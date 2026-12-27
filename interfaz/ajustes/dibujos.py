"""Los iconos y las formas vectoriales de Ajustes (también los usa la ventana de Automatizaciones)."""
from pathlib import Path

from PyQt6.QtCore import QSize, Qt
from PyQt6.QtGui import QColor, QIcon, QImage, QPainter
from PyQt6.QtQuick import QQuickImageProvider
try:
    from PyQt6.QtSvg import QSvgRenderer
except ImportError:
    QSvgRenderer = None

DIR = Path(__file__).resolve().parent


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


def poner(motor):
    motor.addImageProvider("icono", Iconos())
    motor.addImageProvider("svg", Svg())
    motor.addImageProvider("app", Apps())
