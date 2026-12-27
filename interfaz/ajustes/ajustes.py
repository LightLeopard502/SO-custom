#!/usr/bin/env python3
"""Ajustes de Aurora: una sola ventana, ordenada por grupos, con lo que más se usa.

Las páginas leen y cambian el sistema con sistema.py (en segundo plano, para que la ventana
nunca se congele). Lo muy técnico sigue en «Más opciones del sistema» (los ajustes de KDE).

  aurora-ajustes              abre los ajustes
  aurora-ajustes PAGINA       abre directamente una página (wifi, sonido, pantalla, aspecto...)
"""
import os
import re
import sys
import threading
from pathlib import Path

DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(DIR))
import sistema  # noqa: E402

DEMO = os.environ.get("AURORA_AJUSTES_DEMO") == "1"


def tema_oscuro():
    if os.environ.get("AURORA_AJUSTES_OSCURO") in ("0", "1"):     # para capturas de prueba
        return os.environ["AURORA_AJUSTES_OSCURO"] == "1"
    try:
        kg = (sistema.CONF / "kdeglobals").read_text()
        m = re.search(r"^LookAndFeelPackage=(.*)$", kg, re.M)
        if m:
            return m.group(1).strip() == "org.aurora.oscuro"
        return bool(re.search(r"^ColorScheme=AuroraOscuro", kg, re.M))
    except OSError:
        return False


def main():
    from PyQt6.QtCore import QObject, QSize, Qt, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QColor, QGuiApplication, QIcon, QImage, QPainter
    from PyQt6.QtQml import QQmlApplicationEngine
    from PyQt6.QtQuick import QQuickImageProvider
    try:
        from PyQt6.QtSvg import QSvgRenderer
    except ImportError:          # sin QtSvg: los iconos se cargan como imagen normal
        QSvgRenderer = None

    class Iconos(QQuickImageProvider):
        """image://icono/NOMBRE/RRGGBB -> el icono vectorial pintado del color pedido, al tamaño exacto."""
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Image)
            self._cache = {}

        def requestImage(self, ident, tam, *_):
            nombre, _, color = ident.partition("/")
            w = tam.width() if tam.width() > 0 else 48
            h = tam.height() if tam.height() > 0 else w
            clave = (nombre, color, w, h)
            if clave in self._cache:
                img = self._cache[clave]
                return img, img.size()
            f = DIR / "iconos" / f"{nombre}.svg"
            img = QImage(w, h, QImage.Format.Format_ARGB32_Premultiplied)
            img.fill(Qt.GlobalColor.transparent)
            try:
                texto = f.read_text()
            except OSError:
                return img, img.size()
            if QSvgRenderer is not None:
                r = QSvgRenderer(texto.encode())
                p = QPainter(img)
                p.setRenderHint(QPainter.RenderHint.Antialiasing)
                p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
                r.render(p)
                p.end()
            else:
                img.loadFromData(texto.encode(), "SVG")
            if color:      # se pinta todo del color pedido (también la mariposa, que es de colores)
                p = QPainter(img)
                p.setCompositionMode(QPainter.CompositionMode.CompositionMode_SourceIn)
                p.fillRect(img.rect(), QColor("#" + color))
                p.end()
            if len(self._cache) > 400:
                self._cache.clear()
            self._cache[clave] = img
            return img, img.size()

    class Apps(QQuickImageProvider):
        """image://app/ICONO -> el icono de una app, del tema."""
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Pixmap)

        def requestPixmap(self, ident, tam, *_):
            from urllib.parse import unquote
            lado = max(tam.width(), 64)
            nombre = unquote(ident)
            icono = QIcon(nombre) if nombre.startswith("/") else QIcon.fromTheme(nombre)
            if icono.isNull() or not icono.availableSizes() and icono.pixmap(lado, lado).isNull():
                icono = QIcon.fromTheme("application-x-executable")
            pm = icono.pixmap(QSize(lado, lado), 1.0)
            return pm, pm.size()

    class Svg(QQuickImageProvider):
        """image://svg/<svg codificado> -> ese dibujo vectorial al tamaño exacto (formas con degradado)."""
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Image)
            self._cache = {}

        def requestImage(self, ident, tam, *_):
            from urllib.parse import unquote
            w = tam.width() if tam.width() > 0 else 64
            h = tam.height() if tam.height() > 0 else 64
            clave = (ident, w, h)
            if clave in self._cache:
                return self._cache[clave], QSize(w, h)
            img = QImage(w, h, QImage.Format.Format_ARGB32_Premultiplied)
            img.fill(Qt.GlobalColor.transparent)
            datos = unquote(ident).encode()
            if QSvgRenderer is not None:
                r = QSvgRenderer(datos)
                p = QPainter(img)
                p.setRenderHint(QPainter.RenderHint.Antialiasing)
                r.render(p)
                p.end()
            else:
                img.loadFromData(datos, "SVG")
            if len(self._cache) > 300:
                self._cache.clear()
            self._cache[clave] = img
            return img, QSize(w, h)

    class Ajustes(QObject):
        cambio = pyqtSignal()
        aviso = pyqtSignal(str)          # algo salió mal: se enseña abajo
        pideClave = pyqtSignal(str)      # Wi-Fi: hace falta la contraseña de esta red
        _hecho = pyqtSignal(str, "QVariant")
        _accion_hecha = pyqtSignal(str, str, str)

        def __init__(self):
            super().__init__()
            self._datos = {}
            self._cargando = set()
            self._ocupado = set()
            self._oscuro = tema_oscuro()
            self._pagina = ""
            self._hecho.connect(self._guardar)
            self._accion_hecha.connect(self._tras_accion)
            self._reloj = QTimer(self, interval=4000, timeout=self._refrescar)
            self._reloj.start()
            self._tema = QTimer(self, interval=1500, timeout=self._mirar_tema)
            self._tema.start()
            self._marca_permisos = None
            self._permisos = QTimer(self, interval=600, timeout=self._mirar_permisos)
            self._permisos.start()

        # --- datos -------------------------------------------------------------------
        def _leer_en_hilo(self, pagina, extra=None):
            if pagina in self._cargando:
                return
            self._cargando.add(pagina)

            def trabajo():
                if DEMO:
                    import demo
                    d = demo.DATOS.get(pagina) or sistema.leer(pagina)
                elif extra:
                    d = extra()
                else:
                    d = sistema.leer(pagina)
                self._hecho.emit(pagina, d)
            threading.Thread(target=trabajo, daemon=True).start()

        def _guardar(self, pagina, d):
            self._cargando.discard(pagina)
            self._datos[pagina] = d
            self.cambio.emit()

        def _refrescar(self):
            # la página abierta se mantiene al día (volumen cambiado con las teclas, Wi-Fi nuevo...)
            if self._pagina and self._pagina not in ("actualizaciones", "general", "teclado") and not self._ocupado:
                self._leer_en_hilo(self._pagina)

        def _mirar_permisos(self):
            # una app acaba de empezar a usar el micro, o se lo has cortado desde la isla: se ve al momento
            if self._pagina != "privacidad":
                return
            marca = sistema.marca_permisos()
            if marca != self._marca_permisos:
                self._marca_permisos = marca
                self._leer_en_hilo("privacidad")

        def _mirar_tema(self):
            o = tema_oscuro()
            if o != self._oscuro:
                self._oscuro = o
                self.cambio.emit()

        @pyqtProperty("QVariantMap", notify=cambio)
        def datos(self):
            return self._datos

        @pyqtProperty(bool, notify=cambio)
        def oscuro(self):
            return self._oscuro

        @pyqtProperty(bool, constant=True)
        def demo(self):
            return DEMO

        @pyqtProperty("QVariantList", notify=cambio)
        def ocupado(self):
            return list(self._ocupado)

        @pyqtSlot(str)
        def abrir(self, pagina):
            self._pagina = pagina
            self._leer_en_hilo(pagina)

        @pyqtSlot(str)
        def precargar(self, pagina):
            """Lee una página sin abrirla (la cuenta de la barra lateral, el fondo para Pantalla...)."""
            if pagina not in self._datos:
                self._leer_en_hilo(pagina)

        @pyqtSlot(str)
        def mirarActualizaciones(self, _=""):
            self._ocupado.add("actualizaciones")
            self.cambio.emit()

            def leer():
                d = sistema.actualizaciones(True)
                self._ocupado.discard("actualizaciones")
                return d
            self._leer_en_hilo("actualizaciones", leer)

        @pyqtSlot(str, "QVariantList")
        def hacer(self, accion, args):
            """Cambia algo. La página se vuelve a leer al acabar."""
            self._ocupado.add(accion)
            self.cambio.emit()
            pagina = self._pagina
            args = [a for a in args]

            def trabajo():
                err = "" if DEMO else sistema.hacer(accion, args)
                self._accion_hecha.emit(accion, pagina, err or "")
            threading.Thread(target=trabajo, daemon=True).start()

        def _tras_accion(self, accion, pagina, err):
            self._ocupado.discard(accion)
            if err == "CLAVE":
                self.pideClave.emit(str(self._ultima_red))
            elif err:
                self.aviso.emit(err)
            self.cambio.emit()
            if pagina:
                # algunos cambios tardan un momento en verse (Wi-Fi, tema, iconos)
                self._leer_en_hilo(pagina)
                QTimer.singleShot(1500, lambda: self._leer_en_hilo(pagina))

        _ultima_red = ""

        @pyqtSlot(str, str)
        def conectarWifi(self, ssid, clave):
            self._ultima_red = ssid
            self.hacer("wifi-conectar", [ssid, clave])

    app = QGuiApplication(sys.argv)
    app.setApplicationName("Ajustes")
    app.setDesktopFileName("aurora-ajustes")
    app.setWindowIcon(QIcon.fromTheme("aurora-settings", QIcon.fromTheme("preferences-system")))
    aj = Ajustes()
    aj.setParent(app)     # que lo guarde Qt (si no, a veces QML lo ve vacío al arrancar)
    motor = QQmlApplicationEngine()
    motor.addImageProvider("icono", Iconos())
    motor.addImageProvider("svg", Svg())
    motor.addImageProvider("app", Apps())
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):
        if (comun / "Aurora" / "qmldir").is_file():
            motor.addImportPath(str(comun))
            break
    motor.rootContext().setContextProperty("aj", aj)
    inicio = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("-") else "wifi"
    motor.rootContext().setContextProperty("paginaInicial", inicio)
    motor.load(QUrl.fromLocalFile(str(DIR / "Ajustes.qml")))
    if not motor.rootObjects():
        sys.exit(1)
    bajar = os.environ.get("AURORA_AJUSTES_BAJAR")          # para capturas: bajar la página N px
    if bajar:
        from PyQt6.QtCore import QObject
        def _bajar():
            c = motor.rootObjects()[0].findChild(QObject, "cargador")
            if c is not None and c.property("item") is not None:
                c.property("item").setProperty("contentY", float(bajar))
        QTimer.singleShot(1800, _bajar)
    captura = os.environ.get("AURORA_AJUSTES_CAPTURA")     # para hacer capturas de prueba
    if captura:
        ventana = motor.rootObjects()[0]
        QTimer.singleShot(int(os.environ.get("AURORA_AJUSTES_ESPERA", "2500")),
                          lambda: (ventana.grabWindow().save(captura), app.quit()))
    sys.exit(app.exec())


if __name__ == "__main__":
    os.environ.pop("QT_WAYLAND_SHELL_INTEGRATION", None)   # ventana normal, nunca de capa
    main()
