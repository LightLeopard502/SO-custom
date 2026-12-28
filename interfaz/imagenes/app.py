#!/usr/bin/env python3
"""App «Imágenes» de Aurora: escribes lo que quieres ver (imagen o vídeo) y lo crea tu gráfica (ver generador.py).

  aurora-imagenes            abre la ventana (si ya está abierta, la trae delante)
  aurora-imagenes RUTA       la abre enseñando esa imagen
"""
import base64
import os
import re
import shutil
import subprocess
import sys
import threading
from pathlib import Path

DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(DIR))
import generador  # noqa: E402

NOMBRE_SOCKET = f"aurora-imagenes-{os.getuid()}"
CONF_KDE = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))


def tema_oscuro():
    if os.environ.get("AURORA_IMAGENES_OSCURO") in ("0", "1"):      # para capturas de prueba
        return os.environ["AURORA_IMAGENES_OSCURO"] == "1"
    try:
        kg = (CONF_KDE / "kdeglobals").read_text()
    except OSError:
        return False
    m = re.search(r"^LookAndFeelPackage=(.*)$", kg, re.M)
    if m:
        return m.group(1).strip() == "org.aurora.oscuro"
    return bool(re.search(r"^ColorScheme=AuroraOscuro", kg, re.M))


def main():
    from PyQt6.QtCore import QFile, QFileSystemWatcher, QMimeData, QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QGuiApplication, QIcon, QImage
    from PyQt6.QtNetwork import QLocalServer, QLocalSocket
    from PyQt6.QtQml import QQmlApplicationEngine
    from PyQt6.QtQuick import QQuickWindow  # noqa: F401  (la ventana llega como QQuickWindow)

    pedida = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else ""
    s = QLocalSocket()
    s.connectToServer(NOMBRE_SOCKET)
    if s.waitForConnected(300):
        s.write(f"mostrar {pedida}\n".encode())
        s.flush()
        s.waitForBytesWritten(300)
        return 0

    app = QGuiApplication(sys.argv)
    app.setApplicationName("Imágenes")
    app.setDesktopFileName("aurora-imagenes")
    app.setWindowIcon(QIcon.fromTheme("aurora-imagenes", QIcon(str(DIR / "aurora-imagenes.svg"))))

    class Gestor(QObject):
        cambio = pyqtSignal()
        cambioLista = pyqtSignal()
        aviso = pyqtSignal(str)
        mejorada = pyqtSignal(str)
        mostrar = pyqtSignal(str)
        eliminada = pyqtSignal(str)
        _evento = pyqtSignal(object)

        def __init__(self):
            super().__init__()
            self._oscuro = tema_oscuro()
            self._estado, self._detalle, self._error = "quieta", "", ""   # quieta | mejorando | creando
            self._pct, self._vista, self._titulo = 0, "", ""
            self._lista = []
            self._ingles = ("", "")          # (español que enseñamos, su versión en inglés)
            self._instalado, self._con_video = generador.instalado(), generador.instalado_video()
            self._que, self._formato = "imagen", "cuadrada"
            self._borrada = ("", "")         # (dónde estaba, dónde ha quedado en la papelera)
            self.parar = threading.Event()
            self.hilo = None
            self._evento.connect(self._recibir)
            self.releer()
            # modo claro/oscuro en directo, y la carpeta por si llegan imágenes (de Auraxia) o se borran
            self.vigia = QFileSystemWatcher([str(CONF_KDE), str(generador.carpeta_salida()), str(generador.carpeta_videos())], self)
            self.espera = QTimer(self, singleShot=True, interval=250)
            self.espera.timeout.connect(self._mirar)
            self.vigia.directoryChanged.connect(lambda _: self.espera.start())

        def _mirar(self):
            o = tema_oscuro()
            if o != self._oscuro:
                self._oscuro = o
                self.cambio.emit()
            self.releer()

        def releer(self):
            nueva = generador.recientes(60, videos=True)
            if nueva != self._lista:
                self._lista = nueva
                self.cambioLista.emit()

        oscuro = pyqtProperty(bool, lambda s: s._oscuro, notify=cambio)
        estado = pyqtProperty(str, lambda s: s._estado, notify=cambio)
        detalle = pyqtProperty(str, lambda s: s._detalle, notify=cambio)
        titulo = pyqtProperty(str, lambda s: s._titulo, notify=cambio)
        error = pyqtProperty(str, lambda s: s._error, notify=cambio)
        porcentaje = pyqtProperty(int, lambda s: s._pct, notify=cambio)
        vista = pyqtProperty(str, lambda s: s._vista, notify=cambio)
        instalado = pyqtProperty(bool, lambda s: s._instalado, notify=cambio)
        conVideo = pyqtProperty(bool, lambda s: s._con_video, notify=cambio)
        formato = pyqtProperty(str, lambda s: s._formato, notify=cambio)      # y su forma, para el hueco
        que = pyqtProperty(str, lambda s: s._que, notify=cambio)              # lo que se está creando: imagen | vídeo
        lista = pyqtProperty("QStringList", lambda s: s._lista, notify=cambioLista)

        @pyqtSlot(str, result=str)
        def url(self, ruta):
            return QUrl.fromLocalFile(ruta).toString() if ruta else ""

        @pyqtSlot(str, result=str)
        def miniatura(self, ruta):
            return self.url(generador.miniatura(ruta))

        @pyqtSlot(str, result=bool)
        def existe(self, ruta):
            return Path(ruta).is_file()

        @pyqtSlot(str, result=bool)
        def esVideo(self, ruta):
            return generador.es_video(ruta)

        @pyqtSlot(QUrl, result=str)
        def ruta(self, url):
            return url.toLocalFile()

        @pyqtSlot(str, result="QVariantMap")
        def ficha(self, ruta):
            f = dict(generador.ficha(ruta))
            if generador.es_video(ruta):
                return f
            tam = QImage(ruta).size() if ruta else None
            f["medidas"] = f"{tam.width()} × {tam.height()}" if tam and tam.width() > 0 else ""
            return f

        # ------------------------------------------------ crear
        def _en_hilo(self, fn):
            self.hilo = threading.Thread(target=fn, daemon=True)
            self.hilo.start()

        @pyqtSlot(str, str, str)
        def mejorarVideo(self, texto, desde, _=""):
            f = generador.ficha(desde) if desde else {}
            self._mejorar(texto, lambda: generador.mejorar_video(texto, f.get("ingles") or f.get("pedido") or ""))

        @pyqtSlot(str, str)
        def mejorar(self, texto, estilo):
            self._mejorar(texto, lambda: generador.mejorar(texto, estilo))

        def _mejorar(self, texto, pedir):
            if self._estado != "quieta" or not texto.strip():
                return
            self._estado, self._error = "mejorando", ""
            self.cambio.emit()

            def hacer():
                try:
                    self._evento.emit({"tipo": "mejorada", "textos": pedir()})
                except OSError:
                    self._evento.emit({"tipo": "fallo", "texto": "La IA de tu PC (Ollama) no contesta. Enciéndela con: "
                                                                 "sudo systemctl start ollama"})
                except Exception as e:
                    self._evento.emit({"tipo": "fallo", "texto": str(e)})
            self._en_hilo(hacer)

        @pyqtSlot(str, str, str, int)
        def crear(self, texto, formato, estilo, n):
            texto = texto.strip()
            ingles = self._ingles[1] if texto == self._ingles[0] else ""
            self._crear(texto, formato, "imagen", lambda avisar: generador.crear(
                texto, formato, estilo, n, avisar, ingles, parar=self.parar))

        @pyqtSlot(str, str, int, str, str)
        def crearVideo(self, texto, desde, segundos, calidad, formato):
            texto = texto.strip()
            ingles = self._ingles[1] if texto == self._ingles[0] else ""
            try:
                formato = generador.formato_de(desde) if desde else formato if formato != "fondo" else "horizontal"
            except (OSError, ImportError):
                self.aviso.emit("No se puede abrir esa imagen")
                return
            self._crear(texto, formato, "vídeo", lambda avisar: generador.crear_video(
                texto, desde, segundos, calidad, formato, avisar, ingles, parar=self.parar))

        def _crear(self, texto, formato, que, trabajo):
            if self._estado != "quieta" or not texto:
                return
            self._estado, self._error, self._vista, self._pct, self._que = "creando", "", "", 0, que
            self._titulo, self._detalle, self._formato = f"Creando {que}", "Preparando…", formato
            self.parar.clear()
            self.cambio.emit()
            en_isla = generador.contar_en_isla(texto, formato, que=que)

            def avisar(e):
                en_isla(e)
                self._evento.emit(e)

            def hacer():
                try:
                    r = trabajo(avisar)
                    self._evento.emit({"tipo": "fin", **r})
                except Exception as e:
                    self._evento.emit({"tipo": "fallo", "texto": str(e)})
            self._en_hilo(hacer)

        @pyqtSlot(str)
        def otra(self, ruta):
            f = generador.ficha(ruta)
            if f.get("pedido"):
                self._ingles = (f["pedido"], f.get("ingles", ""))
                if generador.es_video(ruta):
                    desde = f.get("desde", "")
                    if not os.path.isfile(desde):
                        self.aviso.emit("Ya no está la imagen de la que partía")
                        return
                    self.crearVideo(f["pedido"], desde, f.get("duracion", 3), f.get("calidad", "rapida"), f.get("formato", ""))
                    return
                self.crear(f["pedido"], f.get("formato", "cuadrada"), f.get("estilo", "foto"), 1)

        @pyqtSlot()
        def cancelar(self):
            self.parar.set()
            self._detalle = "Cancelando…"
            self.cambio.emit()

        def _recibir(self, e):
            t = e["tipo"]
            if t == "estado":
                self._detalle = e["texto"]
            elif t == "progreso":
                self._pct = e["porcentaje"]
                self._titulo = f"Creando {self._que}" if e["de"] == 1 else f"Creando imagen {e['imagen']} de {e['de']}"
                self._detalle = f"Paso {e['paso']} de {e['pasos']}" if e["paso"] else "Preparando…"
                if not e["paso"]:
                    self._vista = ""
            elif t == "vista":
                self._vista = "data:image/jpeg;base64," + base64.b64encode(e["jpeg"]).decode()
            elif t == "lista":
                self.releer()
                self.mostrar.emit(e["ruta"])
            elif t == "mejorada":
                self._estado = "quieta"
                self._ingles = e["textos"]
                self.mejorada.emit(e["textos"][0])
            elif t in ("fin", "fallo"):
                self._estado, self._vista = "quieta", ""
                self._error = e.get("texto", "")
                # si estás en otra cosa, la isla te avisa con la imagen
                if e.get("rutas") and app.applicationState().value != 4:
                    generador.isla_lista(e["rutas"], e["segundos"])
                else:
                    generador.isla({"tipo": "imagen", "estado": "fin"})
            self.cambio.emit()

        # ------------------------------------------------ botones
        def _lanzar(self, *orden):
            try:
                subprocess.Popen(orden, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                return True
            except OSError:
                self.aviso.emit("No se ha podido abrir")
                return False

        @pyqtSlot(str)
        def copiar(self, ruta):
            if generador.es_video(ruta):             # se copia el archivo, para pegarlo en una carpeta o en WhatsApp
                m = QMimeData()
                m.setUrls([QUrl.fromLocalFile(ruta)])
                QGuiApplication.clipboard().setMimeData(m)
                self.aviso.emit("Vídeo copiado")
                return
            im = QImage(ruta)
            if im.isNull():
                self.aviso.emit("No se ha podido copiar")
                return
            QGuiApplication.clipboard().setImage(im)
            self.aviso.emit("Imagen copiada")

        @pyqtSlot(str)
        def fondo(self, ruta):
            if self._lanzar("aurora-fondo", "imagen", ruta):
                self.aviso.emit("Puesta de fondo de pantalla")

        @pyqtSlot(str)
        def carpeta(self, ruta):
            self._lanzar("dolphin", *(["--select", ruta] if ruta else [str(generador.carpeta_salida())]))

        @pyqtSlot(str)
        def eliminar(self, ruta):
            """A la papelera del sistema (nunca se borra del todo). Su ficha se queda hasta que se cree otra."""
            bien, papelera = QFile.moveToTrash(ruta)
            if not bien:
                self.aviso.emit("No se ha podido eliminar")
                return
            self._borrada = (ruta, papelera)
            self.releer()
            self.eliminada.emit(ruta)

        @pyqtSlot()
        def deshacerEliminar(self):
            ruta, papelera = self._borrada
            self._borrada = ("", "")
            try:
                if not papelera or Path(ruta).exists():
                    raise OSError
                shutil.move(papelera, ruta)
            except OSError:
                self.aviso.emit("No se ha podido recuperar: búscala en la papelera")
                return
            p = Path(papelera)
            (p.parent.parent / "info" / (p.name + ".trashinfo")).unlink(missing_ok=True)
            self.releer()
            self.mostrar.emit(ruta)

        @pyqtSlot(str, QUrl)
        def guardar(self, ruta, destino):
            d = destino.toLocalFile()
            d = d if Path(d).suffix else d + (".mp4" if generador.es_video(ruta) else ".png")
            try:
                if not generador.es_video(ruta) and Path(d).suffix.lower() in (".jpg", ".jpeg", ".webp"):
                    if not QImage(ruta).save(d, quality=95):
                        raise OSError
                else:
                    shutil.copyfile(ruta, d)
                self.aviso.emit(f"Guardada en {Path(d).parent.name}")
            except OSError:
                self.aviso.emit("No se ha podido guardar ahí")

        @pyqtSlot()
        def dictar(self):
            self._lanzar("aurora-dictado")

        @pyqtSlot(bool, result=str)
        def ultimoTiempo(self, video):
            ultima = next((x for x in self._lista if generador.es_video(x) == video), "")
            seg = generador.ficha(ultima).get("segundos") if ultima else 0
            if seg:
                return ("el último tardó " if video else "la última tardó ") + generador.tiempo_corto(seg)
            return "tarda varios minutos" if video else ""

    g = Gestor()
    servidor = QLocalServer(app)
    QLocalServer.removeServer(NOMBRE_SOCKET)
    servidor.listen(NOMBRE_SOCKET)

    def conexion():
        c = servidor.nextPendingConnection()
        c.waitForReadyRead(300)
        g.mostrar.emit(bytes(c.readAll()).decode(errors="ignore").strip()[len("mostrar"):].strip())
        ventana.show()
        ventana.raise_()
        ventana.requestActivate()
    servidor.newConnection.connect(conexion)

    motor = QQmlApplicationEngine()
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):
        if (comun / "Aurora" / "qmldir").is_file():
            motor.addImportPath(str(comun))
            break
    motor.rootContext().setContextProperty("g", g)
    motor.rootContext().setContextProperty("dirApp", QUrl.fromLocalFile(str(DIR) + "/"))
    motor.load(QUrl.fromLocalFile(str(DIR / "Imagenes.qml")))
    if not motor.rootObjects():
        return 1
    ventana = motor.rootObjects()[0]
    if pedida:
        g.mostrar.emit(pedida)
    captura = os.environ.get("AURORA_IMAGENES_CAPTURA")      # para capturas de prueba
    if captura:
        QTimer.singleShot(int(os.environ.get("AURORA_IMAGENES_ESPERA", "2000")),
                          lambda: (ventana.grabWindow().save(captura), app.quit()))
    codigo = app.exec()
    # cerrar la ventana a medias cancela la imagen (si no, la gráfica seguiría trabajando para nadie)
    if g.hilo and g.hilo.is_alive():
        g.parar.set()
        g.hilo.join(8)
        generador.isla({"tipo": "imagen", "estado": "fin"})
    return codigo


if __name__ == "__main__":
    sys.exit(main())
