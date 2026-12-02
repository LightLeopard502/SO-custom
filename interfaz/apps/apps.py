#!/usr/bin/env python3
"""Aplicaciones de Aurora: lanzador a pantalla completa (al estilo Launchpad).

  aurora-apps            -> abre o cierra el lanzador
  aurora-apps --fondo    -> lo deja preparado en segundo plano (se usa al iniciar sesión)
  aurora-apps salir      -> lo cierra del todo

Se abre con la tecla Super (Windows), con el logo de arriba a la izquierda o con
el icono «Aplicaciones» del dock. Escribe para buscar, Enter abre la primera.
"""
import configparser
import os
import shlex
import sys
import unicodedata
from pathlib import Path

DIR = Path(__file__).resolve().parent
NOMBRE_SOCKET = f"aurora-apps-{os.getuid()}"
FONDOS = Path("/usr/local/share/wallpapers/Aurora/contents")


def sin_acentos(t):
    return "".join(c for c in unicodedata.normalize("NFD", t.casefold()) if unicodedata.category(c) != "Mn")


def carpetas_apps():
    datos = [os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))]
    datos += os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":")
    datos += [str(Path.home() / ".local/share/flatpak/exports/share"), "/var/lib/flatpak/exports/share"]
    vistas, salida = set(), []
    for d in datos:
        p = Path(d) / "applications"
        if p.is_dir() and p.resolve() not in vistas:
            vistas.add(p.resolve())
            salida.append(p)
    return salida


def leer_apps():
    """Lee los .desktop visibles (sin duplicados) y los ordena por nombre."""
    idioma = (os.environ.get("LANG") or "es").split(".")[0]
    cortos = [f"Name[{idioma}]", f"Name[{idioma.split('_')[0]}]", "Name"]
    escritorio = os.environ.get("XDG_CURRENT_DESKTOP", "KDE").split(":")
    vistos, apps = set(), []
    for carpeta in carpetas_apps():
        for f in sorted(carpeta.rglob("*.desktop")):
            ident = str(f.relative_to(carpeta)).replace("/", "-")
            if ident in vistos:
                continue
            vistos.add(ident)   # el primero gana (el del usuario tapa al del sistema)
            cp = configparser.RawConfigParser(strict=False, interpolation=None)
            cp.optionxform = str
            try:
                cp.read(f, encoding="utf-8")
                e = cp["Desktop Entry"]
            except Exception:
                continue
            if e.get("Type", "Application") != "Application":
                continue
            if e.get("NoDisplay", "false").lower() == "true" or e.get("Hidden", "false").lower() == "true":
                continue
            solo = [x for x in e.get("OnlyShowIn", "").split(";") if x]
            nunca = [x for x in e.get("NotShowIn", "").split(";") if x]
            if (solo and not set(solo) & set(escritorio)) or set(nunca) & set(escritorio):
                continue
            nombre = next((e[k] for k in cortos if k in e), None)
            if not nombre or not e.get("Exec"):
                continue
            extra = " ".join(e.get(k, "") for k in (f"GenericName[{idioma.split('_')[0]}]", "GenericName",
                                                     f"Keywords[{idioma.split('_')[0]}]", "Keywords"))
            apps.append({"nombre": nombre, "icono": e.get("Icon", "application-x-executable"),
                         "archivo": str(f), "n": sin_acentos(nombre), "buscar": sin_acentos(nombre + " " + extra + " " + ident)})
    apps.sort(key=lambda a: sin_acentos(a["nombre"]))
    return apps


def entorno_limpio():
    """Entorno para las apps que se abren desde aquí: sin «layer-shell».

    El lanzador es una capa de Wayland (QT_WAYLAND_SHELL_INTEGRATION=layer-shell). Si esa
    variable pasara a las apps que abre, las apps Qt (Auraxia, Konsole, Dolphin...) saldrían
    como otra capa a pantalla completa, sin poder moverse ni minimizarse.
    """
    e = dict(os.environ)
    e.pop("QT_WAYLAND_SHELL_INTEGRATION", None)
    return e


def enviar(msg):
    from PyQt6.QtNetwork import QLocalSocket
    s = QLocalSocket()
    s.connectToServer(NOMBRE_SOCKET)
    if not s.waitForConnected(300):
        return False
    s.write(msg.encode() + b"\n")
    s.flush()
    s.waitForBytesWritten(300)
    s.disconnectFromServer()
    return True


def principal(oculto):
    wayland = os.environ.get("XDG_SESSION_TYPE") == "wayland" or bool(os.environ.get("WAYLAND_DISPLAY"))
    if wayland:
        os.environ.setdefault("QT_WAYLAND_SHELL_INTEGRATION", "layer-shell")

    from PyQt6.QtCore import (QObject, QProcess, QProcessEnvironment, QSize, QTimer, pyqtClassInfo, pyqtProperty,
                              pyqtSignal, pyqtSlot, QUrl)
    from PyQt6.QtDBus import QDBusConnection
    from PyQt6.QtGui import QGuiApplication, QIcon, QPixmap
    from PyQt6.QtNetwork import QLocalServer
    from PyQt6.QtQml import QQmlApplicationEngine
    from PyQt6.QtQuick import QQuickImageProvider

    app = QGuiApplication(sys.argv)
    entorno_hijos = QProcessEnvironment()
    for k, v in entorno_limpio().items():
        entorno_hijos.insert(k, v)

    def abrir_aparte(programa, argumentos):
        """Abre un programa independiente, con el entorno limpio (ver entorno_limpio)."""
        p = QProcess()
        p.setProgram(programa)
        p.setArguments(argumentos)
        p.setProcessEnvironment(entorno_hijos)
        ok, _pid = p.startDetached()
        return ok

    app.setApplicationName("aurora-apps")
    app.setDesktopFileName("aurora-apps")
    app.setQuitOnLastWindowClosed(False)

    class Iconos(QQuickImageProvider):
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Pixmap)

        def requestPixmap(self, ident, pedido, *args):
            nombre = QUrl.fromPercentEncoding(ident.encode())
            lado = pedido.width() if pedido.width() > 0 else 128
            if nombre.startswith("/"):
                pm = QPixmap(nombre)
                if not pm.isNull():
                    pm = pm.scaled(lado, lado, aspectRatioMode=1, transformMode=1)
            else:
                ic = QIcon.fromTheme(nombre)
                if ic.isNull():
                    ic = QIcon.fromTheme("application-x-executable")
                pm = ic.pixmap(QSize(lado, lado))
            return pm, pm.size()

    @pyqtClassInfo("D-Bus Interface", "org.aurora.Apps")
    class Lanzador(QObject):
        cambioApps = pyqtSignal()
        cambioFondo = pyqtSignal()
        abrir = pyqtSignal()
        cerrar = pyqtSignal()

        def __init__(self):
            super().__init__()
            self._apps = leer_apps()
            self._visible = False

        @pyqtProperty("QVariantList", notify=cambioApps)
        def apps(self):
            return self._apps

        @pyqtProperty(str, notify=cambioFondo)
        def fondo(self):
            oscuro = "Oscuro" in (Path.home() / ".config/kdeglobals").read_text(errors="ignore") \
                if (Path.home() / ".config/kdeglobals").exists() else False
            for carpeta in (["images_dark", "images"] if oscuro else ["images"]):
                for f in sorted((FONDOS / carpeta).glob("*.jpg"), reverse=True):
                    return "file://" + str(f)
            return ""

        @pyqtSlot(result=bool)
        def visible(self):
            return self._visible

        @pyqtSlot(bool)
        def marcarVisible(self, v):
            self._visible = v

        @pyqtSlot()
        def alternar(self):
            if self._visible:
                self.cerrar.emit()
            else:
                self._apps = leer_apps()      # por si se ha instalado algo nuevo
                self.cambioApps.emit()
                self.cambioFondo.emit()
                self.abrir.emit()

        @pyqtSlot()
        def alternarSiVisible(self):
            # La ventana ha perdido el foco (otra app delante): se cierra, como en Mac
            if self._visible:
                QTimer.singleShot(0, self.cerrar.emit)

        @pyqtSlot()
        def mostrar(self):
            if not self._visible:
                self.alternar()

        @pyqtSlot(str)
        def ejecutar(self, orden):
            partes = shlex.split(orden)
            if partes:
                abrir_aparte(partes[0], partes[1:])

        @pyqtSlot(str)
        def lanzar(self, archivo):
            # kioclient (KDE) abre la app como si la pulsaras en el menú; si no, gio o el Exec tal cual
            if abrir_aparte("kioclient", ["exec", archivo]):
                return
            if abrir_aparte("gio", ["launch", archivo]):
                return
            cp = configparser.RawConfigParser(strict=False, interpolation=None)
            cp.read(archivo, encoding="utf-8")
            orden = [a for a in shlex.split(cp["Desktop Entry"]["Exec"]) if not (len(a) == 2 and a[0] == "%")]
            if orden:
                abrir_aparte(orden[0], orden[1:])

    lanzador = Lanzador()
    motor = QQmlApplicationEngine()
    motor.addImageProvider("icono", Iconos())
    motor.rootContext().setContextProperty("lanzador", lanzador)
    motor.load(QUrl.fromLocalFile(str(DIR / ("AppsWayland.qml" if wayland else "AppsX11.qml"))))
    if not motor.rootObjects():
        print("No se pudo cargar el lanzador", file=sys.stderr)
        return 1

    # Tecla Super y otras órdenes llegan por D-Bus...
    bus = QDBusConnection.sessionBus()
    if bus.registerService("org.aurora.Apps"):
        bus.registerObject("/Apps", lanzador, QDBusConnection.RegisterOption.ExportAllSlots)

    # ...o por el comando «aurora-apps»
    QLocalServer.removeServer(NOMBRE_SOCKET)
    servidor = QLocalServer()
    servidor.listen(NOMBRE_SOCKET)

    def nueva():
        c = servidor.nextPendingConnection()

        def leer():
            for linea in bytes(c.readAll()).decode(errors="ignore").split():
                if linea == "alternar":
                    lanzador.alternar()
                elif linea == "mostrar":
                    lanzador.mostrar()
                elif linea == "salir":
                    app.quit()
        c.readyRead.connect(leer)
    servidor.newConnection.connect(nueva)

    if not oculto:
        QTimer.singleShot(0, lanzador.alternar)
    return app.exec()


def main():
    args = sys.argv[1:]
    orden = args[0] if args else "alternar"
    if orden in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if orden == "--fondo":
        if enviar("nada"):
            return 0          # ya estaba en marcha
        return principal(oculto=True)
    if enviar(orden):
        return 0
    if orden == "salir":
        return 0
    return principal(oculto=False)

if __name__ == "__main__":
    sys.exit(main())
