"""Indicador de volumen y brillo de Aurora (arriba a la derecha, debajo de la barra).

Lo arranca la isla (isla.py). De dónde salen los datos:
  - volumen: la isla ya vigila el sonido con «pactl subscribe» y llama a mostrar()
  - brillo, brillo del teclado y micrófono: se escuchan los avisos que Plasma manda a su
    propio indicador (org.kde.osdService) con dbus-monitor. El indicador de Plasma se apaga
    en el instalador ([OSD] Enabled=false en plasmarc) para que no salgan dos.
  - el resto de avisos de Plasma (distribución del teclado, Wi-Fi, Bluetooth, perfil de
    energía...) salen en la isla como un aviso corto.
"""
import re
import shutil
import subprocess
import sys

from PyQt6.QtCore import QObject, QProcess, QRect, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QRegion

ANCHO, ALTO = 270, 64
TARJETA = QRect(ANCHO - 258, 8, 250, 46)      # zona que recibe el ratón (lo de Indicador.qml)
TEXTOS = {
    "wifiEnabledChanged": ("Wi-Fi activado", "Wi-Fi desactivado", "ok"),
    "bluetoothEnabledChanged": ("Bluetooth activado", "Bluetooth desactivado", "auriculares"),
    "touchpadEnabledChanged": ("Panel táctil activado", "Panel táctil desactivado", "ajustes"),
    "powerManagementInhibitedChanged": ("Suspensión bloqueada", "Suspensión permitida", "luna"),
}
PERFILES = {"power-saver": "Ahorro de energía", "balanced": "Energía equilibrada", "performance": "Máximo rendimiento"}


class Indicador(QObject):
    cambio = pyqtSignal()

    def __init__(self, isla, oscuro_fn):
        super().__init__()
        self.isla = isla
        self.oscuro_fn = oscuro_fn
        self._datos = {"tipo": "volumen", "valor": 0, "silencio": False, "texto": ""}
        self._visible = False
        self._ventana = False
        self._oscuro = oscuro_fn()
        self._encima = False
        self.win = None
        self.arriba = 0          # en Wayland la ventana empieza en el borde: la tarjeta va 28 px más abajo
        self.fin = QTimer(self, singleShot=True, interval=1700, timeout=self._ocultar)
        self.quitar = QTimer(self, singleShot=True, interval=420, timeout=self._cerrar_ventana)

    @pyqtProperty("QVariantMap", notify=cambio)
    def datos(self):
        return self._datos

    @pyqtProperty(bool, notify=cambio)
    def visible(self):
        return self._visible

    @pyqtProperty(bool, notify=cambio)
    def ventana(self):
        return self._ventana

    @pyqtProperty(bool, notify=cambio)
    def oscuro(self):
        return self._oscuro

    def mostrar(self, tipo, valor, silencio=False, texto=""):
        self._datos = {"tipo": tipo, "valor": max(0, min(150, int(valor))), "silencio": bool(silencio), "texto": texto}
        if not self._ventana:
            self._oscuro = self.oscuro_fn()
        self.quitar.stop()
        self._ventana = True
        self.cambio.emit()
        if self.win is not None:
            self.win.setMask(QRegion(TARJETA.translated(0, self.arriba)))
        # un instante después, para que se vea la entrada (de oculto a visible)
        QTimer.singleShot(16, self._encender)
        self.fin.start()

    def _encender(self):
        self._visible = True
        self.cambio.emit()

    def _ocultar(self):
        if self._encima:
            self.fin.start()
            return
        self._visible = False
        self.cambio.emit()
        self.quitar.start()

    def _cerrar_ventana(self):
        self._ventana = False
        self.cambio.emit()

    @pyqtSlot(bool)
    def encima(self, si):
        self._encima = si
        if not si:
            self.fin.start()

    @pyqtSlot(int)
    def ajustar(self, v):
        """Mover el volumen con el ratón desde el indicador."""
        if self._datos.get("tipo") != "volumen":
            return
        nulo = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}
        subprocess.Popen(["pactl", "set-sink-volume", "@DEFAULT_SINK@", f"{max(0, min(100, v))}%"], **nulo)
        if v > 0 and self._datos.get("silencio"):
            subprocess.Popen(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "0"], **nulo)
        self.fin.start()

    # --- avisos de Plasma (dbus-monitor)
    def linea_dbus(self, metodo, args):
        def num(i=0):
            try:
                return int(args[i])
            except (IndexError, ValueError):
                return None
        if metodo in ("brightnessChanged", "screenBrightnessChanged"):
            v = num()
            if v is not None:
                self.mostrar("brillo", v)
        elif metodo == "keyboardBrightnessChanged":
            v = num()
            if v is not None:
                self.mostrar("teclado", v)
        elif metodo == "microphoneVolumeChanged":
            v = num()
            if v is not None:
                self.mostrar("micro", v, silencio=(v == 0))
        elif metodo in TEXTOS and args:
            si, no, icono = TEXTOS[metodo]
            self.isla.avisar(si if args[0] == "true" else no, "", icono, "#7B4DFF", 1.6)
        elif metodo == "powerProfileChanged" and args:
            self.isla.avisar(PERFILES.get(args[0], args[0]), "", "ajustes", "#7B4DFF", 1.6)
        elif metodo == "kbdLayoutChanged" and args:
            self.isla.avisar("Teclado", "", "teclado", "#7B4DFF", 1.4, dato=args[0])
        elif metodo == "showText" and len(args) > 1 and args[1]:
            self.isla.avisar(args[1], "", "ajustes", "#7B4DFF", 1.6)


def arrancar(app, motor, isla, wayland, directorio, oscuro_fn):
    ind = Indicador(isla, oscuro_fn)
    ind.setParent(app)        # que lo guarde Qt (si no, a veces QML lo ve vacío al arrancar)
    motor.rootContext().setContextProperty("indicador", ind)
    antes = len(motor.rootObjects())
    motor.load(QUrl.fromLocalFile(str(directorio / ("IndicadorWayland.qml" if wayland else "IndicadorX11.qml"))))
    if len(motor.rootObjects()) <= antes:
        print("No se pudo cargar el indicador de volumen/brillo", file=sys.stderr)
        return None
    ind.win = motor.rootObjects()[-1]
    ind.arriba = 28 if wayland else 0

    if not wayland:
        def colocar(*_):
            p = app.primaryScreen()
            if p is not None:
                g = p.availableGeometry()        # sin la barra de arriba
                ind.win.setPosition(g.x() + g.width() - ANCHO - 4, g.y())
        colocar()
        for ms in (1000, 5000):
            QTimer.singleShot(ms, colocar)

    # avisos que Plasma manda a su indicador (brillo, micro, teclado...)
    if shutil.which("dbus-monitor"):
        proc = QProcess(app)
        estado = {"metodo": None, "args": []}
        cabecera = re.compile(r"^method call .*member=(\w+)")
        valor = re.compile(r'^\s+(?:int32|uint32|double|boolean|string)\s+"?(.*?)"?$')

        def terminar():
            if estado["metodo"]:
                try:
                    ind.linea_dbus(estado["metodo"], estado["args"])
                except Exception as e:  # un aviso raro nunca tumba la isla
                    print("Indicador:", e, file=sys.stderr)
            estado["metodo"], estado["args"] = None, []

        def leer():
            while proc.canReadLine():
                l = bytes(proc.readLine()).decode(errors="replace").rstrip("\n")
                m = cabecera.match(l)
                if m:
                    terminar()
                    estado["metodo"] = m.group(1)
                    continue
                if l.startswith(("signal ", "method return", "error ")):
                    terminar()
                    continue
                v = valor.match(l)
                if v and estado["metodo"]:
                    estado["args"].append(v.group(1))
            # el último mensaje se procesa enseguida (no hay otro detrás que lo cierre)
            QTimer.singleShot(40, terminar)

        argumentos = ["--session", "type='method_call',interface='org.kde.osdService'"]
        proc.readyReadStandardOutput.connect(leer)
        proc.finished.connect(lambda *a: QTimer.singleShot(5000, lambda: proc.start("dbus-monitor", argumentos)))
        proc.start("dbus-monitor", argumentos)
    return ind
