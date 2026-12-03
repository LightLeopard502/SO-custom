#!/usr/bin/env python3
"""«Mi móvil» de Aurora: ve y maneja tu Android en una ventana del PC (con scrcpy).

  aurora-movil              lo busca (Wi-Fi o cable) y abre su pantalla; la primera vez, asistente
  aurora-movil emparejar    vuelve a empezar el asistente
  aurora-movil cable        abre directamente el modo con cable USB

Sin cable usa la «Depuración inalámbrica» de Android 11+: se empareja una sola vez con un
código QR y después el PC encuentra el móvil solo en la red (mDNS, con avahi).
Configuración: ~/.config/aurora/movil.conf
"""
import os
import random
import re
import shutil
import string
import subprocess
import sys
import threading
import time
from pathlib import Path

CONF = Path.home() / ".config" / "aurora" / "movil.conf"
CACHE = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "aurora-movil"
AQUI = Path(__file__).resolve().parent

DEFECTO = {
    "EMPAREJADO": "0",       # 1 = ya se emparejó por Wi-Fi alguna vez
    "CALIDAD": "alta",       # alta | normal (normal gasta menos red)
    "SONIDO": "1",           # el sonido del móvil sale por el PC
    "APAGAR_PANTALLA": "0",  # 1 = la pantalla del móvil se apaga mientras lo ves en el PC
    "NOMBRE": "",            # nombre del móvil (se rellena solo)
}


def leer_conf():
    conf = dict(DEFECTO)
    try:
        for l in CONF.read_text().splitlines():
            if "=" in l and not l.lstrip().startswith("#"):
                k, v = l.split("=", 1)
                conf[k.strip()] = v.strip()
    except FileNotFoundError:
        pass
    return conf


def guardar_conf(conf):
    CONF.parent.mkdir(parents=True, exist_ok=True)
    lineas = ["# Mi móvil (aurora-movil). 1 = sí, 0 = no"] + [f"{k}={v}" for k, v in conf.items()]
    CONF.write_text("\n".join(lineas) + "\n")


def _correr(args, segundos=8):
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=segundos)
        return r.returncode, (r.stdout or "") + (r.stderr or "")
    except (OSError, subprocess.TimeoutExpired) as e:
        return 1, str(e)


def adb(*args, segundos=8):
    return _correr(["adb", *args], segundos)


def dispositivos():
    """[(serie, estado, modelo)] de lo que ve adb: «device», «unauthorized», «offline»..."""
    _, out = adb("devices", "-l", segundos=6)
    lista = []
    for l in out.splitlines()[1:]:
        p = l.split()
        if len(p) >= 2 and not l.startswith("*"):
            modelo = next((x.split(":", 1)[1] for x in p[2:] if x.startswith("model:")), "")
            lista.append((p[0], p[1], modelo.replace("_", " ")))
    return lista


def servicios(tipo, segundos=4):
    """Busca en la red servicios mDNS de Android: [(nombre, ip, puerto)] (solo IPv4)."""
    if not shutil.which("avahi-browse"):
        return []
    rc, out = _correr(["avahi-browse", "-rpt", "-k", tipo], segundos)
    vistos = []
    for l in out.splitlines():
        p = l.split(";")
        if len(p) >= 9 and p[0] == "=" and p[2] == "IPv4":
            vistos.append((p[3], p[7], p[8]))
    return vistos


def nombre_bonito(modelo):
    m = (modelo or "").strip()
    if re.match(r"SM[- ]S928", m):
        return "Galaxy S24 Ultra"
    return m or "tu móvil"


# ----------------------------------------------------------------- ventana (asistente)
def main_ventana(primera_pagina):
    from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QGuiApplication, QIcon
    from PyQt6.QtQml import QQmlApplicationEngine

    app = QGuiApplication(sys.argv)
    app.setApplicationName("Mi móvil")
    app.setDesktopFileName("aurora-movil")
    app.setWindowIcon(QIcon.fromTheme("aurora-movil"))

    class Movil(QObject):
        cambio = pyqtSignal()
        _hilo_listo = pyqtSignal(object)   # para volver al hilo principal desde los hilos de trabajo

        def __init__(self):
            super().__init__()
            self.conf = leer_conf()
            self._pagina = primera_pagina
            self._estado = ""
            self._error = False
            self._qr = ""
            self._nombre = self.conf.get("NOMBRE") or ""
            self.parado = threading.Event()
            self.generacion = 0
            self._hilo_listo.connect(lambda f: f())

        # --- lo que lee la ventana
        @pyqtProperty(str, notify=cambio)
        def pagina(self): return self._pagina

        @pyqtProperty(str, notify=cambio)
        def estado(self): return self._estado

        @pyqtProperty(bool, notify=cambio)
        def error(self): return self._error

        @pyqtProperty(str, notify=cambio)
        def qr(self): return self._qr

        @pyqtProperty(str, notify=cambio)
        def nombre(self): return self._nombre or "tu móvil"

        @pyqtProperty(bool, constant=True)
        def oscuro(self): return tema_oscuro()

        @pyqtProperty(bool, constant=True)
        def emparejado(self): return self.conf.get("EMPAREJADO") == "1"

        @pyqtProperty(str, constant=True)
        def icono(self):
            for d in (AQUI.parent / "iconos" / "Aurora", Path("/usr/local/share/icons/Aurora")):
                f = d / "scalable" / "apps" / "aurora-movil.svg"
                if f.exists():
                    return QUrl.fromLocalFile(str(f)).toString()
            return ""

        def poner(self, pagina=None, estado=None, error=False):
            def f():
                if pagina is not None:
                    self._pagina = pagina
                if estado is not None:
                    self._estado = estado
                self._error = error
                self.cambio.emit()
            self._hilo_listo.emit(f)

        def en_hilo(self, fn, *a):
            self.generacion += 1
            gen = self.generacion
            threading.Thread(target=fn, args=(gen, *a), daemon=True).start()

        def vigente(self, gen):
            return gen == self.generacion and not self.parado.is_set()

        # --- botones
        @pyqtSlot(str)
        def ir(self, pagina):
            self.generacion += 1           # cancela lo que estuviera esperando
            self._pagina, self._estado, self._error = pagina, "", False
            self.cambio.emit()
            if pagina == "wifi3":
                self.en_hilo(self._emparejar_qr)
            elif pagina == "codigo":
                self.en_hilo(self._esperar_codigo)
            elif pagina == "usb":
                self.en_hilo(self._esperar_cable)
            elif pagina == "buscando":
                self.en_hilo(self._buscar)

        @pyqtSlot(str)
        def emparejarConCodigo(self, codigo):
            self.en_hilo(self._emparejar_codigo, codigo.strip())

        @pyqtSlot()
        def verMovil(self):
            self.ir("buscando")

        @pyqtSlot(str)
        def abrirEnlace(self, url):
            subprocess.Popen(["xdg-open", url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        # --- trabajo (en hilos aparte, la ventana nunca se traba)
        def _buscar(self, gen):
            adb("start-server", segundos=10)
            self.poner(estado="Buscando por cable…")
            if self._abrir_si_hay(gen):
                return
            if self.conf.get("EMPAREJADO") == "1":
                self.poner(estado="Buscando en tu red…")
                for _ in range(3):
                    if not self.vigente(gen):
                        return
                    for nombre, ip, puerto in servicios("_adb-tls-connect._tcp"):
                        rc, out = adb("connect", f"{ip}:{puerto}", segundos=8)
                        if "connected" in out and "cannot" not in out and "failed" not in out:
                            if self._abrir_si_hay(gen):
                                return
                    if self._abrir_si_hay(gen):
                        return
                if self.vigente(gen):
                    self.poner(pagina="noEncontrado")
            elif self.vigente(gen):
                self.poner(pagina="inicio")

        def _abrir_si_hay(self, gen):
            for serie, estado, modelo in dispositivos():
                if estado == "device":
                    if not self.vigente(gen):
                        return True
                    self._recordar_nombre(modelo)
                    self.poner(pagina="abriendo", estado=f"Abriendo {nombre_bonito(modelo)}…")
                    ok, msg = abrir_pantalla(serie, self.conf)
                    if ok:
                        self._hilo_listo.emit(lambda: QTimer.singleShot(1200, app.quit))
                    else:
                        self.poner(pagina="noEncontrado", estado=msg, error=True)
                    return True
                if estado == "unauthorized":
                    self.poner(estado="Mira el móvil: acepta «Permitir depuración» (marca «Permitir siempre»).")
            return False

        def _recordar_nombre(self, modelo):
            if modelo:
                self._nombre = nombre_bonito(modelo)
                self.conf["NOMBRE"] = self._nombre
                guardar_conf(self.conf)

        def _emparejar_qr(self, gen):
            CACHE.mkdir(parents=True, exist_ok=True)
            nombre = "aurora-" + "".join(random.choices(string.ascii_lowercase + string.digits, k=6))
            clave = "".join(random.choices(string.ascii_letters + string.digits, k=10))
            archivo = CACHE / f"qr-{nombre}.svg"
            try:
                hacer_qr(f"WIFI:T:ADB;S:{nombre};P:{clave};;", archivo)
            except Exception:
                self.poner(estado="No puedo dibujar el código QR. Usa el código de 6 cifras.", error=True)
                return

            def f():
                self._qr = QUrl.fromLocalFile(str(archivo)).toString()
                self.cambio.emit()
            self._hilo_listo.emit(f)
            adb("start-server", segundos=10)
            self.poner(estado="Esperando a tu móvil…")
            limite = time.time() + 300
            while self.vigente(gen) and time.time() < limite:
                for n, ip, puerto in servicios("_adb-tls-pairing._tcp", 3):
                    if n == nombre:
                        self.poner(estado="Emparejando…")
                        rc, out = adb("pair", f"{ip}:{puerto}", clave, segundos=20)
                        if "Successfully paired" in out:
                            self._tras_emparejar(gen, ip)
                        else:
                            self.poner(estado="No se pudo emparejar. Vuelve a escanear el código.", error=True)
                        return
                time.sleep(1)
            if self.vigente(gen):
                self.poner(estado="Se acabó el tiempo. Pulsa «Atrás» y vuelve a intentarlo.", error=True)

        def _esperar_codigo(self, gen):
            adb("start-server", segundos=10)
            self.poner(estado="Abre «Vincular con código de vinculación» en el móvil…")
            self._pareja = None
            limite = time.time() + 300
            while self.vigente(gen) and time.time() < limite:
                vistos = servicios("_adb-tls-pairing._tcp", 3)
                if vistos:
                    self._pareja = vistos[0]
                    self.poner(estado="Móvil encontrado. Escribe las 6 cifras que ves en su pantalla.")
                    return
                time.sleep(1)

        def _emparejar_codigo(self, gen, codigo):
            if not re.fullmatch(r"\d{6}", codigo):
                self.poner(estado="Son 6 cifras, tal como salen en el móvil.", error=True)
                return
            pareja = getattr(self, "_pareja", None) or (servicios("_adb-tls-pairing._tcp", 3) or [None])[0]
            if not pareja:
                self.poner(estado="Todavía no veo el móvil. Abre «Vincular con código de vinculación».", error=True)
                return
            self.poner(estado="Emparejando…")
            rc, out = adb("pair", f"{pareja[1]}:{pareja[2]}", codigo, segundos=20)
            if "Successfully paired" in out:
                self._tras_emparejar(gen, pareja[1])
            else:
                self.poner(estado="El código no vale (caduca enseguida). Pide otro en el móvil.", error=True)

        def _tras_emparejar(self, gen, ip):
            self.conf["EMPAREJADO"] = "1"
            guardar_conf(self.conf)
            self.poner(estado="Emparejado. Conectando…")
            limite = time.time() + 20
            while time.time() < limite and self.vigente(gen):
                for n, ip2, puerto in servicios("_adb-tls-connect._tcp", 3):
                    if ip2 == ip:
                        adb("connect", f"{ip2}:{puerto}", segundos=8)
                        for serie, estado, modelo in dispositivos():
                            if estado == "device":
                                self._recordar_nombre(modelo)
                                self.poner(pagina="listo", estado="")
                                return
                time.sleep(1)
            self.poner(pagina="listo", estado="")

        def _esperar_cable(self, gen):
            adb("start-server", segundos=10)
            self.poner(estado="Esperando el cable…")
            while self.vigente(gen):
                lista = [d for d in dispositivos() if ":" not in d[0] and not d[0].startswith("adb-")]
                for serie, estado, modelo in lista:
                    if estado == "unauthorized":
                        self.poner(estado="Mira el móvil: toca «Permitir» (y marca «Permitir siempre desde este equipo»).")
                    elif estado == "device":
                        self._recordar_nombre(modelo)
                        self.poner(pagina="abriendo", estado=f"Abriendo {nombre_bonito(modelo)}…")
                        ok, msg = abrir_pantalla(serie, self.conf, cable=True)
                        if ok:
                            self._hilo_listo.emit(lambda: QTimer.singleShot(1200, app.quit))
                        else:
                            self.poner(pagina="usb", estado=msg, error=True)
                        return
                time.sleep(1)

    movil = Movil()
    movil.setParent(app)      # que lo guarde Qt (si no, a veces QML lo ve vacío al arrancar)
    motor = QQmlApplicationEngine()
    motor.rootContext().setContextProperty("movil", movil)
    motor.load(QUrl.fromLocalFile(str(AQUI / "Movil.qml")))
    if not motor.rootObjects():
        return 1
    app.aboutToQuit.connect(movil.parado.set)
    if primera_pagina in ("buscando", "wifi3", "usb", "codigo"):
        QTimer.singleShot(0, lambda: movil.ir(primera_pagina))
    return app.exec()


def tema_oscuro():
    try:
        txt = (Path.home() / ".config/kdeglobals").read_text(errors="ignore")
        for linea in txt.splitlines():
            if linea.startswith("ColorScheme="):
                return "oscuro" in linea.lower() or "dark" in linea.lower()
    except OSError:
        pass
    return True


def hacer_qr(texto, archivo):
    """Código QR en SVG (con python3-qrcode, o con qrencode si no está)."""
    try:
        import qrcode
        import qrcode.image.svg
        img = qrcode.make(texto, image_factory=qrcode.image.svg.SvgPathFillImage, box_size=10, border=2)
        img.save(str(archivo))
        return
    except ImportError:
        pass
    if shutil.which("qrencode"):
        subprocess.run(["qrencode", "-t", "SVG", "-m", "2", "-o", str(archivo), texto], check=True, timeout=5)
        return
    raise RuntimeError("sin generador de QR")


# ----------------------------------------------------------------- abrir la pantalla (scrcpy)
def abrir_pantalla(serie, conf, cable=None):
    """Abre scrcpy con buena calidad. Si el móvil no acepta H.265, prueba con H.264."""
    if cable is None:
        cable = ":" not in serie and not serie.startswith("adb-")
    alta = conf.get("CALIDAD", "alta") != "normal"
    base = ["scrcpy", f"--serial={serie}", "--window-title=Mi móvil", "--max-fps=60", "--stay-awake",
            "--video-bit-rate=" + (("20M" if cable else "12M") if alta else ("10M" if cable else "6M")),
            "--max-size=" + ("2400" if cable and alta else "1920")]
    if conf.get("SONIDO", "1") != "1":
        base.append("--no-audio")
    if conf.get("APAGAR_PANTALLA") == "1":
        base.append("--turn-screen-off")
    entorno = dict(os.environ)
    # el dock reconoce la ventana como «Mi móvil» (y no como otra app)
    entorno.update(SDL_APP_ID="aurora-movil", SDL_VIDEO_WAYLAND_WMCLASS="aurora-movil",
                   SDL_VIDEO_X11_WMCLASS="aurora-movil")
    ultimo = ""
    for codec in ("h265", "h264"):
        CACHE.mkdir(parents=True, exist_ok=True)
        registro = open(CACHE / "scrcpy.log", "w")
        p = subprocess.Popen(base + [f"--video-codec={codec}"], env=entorno, stdout=registro, stderr=subprocess.STDOUT,
                             start_new_session=True)
        try:
            rc = p.wait(timeout=6)
        except subprocess.TimeoutExpired:
            return True, ""        # sigue abierto: todo bien
        try:
            ultimo = (CACHE / "scrcpy.log").read_text(errors="ignore")[-400:]
        except OSError:
            ultimo = ""
        if rc == 0:
            return True, ""        # lo cerraron enseguida a mano
    return False, "No se pudo abrir la pantalla del móvil. " + (ultimo.strip().splitlines() or [""])[-1][:160]


def main():
    a = sys.argv[1:]
    if a and a[0] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if not shutil.which("scrcpy") or not shutil.which("adb"):
        return main_ventana("falta")
    if a and a[0] == "emparejar":
        return main_ventana("inicio")
    if a and a[0] == "cable":
        return main_ventana("usb")
    return main_ventana("buscando")


if __name__ == "__main__":
    sys.exit(main())
