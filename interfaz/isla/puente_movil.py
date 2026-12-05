"""Tu móvil en la isla (va dentro de la isla; lo arranca vigilantes.py).

Usa KDE Connect, que ya está emparejado con el móvil, y la conexión de «Mi móvil» (adb por wifi):
  - Portapapeles compartido: lo que copias en el móvil llega solo al PC y la isla lo enseña
    («Copiado en tu S24 Ultra»). Super+Mayús+V pega lo último del móvil aunque después hayas
    copiado otra cosa en el PC (aurora-isla movil pegar).
  - Llamadas: Rechazar, Silenciar y Responder desde la isla. Los botones necesitan «Mi móvil»
    conectado (adb); la voz sigue en el móvil.
  - SMS: se leen y se contestan desde la isla (respuesta rápida de la notificación del móvil).
  - Códigos de verificación: en grande, con botón Copiar.

¿Cómo sabe que algo lo has copiado en el móvil? KDE Connect manda al móvil lo que copias en el
PC, y del móvil recibe lo que copias allí. Al cambiar el portapapeles se mira cuántos bytes ha
mandado y recibido KDE Connect por la red (ss): si ha RECIBIDO el texto y no lo ha MANDADO, venía
del móvil. Nada de esto se guarda en disco: lo último del móvil solo vive en la memoria de la isla.
"""
import os
import re
import shutil
import subprocess
import threading
import time
from pathlib import Path

KDC = "org.kde.kdeconnect"
PAQUETE_ANDROID = "org.kde.kdeconnect_tp"
IFZ_NOTI = "org.kde.kdeconnect.device.notifications"
IFZ_UNA = "org.kde.kdeconnect.device.notifications.notification"
IFZ_TEL = "org.kde.kdeconnect.device.telephony"
VERDE = "#30c85a"
LISTO_PORTAPAPELES = Path.home() / ".config" / "aurora" / "movil-portapapeles-listo"

# Códigos de verificación: una palabra clave y un número de 4 a 8 cifras (o «123 456»)
CLAVE_CODIGO = re.compile(r"c[oó]digo|code|clave|verificaci|\botp\b|\bpin\b|token|contrase|autentic", re.I)
NUM_CODIGO = re.compile(r"(?<![\d.,:/€$])(\d{3}[ \-]\d{3}|\d{4,8})(?![\d,:/%€$]|\.\d)")
# apps de SMS (por su nombre en el móvil); WhatsApp ya lo enseña la isla por otro lado
APPS_SMS = re.compile(r"mensajes|messages|\bsms\b", re.I)
NO_SMS = re.compile(r"whatsapp|telegram|messenger|signal|instagram|slack|teams|discord", re.I)


def buscar_codigo(texto):
    """«Tu código es 482913» → «482 913». Sin palabra clave no se considera código."""
    t = " ".join((texto or "").replace("⁣", "").split())
    if not CLAVE_CODIGO.search(t) or re.search(r"postal", t, re.I):
        return ""
    for m in NUM_CODIGO.finditer(t):
        c = re.sub(r"\D", "", m.group(1))
        if 4 <= len(c) <= 8 and not re.fullmatch(r"(19|20)\d\d", c):   # que no sea un año
            return c[:3] + " " + c[3:] if len(c) == 6 else c
    return ""


def bytes_kdeconnect():
    """(mandados, recibidos) por las conexiones de KDE Connect ahora mismo, o None."""
    try:
        out = subprocess.run(["ss", "-tinpH", "state", "established"], capture_output=True, text=True,
                             timeout=2).stdout
    except Exception:
        return None
    mandados = recibidos = 0
    hay = False
    suyo = False
    for linea in out.splitlines():
        if not linea.startswith((" ", "\t")):
            suyo = "kdeconnect" in linea
            continue
        if suyo:
            m1 = re.search(r"bytes_sent:(\d+)", linea)
            m2 = re.search(r"bytes_received:(\d+)", linea)
            if m1 or m2:
                hay = True
                mandados += int(m1.group(1)) if m1 else 0
                recibidos += int(m2.group(1)) if m2 else 0
    return (mandados, recibidos) if hay else None


def _adb(*args, serie=None, seg=6):
    if not shutil.which("adb"):
        return 1, ""
    orden = ["adb"] + (["-s", serie] if serie else []) + list(args)
    try:
        r = subprocess.run(orden, capture_output=True, text=True, timeout=seg)
        return r.returncode, (r.stdout or "") + (r.stderr or "")
    except Exception:
        return 1, ""


def movil_adb(buscar=True):
    """Serie del móvil conectado por adb («Mi móvil»), o "" si no hay. Si buscar, intenta
    reconectar por wifi (el móvil se anuncia en la red con mDNS)."""
    _, out = _adb("devices", seg=5)
    series = [l.split()[0] for l in out.splitlines()[1:] if l.strip().endswith("\tdevice")]
    if series or not buscar or not shutil.which("avahi-browse"):
        return series[0] if series else ""
    try:
        out = subprocess.run(["avahi-browse", "-rpt", "_adb-tls-connect._tcp"], capture_output=True,
                             text=True, timeout=4).stdout
    except Exception:
        return ""
    for l in out.splitlines():
        p = l.split(";")
        if len(p) > 8 and p[0] == "=" and p[2] == "IPv4":
            _, r = _adb("connect", f"{p[7]}:{p[8]}", seg=6)
            if "connected" in r and "cannot" not in r and "failed" not in r:
                return f"{p[7]}:{p[8]}"
    return ""


def copiar(texto):
    for orden in (["qdbus6", "org.kde.klipper", "/klipper", "setClipboardContents", texto], ["wl-copy", texto]):
        if shutil.which(orden[0]):
            try:
                if subprocess.run(orden, timeout=2, capture_output=True).returncode == 0:
                    return True
            except Exception:
                pass
    return False


def arrancar(app, isla, conf, activo):
    from PyQt6.QtCore import QObject, QTimer, pyqtSignal, pyqtSlot
    from PyQt6.QtDBus import QDBusConnection, QDBusMessage

    bus = QDBusConnection.sessionBus()
    nulo = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}

    def llamar(ruta, ifz, metodo, *args, seg=3000):
        m = QDBusMessage.createMethodCall(KDC, ruta, ifz, metodo)
        if args:
            m.setArguments(list(args))
        r = bus.call(m, timeout=seg)
        return r.arguments() if r.type() == QDBusMessage.MessageType.ReplyMessage else None

    def propiedades(ruta, ifz):
        r = llamar(ruta, "org.freedesktop.DBus.Properties", "GetAll", ifz)
        d = r[0] if r else {}
        return {str(k): (v.value() if hasattr(v, "value") else v) for k, v in dict(d).items()}

    class Puente(QObject):
        hecho = pyqtSignal(object)        # para volver al hilo de la isla desde un hilo de adb

        def __init__(self):
            super().__init__(app)
            self.hecho.connect(lambda f: f())
            self.ultimo_movil = ""          # lo último que copiaste en el móvil (solo en memoria)
            self.muestras = []              # [(t, mandados, recibidos)] del último par de segundos
            self.nombre = "tu móvil"
            self.serie = ""                 # móvil por adb (para los botones de las llamadas)
            self.sms = {}                   # SMS que se enseña (ruta del dispositivo, replyId)
            self.fin_llamada = None
            isla.manejadores["movil"] = self.mensaje
            isla.puente_movil = self

        # ------------------------------------------------------------ utilidades
        def en_hilo(self, fn, luego=None):
            def correr():
                r = fn()
                if luego:
                    self.hecho.emit(lambda: luego(r))
            threading.Thread(target=correr, daemon=True).start()

        def poner(self, **datos):
            isla._movil = datos
            isla.cambio.emit()
            isla._decidir()

        def quitar(self, *estados):
            if isla._movil.get("vista") in estados or not estados:
                isla._movil = {}
                if isla.temporal in ("movilSms", "movilCodigo", "movilCopiado"):
                    isla.temporal = None
                isla.cambio.emit()
                isla._decidir()

        def aviso(self, titulo, texto="", icono="ok", color=VERDE, seg=2.5):
            isla.avisar(titulo, texto, icono, color, seg)

        def dispositivo(self):
            """Ruta D-Bus del móvil emparejado y al alcance (y su nombre)."""
            r = llamar("/modules/kdeconnect", "org.kde.kdeconnect.daemon", "devices", True, True)
            ids = list(r[0]) if r else []
            if not ids:
                return ""
            ruta = f"/modules/kdeconnect/devices/{ids[0]}"
            n = propiedades(ruta, "org.kde.kdeconnect.device").get("name")
            if n:
                self.nombre = str(n)
            return ruta

        # ------------------------------------------------------------ portapapeles
        def muestrear(self):
            if not activo("PORTAPAPELES"):
                return
            b = bytes_kdeconnect()
            ahora = time.time()
            if b is None:
                self.muestras = []
                return
            self.muestras = [m for m in self.muestras if ahora - m[0] < 6] + [(ahora, *b)]

        def copiado(self, texto, normal):
            """Lo llama vigilantes.py cada vez que cambia el portapapeles. normal() enseña el
            «Copiado» de siempre (lo copiado en el PC)."""
            if not self.muestras:
                return normal()
            base = self.muestras[-1]

            def decidir():
                ahora = bytes_kdeconnect()
                n = len(texto.encode())
                if not ahora or n == 0:
                    return normal()
                mandado, recibido = ahora[0] - base[1], ahora[1] - base[2]
                if mandado >= n or recibido < n:
                    return normal()             # lo copiaste en el PC (KDE Connect lo ha mandado)
                self.ultimo_movil = texto
                corto = " ".join(texto.split())
                self.poner(vista="copiado", titulo=f"Copiado en tu {self.nombre_corto()}",
                           texto=(corto[:90] + "…") if len(corto) > 90 else corto)
                isla.temporal_("movilCopiado", 3.2)
            # KDE Connect manda lo copiado en el PC justo después de que cambie: un momento de margen
            QTimer.singleShot(450, decidir)

        def nombre_corto(self):
            n = re.sub(r"^(Samsung\s+)?(Galaxy\s+)", "", self.nombre or "", flags=re.I).strip()
            return n or "móvil"

        def pegar(self):
            if not self.ultimo_movil:
                self.aviso("Aún no has copiado nada en el móvil", "Cópialo en el móvil y pulsa otra vez Super+Mayús+V",
                           "alerta", "#ff9f0a", 3)
                return
            subprocess.Popen(["aurora-escribir", self.ultimo_movil], **nulo)

        def preparar_portapapeles(self):
            """Android 10+ no deja a las apps leer el portapapeles en segundo plano. KDE Connect lo
            consigue con un permiso que solo se puede dar por adb (lo explica su ayuda oficial).
            Se da una vez, cuando «Mi móvil» está conectado."""
            if LISTO_PORTAPAPELES.exists():
                return

            def dar():
                serie = movil_adb(buscar=False)
                if not serie:
                    return False
                _adb("shell", "pm", "grant", PAQUETE_ANDROID, "android.permission.READ_LOGS", serie=serie)
                _adb("shell", "appops", "set", PAQUETE_ANDROID, "SYSTEM_ALERT_WINDOW", "allow", serie=serie)
                _, out = _adb("shell", "dumpsys", "package", PAQUETE_ANDROID, serie=serie, seg=10)
                if "android.permission.READ_LOGS: granted=true" not in out:
                    return False
                # que KDE Connect se reinicie para usar el permiso (y vuelva a conectarse solo)
                _adb("shell", "am", "force-stop", PAQUETE_ANDROID, serie=serie)
                _adb("shell", "monkey", "-p", PAQUETE_ANDROID, "-c", "android.intent.category.LAUNCHER", "1",
                     serie=serie, seg=10)
                _adb("shell", "input", "keyevent", "KEYCODE_HOME", serie=serie)
                return True

            def luego(ok):
                if ok:
                    LISTO_PORTAPAPELES.parent.mkdir(parents=True, exist_ok=True)
                    LISTO_PORTAPAPELES.write_text("1\n")
                    self.aviso("Portapapeles con el móvil listo", "Lo que copies en el móvil llegará solo al PC")
            self.en_hilo(dar, luego)

        # ------------------------------------------------------------ llamadas
        @pyqtSlot(QDBusMessage)
        def llamada(self, msg):
            if not activo("LLAMADAS"):
                return
            a = list(msg.arguments()) + ["", "", ""]
            evento, numero, nombre = str(a[0]), str(a[1]), str(a[2] or a[1])
            if evento == "callReceived":
                iniciales = "".join(p[0] for p in re.findall(r"[^\W\d_]+", nombre)[:2]).upper()
                self.poner(vista="llamada", llamada=True, nombre=nombre or "Número oculto", numero=numero,
                           iniciales=iniciales, desde=time.time())
                self.fin_llamada = time.time() + 40
                QTimer.singleShot(41_000, self.revisar_llamada)
                # buscar el móvil por adb para que funcionen los botones (si no, solo se avisa)
                self.en_hilo(lambda: movil_adb(buscar=True), self.adb_listo)
            elif evento == "missedCall":
                self.fin_llamada = None
                self.quitar("llamada")
                self.aviso(f"Llamada perdida de {nombre}", "En tu móvil", "telefono", "#ff3b30", 5)

        def adb_listo(self, serie):
            self.serie = serie
            if isla._movil.get("llamada"):
                isla._movil = dict(isla._movil, botones=bool(serie))
                isla.cambio.emit()
                if serie:
                    self.vigilar_llamada()

        def vigilar_llamada(self):
            """Con adb se sabe cuándo deja de sonar (cogida en el móvil, colgada...)."""
            def estado():
                _, out = _adb("shell", "dumpsys", "telephony.registry", serie=self.serie, seg=4)
                m = re.search(r"mCallState=(\d)", out)
                return int(m.group(1)) if m else -1

            def luego(e):
                if not isla._movil.get("llamada"):
                    return
                if e in (0, 2):           # 0 = ya no suena, 2 = en llamada
                    self.fin_llamada = None
                    self.quitar("llamada")
                else:
                    QTimer.singleShot(1500, self.vigilar_llamada)
            self.en_hilo(estado, luego)

        def revisar_llamada(self):
            if self.fin_llamada and time.time() >= self.fin_llamada - 0.5:
                self.fin_llamada = None
                self.quitar("llamada")

        def tecla_llamada(self, tecla, hecho_titulo):
            serie = self.serie
            self.quitar("llamada")
            self.fin_llamada = None

            def pulsar():
                s = serie or movil_adb(buscar=True)
                return bool(s) and _adb("shell", "input", "keyevent", tecla, serie=s)[0] == 0

            def luego(ok):
                if ok:
                    self.aviso(hecho_titulo, "", "telefono", VERDE, 2)
                else:
                    self.aviso("No llego a tu móvil", "Abre «Mi móvil» una vez para conectarlo por wifi",
                               "alerta", "#ff9f0a", 4)
            self.en_hilo(pulsar, luego)

        # ------------------------------------------------------------ SMS y códigos
        @pyqtSlot(QDBusMessage)
        def notificacion(self, msg):
            a = msg.arguments()
            if not a:
                return
            ruta_dev = msg.path().rsplit("/notifications", 1)[0]
            ruta = f"{ruta_dev}/notifications/{a[0]}"
            # las propiedades llegan cuando la notificación está «lista»: un momento de margen
            QTimer.singleShot(150, lambda: self.leer_notificacion(ruta, ruta_dev))

        def leer_notificacion(self, ruta, ruta_dev):
            p = propiedades(ruta, IFZ_UNA)
            if not p or p.get("silent"):
                return
            app_n, titulo, texto = str(p.get("appName", "")), str(p.get("title", "")), str(p.get("text", ""))
            if NO_SMS.search(app_n):
                return
            codigo = buscar_codigo(f"{titulo} {texto}") if activo("SMS") else ""
            if codigo:
                origen = titulo if titulo and not titulo.isdigit() else app_n
                self.poner(vista="codigo", codigo=codigo, origen=f"Código de {origen or 'tu móvil'}",
                           app=app_n)
                isla.temporal_("movilCodigo", 20)
                return
            if not (activo("SMS") and APPS_SMS.search(app_n)):
                return
            self.sms = {"dispositivo": ruta_dev, "reply": str(p.get("replyId", ""))}
            self.poner(vista="sms", titulo=titulo or "SMS", texto=" ".join(texto.split()),
                       puedeResponder=bool(self.sms["reply"]), escribiendo=False)
            isla.temporal_("movilSms", 12)

        def responder(self, texto):
            texto = texto.strip()
            if not texto or not self.sms.get("reply"):
                return
            llamar(self.sms["dispositivo"] + "/notifications", IFZ_NOTI, "sendReply", self.sms["reply"], texto)
            self.sms = {}
            self.quitar("sms")
            self.aviso("Enviado", "", "enviar", VERDE, 1.6)

        # ------------------------------------------------------------ órdenes (isla.accion / aurora-isla movil)
        def mensaje(self, m):
            que = str(m.get("que", ""))
            if que == "pegar":
                self.pegar()
            elif que == "rechazar":
                self.tecla_llamada("KEYCODE_ENDCALL", "Llamada rechazada")
            elif que == "responder":
                self.tecla_llamada("KEYCODE_CALL", "Llamada cogida en el móvil")
            elif que == "silenciar":
                # bajar el volumen mientras suena = quitar el timbre (Android); la llamada sigue
                serie = self.serie
                isla._movil = dict(isla._movil, silenciada=True)
                isla.cambio.emit()
                self.en_hilo(lambda: bool(serie or movil_adb()) and _adb(
                    "shell", "input", "keyevent", "KEYCODE_VOLUME_DOWN", serie=serie or None)[0] == 0)
            elif que == "copiar-codigo":
                copiar(re.sub(r"\D", "", isla._movil.get("codigo", "")))
                self.quitar("codigo")       # la isla enseña «Copiado: 482913» como con todo lo copiado
            elif que == "escribiendo":
                # mientras escribes la respuesta, el SMS no se va
                isla._movil = dict(isla._movil, escribiendo=True)
                isla.temporal_("movilSms", 300)
            elif que.startswith("responder:"):
                self.responder(que[len("responder:"):])
            elif que == "cerrar":
                self.quitar()
            elif que == "abrir-movil":
                self.quitar()
                subprocess.Popen(["aurora-movil"], **nulo)

    p = Puente()
    # señales de KDE Connect (de cualquier móvil emparejado)
    bus.connect("", "", IFZ_TEL, "callReceived", p.llamada)
    bus.connect("", "", IFZ_NOTI, "notificationPosted", p.notificacion)
    # tráfico de KDE Connect (para saber de dónde viene lo copiado): solo con el móvil al alcance
    alcance = {"ruta": "", "t": 0}

    def tic():
        if time.time() - alcance["t"] > 30:
            alcance.update(ruta=p.dispositivo(), t=time.time())
            if alcance["ruta"] and activo("PORTAPAPELES"):
                p.preparar_portapapeles()
        if alcance["ruta"]:
            p.muestrear()
        else:
            p.muestras = []
    QTimer(app, interval=1000, timeout=tic).start()

    # la isla ya avisa de las llamadas: el aviso de KDE Connect de la esquina sobra
    if activo("LLAMADAS") and shutil.which("kwriteconfig6"):
        subprocess.Popen(["kwriteconfig6", "--file", "kdeconnect.notifyrc", "--group", "Event/callReceived",
                          "--key", "Action", ""], **nulo)
    return p
