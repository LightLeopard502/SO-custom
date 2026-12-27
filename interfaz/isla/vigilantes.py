"""Vigilantes de la isla dinámica: cada uno mira una cosa del sistema y se lo cuenta a la isla.

  WHATSAPP      mensajes nuevos de WhatsApp (nombre y texto) con botón «Abrir»
  LLAMADAS      llamada de WhatsApp en curso: tiempo y botón para volver
  PRIVACIDAD    iconos en la isla si una app usa el micro (naranja), la cámara (verde)
                o está grabando la pantalla (rojo); qué puede usar cada app: permisos.py
  TAREAS        tareas largas: git push/pull/clone, apt, flatpak, pip, npm, docker, ollama pull...
  GPU           tareas largas en la gráfica NVIDIA (Ollama, PyTorch...) con el % de uso
  BATERIA       batería baja y «cargando» (solo portátiles)
  BLUETOOTH     auriculares que se conectan (y su batería, si la dan)
  CAPTURAS      capturas de pantalla nuevas con Abrir / Copiar / Mostrar
  PORTAPAPELES  «Copiado: ...» un momento al copiar algo
  CLIMA         tiempo de tu ciudad y hora de otras ciudades (al pasar el ratón por la isla)
  CALENDARIO_URL  avisos 5 minutos antes de tus eventos de Google Calendar, con «Unirse»

Todo se apaga en ~/.config/aurora/isla.conf (o con «aurora-isla ajustes»). Si una pieza del
sistema no está (por ejemplo no hay gráfica NVIDIA o batería), ese vigilante no hace nada.
"""
import json
import os
import re
import shutil
import subprocess
import threading
import time
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

PERFIL_WHATSAPP = "aurora-whatsapp"     # carpeta del perfil de Chrome de la app de WhatsApp
ABRIR_WHATSAPP = "aurora-whatsapp"


def _sin_salida(orden, **kw):
    return subprocess.Popen(orden, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                            shell=isinstance(orden, str), **kw)


def _cmdline(pid):
    try:
        return Path(f"/proc/{pid}/cmdline").read_bytes().replace(b"\0", b" ").decode(errors="replace")
    except OSError:
        return ""


def _padre(pid):
    try:
        campos = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
        return int(campos[1])
    except Exception:
        return 0


def es_whatsapp(pid, saltos=12):
    """¿Este proceso (o alguno de sus padres) es la app de WhatsApp?"""
    pid = int(pid or 0)
    while pid > 1 and saltos > 0:
        if PERFIL_WHATSAPP in _cmdline(pid):
            return True
        pid = _padre(pid)
        saltos -= 1
    return False


def _nombre_app(pid):
    linea = _cmdline(pid).split(" ")[0]
    return Path(linea).name if linea else ""


# ------------------------------------------------------------------ arranque
def arrancar(app, isla, conf, activo):
    from PyQt6.QtCore import QFileSystemWatcher, QProcess, QTimer

    temporizadores = []

    def cada(ms, fn, primero=1500):
        t = QTimer(app, interval=ms, timeout=fn)
        t.start()
        QTimer.singleShot(primero, fn)
        temporizadores.append(t)

    def de_fondo(fn):
        """Lo que va por Internet se hace aparte, para que la isla nunca se quede trabada."""
        return lambda: threading.Thread(target=fn, daemon=True).start()

    # ---------------------------------------------------------- micro, cámara, pantalla, llamadas
    estado_llamada = {"desde": 0, "visto": 0}

    permisos = _modulo_permisos()

    def revisar_privacidad():
        usos = {"micro": [], "camara": [], "pantalla": []}
        datos = []
        if shutil.which("pw-dump"):
            try:
                datos = json.loads(subprocess.run(["pw-dump"], capture_output=True, text=True, timeout=3).stdout or "[]")
            except Exception:
                datos = []
        # la cámara también se puede usar sin PipeWire (Chrome, Zoom...): ¿qué programa tuyo la tiene abierta?
        usos = permisos.mirar(datos, _quien_usa_camara())
        micro_apps = [u["pid"] for u in usos["micro"]]
        # apunta quién lo usa (Ajustes › Privacidad) y se lo corta a las apps sin permiso
        usos = permisos.vigilar(usos)
        camara = bool(usos["camara"])
        # si la pantalla la grabas tú con la captura de Aurora, la isla ya enseña el tiempo y el botón de parar
        if isla._grabacion:
            usos["pantalla"] = [u for u in usos["pantalla"] if u["id"]]
        nuevo = {"micro": False, "camara": False, "pantalla": False, "apps": []}
        if activo("PRIVACIDAD"):
            for que in ("micro", "camara", "pantalla"):
                nuevo[que] = bool(usos[que])
                nuevo["apps"] += [{"que": que, "id": u["id"], "nombre": u["nombre"], "icono": u["icono"],
                                   "sePuede": bool(u["nodo"])} for u in usos[que] if u["id"]]
        if nuevo != isla._privacidad:
            isla.poner("privacidad", nuevo)

        # llamada de WhatsApp: su app está usando el micro
        if activo("LLAMADAS"):
            en_llamada = any(es_whatsapp(p) for p in micro_apps if p)
            ahora = time.time()
            if en_llamada and isla._llamada.get("app") not in (None, "WhatsApp"):
                pass                    # ya hay una llamada del móvil en la isla (puente_movil.py)
            elif en_llamada:
                estado_llamada["visto"] = ahora
                if not isla._llamada.get("activa"):
                    estado_llamada["desde"] = ahora
                    isla.poner("llamada", {"activa": True, "desde": ahora, "app": "WhatsApp",
                                           "abrir": ABRIR_WHATSAPP, "camara": camara})
            elif isla._llamada.get("app") == "WhatsApp" and ahora - estado_llamada["visto"] > 4:
                dur = int(estado_llamada["visto"] - estado_llamada["desde"])
                isla.poner("llamada", {})
                isla.avisar("Llamada terminada", "", "telefono", "#25d366", 3, dato=f"{dur // 60}:{dur % 60:02d}")

    if activo("PRIVACIDAD") or activo("LLAMADAS"):
        cada(3000, revisar_privacidad)
        # en cuanto una app abre el micro (sin esperar a la siguiente vuelta)
        pronto = QTimer(app, interval=120, singleShot=True, timeout=revisar_privacidad)
        if shutil.which("pactl"):
            oye = QProcess(app)
            oye.readyReadStandardOutput.connect(
                lambda: pronto.start() if b"source-output" in bytes(oye.readAllStandardOutput()) else None)
            oye.start("pactl", ["subscribe"])
            app.aboutToQuit.connect(oye.kill)

        def permiso(m):         # de Ajustes o del botón «Cortar» de la isla
            if m.get("quitar"):
                que, _, ident = str(m["quitar"]).partition(":")
                threading.Thread(target=lambda: permisos.poner(que, ident, False), daemon=True).start()
                # se nota al momento, sin esperar a la siguiente vuelta
                quedan = [a for a in isla._privacidad.get("apps", []) if (a["que"], a["id"]) != (que, ident)]
                nombre = next((a["nombre"] for a in isla._privacidad.get("apps", []) if (a["que"], a["id"]) == (que, ident)), "")
                if nombre:
                    isla.avisar(f"{nombre}, " + {"micro": "sin micrófono", "camara": "sin cámara", "pantalla": "sin ver la pantalla"}[que],
                                "", "ok", segundos=2.4)
                isla.poner("privacidad", dict(isla._privacidad, apps=quedan, **{que: any(a["que"] == que for a in quedan)}))
        isla.manejadores["permiso"] = permiso

    # ---------------------------------------------------------- notificaciones (WhatsApp)
    if activo("WHATSAPP") and shutil.which("busctl"):
        pn = QProcess(app)
        ultimo_whatsapp = {}
        pn.setProcessChannelMode(QProcess.ProcessChannelMode.SeparateChannels)

        def leer_notificaciones():
            while pn.canReadLine():
                linea = bytes(pn.readLine()).decode(errors="replace").strip()
                try:
                    m = json.loads(linea)
                except ValueError:
                    continue
                if m.get("member") != "Notify" or m.get("type") != "method_call":
                    continue
                datos = (m.get("payload") or {}).get("data") or []
                if len(datos) < 5:
                    continue
                app_nombre, _, _, titulo, cuerpo = datos[:5]
                # con los avisos de Aurora (tarjetas arriba a la derecha, con «Responder…») los
                # mensajes de WhatsApp ya salen allí: la isla no los repite
                if getattr(isla, "avisos", None) is not None:
                    continue
                pid = _pid_de(m.get("sender", ""))
                cuerpo = re.sub(r"<[^>]+>", "", str(cuerpo))
                titulo = str(titulo).strip()
                # WhatsApp del MÓVIL, que llega por KDE Connect (título «WhatsApp», texto «Nombre: mensaje»).
                # Así llegan los mensajes aunque la app de WhatsApp del PC esté cerrada.
                if "connect" in str(app_nombre).lower() and "whatsapp" in titulo.lower():
                    quien, _, texto = cuerpo.partition(": ")
                    if not texto:
                        quien, texto = "WhatsApp", cuerpo
                    clave = (quien.strip(), " ".join(texto.split())[:80])
                    if clave == ultimo_whatsapp.get("clave") and time.time() - ultimo_whatsapp.get("t", 0) < 20:
                        continue      # el mismo mensaje ya llegó por la app del PC
                    ultimo_whatsapp.update(clave=clave, t=time.time())
                    isla.avisar(quien.strip() or "WhatsApp", " ".join(texto.split()) or "Mensaje nuevo", "whatsapp",
                                "#25d366", 6, [("Ver en el móvil", lambda: _sin_salida(["aurora-movil"]))],
                                persona=quien.strip() or "WhatsApp", app="aurora-whatsapp", cuando="ahora", al_pasar=True,
                                al_tocar=lambda: _sin_salida(["aurora-movil"]))
                    continue
                # la app de WhatsApp de Aurora, o WhatsApp Web abierto en una pestaña de Chrome
                if not ("whatsapp" in str(app_nombre).lower() or "web.whatsapp.com" in cuerpo.lower()
                        or (pid and es_whatsapp(pid))):
                    continue
                lineas = [l for l in cuerpo.splitlines() if l.strip() and "whatsapp.com" not in l.lower()]
                texto = " ".join(" ".join(lineas).split())
                titulo = titulo or "WhatsApp"
                if titulo.lower() == "whatsapp" and not texto:
                    continue
                clave = (titulo, texto[:80])
                if clave == ultimo_whatsapp.get("clave") and time.time() - ultimo_whatsapp.get("t", 0) < 20:
                    continue
                ultimo_whatsapp.update(clave=clave, t=time.time())
                isla.avisar(titulo, texto or "Mensaje nuevo", "whatsapp", "#25d366", 6,
                            [("Responder", lambda: _sin_salida(ABRIR_WHATSAPP)),
                             ("Abrir WhatsApp", lambda: _sin_salida(ABRIR_WHATSAPP))],
                            persona=titulo, app="aurora-whatsapp", cuando="ahora", al_pasar=True,
                            al_tocar=lambda: _sin_salida(ABRIR_WHATSAPP))

        pn.readyReadStandardOutput.connect(leer_notificaciones)
        argumentos = ["--user", "monitor", "--json=short", "--match",
                      "type='method_call',interface='org.freedesktop.Notifications',member='Notify'"]
        pn.finished.connect(lambda *a: QTimer.singleShot(5000, lambda: pn.start("busctl", argumentos)))
        pn.start("busctl", argumentos)

    # ---------------------------------------------------------- tareas largas
    PATRONES = [
        (r"\b(apt|apt-get)\s+(install|reinstall)\b", "Instalando con apt", "caja"),
        (r"\b(apt|apt-get)\s+(upgrade|full-upgrade|dist-upgrade)\b", "Actualizando el sistema", "caja"),
        (r"\b(apt|apt-get)\s+(remove|purge|autoremove)\b", "Desinstalando con apt", "caja"),
        (r"\bflatpak\s+(install|update|upgrade)\b", "Instalando con Flatpak", "caja"),
        (r"\bsnap\s+(install|refresh)\b", "Instalando con Snap", "caja"),
        (r"\bpip3?\s+install\b|-m\s+pip\s+install\b", "Instalando paquetes de Python", "caja"),
        (r"\b(npm|pnpm|yarn)\s+(install|ci|add|i)\b", "Instalando paquetes de Node", "caja"),
        (r"\bgit(-remote-https?)?\b.*\bpush\b|\bgit\s+push\b", "git push", "git"),
        (r"\bgit\s+(clone)\b", "git clone", "git"),
        (r"\bgit\s+pull\b", "git pull", "git"),
        (r"\bdocker\s+(pull|build|compose\s+.*--build|buildx)\b", "Docker", "caja"),
        (r"\bollama\s+pull\b", "Descargando modelo de Ollama", "gpu"),
        (r"instalar\.sh\b", "Instalando Aurora", "caja"),
    ]
    compilados = [(re.compile(p), t, i) for p, t, i in PATRONES]
    tarea = {"clave": None, "desde": 0, "texto": ""}

    def revisar_tareas():
        if isla._progreso.get("origen") in ("orden", "gpu", "lanzador"):
            return
        try:
            salida = subprocess.run(["ps", "-eo", "pid=,etimes=,args="], capture_output=True, text=True, timeout=2).stdout
        except Exception:
            return
        mejor = None
        for linea in salida.splitlines():
            partes = linea.strip().split(None, 2)
            if len(partes) < 3:
                continue
            pid, segundos, args = partes
            if "aurora-isla" in args or "isla.py" in args:
                continue
            # los «git» que hace VS Code por su cuenta (cada pocos minutos) no se enseñan
            if args.startswith("git") and any(x in _cmdline(_padre(pid)).lower() for x in ("code", "electron", "codium")):
                continue
            for i, (rx, texto, icono) in enumerate(compilados):
                if rx.search(args):
                    extra = ""
                    if icono == "git":
                        repo = _repo_de(pid)
                        extra = f" · {repo}" if repo else ""
                    cand = (i, int(segundos), texto + extra, icono)
                    if mejor is None or cand[1] > mejor[1]:
                        mejor = cand
                    break
        ahora = time.time()
        if mejor and mejor[1] >= 2:
            if tarea["clave"] != mejor[2]:
                tarea.update(clave=mejor[2], desde=ahora - mejor[1], texto=mejor[2])
            isla.poner("progreso", {"activo": True, "texto": mejor[2] + "…", "porcentaje": -1,
                                    "icono": mejor[3], "desde": tarea["desde"], "origen": "tarea"})
        elif tarea["clave"]:
            dur = ahora - tarea["desde"]
            texto = tarea["texto"]
            tarea.update(clave=None)
            isla.poner("progreso", {})
            if dur >= 5:
                isla.avisar(f"{texto} terminado", "", "ok", "#22c55e", 3.5, dato=_duracion(dur))

    if activo("TAREAS"):
        cada(2000, revisar_tareas)

    # ---------------------------------------------------------- GPU (NVIDIA)
    gpu = {"desde": 0, "nombre": ""}

    def revisar_gpu():
        if isla._progreso.get("origen") in ("orden", "tarea", "lanzador"):
            return
        try:
            uso = subprocess.run(["nvidia-smi", "--query-gpu=utilization.gpu,memory.used,memory.total",
                                  "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=3).stdout
            apps = subprocess.run(["nvidia-smi", "--query-compute-apps=pid,process_name",
                                   "--format=csv,noheader"], capture_output=True, text=True, timeout=3).stdout
        except Exception:
            return
        try:
            util, mem, total = [float(x) for x in uso.splitlines()[0].split(",")[:3]]
        except (ValueError, IndexError):
            return
        nombres = [Path(l.split(",")[1].strip()).name for l in apps.splitlines() if "," in l]
        ahora = time.time()
        if nombres and util >= 35:
            if not gpu["desde"]:
                gpu["desde"] = ahora
            gpu["nombre"] = _nombre_bonito(nombres[0])
            if ahora - gpu["desde"] >= 8:
                isla.poner("progreso", {"activo": True, "texto": f"GPU · {gpu['nombre']}", "porcentaje": util,
                                        "icono": "gpu", "desde": gpu["desde"], "origen": "gpu",
                                        "detalle": f"{mem / 1024:.1f} de {total / 1024:.0f} GB".replace(".", ",")})
        elif gpu["desde"]:
            dur = ahora - gpu["desde"]
            gpu["desde"] = 0
            if isla._progreso.get("origen") == "gpu":
                isla.poner("progreso", {})
                if dur >= 60:
                    isla.avisar(f"{gpu['nombre']} ha terminado", "", "ok", "#22c55e", 5, dato=_duracion(dur))

    if activo("GPU") and shutil.which("nvidia-smi"):
        cada(4000, revisar_gpu, 6000)

    # ---------------------------------------------------------- batería
    bateria = {"pct": None, "cargando": None}

    def revisar_bateria():
        try:
            disp = [d for d in subprocess.run(["upower", "-e"], capture_output=True, text=True, timeout=2).stdout.split()
                    if "BAT" in d]
            if not disp:
                return
            info = subprocess.run(["upower", "-i", disp[0]], capture_output=True, text=True, timeout=2).stdout
        except Exception:
            return
        m = re.search(r"percentage:\s*([\d.]+)%", info)
        e = re.search(r"state:\s*(\S+)", info)
        if not m or not e:
            return
        pct, cargando = int(float(m.group(1))), e.group(1) in ("charging", "fully-charged")
        antes = bateria["pct"]
        if bateria["cargando"] is not None and cargando and not bateria["cargando"]:
            isla.avisar("Cargando", "", "bateria", "#22c55e", 2.5, dato=f"{pct} %")
        elif antes is not None and not cargando:
            for limite in (20, 10, 5):
                if antes > limite >= pct:
                    isla.avisar(f"Te queda un {pct} % de batería", "Conecta el cargador pronto", "bateria", "#ef4444", 6)
        bateria.update(pct=pct, cargando=cargando)

    if activo("BATERIA") and shutil.which("upower"):
        cada(30000, revisar_bateria, 4000)

    # ---------------------------------------------------------- auriculares Bluetooth
    bt = {"vistos": None}

    def revisar_bluetooth():
        try:
            sinks = json.loads(subprocess.run(["pactl", "-f", "json", "list", "sinks"], capture_output=True,
                                              text=True, timeout=2).stdout or "[]")
        except Exception:
            return
        actuales = {s.get("name"): s.get("description") or "Auriculares" for s in sinks
                    if str(s.get("name", "")).startswith("bluez_output")}
        if bt["vistos"] is not None:
            for nombre, desc in actuales.items():
                if nombre not in bt["vistos"]:
                    pct = _bateria_bluetooth()
                    isla.avisar(desc, "", "auriculares", "#3b82f6", 3.5,
                                dato=f"{pct} %" if pct is not None else "Conectados")
            for nombre, desc in bt["vistos"].items():
                if nombre not in actuales:
                    isla.avisar(desc, "", "auriculares", "#6b7280", 2.2, dato="Desconectados")
        bt["vistos"] = actuales

    if activo("BLUETOOTH") and shutil.which("pactl"):
        cada(4000, revisar_bluetooth, 3000)

    # ---------------------------------------------------------- capturas de pantalla
    if activo("CAPTURAS"):
        carpetas = _carpetas_capturas()
        vistos = {}
        for c in carpetas:
            vistos[str(c)] = set(p.name for p in c.glob("*"))
        vigia = QFileSystemWatcher([str(c) for c in carpetas], app)

        def nueva_captura(carpeta):
            c = Path(carpeta)
            actuales = set(p.name for p in c.glob("*"))
            nuevos = [c / n for n in actuales - vistos.get(carpeta, set())
                      if n.lower().endswith((".png", ".jpg", ".jpeg", ".webp"))]
            vistos[carpeta] = actuales
            if not nuevos:
                return
            f = max(nuevos, key=lambda p: p.stat().st_mtime if p.exists() else 0)

            def mostrar():
                if not f.exists() or f.stat().st_size == 0:
                    QTimer.singleShot(400, mostrar)
                    return
                isla.avisar("Captura de pantalla", f"Guardada en {f.parent.name}. Pulsa para abrirla", "foto", "#8b5cff", 6, [
                    ("Copiar", lambda: _copiar_imagen(f)),
                    ("Mostrar en la carpeta", lambda: _sin_salida(["dolphin", "--select", str(f)])),
                ], imagen=f.as_uri(), cuando="ahora", al_tocar=lambda: _sin_salida(["xdg-open", str(f)]))
            QTimer.singleShot(500, mostrar)

        vigia.directoryChanged.connect(nueva_captura)
        app._vigia_capturas = vigia

    # ---------------------------------------------------------- tu móvil (KDE Connect)
    # portapapeles compartido, llamadas y SMS del móvil en la isla (puente_movil.py)
    if (activo("LLAMADAS") or activo("SMS") or activo("PORTAPAPELES")) and shutil.which("kdeconnect-cli"):
        try:
            import puente_movil
            puente_movil.arrancar(app, isla, conf, activo)
        except Exception as e:
            print("Móvil en la isla:", e, flush=True)

    # ---------------------------------------------------------- portapapeles
    def guardar_copiado(texto):
        """Historial para el Buscador (Ctrl+4): lo de las últimas 8 horas, solo en tu PC.
        No guarda nada que parezca una contraseña (los gestores de contraseñas además avisan
        a Plasma para que ni siquiera llegue aquí)."""
        t = (texto or "").strip()
        if not t or len(t) > 20000:
            return
        palabra = re.fullmatch(r"\S{8,64}", t)
        if palabra and re.search(r"[A-Z]", t) and re.search(r"[a-z]", t) and re.search(r"\d", t) \
                and not re.match(r"(https?://|www\.|/|~)", t):
            return      # una sola «palabra» con mayúsculas, minúsculas y números: probablemente una contraseña
        f = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "aurora" / "portapapeles.json"
        try:
            datos = json.loads(f.read_text())
        except (OSError, ValueError):
            datos = []
        ahora = time.time()
        datos = [d for d in datos if ahora - d.get("t", 0) < 8 * 3600 and d.get("texto") != t][-99:]
        datos.append({"texto": t[:4000], "t": ahora})
        try:
            f.parent.mkdir(parents=True, exist_ok=True)
            tmp = f.with_suffix(".tmp")
            tmp.write_text(json.dumps(datos, ensure_ascii=False))
            os.chmod(tmp, 0o600)
            tmp.replace(f)
        except OSError:
            pass

    if activo("PORTAPAPELES"):
        try:
            from PyQt6.QtDBus import QDBusConnection, QDBusInterface

            klipper = QDBusInterface("org.kde.klipper", "/klipper", "org.kde.klipper.klipper",
                                     QDBusConnection.sessionBus())
            ultimo = {"texto": None, "t": 0}

            from PyQt6.QtCore import QObject, pyqtSlot

            class Receptor(QObject):
                @pyqtSlot()
                def cambio(self):
                    if time.time() - ultimo["t"] < 0.4:
                        return
                    ultimo["t"] = time.time()
                    r = klipper.call("getClipboardContents")
                    args = r.arguments() if r is not None else []
                    texto = str(args[0]) if args else ""
                    if texto == ultimo["texto"]:
                        return
                    ultimo["texto"] = texto
                    guardar_copiado(texto)

                    def normal():
                        # avisos «grandes» o llamadas en curso tienen prioridad
                        if isla.temporal in ("aviso", "avisoBotones", "iaLista", "movilSms", "movilCodigo"):
                            return
                        corto = " ".join(texto.split())
                        isla._aviso = {"titulo": "Copiado", "texto": (corto[:70] + "…") if len(corto) > 70 else corto,
                                       "icono": "copiar", "color": "#8b5cff", "botones": [], "imagen": ""}
                        isla.cambio.emit()
                        isla.temporal_("copiado", 1.6)
                    # ¿lo has copiado en el móvil? (puente_movil.py lo distingue y lo enseña distinto)
                    puente = getattr(isla, "puente_movil", None)
                    if puente:
                        puente.copiado(texto, normal)
                    else:
                        normal()

            receptor = Receptor(app)
            QDBusConnection.sessionBus().connect("org.kde.klipper", "/klipper", "org.kde.klipper.klipper",
                                                 "clipboardHistoryUpdated", receptor.cambio)
            app._receptor_portapapeles = receptor
        except Exception:
            pass

    # ---------------------------------------------------------- clima y hora de otras ciudades
    if activo("CLIMA"):
        ciudad = conf.get("CIUDAD") or _ciudad_por_zona()
        ciudades = []
        for trozo in (conf.get("CIUDADES") or "").split(","):
            if "=" in trozo:
                n, z = trozo.split("=", 1)
                ciudades.append((n.strip(), z.strip()))
        clima = {}

        def horas():
            from zoneinfo import ZoneInfo
            lista = []
            for n, z in ciudades[:3]:
                try:
                    lista.append({"nombre": n, "hora": datetime.now(ZoneInfo(z)).strftime("%H:%M")})
                except Exception:
                    pass
            isla.poner("entorno", {**clima, "ciudades": lista})

        def tiempo():
            if not ciudad:
                return
            try:
                url = "https://wttr.in/" + urllib.parse.quote(ciudad) + "?format=j1&lang=es"
                req = urllib.request.Request(url, headers={"User-Agent": "curl/8"})
                with urllib.request.urlopen(req, timeout=8) as r:
                    d = json.load(r)
                ahora = d["current_condition"][0]
                clima.update({"ciudad": ciudad, "temp": ahora.get("temp_C", ""),
                              "icono": _icono_clima(int(ahora.get("weatherCode", 113)))})
            except Exception:
                pass

        def tiempo_y_mostrar():
            de_fondo(tiempo)()
            QTimer.singleShot(10000, horas)

        cada(60000, horas, 800)
        cada(30 * 60000, tiempo_y_mostrar, 3000)

    # ---------------------------------------------------------- Google Calendar
    url_cal = (conf.get("CALENDARIO_URL") or "").strip()
    if url_cal:
        eventos = {"lista": [], "avisados": set()}

        def descargar():
            try:
                req = urllib.request.Request(url_cal, headers={"User-Agent": "Aurora"})
                with urllib.request.urlopen(req, timeout=15) as r:
                    datos = r.read()
                eventos["lista"] = proximos_eventos(datos, horas=26)
            except Exception:
                pass

        def revisar_eventos():
            ahora = datetime.now(timezone.utc)
            for ev in eventos["lista"]:
                falta = (ev["inicio"] - ahora).total_seconds()
                clave = (ev["uid"], ev["inicio"].isoformat())
                if 0 <= falta <= 5 * 60 + 20 and clave not in eventos["avisados"]:
                    eventos["avisados"].add(clave)
                    hora = ev["inicio"].astimezone().strftime("%H:%M")
                    minutos = max(1, round(falta / 60))
                    botones = []
                    if ev.get("enlace"):
                        botones.append(("Unirse", lambda e=ev: _sin_salida(["xdg-open", e["enlace"]])))
                    botones.append(("Calendario", lambda: _sin_salida(["xdg-open", "https://calendar.google.com"])))
                    isla.avisar(ev['titulo'], f"{hora}" + (f", {ev['lugar']}" if ev.get("lugar") else ""),
                                "calendario", "#4285f4", 12, botones, cuando=f"en {minutos} min",
                                principal=bool(ev.get("enlace")))

        cada(10 * 60000, de_fondo(descargar), 4000)
        cada(20000, revisar_eventos, 9000)

    app._temporizadores_vigilantes = temporizadores


# ------------------------------------------------------------------ ayudantes
def _pid_de(remitente):
    if not remitente:
        return 0
    try:
        r = subprocess.run(["busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
                            "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", remitente],
                           capture_output=True, text=True, timeout=1)
        return int(r.stdout.split()[1])
    except Exception:
        return 0


def _modulo_permisos():
    import sys
    for d in (Path(__file__).resolve().parent.parent / "permisos", Path("/usr/local/share/aurora/permisos")):
        if (d / "permisos.py").is_file():
            sys.path.insert(0, str(d))
            break
    import permisos
    return permisos


def _quien_usa_camara():
    """Procesos tuyos que tienen abierta la cámara (sin contar a PipeWire, que la abre para las demás apps)."""
    camaras = set(str(p) for p in Path("/dev").glob("video*"))
    if not camaras:
        return []
    quienes = []
    uid = os.getuid()
    for proc in Path("/proc").iterdir():
        if not proc.name.isdigit():
            continue
        try:
            if proc.stat().st_uid != uid:
                continue
            for fd in (proc / "fd").iterdir():
                try:
                    if os.readlink(fd) in camaras and proc.name not in quienes:
                        if (proc / "comm").read_text().strip() not in ("pipewire", "wireplumber"):
                            quienes.append(proc.name)
                except OSError:
                    pass
        except OSError:
            continue
    return quienes


def _repo_de(pid):
    try:
        return Path(os.readlink(f"/proc/{pid}/cwd")).name
    except OSError:
        return ""


def _duracion(seg):
    seg = int(seg)
    if seg < 60:
        return f"{seg} s"
    if seg < 3600:
        return f"{seg // 60} min {seg % 60:02d} s"
    return f"{seg // 3600} h {(seg % 3600) // 60:02d} min"


def _nombre_bonito(proceso):
    p = proceso.lower()
    for clave, bonito in (("ollama", "Ollama"), ("python", "Python"), ("torch", "PyTorch"), ("comfy", "ComfyUI"),
                          ("blender", "Blender"), ("ffmpeg", "ffmpeg")):
        if clave in p:
            return bonito
    return proceso


def _bateria_bluetooth():
    try:
        for d in subprocess.run(["upower", "-e"], capture_output=True, text=True, timeout=2).stdout.split():
            if "headset" in d or "headphones" in d or "audio" in d:
                info = subprocess.run(["upower", "-i", d], capture_output=True, text=True, timeout=2).stdout
                m = re.search(r"percentage:\s*([\d.]+)%", info)
                if m:
                    return int(float(m.group(1)))
    except Exception:
        pass
    return None


def _carpetas_capturas():
    candidatas = []
    try:
        imagenes = subprocess.run(["xdg-user-dir", "PICTURES"], capture_output=True, text=True, timeout=2).stdout.strip()
    except Exception:
        imagenes = ""
    bases = [Path(imagenes)] if imagenes else []
    bases += [Path.home() / "Imágenes", Path.home() / "Pictures"]
    for b in bases:
        for n in ("Capturas de pantalla", "Screenshots", "Capturas"):
            candidatas.append(b / n)
    # Spectacle guarda en Imágenes/Capturas de pantalla: se crea para poder vigilarla desde el principio
    if bases and not any(c.is_dir() for c in candidatas):
        try:
            (bases[0] / "Capturas de pantalla").mkdir(parents=True, exist_ok=True)
        except OSError:
            pass
    vistas, salida = set(), []
    for c in candidatas:
        if c.is_dir() and c.resolve() not in vistas:
            vistas.add(c.resolve())
            salida.append(c)
    return salida


def _copiar_imagen(f):
    tipo = "image/png" if str(f).lower().endswith(".png") else "image/jpeg"
    try:
        if shutil.which("wl-copy") and os.environ.get("WAYLAND_DISPLAY"):
            with open(f, "rb") as e:
                subprocess.Popen(["wl-copy", "--type", tipo], stdin=e)
        elif shutil.which("xclip"):
            subprocess.Popen(["xclip", "-selection", "clipboard", "-t", tipo, "-i", str(f)])
    except Exception:
        pass


def _ciudad_por_zona():
    zona = os.environ.get("TZ", "")
    if not zona:
        try:
            zona = os.readlink("/etc/localtime").split("zoneinfo/")[-1]
        except OSError:
            zona = ""
    return zona.split("/")[-1].replace("_", " ") if "/" in zona else ""


def _icono_clima(codigo):
    if codigo == 113:
        return "sol"
    if codigo in (116,):
        return "solNube"
    if codigo in (119, 122):
        return "nube"
    if codigo in (143, 248, 260):
        return "niebla"
    if codigo in (200, 386, 389, 392, 395):
        return "tormenta"
    if codigo in (179, 227, 230, 323, 326, 329, 332, 335, 338, 368, 371, 374, 377, 350, 362, 365):
        return "nieve"
    return "lluvia"


def proximos_eventos(ics, horas=26, desde=None):
    """Eventos (también los que se repiten) que empiezan en las próximas «horas» (desde ahora o
    desde «desde», para ver un mes entero en el calendario de la barra)."""
    from icalendar import Calendar
    from dateutil.rrule import rrulestr

    cal = Calendar.from_ical(ics)
    ahora = desde.astimezone(timezone.utc) + timedelta(minutes=10) if desde else datetime.now(timezone.utc)
    hasta = ahora + timedelta(hours=horas)
    salida = []
    cambios = {}
    for ev in cal.walk("VEVENT"):
        if ev.get("RECURRENCE-ID"):
            cambios[(str(ev.get("UID")), _a_utc(ev.get("RECURRENCE-ID").dt).isoformat())] = ev
    for ev in cal.walk("VEVENT"):
        if ev.get("RECURRENCE-ID") or str(ev.get("STATUS", "")).upper() == "CANCELLED":
            continue
        inicio = ev.get("DTSTART")
        if inicio is None or not isinstance(inicio.dt, datetime):
            continue  # eventos de todo el día: sin aviso
        dt = inicio.dt
        fechas = []
        if ev.get("RRULE"):
            regla = ev.get("RRULE").to_ical().decode()
            try:
                base = dt if dt.tzinfo else dt.astimezone()  # hora «flotante»: la de este equipo
                r = rrulestr(regla, dtstart=base)
                fechas = [f for f in r.between(ahora - timedelta(days=2), hasta + timedelta(days=2), inc=True)]
            except Exception:
                fechas = []
            excluidas = set()
            ex = ev.get("EXDATE")
            for e in (ex if isinstance(ex, list) else [ex] if ex else []):
                for d in e.dts:
                    if isinstance(d.dt, datetime):
                        excluidas.add(_a_utc(d.dt).isoformat())
            fechas = [f for f in fechas if _a_utc(f).isoformat() not in excluidas]
        else:
            fechas = [dt]
        for f in fechas:
            f = _a_utc(f)
            uid = str(ev.get("UID"))
            real = cambios.get((uid, f.isoformat()), ev)
            if str(real.get("STATUS", "")).upper() == "CANCELLED":
                continue
            ini = real.get("DTSTART")
            # si esa vez concreta se movió de hora, vale la hora nueva
            f_real = _a_utc(ini.dt) if real is not ev and ini is not None and isinstance(ini.dt, datetime) else f
            if not (ahora - timedelta(minutes=10) <= f_real <= hasta):
                continue
            texto = " ".join(str(real.get(k, "")) for k in ("DESCRIPTION", "LOCATION", "X-GOOGLE-CONFERENCE", "URL"))
            enlace = re.search(r"https://(meet\.google\.com|[\w.-]*zoom\.us|teams\.microsoft\.com|teams\.live\.com)/[^\s<>\"\\\\]+", texto)
            lugar = str(real.get("LOCATION", "")).strip()
            salida.append({"uid": uid, "inicio": f_real, "titulo": str(real.get("SUMMARY", "Evento")).strip() or "Evento",
                           "lugar": "" if lugar.startswith("http") else lugar[:40],
                           "enlace": enlace.group(0) if enlace else ""})
    return sorted(salida, key=lambda e: e["inicio"])


def _a_utc(d):
    if not isinstance(d, datetime):
        return datetime(d.year, d.month, d.day, tzinfo=timezone.utc)
    if d.tzinfo is None:
        return d.astimezone(timezone.utc)   # hora «flotante»: la de este equipo
    return d.astimezone(timezone.utc)
