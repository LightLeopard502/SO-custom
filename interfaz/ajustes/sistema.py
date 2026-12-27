"""Lo que leen y cambian los Ajustes de Aurora, página a página.

leer(pagina)        -> dict con lo que enseña esa página
hacer(accion, *a)   -> hace un cambio; devuelve "" si fue bien o un texto con el problema

Todo se hace con las herramientas que ya trae el sistema (nmcli, bluetoothctl, pactl,
kscreen-doctor, powerprofilesctl, timedatectl...) y con las órdenes de Aurora (aurora-tema,
aurora-dock, aurora-control...). Si falta una herramienta, la página lo dice y no se rompe.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
AURORA = CONF / "aurora"
DIR = Path(__file__).resolve().parent
QDBUS = shutil.which("qdbus6") or shutil.which("qdbus") or "qdbus6"
KWRITE = shutil.which("kwriteconfig6") or "kwriteconfig6"
KREAD = shutil.which("kreadconfig6") or "kreadconfig6"


# ------------------------------------------------------------------ utilidades
def sh(*orden, t=4, entrada=None):
    """Salida de una orden (vacía si falla o no existe)."""
    try:
        r = subprocess.run(orden, capture_output=True, text=True, timeout=t, input=entrada,
                           env={**os.environ, "LC_ALL": "C"})
        return r.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def corre(*orden, t=20):
    """Ejecuta y devuelve "" si fue bien, o el error en una línea."""
    try:
        r = subprocess.run(orden, capture_output=True, text=True, timeout=t)
    except FileNotFoundError:
        return f"Falta el programa «{orden[0]}»"
    except subprocess.TimeoutExpired:
        return "Ha tardado demasiado"
    except OSError as e:
        return str(e)
    if r.returncode != 0:
        msg = (r.stderr or r.stdout or "").strip().splitlines()
        return msg[-1] if msg else "No se ha podido hacer"
    return ""


def lanzar(*orden):
    try:
        subprocess.Popen(orden, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return ""
    except OSError:
        return f"Falta el programa «{orden[0]}»"


def orden_aurora(nombre):
    """La orden instalada o, si se prueba desde el repositorio, la de interfaz/bin."""
    return shutil.which(nombre) or str(DIR.parent / "bin" / nombre)


def hay(nombre):
    return shutil.which(nombre) is not None


def leer_kv(f, defecto=None):
    c = dict(defecto or {})
    try:
        for linea in Path(f).read_text().splitlines():
            if "=" in linea and not linea.lstrip().startswith("#"):
                k, v = linea.split("=", 1)
                c[k.strip()] = v.strip()
    except OSError:
        pass
    return c


def kleer(archivo, grupos, clave, defecto=""):
    args = [KREAD, "--file", archivo]
    for g in grupos:
        args += ["--group", g]
    v = sh(*args, "--key", clave, "--default", str(defecto))
    return v if v != "" else str(defecto)


def kescribir(archivo, grupos, clave, valor, tipo=None):
    args = [KWRITE, "--file", archivo]
    for g in grupos:
        args += ["--group", g]
    args += ["--key", clave]
    if tipo:
        args += ["--type", tipo]
    return corre(*args, str(valor))


def kcm(nombre):
    """Abre un módulo de los ajustes de KDE (lo técnico, en su propia ventana)."""
    if hay("kcmshell6"):
        return lanzar("kcmshell6", nombre)
    return lanzar("systemsettings", nombre)


def control_estado():
    try:
        return json.loads(sh(orden_aurora("aurora-control"), "estado", t=6) or "{}")
    except ValueError:
        return {}


def senal_a_barras(s):
    try:
        s = int(s)
    except (TypeError, ValueError):
        return 0
    return 3 if s >= 67 else 2 if s >= 34 else 1


# ------------------------------------------------------------------ Wi-Fi
def _dispositivo(tipo):
    for linea in sh("nmcli", "-t", "-f", "DEVICE,TYPE", "device").splitlines():
        d, _, t = linea.rpartition(":")
        if t == tipo:
            return d
    return ""


def _partir_nmcli(linea):
    """nmcli -t separa con «:» y escapa los «:» de dentro como «\\:»."""
    partes, actual, i = [], "", 0
    while i < len(linea):
        c = linea[i]
        if c == "\\" and i + 1 < len(linea):
            actual += linea[i + 1]
            i += 2
            continue
        if c == ":":
            partes.append(actual)
            actual = ""
        else:
            actual += c
        i += 1
    partes.append(actual)
    return partes


def wifi(escanear=False):
    d = {"hay": False, "on": False, "actual": None, "redes": []}
    if not hay("nmcli"):
        d["falta"] = "nmcli"
        return d
    d["on"] = sh("nmcli", "-t", "radio", "wifi") == "enabled"
    d["hay"] = bool(_dispositivo("wifi"))
    if not d["hay"] or not d["on"]:
        return d
    conocidas = set()
    for linea in sh("nmcli", "-t", "-f", "NAME,TYPE", "connection", "show").splitlines():
        p = _partir_nmcli(linea)
        if len(p) >= 2 and p[1] in ("802-11-wireless", "wifi"):
            conocidas.add(p[0])
    lista = sh("nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY,FREQ", "device", "wifi", "list",
               "--rescan", "yes" if escanear else "auto", t=15)
    vistas = {}
    for linea in lista.splitlines():
        p = _partir_nmcli(linea)
        if len(p) < 5 or not p[1]:
            continue
        uso, ssid, senal, seg, freq = p[:5]
        r = {"ssid": ssid, "senal": int(senal or 0), "barras": senal_a_barras(senal),
             "segura": bool(seg and seg != "--"), "conocida": ssid in conocidas,
             "banda": "5 GHz" if freq.startswith("5") or freq.startswith("6") else "2,4 GHz"}
        if uso == "*":
            d["actual"] = r
            continue
        if ssid not in vistas or vistas[ssid]["senal"] < r["senal"]:
            vistas[ssid] = r
    if d["actual"]:
        vistas.pop(d["actual"]["ssid"], None)
    d["redes"] = sorted(vistas.values(), key=lambda r: (not r["conocida"], -r["senal"]))[:14]
    return d


def wifi_conectar(ssid, clave=""):
    conocidas = sh("nmcli", "-t", "-f", "NAME", "connection", "show").splitlines()
    if ssid in conocidas and not clave:
        return corre("nmcli", "connection", "up", "id", ssid, t=40)
    args = ["nmcli", "device", "wifi", "connect", ssid]
    if clave:
        args += ["password", clave]
    err = corre(*args, t=45)
    if err and ("Secrets were required" in err or "property is invalid" in err or "802-11-wireless-security" in err):
        return "CLAVE"
    return err


def wifi_desconectar():
    dev = _dispositivo("wifi")
    return corre("nmcli", "device", "disconnect", dev) if dev else "No hay Wi-Fi"


# ------------------------------------------------------------------ Bluetooth
def bluetooth():
    d = {"hay": False, "on": False, "dispositivos": []}
    if not hay("bluetoothctl"):
        d["falta"] = "bluetoothctl"
        return d
    s = sh("bluetoothctl", "show", t=3)
    if not s or "No default controller" in s:
        return d
    d["hay"] = True
    d["on"] = "Powered: yes" in s
    emparejados = sh("bluetoothctl", "devices", "Paired", t=3) or sh("bluetoothctl", "paired-devices", t=3)
    for linea in emparejados.splitlines():
        m = re.match(r"Device\s+([0-9A-F:]{17})\s+(.*)", linea.strip())
        if not m:
            continue
        info = sh("bluetoothctl", "info", m.group(1), t=3)
        icono = re.search(r"Icon:\s*(\S+)", info)
        bateria = re.search(r"Battery Percentage:.*\((\d+)\)", info)
        d["dispositivos"].append({
            "mac": m.group(1), "nombre": m.group(2),
            "conectado": "Connected: yes" in info,
            "tipo": _tipo_bt(icono.group(1) if icono else ""),
            "bateria": int(bateria.group(1)) if bateria else -1})
    d["dispositivos"].sort(key=lambda x: (not x["conectado"], x["nombre"].lower()))
    return d


def _tipo_bt(icono):
    if "headset" in icono or "headphone" in icono or "audio" in icono:
        return "Auriculares"
    if "mouse" in icono:
        return "Ratón"
    if "keyboard" in icono:
        return "Teclado"
    if "phone" in icono:
        return "Móvil"
    if "gaming" in icono or "joystick" in icono:
        return "Mando"
    return "Dispositivo"


# ------------------------------------------------------------------ Red
def red():
    d = {"conexiones": [], "vpn": []}
    if not hay("nmcli"):
        d["falta"] = "nmcli"
        return d
    for linea in sh("nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device").splitlines():
        p = _partir_nmcli(linea)
        if len(p) < 4 or p[1] not in ("ethernet", "wifi"):
            continue
        dev, tipo, estado, con = p[:4]
        c = {"dispositivo": dev, "tipo": "Cable" if tipo == "ethernet" else "Wi-Fi",
             "conectado": estado.startswith("connected"), "nombre": con, "ip": "", "puerta": "", "dns": ""}
        if c["conectado"]:
            for l in sh("nmcli", "-t", "-f", "IP4.ADDRESS,IP4.GATEWAY,IP4.DNS", "device", "show", dev).splitlines():
                k, _, v = l.partition(":")
                if k.startswith("IP4.ADDRESS") and not c["ip"]:
                    c["ip"] = v.split("/")[0]
                elif k.startswith("IP4.GATEWAY"):
                    c["puerta"] = v
                elif k.startswith("IP4.DNS") and not c["dns"]:
                    c["dns"] = v
        d["conexiones"].append(c)
    activas = set(sh("nmcli", "-t", "-f", "NAME", "connection", "show", "--active").splitlines())
    for linea in sh("nmcli", "-t", "-f", "NAME,TYPE", "connection", "show").splitlines():
        p = _partir_nmcli(linea)
        if len(p) >= 2 and p[1] in ("vpn", "wireguard"):
            d["vpn"].append({"nombre": p[0], "activa": p[0] in activas})
    return d


# ------------------------------------------------------------------ Servidores
def servidores():
    try:
        d = json.loads(sh(orden_aurora("aurora-estado"), "servidores", t=10) or "{}")
    except ValueError:
        d = {}
    d.setdefault("servidores", [])
    d.setdefault("config", str(AURORA / "servidores.conf"))
    return d


# ------------------------------------------------------------------ Notificaciones
def notificaciones():
    c = control_estado()
    isla = leer_kv(AURORA / "isla.conf", {})
    return {"noMolestar": bool(c.get("nm")),
            "criticas": kleer("plasmanotifyrc", ["Notifications"], "CriticalInFullscreen", "false") == "true",
            "posicion": kleer("plasmanotifyrc", ["Notifications"], "PopupPosition", "CloseToWidget"),
            "whatsapp": isla.get("WHATSAPP", "1") == "1"}


# ------------------------------------------------------------------ Sonido
def _fuentes():
    if not hay("pactl"):
        return []
    defecto = sh("pactl", "get-default-source")
    lista, actual = [], None
    for linea in sh("pactl", "list", "sources", t=4).splitlines():
        linea = linea.strip()
        if linea.startswith("Name:"):
            actual = {"id": linea.split(":", 1)[1].strip(), "nombre": ""}
            if not actual["id"].endswith(".monitor"):
                lista.append(actual)
        elif linea.startswith("Description:") and actual is not None:
            actual["nombre"] = linea.split(":", 1)[1].strip()
    for f in lista:
        f["activa"] = f["id"] == defecto
        f["nombre"] = (f["nombre"] or f["id"]).replace("Monitor of ", "")
    return lista


def _vol_micro():
    m = re.search(r"(\d+)%", sh("pactl", "get-source-volume", "@DEFAULT_SOURCE@"))
    return int(m.group(1)) if m else 0


def sonido():
    c = control_estado()
    d = {"volumen": c.get("vol", 0), "mudo": bool(c.get("mudo")), "salidas": c.get("salidas", []),
         "entradas": _fuentes(), "micro": _vol_micro() if hay("pactl") else 0,
         "microMudo": "yes" in sh("pactl", "get-source-mute", "@DEFAULT_SOURCE@")}
    if not hay("pactl"):
        d["falta"] = "pactl"
    return d


# ------------------------------------------------------------------ Pantalla
def pantalla():
    d = {"pantallas": [], "brillo": -1}
    if hay("kscreen-doctor"):
        try:
            j = json.loads(sh("kscreen-doctor", "-j", t=6) or "{}")
        except ValueError:
            j = {}
        for o in j.get("outputs", []):
            if not o.get("connected", True) or not o.get("enabled", True):
                continue
            modos = {}
            actual = str(o.get("currentModeId", ""))
            res_actual, hz_actual = "", 0
            for m in o.get("modes", []):
                tam = m.get("size", {})
                w, h = tam.get("width", 0), tam.get("height", 0)
                hz = round(float(m.get("refreshRate", 0)))
                clave = f"{w}x{h}"
                modos.setdefault(clave, {"w": w, "h": h, "hz": set(), "ids": {}})
                modos[clave]["hz"].add(hz)
                modos[clave]["ids"][hz] = str(m.get("id"))
                if str(m.get("id")) == actual:
                    res_actual, hz_actual = clave, hz
            orden = sorted(modos.values(), key=lambda m: -(m["w"] * m["h"]))
            resoluciones = [{"clave": f"{m['w']}x{m['h']}", "texto": f"{m['w']} × {m['h']}"
                             + (" (recomendada)" if i == 0 else "")} for i, m in enumerate(orden)]
            hz = sorted(modos.get(res_actual, {"hz": set()})["hz"], reverse=True)
            nombre = o.get("name", "")
            d["pantallas"].append({
                "nombre": nombre,
                "titulo": _nombre_pantalla(nombre, o),
                "principal": o.get("priority", 1) == 1,
                "resolucion": res_actual, "resoluciones": resoluciones,
                "hz": hz_actual, "frecuencias": [{"clave": str(x), "texto": f"{x} Hz"} for x in hz],
                "escala": round(float(o.get("scale", 1)) * 100),
                "vrr": o.get("vrrPolicy", None) if "vrrPolicy" in o else None,
                "modos": {k: v["ids"] for k, v in ((k, {"ids": {str(h): i for h, i in m["ids"].items()}})
                                                   for k, m in modos.items())},
            })
    c = control_estado()
    d["brillo"] = c.get("brillo", -1)
    d["luzNocturna"] = kleer("kwinrc", ["NightColor"], "Active", "false") == "true"
    modo = kleer("kwinrc", ["NightColor"], "Mode", "Automatic")
    d["luzModo"] = {"Automatic": "auto", "Location": "auto", "Times": "horario", "Constant": "siempre"}.get(modo, "auto")
    try:
        temp = int(kleer("kwinrc", ["NightColor"], "NightTemperature", "4500"))
    except ValueError:
        temp = 4500
    d["calidez"] = round((6500 - max(1000, min(6500, temp))) / 55)   # 6500 K = 0 %, 1000 K = 100 %
    return d


def _nombre_pantalla(nombre, o):
    if nombre.startswith(("eDP", "LVDS")):
        return "Pantalla del portátil"
    if nombre.startswith("Virtual"):
        return "Pantalla de la máquina virtual"
    return "Monitor" + (f" {o['model']}" if o.get("model") else "")


def pantalla_modo(nombre, res, hz=""):
    p = next((x for x in pantalla()["pantallas"] if x["nombre"] == nombre), None)
    if not p or res not in p["modos"]:
        return "No encuentro ese modo"
    ids = p["modos"][res]
    elegido = ids.get(str(hz)) if hz else None
    if not elegido:
        elegido = ids[max(ids, key=lambda x: int(x))]
    return corre("kscreen-doctor", f"output.{nombre}.mode.{elegido}")


def luz_nocturna(activa=None, modo=None, calidez=None):
    errs = []
    if activa is not None:
        errs.append(kescribir("kwinrc", ["NightColor"], "Active", "true" if activa else "false", "bool"))
    if modo is not None:
        m = {"auto": "Automatic", "horario": "Times", "siempre": "Constant"}[modo]
        errs.append(kescribir("kwinrc", ["NightColor"], "Mode", m))
        if m == "Times":
            errs.append(kescribir("kwinrc", ["NightColor"], "EveningBeginFixed", "2000"))
            errs.append(kescribir("kwinrc", ["NightColor"], "MorningBeginFixed", "0700"))
    if calidez is not None:
        temp = round(6500 - max(0, min(100, int(calidez))) * 55)
        errs.append(kescribir("kwinrc", ["NightColor"], "NightTemperature", str(temp)))
    sh(QDBUS, "org.kde.KWin", "/KWin", "reconfigure")
    return next((e for e in errs if e), "")


# ------------------------------------------------------------------ Aspecto y fondo
def _iconos_mod():
    try:
        import importlib.util
        from importlib.machinery import SourceFileLoader
        cargador = SourceFileLoader("aurora_iconos", orden_aurora("aurora-iconos"))
        spec = importlib.util.spec_from_loader("aurora_iconos", cargador)
        mod = importlib.util.module_from_spec(spec)
        cargador.exec_module(mod)
        return mod
    except Exception:  # noqa: BLE001
        return None


_ICONOS = None


def aspecto():
    global _ICONOS
    if _ICONOS is None:
        _ICONOS = _iconos_mod() or False
    t = leer_kv(AURORA / "tema.conf", {"MODO": "auto", "CLARO_DESDE": "8", "OSCURO_DESDE": "20"})
    i = leer_kv(AURORA / "iconos.conf", {"ESTILO": "normal", "COLOR": "#A58BFF"})
    colores = [{"nombre": k, "hex": v} for k, v in _ICONOS.COLORES.items()] if _ICONOS else []
    return {"modo": t["MODO"], "claroDesde": int(t["CLARO_DESDE"] or 8), "oscuroDesde": int(t["OSCURO_DESDE"] or 20),
            "estilo": i["ESTILO"], "color": i["COLOR"].upper(), "colores": colores,
            "cristal": int(leer_kv(AURORA / "cristal.conf", {"NIVEL": "50"})["NIVEL"] or 50),
            "acento": kleer("kdeglobals", ["General"], "AccentColor", "")}


def poner_horas(claro, oscuro):
    claro, oscuro = max(0, min(23, int(claro))), max(0, min(23, int(oscuro)))
    if claro == oscuro:
        return "Las dos horas no pueden ser la misma"
    f = AURORA / "tema.conf"
    try:
        texto = f.read_text()
    except OSError:
        texto = "MODO=auto\n"
    for k, v in (("CLARO_DESDE", claro), ("OSCURO_DESDE", oscuro), ("HORARIO", "horas")):
        if re.search(rf"^{k}=", texto, re.M):
            texto = re.sub(rf"^{k}=.*$", f"{k}={v}", texto, flags=re.M)
        else:
            texto += f"{k}={v}\n"
    AURORA.mkdir(parents=True, exist_ok=True)
    f.write_text(texto)
    if leer_kv(f, {"MODO": "auto"})["MODO"] == "auto":
        lanzar(orden_aurora("aurora-tema"), "auto")
    return ""


def poner_color_iconos(hexa):
    c = leer_kv(AURORA / "iconos.conf", {"ESTILO": "normal"})
    if c["ESTILO"] == "tintado":
        return lanzar(orden_aurora("aurora-iconos"), "tintado", hexa.upper())
    AURORA.mkdir(parents=True, exist_ok=True)
    (AURORA / "iconos.conf").write_text(
        "# Estilo de los iconos: normal, tintado o cristal (cámbialo con aurora-iconos)\n"
        f"ESTILO={c['ESTILO']}\nCOLOR={hexa.upper()}\n")
    return ""


MINIS = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache")) / "aurora" / "ajustes"


def miniatura(ruta, ancho=480):
    f = Path(ruta)
    if not f.is_file():
        return ""
    try:
        from PIL import Image
        MINIS.mkdir(parents=True, exist_ok=True)
        m = MINIS / (re.sub(r"[^A-Za-z0-9]", "_", str(f))[-80:] + ".jpg")
        if not m.exists() or m.stat().st_mtime < f.stat().st_mtime:
            with Image.open(f) as im:
                im = im.convert("RGB")
                im.thumbnail((ancho, ancho))
                im.save(m, quality=90)
        return m.as_uri()
    except Exception:  # noqa: BLE001
        return f.as_uri()


DINAMICO = [Path("/usr/local/share/aurora/fondo-dinamico"), DIR.parent / "fondos/dinamico"]
CLASICO = [Path("/usr/local/share/wallpapers/Aurora/contents/images"), DIR.parent / "fondos/Aurora/contents/images"]


def _primera(carpetas, patron="*"):
    for c in carpetas:
        if c.is_dir():
            fs = sorted(c.glob(patron))
            if fs:
                return fs[0]
    return None


def fondo():
    conf = leer_kv(AURORA / "fondo.conf", {"FONDO": "dinamico"})
    momentos = []
    for n in ("2-amanecer", "4-mediodia", "6-atardecer", "8-noche"):
        f = _primera(DINAMICO, f"{n}.jpg")
        momentos.append(miniatura(f) if f else "")
    clasico = _primera(CLASICO)
    propio = conf.get("PROPIO", "")
    return {"fondo": conf["FONDO"], "momentos": momentos,
            "clasico": miniatura(clasico) if clasico else "",
            "propio": miniatura(propio) if propio else "", "rutaPropia": propio}


def fondo_propio(ruta):
    ruta = ruta.replace("file://", "")
    if not Path(ruta).is_file():
        return "No encuentro esa imagen"
    f = AURORA / "fondo.conf"
    conf = leer_kv(f, {"FONDO": "dinamico"})
    conf["FONDO"] = "propio"
    conf["PROPIO"] = ruta
    AURORA.mkdir(parents=True, exist_ok=True)
    f.write_text("# Fondo de pantalla: dinamico, clasico o propio (lo cambia Ajustes > Fondo)\n"
                 + "".join(f"{k}={v}\n" for k, v in conf.items()))
    err = corre("plasma-apply-wallpaperimage", ruta)
    kescribir("kscreenlockerrc", ["Greeter", "Wallpaper", "org.kde.image", "General"], "Image", "file://" + ruta)
    return err


def poner_fondo(modo):
    if modo in ("dinamico", "clasico"):
        return lanzar(orden_aurora("aurora-fondo"), modo)
    ruta = leer_kv(AURORA / "fondo.conf", {}).get("PROPIO", "")
    return fondo_propio(ruta) if ruta else "Elige primero una imagen"


# ------------------------------------------------------------------ Dock e isla
def dock():
    c = leer_kv(AURORA / "dock.conf", {"MODO": "inteligente", "ESTILO": "aurora"})
    return {"modo": c["MODO"], "estilo": "clasico" if c["ESTILO"] == "clasico" else "aurora",
            "iconos": barra_iconos()}


ESQUINAS = {"ArribaIzquierda": "nada", "ArribaDerecha": "todas", "AbajoIzquierda": "nada", "AbajoDerecha": "nada"}


def ventanas():
    return {"esquinas": {c: kleer("kwinrc", ["Effect-aurora_todas"], c, v) for c, v in ESQUINAS.items()}}


def poner_esquina(cual, que):
    if cual not in ESQUINAS or que not in ("nada", "todas", "escritorio", "apps", "bloquear"):
        return "Esa esquina no existe"
    return kescribir("kwinrc", ["Effect-aurora_todas"], cual, que) or \
        corre("qdbus6", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects.reconfigureEffect", "aurora_todas")


def barra_iconos():
    try:
        return json.loads(sh(orden_aurora("aurora-barra"), "estado"))
    except (ValueError, TypeError):
        return []


def _isla_mod():
    import importlib.util
    for d in (Path("/usr/local/share/aurora/isla"), DIR.parent / "isla"):
        f = d / "ajustes.py"
        if f.is_file():
            spec = importlib.util.spec_from_file_location("aurora_isla_ajustes", f)
            m = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(m)
            return m
    return None


def isla():
    m = _isla_mod()
    if not m:
        return {"opciones": [], "falta": "la isla"}
    conf = m.leer()
    ops = [{"clave": k, "texto": t, "activa": conf.get(k, "0" if k == "RESUMEN_NOCHE" else "1") == "1"} for k, t in m.OPCIONES]
    barra = {"estilo": conf.get("BARRA_ESTILO", "aurora"), "mover": conf.get("BARRA_MOVER", "1") != "0",
             "rodar": conf.get("BARRA_RODAR", "1") != "0", "quieta": conf.get("BARRA_QUIETA", "1") != "0"}
    return {"opciones": ops, "ciudad": conf.get("CIUDAD", ""), "calendario": bool(conf.get("CALENDARIO_URL")),
            "barra": barra}


def isla_poner(clave, valor):
    m = _isla_mod()
    if not m:
        return "No encuentro la isla"
    m.guardar({clave: valor})     # guarda y reinicia la isla
    return ""


# ------------------------------------------------------------------ Auraxia
AURAXIA = CONF / "auraxia" / "config.json"


def auraxia():
    try:
        c = json.loads(AURAXIA.read_text())
    except (OSError, ValueError):
        c = {}
    modelos = []
    for linea in sh("ollama", "list", t=6).splitlines()[1:]:
        n = linea.split()
        if n:
            modelos.append(n[0])
    actual = c.get("modelo_local", "qwen3.5:9b")
    return {"modelo": actual, "modelos": [{"clave": m, "texto": m} for m in (modelos or [actual])],
            "control": bool(c.get("control", False)), "ollama": hay("ollama"), **oyente()}


# «Oye Auraxia» (aurora-oyente): ~/.config/aurora/oyente.conf
OYENTE = CONF / "aurora" / "oyente.conf"
OYENTE_DIR = Path("/usr/local/share/aurora/oyente")


def _oyente_conf():
    c = {"ACTIVO": "1", "SENSIBILIDAD": "normal", "TIN": "1", "SEGUIR": "1", "VOZ": "0",
         "PAUSA_JUEGO": "1", "PAUSA_MUSICA": "1", "PAUSA_BLOQUEO": "1"}
    try:
        for l in OYENTE.read_text().splitlines():
            if "=" in l and not l.lstrip().startswith("#"):
                k, v = l.split("=", 1)
                c[k.strip().upper()] = v.strip()
    except OSError:
        pass
    return c


def oyente():
    c = _oyente_conf()
    s = lambda k: c.get(k, "0") == "1"
    activo = s("ACTIVO")
    estado, motivo = ("activo" if activo else "apagado"), ""
    if activo:
        # el propio servicio sabe si está en pausa (modo juego, música alta...)
        r = sh("aurora-oyente", "estado", t=4)
        if r.rstrip().endswith("· detenido"):
            # el servicio no está en marcha (se cerró o no arrancó): se arranca ya, en vez de enseñar
            # «Escuchando» sin estar escuchando de verdad
            try:
                subprocess.Popen(["aurora-oyente"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                 start_new_session=True)
                estado = "arrancando"
            except OSError:
                estado = "detenido"
        elif " · " in r and "sin pausas" not in r:
            estado, motivo = "pausa", r.rsplit(" · ", 1)[-1].strip()
    voces = Path("/usr/local/share/aurora/voz")
    return {"activo": activo, "oyente": estado, "motivo": motivo, "sensibilidad": c.get("SENSIBILIDAD", "normal"),
            "tin": s("TIN"), "seguir": s("SEGUIR"), "voz": s("VOZ"), "pausaJuego": s("PAUSA_JUEGO"),
            "pausaMusica": s("PAUSA_MUSICA"), "pausaBloqueo": s("PAUSA_BLOQUEO"),
            "oyenteModelo": (OYENTE_DIR / "modelos" / "auraxia.onnx").exists() or not OYENTE_DIR.exists(),
            "hayVoz": voces.is_dir() and any(voces.glob("*.onnx"))}


def oyente_poner(clave, valor):
    c = _oyente_conf()
    c[clave.upper()] = str(valor)
    OYENTE.parent.mkdir(parents=True, exist_ok=True)
    OYENTE.write_text("# «Oye Auraxia» (lo cambian Ajustes → Auraxia, el Centro de control y Super+Mayús+A)\n"
                      + "".join(f"{k}={v}\n" for k, v in c.items()))
    return ""


def auraxia_poner(clave, valor):
    try:
        c = json.loads(AURAXIA.read_text())
    except (OSError, ValueError):
        c = {}
    c[clave] = valor
    AURAXIA.parent.mkdir(parents=True, exist_ok=True)
    AURAXIA.write_text(json.dumps(c, indent=2, ensure_ascii=False))
    return ""


# ------------------------------------------------------------------ Teclado y ratón
ATAJOS = [
    ("Super", "Abrir las aplicaciones"), ("Super + Espacio", "Buscar"), ("Super + A", "Auraxia"),
    ("Super + D", "Dictar por voz"), ("Super + Mayús + S", "Captura inteligente"),
    ("Super + V", "Portapapeles"), ("Super + E", "Archivos"), ("Super + T", "Traducir lo seleccionado"),
    ("Super + Mayús + E", "Escribir con Auraxia"), ("Espacio, en Archivos", "Vista rápida"),
    ("Super + ← / →", "Ventana a media pantalla"), ("Super + ↑", "Maximizar"),
    ("Super + Ctrl + D", "Ver el escritorio"), ("Alt + Tab", "Cambiar de ventana"),
    ("Super + Mayús + W", "Todas las ventanas"),
]


def teclado():
    capas = kleer("kxkbrc", ["Layout"], "LayoutList", "es")
    nombres = {"es": "Español", "us": "Inglés (EE. UU.)", "gb": "Inglés (Reino Unido)", "latam": "Español (Latinoamérica)",
               "fr": "Francés", "de": "Alemán", "pt": "Portugués", "it": "Italiano"}
    return {"distribuciones": [nombres.get(x, x) for x in capas.split(",") if x],
            "atajos": [{"tecla": a, "que": b} for a, b in ATAJOS],
            "repeticion": kleer("kcminputrc", ["Keyboard"], "RepeatRate", "25")}


def raton():
    zurdo = kleer("kcminputrc", ["Mouse"], "XLbInptLeftHanded", "false") == "true"
    return {"zurdo": zurdo, "natural": kleer("kcminputrc", ["Mouse"], "XLbInptNaturalScroll", "false") == "true"}


# ------------------------------------------------------------------ Mi móvil e impresoras
def movil():
    d = {"kdeconnect": hay("kdeconnect-cli"), "dispositivos": [], "scrcpy": hay("scrcpy")}
    if d["kdeconnect"]:
        conectados = set(sh("kdeconnect-cli", "-a", "--id-only", t=5).split())
        for linea in sh("kdeconnect-cli", "-l", "--id-name-only", t=5).splitlines():
            ident, _, nombre = linea.partition(" ")
            if ident:
                d["dispositivos"].append({"id": ident, "nombre": nombre or ident, "conectado": ident in conectados})
    return d


def impresoras():
    d = {"impresoras": [], "hay": hay("lpstat")}
    defecto = sh("lpstat", "-d").rpartition(":")[2].strip()
    for linea in sh("lpstat", "-p").splitlines():
        m = re.match(r"printer\s+(\S+)\s+(.*)", linea)
        if m:
            d["impresoras"].append({"nombre": m.group(1).replace("_", " "), "id": m.group(1),
                                    "defecto": m.group(1) == defecto,
                                    "estado": "Lista" if "idle" in m.group(2) else
                                    "Imprimiendo" if "printing" in m.group(2) else "Parada"})
    return d


# ------------------------------------------------------------------ Energía y privacidad
def energia():
    perfil = sh("powerprofilesctl", "get") if hay("powerprofilesctl") else ""
    perfiles = sh("powerprofilesctl", "list") if perfil else ""
    def seg(grupo, clave, defecto):
        try:
            return int(kleer("powerdevilrc", ["AC", grupo], clave, defecto))
        except ValueError:
            return int(defecto)
    return {"perfil": perfil, "rendimiento": "performance" in perfiles,
            "pantalla": seg("Display", "TurnOffDisplayIdleTimeoutSec", "600") // 60,
            "suspender": seg("SuspendAndShutdown", "AutoSuspendIdleTimeoutSec", "0") // 60,
            "bateria": Path("/sys/class/power_supply/BAT0").exists() or Path("/sys/class/power_supply/BAT1").exists()}


def energia_tiempo(que, minutos):
    minutos = int(minutos)
    if que == "pantalla":
        err = kescribir("powerdevilrc", ["AC", "Display"], "TurnOffDisplayIdleTimeoutSec", str(minutos * 60 if minutos else -1))
        kescribir("powerdevilrc", ["AC", "Display"], "TurnOffDisplayWhenIdle", "true" if minutos else "false", "bool")
    else:
        err = kescribir("powerdevilrc", ["AC", "SuspendAndShutdown"], "AutoSuspendIdleTimeoutSec", str(minutos * 60))
        kescribir("powerdevilrc", ["AC", "SuspendAndShutdown"], "AutoSuspendAction", "1" if minutos else "0")
    sh(QDBUS, "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement",
       "org.kde.Solid.PowerManagement.reparseConfiguration")
    return err


def _permisos():
    if str(DIR.parent / "permisos") not in sys.path:
        sys.path.insert(0, str(DIR.parent / "permisos"))
    import permisos
    return permisos


def marca_permisos():
    p = _permisos()
    return [f.stat().st_mtime_ns if f.exists() else 0 for f in (p.CONF, p.AHORA)]


def privacidad():
    try:
        minutos = int(kleer("kscreenlockerrc", ["Daemon"], "Timeout", "5"))
    except ValueError:
        minutos = 5
    return {"bloqueo": kleer("kscreenlockerrc", ["Daemon"], "Autolock", "true") != "false",
            "minutos": minutos, "permisos": _permisos().resumen(),
            "alDespertar": kleer("kscreenlockerrc", ["Daemon"], "LockOnResume", "true") != "false",
            "recientes": kleer("kactivitymanagerdrc", ["Plugins"], "org.kde.ActivityManager.ResourceScoringEnabled", "true") != "false"}


def borrar_recientes():
    for f in (HOME / ".local/share/recently-used.xbel",):
        try:
            f.unlink()
        except OSError:
            pass
    for d in (HOME / ".local/share/RecentDocuments",):
        if d.is_dir():
            for f in d.iterdir():
                try:
                    f.unlink()
                except OSError:
                    pass
    return ""


# ------------------------------------------------------------------ Usuarios, hora, actualizaciones, general
def usuarios():
    usuario = os.environ.get("USER") or HOME.name
    nombre = ""
    for linea in sh("getent", "passwd", usuario).splitlines():
        partes = linea.split(":")
        if len(partes) > 4:
            nombre = partes[4].split(",")[0]
    grupos = sh("id", "-nG").split()
    cara = next((f for f in (HOME / ".face.icon", HOME / ".face",
                             Path(f"/var/lib/AccountsService/icons/{usuario}")) if f.is_file()), None)
    # la foto de serie de Kubuntu (el logo de KDE) no se enseña: van las iniciales
    if cara and subprocess.run(["aurora-avatar", "es-de-serie", str(cara)],
                               capture_output=True).returncode == 0:
        cara = None
    # la foto con las iniciales que pone Aurora no hace falta: Ajustes las dibuja igual (y más nítidas)
    propia = HOME / ".local/share/aurora/avatar.png"
    try:
        if cara and propia.is_file() and cara.read_bytes() == propia.read_bytes():
            cara = None
    except OSError:
        pass
    return {"usuario": usuario, "nombre": nombre or usuario, "admin": "sudo" in grupos or "wheel" in grupos,
            "foto": foto_redonda(cara, 256) if cara else "", "iniciales": _iniciales(nombre or usuario)}


def foto_redonda(ruta, lado=256):
    # foto de perfil recortada en círculo (PNG con transparencia: sin esquinas negras)
    f = Path(ruta)
    try:
        from PIL import Image, ImageDraw
        MINIS.mkdir(parents=True, exist_ok=True)
        m = MINIS / ("cara_" + re.sub(r"[^A-Za-z0-9]", "_", str(f))[-70:] + ".png")
        if not m.exists() or m.stat().st_mtime < f.stat().st_mtime:
            with Image.open(f) as im:
                im = im.convert("RGBA")
                c = min(im.size)
                im = im.crop(((im.width - c) // 2, (im.height - c) // 2, (im.width + c) // 2, (im.height + c) // 2))
                im = im.resize((lado * 4, lado * 4), Image.LANCZOS)
                mascara = Image.new("L", im.size, 0)
                ImageDraw.Draw(mascara).ellipse((0, 0, im.width - 1, im.height - 1), fill=255)
                im.putalpha(Image.composite(im.getchannel("A"), mascara, mascara))
                im.resize((lado, lado), Image.LANCZOS).save(m)
        return m.as_uri()
    except Exception:  # noqa: BLE001
        return miniatura(ruta, lado)


def _iniciales(n):
    p = [x for x in re.split(r"[\s._-]+", n) if x]
    return (p[0][0] + (p[1][0] if len(p) > 1 else "")).upper() if p else "?"


def hora():
    d = {}
    for linea in sh("timedatectl", "show").splitlines():
        k, _, v = linea.partition("=")
        d[k] = v
    zona = d.get("Timezone", "")
    return {"zona": zona, "zonaTexto": zona.replace("_", " ").replace("/", " · "),
            "auto": d.get("NTP", "no") == "yes", "sincronizada": d.get("NTPSynchronized", "no") == "yes",
            "zonas": [{"clave": z, "texto": t} for z, t in ZONAS],
            "ahora": time.strftime("%H:%M")}


ZONAS = [("Europe/Madrid", "España (península)"), ("Atlantic/Canary", "Canarias"),
         ("Europe/London", "Reino Unido"), ("Europe/Lisbon", "Portugal"), ("Europe/Paris", "Francia"),
         ("America/Mexico_City", "México"), ("America/Bogota", "Colombia"), ("America/Argentina/Buenos_Aires", "Argentina"),
         ("America/New_York", "Nueva York"), ("Asia/Tokyo", "Tokio")]


REPO = HOME / "SO-custom"


def actualizaciones(mirar=False):
    d = {"sistema": -1, "flatpak": -1, "aurora": -1, "repo": REPO.is_dir()}
    if mirar:
        simul = sh("apt-get", "-s", "-o", "Debug::NoLocking=1", "upgrade", t=40)
        d["sistema"] = sum(1 for l in simul.splitlines() if l.startswith("Inst "))
        if hay("flatpak"):
            d["flatpak"] = max(0, len(sh("flatpak", "remote-ls", "--updates", "--columns=application", t=40).splitlines()))
        if d["repo"]:
            sh("git", "-C", str(REPO), "fetch", "-q", "origin", t=40)
            n = sh("git", "-C", str(REPO), "rev-list", "--count", "HEAD..@{u}")
            d["aurora"] = int(n) if n.isdigit() else -1
    return d


def terminal(orden):
    """Abre una terminal que hace algo y espera a que lo leas."""
    script = orden + '; echo; read -rp "Listo. Pulsa Intro para cerrar esta ventana."'
    for t in (["konsole", "-e", "bash", "-c", script], ["x-terminal-emulator", "-e", "bash", "-c", script]):
        if hay(t[0]):
            return lanzar(*t)
    return "No encuentro una terminal"


def general():
    os_rel = leer_kv("/etc/os-release", {})
    cpu = ""
    try:
        m = re.search(r"model name\s*:\s*(.*)", Path("/proc/cpuinfo").read_text())
        cpu = re.sub(r"\s+", " ", m.group(1)).replace("(R)", "").replace("(TM)", "").strip() if m else ""
    except OSError:
        pass
    gpu = sh("nvidia-smi", "--query-gpu=name", "--format=csv,noheader") if hay("nvidia-smi") else ""
    if not gpu:
        m = re.search(r"(?:VGA|3D)[^:]*:\s*(.*)", sh("lspci"))
        gpu = m.group(1) if m else ""
        gpu = re.sub(r"\s*\(rev .*\)$", "", gpu)
    ram = 0
    try:
        m = re.search(r"MemTotal:\s*(\d+)", Path("/proc/meminfo").read_text())
        ram = round(int(m.group(1)) / 1024 / 1024) if m else 0
    except OSError:
        pass
    total = usado = 0
    try:
        st = os.statvfs("/")
        total = st.f_blocks * st.f_frsize
        usado = total - st.f_bavail * st.f_frsize
    except OSError:
        pass
    version = sh("git", "-C", str(REPO), "log", "-1", "--format=%cd", "--date=format:%d-%m-%Y") if REPO.is_dir() else ""
    return {"equipo": os.uname().nodename, "sistema": os_rel.get("PRETTY_NAME", "Linux").strip('"'),
            "nucleo": os.uname().release, "cpu": cpu, "gpu": gpu, "ram": ram,
            "discoTotal": round(total / 1e9), "discoUsado": round(usado / 1e9),
            "discoPct": round(usado * 100 / total) if total else 0,
            "plasma": sh("plasmashell", "--version").replace("plasmashell ", ""),
            "version": version}


# ------------------------------------------------------------------ Modos (examen, cine, concentración)
def modos():
    am = orden_aurora("aurora-modo")
    try:
        d = json.loads(sh(am, "estado", t=6) or "{}")
        d["todas"] = json.loads(sh(am, "apps", t=10) or "[]")
    except ValueError:
        d = {"error": "No se pudo leer aurora-modo"}
    return d


# ------------------------------------------------------------------ entrada única
LECTORES = {
    "wifi": wifi, "bluetooth": bluetooth, "red": red, "servidores": servidores,
    "notificaciones": notificaciones, "modos": modos, "sonido": sonido, "pantalla": pantalla, "aspecto": aspecto,
    "fondo": fondo, "dock": dock, "ventanas": ventanas, "isla": isla, "auraxia": auraxia, "teclado": teclado, "raton": raton,
    "movil": movil, "impresoras": impresoras, "energia": energia, "privacidad": privacidad,
    "usuarios": usuarios, "hora": hora, "actualizaciones": actualizaciones, "general": general,
}


def leer(pagina):
    f = LECTORES.get(pagina)
    if not f:
        return {}
    try:
        return f()
    except Exception as e:  # noqa: BLE001  (una página nunca debe tumbar la ventana)
        return {"error": str(e)}


def hacer(accion, args):
    """Acción pedida desde la ventana. args es una lista de textos/números."""
    a = list(args) + [""] * 4
    ctl = orden_aurora("aurora-control")
    acciones = {
        "wifi-on": lambda: corre("nmcli", "radio", "wifi", "on" if a[0] else "off"),
        "wifi-buscar": lambda: (wifi(True), "")[1],
        "wifi-conectar": lambda: wifi_conectar(a[0], a[1]),
        "wifi-desconectar": wifi_desconectar,
        "wifi-olvidar": lambda: corre("nmcli", "connection", "delete", "id", a[0]),
        "bt-on": lambda: corre("bluetoothctl", "power", "on" if a[0] else "off"),
        "bt-conectar": lambda: corre("bluetoothctl", "connect", a[0], t=25),
        "bt-desconectar": lambda: corre("bluetoothctl", "disconnect", a[0]),
        "bt-olvidar": lambda: corre("bluetoothctl", "remove", a[0]),
        "bt-nuevo": lambda: lanzar("bluedevil-wizard") if hay("bluedevil-wizard") else kcm("kcm_bluetooth"),
        "vpn": lambda: corre("nmcli", "connection", "up" if a[1] else "down", "id", a[0], t=40),
        "servidores-editar": lambda: lanzar("xdg-open", a[0]),
        "no-molestar": lambda: corre(ctl, "no-molestar"),
        "modo-poner": lambda: corre(orden_aurora("aurora-modo"), "poner", a[0], str(a[1])),
        "notif-criticas": lambda: kescribir("plasmanotifyrc", ["Notifications"], "CriticalInFullscreen", "true" if a[0] else "false", "bool"),
        "notif-posicion": lambda: kescribir("plasmanotifyrc", ["Notifications"], "PopupPosition", a[0]),
        "volumen": lambda: corre(ctl, "volumen", str(int(a[0]))),
        "mudo": lambda: corre(ctl, "mudo"),
        "salida": lambda: corre(ctl, "salida", a[0]),
        "entrada": lambda: corre("pactl", "set-default-source", a[0]),
        "micro": lambda: corre("pactl", "set-source-volume", "@DEFAULT_SOURCE@", f"{int(a[0])}%"),
        "micro-mudo": lambda: corre("pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle"),
        "brillo": lambda: corre(ctl, "brillo", str(int(a[0]))),
        "resolucion": lambda: pantalla_modo(a[0], a[1]),
        "frecuencia": lambda: pantalla_modo(a[0], a[1], a[2]),
        "escala": lambda: corre("kscreen-doctor", f"output.{a[0]}.scale.{int(a[1]) / 100:g}"),
        "vrr": lambda: corre("kscreen-doctor", f"output.{a[0]}.vrrpolicy.{'automatic' if a[1] else 'never'}"),
        "luz": lambda: luz_nocturna(activa=bool(a[0])),
        "luz-modo": lambda: luz_nocturna(modo=a[0]),
        "calidez": lambda: luz_nocturna(calidez=a[0]),
        "tema": lambda: lanzar(orden_aurora("aurora-tema"), a[0]),
        "horas": lambda: poner_horas(a[0], a[1]),
        "iconos": lambda: lanzar(orden_aurora("aurora-iconos"), *(["tintado", leer_kv(AURORA / "iconos.conf", {"COLOR": "#A58BFF"})["COLOR"]] if a[0] == "tintado" else [a[0]])),
        "cristal": lambda: lanzar(orden_aurora("aurora-cristal"), str(int(a[0]))),
        "color-iconos": lambda: poner_color_iconos(a[0]),
        "fondo": lambda: poner_fondo(a[0]),
        "fondo-propio": lambda: fondo_propio(a[0]),
        "dock": lambda: lanzar(orden_aurora("aurora-dock"), a[0]),
        "barra-icono": lambda: corre(orden_aurora("aurora-barra"), "poner", a[0], "si" if a[1] else "no"),
        "barra-orden": lambda: corre(orden_aurora("aurora-barra"), "orden", a[0]),
        "esquina": lambda: poner_esquina(a[0], a[1]),
        "isla": lambda: isla_poner(a[0], "1" if a[1] else "0"),
        "isla-valor": lambda: isla_poner(a[0], str(a[1])),
        "isla-calendario": lambda: lanzar(orden_aurora("aurora-isla"), "calendario"),
        "auraxia-modelo": lambda: auraxia_poner("modelo_local", a[0]),
        "auraxia-control": lambda: auraxia_poner("control", bool(a[0])),
        "oyente-poner": lambda: oyente_poner(a[0], a[1]),
        "auraxia-abrir": lambda: lanzar(orden_aurora("auraxia")),
        "raton-zurdo": lambda: kescribir("kcminputrc", ["Mouse"], "XLbInptLeftHanded", "true" if a[0] else "false", "bool"),
        "movil-abrir": lambda: lanzar(orden_aurora("aurora-movil")),
        "kdeconnect": lambda: lanzar("kdeconnect-app") if hay("kdeconnect-app") else kcm("kcm_kdeconnect"),
        "impresora-defecto": lambda: corre("lpoptions", "-d", a[0]),
        "perfil": lambda: corre("powerprofilesctl", "set", a[0]),
        "energia-tiempo": lambda: energia_tiempo(a[0], a[1]),
        "bloqueo": lambda: kescribir("kscreenlockerrc", ["Daemon"], "Autolock", "true" if a[0] else "false", "bool"),
        "bloqueo-minutos": lambda: kescribir("kscreenlockerrc", ["Daemon"], "Timeout", str(int(a[0]))),
        "bloqueo-despertar": lambda: kescribir("kscreenlockerrc", ["Daemon"], "LockOnResume", "true" if a[0] else "false", "bool"),
        "permiso": lambda: _permisos().poner(a[0], a[1], bool(a[2])),
        "borrar-recientes": borrar_recientes,
        "hora-auto": lambda: corre("timedatectl", "set-ntp", "true" if a[0] else "false", t=60),
        "zona": lambda: corre("timedatectl", "set-timezone", a[0], t=60),
        "actualizar-sistema": lambda: terminal("sudo apt update && sudo apt full-upgrade -y && flatpak update -y"),
        "actualizar-aurora": lambda: terminal(f"cd {REPO} && git pull && ./instalar.sh --solo interfaz"),
        "kcm": lambda: kcm(a[0]),
        "abrir": lambda: lanzar(*[x for x in a if x]),
        "systemsettings": lambda: lanzar("systemsettings"),
    }
    f = acciones.get(accion)
    if not f:
        return f"No sé hacer «{accion}»"
    try:
        return f() or ""
    except Exception as e:  # noqa: BLE001
        return str(e)
