#!/usr/bin/env python3
"""Qué puede usar cada app: micrófono, cámara, grabar la pantalla y tus documentos.

La isla mira quién los está usando (vigilantes.py) y lo apunta aquí; Ajustes › Privacidad lo enseña y
deja quitárselo a una app. Cómo se le quita de verdad:
  micro      se silencia lo que esa app graba: le llega silencio. Vale para cualquier app.
  pantalla   se corta la imagen que le llega a esa app. Vale para cualquier app.
  camara     igual si la usa por PipeWire. Si la abre ella misma, solo se le puede quitar a las apps
             Flatpak (la próxima vez que se abran); en las demás se avisa de quién la usa.
  documentos solo las apps Flatpak van aparte del sistema: se les quita la carpeta.

  aurora-permisos                      lo que hay, en JSON
  aurora-permisos poner QUE APP si|no
"""
import fcntl
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config")) / "aurora" / "permisos.json"
CORRER = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
AHORA = CORRER / "aurora-permisos.json"        # quién usa qué en este momento (lo escribe la isla)
QUES = ("micro", "camara", "pantalla", "documentos")
PERFIL_WHATSAPP = "share/aurora/whatsapp"


# ------------------------------------------------------------------ lo guardado
def leer():
    try:
        d = json.loads(CONF.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        d = {}
    return {"usos": d.get("usos") or {}, "cortados": d.get("cortados") or {}, "silenciadas": d.get("silenciadas") or []}


def cambiar(fn):
    """Lee, cambia con fn(datos) y guarda, sin que la isla y Ajustes se pisen."""
    CONF.parent.mkdir(parents=True, exist_ok=True)
    with open(CONF.with_suffix(".bloqueo"), "w") as llave:
        fcntl.flock(llave, fcntl.LOCK_EX)
        d = leer()
        fn(d)
        tmp = CONF.with_suffix(".nuevo")
        tmp.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
        tmp.replace(CONF)


def apuntar(que, app):
    def fn(d):
        d["usos"].setdefault(que, {})[app["id"]] = {"nombre": app["nombre"], "icono": app["icono"], "ultima": int(time.time()),
                                                    "directa": app.get("directa", False)}
    cambiar(fn)


def cortado(que, ident, datos=None):
    return ident in (datos or leer())["cortados"].get(que, [])


# ------------------------------------------------------------------ qué app es
def _leer_proc(pid, que):
    try:
        return Path(f"/proc/{pid}/{que}").read_bytes().replace(b"\0", b" ").decode(errors="replace")
    except OSError:
        return ""


def _padre(pid):
    try:
        return int(_leer_proc(pid, "stat").rsplit(")", 1)[1].split()[1])
    except (IndexError, ValueError):
        return 0


def _carpetas_apps():
    datos = [os.environ.get("XDG_DATA_HOME", str(HOME / ".local/share"))]
    datos += os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":")
    datos += ["/var/lib/flatpak/exports/share", str(HOME / ".local/share/flatpak/exports/share"), "/var/lib/snapd/desktop"]
    return [Path(d) / "applications" for d in dict.fromkeys(datos) if d]


def ficha(entrada):
    """El .desktop de una app: {id, nombre, icono}, o None."""
    for d in _carpetas_apps():
        try:
            texto = (d / f"{entrada}.desktop").read_text(errors="ignore")
        except OSError:
            continue
        campos = {}
        for linea in texto.split("\n[Desktop Action", 1)[0].splitlines():
            clave, igual, valor = linea.partition("=")
            if igual:
                campos.setdefault(clave.strip(), valor.strip())
        if campos.get("Name"):
            return {"id": entrada, "nombre": campos.get("Name[es]") or campos["Name"], "icono": campos.get("Icon") or entrada}
    return None


def _por_programa(programa):
    """La app cuyo .desktop lanza este programa."""
    for d in _carpetas_apps():
        try:
            archivos = sorted(d.glob("*.desktop"))
        except OSError:
            continue
        for f in archivos:
            try:
                m = re.search(r"^Exec=(?:env (?:\S+=\S+ )*)?\"?([^\s\"]+)", f.read_text(errors="ignore"), re.M)
            except OSError:
                continue
            if m and Path(m[1]).name == programa:
                return ficha(f.stem)
    return None


_vistas = {}


def app_de(pid, nombre=""):
    """La app a la que pertenece un proceso: {id, nombre, icono}. None si es una pieza de Aurora."""
    pid = int(pid or 0)
    if pid in _vistas:
        return _vistas[pid]
    if len(_vistas) > 300:
        _vistas.clear()
    r = _app_de(pid, nombre)
    if pid:
        _vistas[pid] = r
    return r


def _es_de_aurora(pid):
    """Dictado, «Oye Auraxia», la captura...: son del sistema y la isla ya los enseña a su manera."""
    orden = _leer_proc(pid, "cmdline")
    if Path(orden.split(" ")[0]).name in ("parec", "parecord", "pw-record", "arecord", "ffmpeg", "gst-launch-1.0"):
        orden = _leer_proc(_padre(pid), "cmdline")
    return "/share/aurora/" in orden or "/bin/aurora-" in orden


def _app_de(pid, nombre):
    p, saltos = pid, 0
    while p > 1 and saltos < 12:
        orden = _leer_proc(p, "cmdline")
        if PERFIL_WHATSAPP in orden:
            return ficha("aurora-whatsapp") or {"id": "aurora-whatsapp", "nombre": "WhatsApp", "icono": "aurora-whatsapp"}
        p, saltos = _padre(p), saltos + 1
    if _es_de_aurora(pid):
        return None
    # una app Flatpak lo dice ella; las demás, el grupo en el que las abre Plasma
    try:
        m = re.search(r"^name=(\S+)", Path(f"/proc/{pid}/root/.flatpak-info").read_text(), re.M)
        if m:
            return ficha(m[1]) or {"id": m[1], "nombre": nombre or m[1].rpartition(".")[2], "icono": m[1]}
    except OSError:
        pass
    m = re.search(r"/app-(?:flatpak-|snap-)?(.+?)(?:@[^/.]*)?(?:-\d+)?\.(?:scope|service)", _leer_proc(pid, "cgroup"))
    if m:
        f = ficha(re.sub(r"\\x([0-9a-f]{2})", lambda c: chr(int(c[1], 16)), m[1]))
        if f:
            return f
    try:
        programa = Path(os.readlink(f"/proc/{pid}/exe")).name.split(" ")[0]
    except OSError:
        programa = ""
    f = programa and _por_programa(programa)
    if f:
        return f
    programa = programa or nombre
    return {"id": programa, "nombre": nombre or programa, "icono": programa} if programa else None


# ------------------------------------------------------------------ quién lo usa ahora
def mirar(datos, camara_directa=()):
    """De lo que cuenta pw-dump saca quién usa qué: {micro: [...], camara: [...], pantalla: [...]}.

    Cada uso es {id, nombre, icono, nodo, pid}. «camara_directa»: procesos que tienen abierta la cámara.
    """
    clientes, nodos, enlaces = {}, {}, []
    for o in datos:
        info = o.get("info") or {}
        props = info.get("props") or {}
        tipo = o.get("type", "")
        if tipo.endswith("Client"):
            clientes[o.get("id")] = props
        elif tipo.endswith("Node"):
            nodos[o.get("id")] = (props, info.get("state"))
        elif tipo.endswith("Link"):
            enlaces.append((info.get("output-node-id"), info.get("input-node-id")))
    usos = {"micro": [], "camara": [], "pantalla": []}

    def sumar(que, nodo, props):
        cliente = clientes.get(props.get("client.id")) or {}
        # las apps Flatpak que piden la pantalla llegan por el portal, que dice cuál es
        portal = cliente.get("pipewire.access.portal.app_id")
        pid = props.get("application.process.id") or cliente.get("application.process.id") or cliente.get("pipewire.sec.pid")
        app = (portal and ficha(portal)) or app_de(pid, props.get("application.name") or cliente.get("application.name") or "")
        uso = dict(app or {"id": "", "nombre": "", "icono": ""}, nodo=nodo, pid=int(pid or 0))
        if not any(u["nodo"] == nodo for u in usos[que]):
            usos[que].append(uso)

    for ident, (props, estado) in nodos.items():
        if props.get("media.class") == "Stream/Input/Audio" and estado == "running":
            nombre = (props.get("media.name") or "").lower()
            # medir el volumen o grabar lo que suena no es escuchar el micro
            if props.get("stream.monitor") or props.get("stream.capture.sink") or "peak" in nombre \
                    or props.get("application.id") == "org.PulseAudio.pavucontrol":
                continue
            if "aurora-oyente" in (nombre, props.get("application.name"), props.get("node.name")):
                continue            # «Oye Auraxia»: tiene su propio puntito (cian)
            sumar("micro", ident, props)
    for salida, entrada in enlaces:
        props, estado = nodos.get(salida) or ({}, "")
        clase = props.get("media.class", "")
        if estado != "running" or entrada not in nodos:
            continue
        if clase == "Video/Source" and props.get("device.api") in ("v4l2", "libcamera"):
            sumar("camara", entrada, nodos[entrada][0])
        elif clase in ("Video/Source", "Stream/Output/Video"):      # la pantalla la da KWin como un flujo de vídeo
            sumar("pantalla", entrada, nodos[entrada][0])
    for pid in camara_directa:
        app = app_de(pid)
        if app and not any(u["id"] == app["id"] for u in usos["camara"]):
            usos["camara"].append(dict(app, nodo=0, pid=pid, directa=True))
    return usos


def cortar_uso(que, uso):
    """Le quita ahora mismo a la app lo que está usando."""
    if not uso.get("nodo"):
        return
    if que == "micro":
        _silenciar(uso, True)
    else:
        subprocess.run(["pw-cli", "destroy", str(uso["nodo"])], capture_output=True)


def _silenciar(uso, si):
    """En silencio (o no) lo que graba la app. El sistema recuerda el silencio de cada app para la próxima
    vez, así que se apunta cuáles se han silenciado: al devolver el permiso hay que quitárselo."""
    subprocess.run(["wpctl", "set-mute", str(uso["nodo"]), "1" if si else "0"], capture_output=True)
    if si != (uso["id"] in leer()["silenciadas"]):
        cambiar(lambda d: d.update(silenciadas=[i for i in d["silenciadas"] if i != uso["id"]] + ([uso["id"]] if si else [])))


def vigilar(usos):
    """Lo llama la isla cada vez que mira: apunta los usos, corta los que no tienen permiso y devuelve los demás."""
    d, r = leer(), {}
    for que, lista in usos.items():
        r[que] = []
        for uso in lista:
            fuera = uso["id"] and uso["id"] in d["cortados"].get(que, [])
            if fuera and uso.get("nodo"):
                cortar_uso(que, uso)
                continue
            if que == "micro" and uso["id"] in d["silenciadas"]:
                _silenciar(uso, False)
            r[que].append(uso)
            if uso["id"]:
                antes = (d["usos"].get(que) or {}).get(uso["id"]) or {}
                if time.time() - antes.get("ultima", 0) > 50:
                    apuntar(que, uso)
    try:
        nuevo = json.dumps(r, ensure_ascii=False)
        if not AHORA.exists() or AHORA.read_text(encoding="utf-8") != nuevo:
            AHORA.write_text(nuevo, encoding="utf-8")
    except OSError:
        pass
    return r


# ------------------------------------------------------------------ apps Flatpak
def _flatpak(*a):
    try:
        return subprocess.run(["flatpak", *a], capture_output=True, text=True, timeout=8).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


CARPETAS = {"host": "Todos tus archivos", "home": "Toda tu carpeta personal", "xdg-documents": "Tus Documentos"}


_fl = [0, {}]


def flatpaks():
    # Ajustes vuelve a leer la página cada pocos segundos: esto cambia muy de tarde en tarde
    if time.time() - _fl[0] > 60:
        _fl[:] = [time.time(), _flatpaks()]
    return _fl[1]


def _flatpaks():
    """{id: {"carpetas": [...], "camara": bool}} de las apps Flatpak que traen permiso de serie."""
    if not shutil.which("flatpak"):
        return {}
    r = {}
    for ident in _flatpak("list", "--app", "--columns=application").split():
        permisos = _flatpak("info", "--show-metadata", ident)
        fs = re.search(r"^filesystems=(.*)", permisos, re.M)
        dv = re.search(r"^devices=(.*)", permisos, re.M)
        carpetas = [c for c in CARPETAS if c in [x.split(":")[0] for x in (fs[1] if fs else "").split(";")]]
        r[ident] = {"carpetas": carpetas, "camara": "all" in (dv[1].split(";") if dv else [])}
    return r


def _flatpak_poner(que, ident, si):
    fl = flatpaks().get(ident)
    if not fl:
        return ""
    if que == "documentos":
        opciones = [("--filesystem=" if si else "--nofilesystem=") + c for c in (*fl["carpetas"], *(() if si else ("xdg-documents",)))]
    elif que == "camara" and fl["camara"]:
        opciones = ["--device=all"] if si else ["--nodevice=all", "--device=dri"]
    else:
        return ""
    try:
        r = subprocess.run(["flatpak", "override", "--user", *opciones, ident], capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.SubprocessError):
        return "No se ha podido cambiar"
    return "" if r.returncode == 0 else (r.stderr.strip().splitlines() or ["No se ha podido cambiar"])[-1]


# ------------------------------------------------------------------ para Ajustes y la isla
def ahora():
    try:
        return json.loads(AHORA.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def poner(que, ident, si):
    """Da o quita un permiso. Devuelve "" o por qué no se ha podido."""
    if que not in QUES or not ident:
        return "No conozco ese permiso"
    if que in ("camara", "documentos"):
        error = _flatpak_poner(que, ident, si)
        if error:
            return error

    def fn(d):
        lista = [i for i in d["cortados"].get(que, []) if i != ident]
        d["cortados"][que] = lista if si else lista + [ident]
    cambiar(fn)
    for uso in ahora().get(que, []):
        if uso["id"] == ident:
            if not si:
                cortar_uso(que, uso)
            elif que == "micro":
                _silenciar(uso, False)
    return ""


def cuando(t):
    d = time.time() - t
    if d < 60:
        return "Hace un momento"
    if d < 3600:
        return f"Hace {int(d // 60)} min"
    hoy, ese = time.localtime(), time.localtime(t)
    dias = round((time.mktime((*hoy[:3], 12, 0, 0, 0, 0, -1)) - time.mktime((*ese[:3], 12, 0, 0, 0, 0, -1))) / 86400)
    if dias == 0:
        h = int(d // 3600)
        return "Hace 1 hora" if h == 1 else f"Hace {h} horas"
    return "Ayer" if dias == 1 else f"Hace {dias} días" if dias < 30 else "Hace más de un mes"


def resumen():
    """Lo que enseña Ajustes: {que: [{id, nombre, icono, uso, ahora, si, sePuede}]}."""
    d, ya, fl = leer(), ahora(), flatpaks()
    r = {}
    for que in ("micro", "camara", "pantalla"):
        activos = {u["id"] for u in ya.get(que, [])}
        cortados = d["cortados"].get(que, [])
        filas = []
        for ident, u in sorted((d["usos"].get(que) or {}).items(), key=lambda x: (x[0] not in activos, -x[1].get("ultima", 0))):
            si = ident not in cortados
            directa = que == "camara" and u.get("directa")
            filas.append({"id": ident, "nombre": u["nombre"], "icono": u["icono"], "si": si, "ahora": si and ident in activos,
                          "uso": "Sin permiso" if not si else "En uso ahora" if ident in activos else cuando(u.get("ultima", 0)),
                          "sePuede": not directa or bool(fl.get(ident, {}).get("camara")), "alAbrir": bool(directa)})
        r[que] = filas
    quitados = d["cortados"].get("documentos", [])
    r["documentos"] = []
    for ident, f in fl.items():
        if f["carpetas"]:
            app = ficha(ident) or {"nombre": ident, "icono": ident}
            si = ident not in quitados
            r["documentos"].append({"id": ident, "nombre": app["nombre"], "icono": app["icono"], "si": si, "ahora": False,
                                    "uso": CARPETAS[f["carpetas"][0]] if si else "Sin permiso", "sePuede": True, "alAbrir": True})
    r["documentos"].sort(key=lambda a: a["nombre"].lower())
    return r


def main():
    a = sys.argv[1:]
    if len(a) == 4 and a[0] == "poner":
        error = poner(a[1], a[2], a[3] == "si")
        if error:
            print(error, file=sys.stderr)
        return 1 if error else 0
    print(json.dumps(resumen(), ensure_ascii=False, indent=1) if not a else __doc__)
    return 0


if __name__ == "__main__":
    sys.exit(main())
