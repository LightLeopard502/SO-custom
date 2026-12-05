#!/usr/bin/env python3
"""Traducir lo seleccionado (Super + T, o clic derecho › «Traducir»).

Seleccionas un texto en cualquier app y pulsas Super + T: sale una burbuja de cristal junto
al ratón con la traducción. Del inglés (y francés, alemán, italiano, portugués) al español;
si ya está en español, al inglés, con «Reemplazar» para cambiar tu texto por la traducción
(para escribir a un cliente en inglés). Esc o un clic fuera la cierra.

  aurora-traducir                  traduce lo seleccionado
  aurora-traducir --texto "..."    traduce ese texto (para probar o desde otros programas)

Todo en el PC: traductor ligero en el procesador (motor.py). No usa la gráfica ni internet.
"""
import os
import shutil
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path

DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(DIR))
import motor  # noqa: E402

RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/aurora-{os.getuid()}")
PID = RUN / "aurora-traducir.pid"
MAX_CARACTERES = 4000


def seleccion():
    """Texto seleccionado ahora mismo (la «selección primaria»); si no hay, None."""
    ordenes = []
    if os.environ.get("WAYLAND_DISPLAY"):
        ordenes.append(["wl-paste", "--primary", "--no-newline", "--type", "text"])
    ordenes.append(["xclip", "-o", "-selection", "primary"])
    ordenes.append(["xsel", "-o", "-p"])
    for o in ordenes:
        if shutil.which(o[0]):
            try:
                r = subprocess.run(o, capture_output=True, text=True, timeout=1.5)
                if r.returncode == 0 and r.stdout.strip():
                    return r.stdout
            except Exception:
                pass
    return None


def copiar(texto):
    for orden in (["qdbus6", "org.kde.klipper", "/klipper", "setClipboardContents", texto],
                  ["wl-copy", texto], ["xclip", "-selection", "clipboard"]):
        if shutil.which(orden[0]):
            try:
                if orden[0] == "xclip":
                    subprocess.run(orden, input=texto.encode(), timeout=2)
                else:
                    subprocess.run(orden, timeout=2, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                return True
            except Exception:
                continue
    return False


def tema_oscuro():
    try:
        for l in (Path.home() / ".config/kdeglobals").read_text(errors="ignore").splitlines():
            if l.startswith("ColorScheme="):
                return "oscuro" in l.lower() or "dark" in l.lower()
    except OSError:
        pass
    return False


def hablar_py():
    for d in (DIR.parent / "oyente", Path("/usr/local/share/aurora/oyente")):
        if (d / "hablar.py").exists():
            return d / "hablar.py"
    return None


def hay_voz():
    return any(Path(d).is_dir() and any(Path(d).glob("*.onnx"))
               for d in ("/usr/local/share/aurora/voz", Path.home() / ".local/share/aurora/voz"))


def sin_dobles():
    """Solo una burbuja a la vez: si ya hay una, se cierra y sale la nueva."""
    try:
        viejo = int(PID.read_text())
        if viejo != os.getpid():
            os.kill(viejo, signal.SIGTERM)
            time.sleep(0.05)
    except (OSError, ValueError):
        pass
    RUN.mkdir(parents=True, exist_ok=True)
    PID.write_text(str(os.getpid()))


def main():
    if len(sys.argv) > 1 and sys.argv[1] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    texto = None
    if "--texto" in sys.argv:
        i = sys.argv.index("--texto")
        texto = sys.argv[i + 1] if i + 1 < len(sys.argv) else ""
    if texto is None:
        texto = seleccion() or ""
    texto = texto.strip()[:MAX_CARACTERES]
    sin_dobles()

    wayland = os.environ.get("XDG_SESSION_TYPE") == "wayland" or bool(os.environ.get("WAYLAND_DISPLAY"))
    if wayland:
        os.environ.setdefault("QT_WAYLAND_SHELL_INTEGRATION", "layer-shell")
    limpio = {k: v for k, v in os.environ.items() if k != "QT_WAYLAND_SHELL_INTEGRATION"}

    from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QCursor, QGuiApplication
    from PyQt6.QtQml import QQmlApplicationEngine

    app = QGuiApplication(sys.argv)
    app.setApplicationName("aurora-traducir")
    app.setDesktopFileName("aurora-traducir")
    signal.signal(signal.SIGTERM, lambda *_: app.quit())
    vigia = QTimer(interval=300, timeout=lambda: None)   # deja a Python atender el SIGTERM
    vigia.start()

    class Burbuja(QObject):
        cambio = pyqtSignal()
        listo = pyqtSignal(str, str, str, str)

        def __init__(self):
            super().__init__()
            self._estado = "vacia" if not texto else "traduciendo"
            self._traduccion = ""
            self._origen = motor.detectar(texto) if texto else "en"
            self._destino = motor.destino_para(self._origen)
            self._motor = ""
            self._oscuro = tema_oscuro()
            self._x = -1
            self._y = -1
            self.listo.connect(self._listo)
            if texto:
                self._lanzar()

        def _lanzar(self):
            o, d = self._origen, self._destino

            def trabajo():
                try:
                    res, o2, d2, m = motor.traducir(texto, o, d)
                except Exception as e:
                    print("traducir:", e, file=sys.stderr)
                    res, o2, d2, m = "", o, d, ""
                self.listo.emit(res, o2, d2, m)
            threading.Thread(target=trabajo, daemon=True).start()

        def _listo(self, res, o, d, m):
            self._traduccion = res
            self._origen, self._destino, self._motor = o, d, m
            self._estado = "lista" if res else "sinMotor"
            self.cambio.emit()

        @pyqtProperty(str, notify=cambio)
        def estado(self):
            return self._estado

        @pyqtProperty(str, constant=True)
        def original(self):
            return texto

        @pyqtProperty(str, notify=cambio)
        def traduccion(self):
            return self._traduccion

        @pyqtProperty(str, notify=cambio)
        def titulo(self):
            return f"Traducción · {motor.NOMBRES.get(self._origen, self._origen)} → {motor.NOMBRES.get(self._destino, self._destino)}"

        @pyqtProperty(str, notify=cambio)
        def destinoNombre(self):
            return motor.NOMBRES.get(self._destino, self._destino)

        def destinos(self):
            ops = [d for d in ("es", "en", "fr", "de", "it", "pt") if d != self._origen and motor.ruta(self._origen, d)]
            return ops or [self._destino]

        @pyqtProperty(bool, notify=cambio)
        def variosDestinos(self):
            try:
                return len(self.destinos()) > 1
            except Exception:
                return False

        @pyqtProperty(bool, notify=cambio)
        def escritura(self):
            """Lo seleccionado está en español: lo estás escribiendo tú → «Reemplazar»."""
            return self._origen == "es"

        @pyqtProperty(bool, notify=cambio)
        def conIa(self):
            return self._motor == "ia"

        @pyqtProperty(bool, constant=True)
        def puedeEscuchar(self):
            return hay_voz() and hablar_py() is not None

        @pyqtProperty(bool, constant=True)
        def oscuro(self):
            return self._oscuro

        @pyqtProperty(int, notify=cambio)
        def px(self):
            return self._x

        @pyqtProperty(int, notify=cambio)
        def py(self):
            return self._y

        @pyqtSlot(int, int)
        def colocar(self, x, y):
            if self._x < 0:
                self._x, self._y = x, y
                self.cambio.emit()

        @pyqtSlot(str)
        def accion(self, que):
            nulo = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL, "env": limpio}
            t = self._traduccion
            if que == "copiar" and t:
                copiar(t)
                subprocess.Popen(["aurora-isla", "aviso", "Traducción copiada", "Pégala con Ctrl+V"], **nulo)
                app.quit()
            elif que == "reemplazar" and t:
                # se cierra la burbuja (el foco vuelve a tu ventana) y se pega encima de lo seleccionado
                motor_vis.hide()
                QTimer.singleShot(250, lambda: (subprocess.Popen(["aurora-escribir", t], **nulo), app.quit()))
            elif que == "escuchar" and t:
                h = hablar_py()
                py = Path("/usr/local/share/aurora/venv/bin/python3")
                if h:
                    subprocess.Popen([str(py) if py.exists() else sys.executable, str(h), t], **nulo)
            elif que == "explicar":
                subprocess.Popen(["auraxia", "--preguntar",
                                  f"Explícame de forma sencilla qué quiere decir este texto:\n\n{texto}"], **nulo)
                app.quit()
            elif que == "cambiar":
                # otro idioma de destino (solo entre los que se pueden traducir)
                ops = self.destinos()
                if len(ops) > 1:
                    self._destino = ops[(ops.index(self._destino) + 1) % len(ops)] if self._destino in ops else ops[0]
                    self._estado = "traduciendo"
                    self.cambio.emit()
                    self._lanzar()
            elif que == "cerrar":
                app.quit()

    burbuja = Burbuja()
    motor_qml = QQmlApplicationEngine()
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):
        if (comun / "Aurora" / "qmldir").is_file():
            motor_qml.addImportPath(str(comun))
    motor_qml.rootContext().setContextProperty("burbuja", burbuja)
    motor_qml.load(QUrl.fromLocalFile(str(DIR / ("BurbujaWayland.qml" if wayland else "BurbujaX11.qml"))))
    if not motor_qml.rootObjects():
        return 1
    motor_vis = motor_qml.rootObjects()[0]
    if not wayland:
        # X11: la ventana tapa la pantalla donde está el ratón y la burbuja sale junto a él
        p = QCursor.pos()
        pant = QGuiApplication.screenAt(p) or QGuiApplication.primaryScreen()
        g = pant.geometry()
        motor_vis.setGeometry(g)
        burbuja.colocar(p.x() - g.x(), p.y() - g.y())
    app.aboutToQuit.connect(lambda: PID.unlink(missing_ok=True))
    if os.environ.get("AURORA_CAPTURA"):       # solo para pruebas: foto de la ventana y salir
        from PyQt6.QtCore import QTimer as _T
        from PyQt6 import sip
        from PyQt6.QtQuick import QQuickWindow
        _cast = lambda v: sip.cast(v, QQuickWindow)
        _T.singleShot(int(os.environ.get("AURORA_CAPTURA_MS", "2500")),
                      lambda: (_cast(motor_vis).grabWindow().save(os.environ["AURORA_CAPTURA"]), app.quit()))
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
