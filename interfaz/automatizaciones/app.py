#!/usr/bin/env python3
"""Automatizaciones: dices lo que quieres que pase solo y el PC lo monta (ver recetas.py y hacer.py).

  aurora-automatizaciones              abre la ventana (si ya está abierta, la trae delante)
  aurora-automatizaciones "frase"      la abre con esa frase ya puesta
"""
import os
import sys
import threading
import time
from pathlib import Path

DIR = Path(__file__).resolve().parent
sys.path[:0] = [str(DIR), str(DIR.parent / "ajustes")]
import hacer  # noqa: E402
import recetas  # noqa: E402
from ajustes import tema_oscuro  # noqa: E402

ENCHUFE = f"aurora-automatizaciones-{os.getuid()}"


def a_la_isla(texto, icono, dato=""):
    """El aviso de «Probar», igual que saldrá de verdad."""
    from PyQt6.QtNetwork import QLocalSocket
    import json
    s = QLocalSocket()
    s.connectToServer(f"aurora-isla-{os.getuid()}")
    if s.waitForConnected(300):
        s.write((json.dumps({"tipo": "automatizacion", "texto": texto, "icono": icono, "dato": dato}) + "\n").encode())
        s.waitForBytesWritten(300)
        s.disconnectFromServer()


def main():
    frase = " ".join(sys.argv[1:]).strip()
    if frase in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    import dibujos
    from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QGuiApplication, QIcon
    from PyQt6.QtNetwork import QLocalServer, QLocalSocket
    from PyQt6.QtQml import QQmlApplicationEngine

    app = QGuiApplication(sys.argv[:1])
    app.setApplicationName("Automatizaciones")
    app.setDesktopFileName("aurora-automatizaciones")
    app.setWindowIcon(QIcon.fromTheme("aurora-automatizaciones"))
    otra = QLocalSocket()
    otra.connectToServer(ENCHUFE)
    if otra.waitForConnected(200):          # ya está abierta
        otra.write((frase + "\n").encode())
        otra.waitForBytesWritten(300)
        return 0

    class Automatizaciones(QObject):
        cambio = pyqtSignal()
        entendida = pyqtSignal(int, "QVariant", str)
        probada = pyqtSignal(int, int, str, bool)
        escribir = pyqtSignal(str)       # una frase que entra sola, palabra a palabra
        delante = pyqtSignal()

        def __init__(self):
            super().__init__()
            self._oscuro = tema_oscuro()
            self._auto = None
            self._estado = "nueva"       # nueva → pensando → lista | error
            self._error = ""
            self._vez = 0
            self._pruebas = {}
            self._probando = False
            self.entendida.connect(self._entendida)
            self.probada.connect(self._probada)
            self._marca = 0
            self._tic = QTimer(self, interval=1000, timeout=self._mirar)
            self._tic.start()

        def _mirar(self):
            o = tema_oscuro()
            try:
                m = recetas.CONF.stat().st_mtime_ns
            except OSError:
                m = 0
            if o != self._oscuro or m != self._marca:
                self._oscuro, self._marca = o, m
                if self._auto and self._auto["encendida"]:      # las veces que ha funcionado las apunta la isla
                    self._auto = next((a for a in recetas.leer() if a["id"] == self._auto["id"]), self._auto)
                self.cambio.emit()

        @pyqtProperty(bool, notify=cambio)
        def oscuro(self):
            return self._oscuro

        @pyqtProperty("QVariantList", notify=cambio)
        def lista(self):
            return [{"id": a["id"], "nombre": a["nombre"], "icono": recetas.icono(a), "encendida": bool(a.get("encendida"))} for a in recetas.leer()]

        @pyqtProperty(str, notify=cambio)
        def estado(self):
            return self._estado

        @pyqtProperty(str, notify=cambio)
        def error(self):
            return self._error

        @pyqtProperty(str, notify=cambio)
        def id(self):
            return self._auto["id"] if self._auto else ""

        @pyqtProperty(str, notify=cambio)
        def frase(self):
            return self._auto["frase"] if self._auto else ""

        @pyqtProperty(bool, notify=cambio)
        def encendida(self):
            return bool(self._auto and self._auto["encendida"])

        @pyqtProperty(bool, notify=cambio)
        def guardada(self):
            return bool(self._auto and any(a["id"] == self._auto["id"] for a in recetas.leer()))

        @pyqtProperty(bool, notify=cambio)
        def probando(self):
            return self._probando

        @pyqtProperty("QVariantList", notify=cambio)
        def pasos(self):
            if not self._auto:
                return []
            r = recetas.tarjetas(self._auto)
            for i, t in enumerate(r):
                t["prueba"], t["bien"] = self._pruebas.get(i, ("", True))
            return r

        @pyqtProperty(bool, notify=cambio)
        def sePuede(self):  # noqa: N802
            return bool(self._auto) and not any(t["mal"] for t in recetas.tarjetas(self._auto))

        @pyqtProperty(str, notify=cambio)
        def historia(self):
            a = self._auto
            if not a or not a["encendida"]:
                return ""
            n = a.get("veces", 0)
            if not n:
                return "Encendida. Todavía no ha hecho falta."
            u = time.localtime(a["ultima"])
            hoy = time.strftime("%Y%j", u) == time.strftime("%Y%j")
            return f"Ha funcionado {n} {'vez' if n == 1 else 'veces'}. La última, {'hoy' if hoy else 'el ' + time.strftime('%d/%m', u)} a las {time.strftime('%H:%M', u)}."

        @pyqtSlot()
        def nueva(self):
            self._vez += 1
            self._auto, self._estado, self._error, self._pruebas = None, "nueva", "", {}
            self.cambio.emit()

        @pyqtSlot(str)
        def elegir(self, ident):
            a = next((a for a in recetas.leer() if a["id"] == ident), None)
            if a and (not self._auto or a["id"] != self._auto["id"]):
                self._vez += 1
                self._auto, self._estado, self._error, self._pruebas = a, "lista", "", {}
                self.cambio.emit()

        @pyqtSlot(str)
        def entender(self, texto):
            texto = texto.strip()
            if not texto or self._auto and self._estado == "lista" and texto == self._auto["frase"]:
                return
            self._vez += 1
            self._estado, self._error, self._pruebas = "pensando", "", {}
            self.cambio.emit()
            vez = self._vez

            def trabajo():
                try:
                    self.entendida.emit(vez, recetas.entender(texto), "")
                except ValueError as e:
                    self.entendida.emit(vez, None, str(e))
            threading.Thread(target=trabajo, daemon=True).start()

        def _entendida(self, vez, auto, error):
            if vez != self._vez:
                return
            if error:
                self._estado, self._error = "error", error
            else:
                # si se ha cambiado la frase de una que ya estaba, sigue siendo la misma
                if self._auto and self.guardada:
                    auto.update({k: self._auto[k] for k in ("id", "encendida", "veces", "ultima") if k in self._auto})
                    if any(t["mal"] for t in recetas.tarjetas(auto)):
                        auto["encendida"] = False
                    recetas.guardar(auto)
                self._auto, self._estado = auto, "lista"
            self.cambio.emit()

        @pyqtSlot(int, str, str)
        def retocar(self, cual, clave, valor):
            if self._auto:
                recetas.retocar(self._auto, cual, clave, valor)
                self._pruebas = {}
                self._apuntar()

        @pyqtSlot(int)
        def quitar(self, cual):
            if self._auto and cual > 0 and len(self._auto["pasos"]) > 1:
                del self._auto["pasos"][cual - 1]
                self._pruebas = {}
                self._apuntar()

        def _apuntar(self):
            if self.guardada:
                recetas.guardar(self._auto)
            self.cambio.emit()

        @pyqtSlot()
        def encender(self):
            if not self._auto or not self._auto["encendida"] and not self.sePuede:
                return
            self._auto["encendida"] = not self._auto["encendida"]
            if self._auto["encendida"]:
                self._auto["creada"] = int(time.time())
            recetas.guardar(self._auto)
            self.cambio.emit()

        @pyqtSlot()
        def borrar(self):
            if self._auto:
                recetas.borrar(self._auto["id"])
                self.nueva()

        @pyqtSlot()
        def probar(self):
            """Paso a paso: lo de los archivos se cuenta sin tocarlos; lo demás se hace de verdad."""
            if not self._auto or self._probando:
                return
            self._probando, self._pruebas = True, {}
            self.cambio.emit()
            auto, vez = self._auto, self._vez

            def trabajo():
                c = auto["cuando"]
                f = hacer.de_prueba(auto)
                if c["tipo"] == "archivo":
                    self.probada.emit(vez, 0, f"Con «{f.name}»" if f else "No hay ninguno así ahora mismo para probar", bool(f))
                else:
                    self.probada.emit(vez, 0, "Como si fuera ahora", True)
                for i, p in enumerate(auto["pasos"], 1):
                    time.sleep(0.55)
                    try:
                        if c["tipo"] == "archivo" and not f and p["tipo"] in ("mover", "copiar"):
                            continue
                        dato = next((Path(q["carpeta"]).name for q in auto["pasos"] if q["tipo"] in ("mover", "copiar")), "")
                        r, _ = hacer.paso(p, f, lambda t, a: a_la_isla(t, "documento" if a else "ok", dato), probando=True)
                        self.probada.emit(vez, i, r, True)
                    except Exception as e:  # noqa: BLE001
                        self.probada.emit(vez, i, f"No se ha podido: {e}", False)
                self.probada.emit(vez, -1, "", True)
            threading.Thread(target=trabajo, daemon=True).start()

        def _probada(self, vez, i, texto, bien):
            if i < 0:
                self._probando = False
            elif vez == self._vez:
                self._pruebas[i] = (texto, bien)
            self.cambio.emit()

    au = Automatizaciones()
    au.setParent(app)
    enchufe = QLocalServer(app)
    QLocalServer.removeServer(ENCHUFE)
    enchufe.listen(ENCHUFE)

    def llega():
        c = enchufe.nextPendingConnection()

        def lee():
            t = bytes(c.readAll()).decode(errors="replace").strip()
            au.delante.emit()
            if t:
                au.nueva()
                au.escribir.emit(t)
        c.readyRead.connect(lee)
    enchufe.newConnection.connect(llega)

    motor = QQmlApplicationEngine()
    dibujos.poner(motor)
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):
        if (comun / "Aurora" / "qmldir").is_file():
            motor.addImportPath(str(comun))
            break
    motor.rootContext().setContextProperty("au", au)
    motor.load(QUrl.fromLocalFile(str(DIR / "Automatizaciones.qml")))
    if not motor.rootObjects():
        return 1
    if frase:
        QTimer.singleShot(450, lambda: au.escribir.emit(frase))
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
