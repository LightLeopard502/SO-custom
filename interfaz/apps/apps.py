#!/usr/bin/env python3
"""Aplicaciones y Buscador de Aurora (como el Launchpad y el Spotlight del Mac).

  aurora-apps              -> abre o cierra Aplicaciones (todas tus apps, por categorías)
  aurora-apps buscar       -> abre o cierra el Buscador (Super+Espacio)
  aurora-apps buscar N     -> el Buscador directamente en una pestaña:
                              1 Aplicaciones · 2 Archivos · 3 Acciones · 4 Portapapeles
  aurora-apps --fondo      -> lo deja preparado en segundo plano (se usa al iniciar sesión)
  aurora-apps salir        -> lo cierra del todo

Aplicaciones: tecla Super, el icono de cuadritos del dock o el logo de arriba.
Buscador: Super+Espacio o la lupa de la barra de arriba. Escribe y pulsa Enter.
  Ctrl+1..4 cambia de pestaña. En Acciones, escribe el atajo de letras y lo que quieras
  (p. ej. «co presupuesto para un cliente» = escribir un correo con Auraxia).

Tus acciones propias: ~/.config/aurora/acciones.conf (se crea con ejemplos).
"""
import ast
import configparser
import json
import operator
import os
import re
import shlex
import shutil
import subprocess
import sys
import time
import unicodedata
import urllib.parse
from pathlib import Path

DIR = Path(__file__).resolve().parent
NOMBRE_SOCKET = f"aurora-apps-{os.getuid()}"
FONDOS = Path("/usr/local/share/wallpapers/Aurora/contents")
CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "aurora"
ESTADO = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "aurora"
USO = ESTADO / "apps-uso.json"
PORTAPAPELES = ESTADO / "portapapeles.json"
ACCIONES = CONF / "acciones.conf"


def sin_acentos(t):
    return "".join(c for c in unicodedata.normalize("NFD", t.casefold()) if unicodedata.category(c) != "Mn")


def entorno_limpio():
    """Entorno para las apps que se abren desde aquí: sin «layer-shell».

    El lanzador es una capa de Wayland (QT_WAYLAND_SHELL_INTEGRATION=layer-shell). Si esa
    variable pasara a las apps que abre, las apps Qt (Auraxia, Konsole, Dolphin...) saldrían
    como otra capa a pantalla completa, sin poder moverse ni minimizarse.
    """
    e = dict(os.environ)
    e.pop("QT_WAYLAND_SHELL_INTEGRATION", None)
    return e


def _ajuste_kde(archivo, grupo, clave, defecto):
    """Lee un valor de un archivo de ajustes de KDE."""
    try:
        dentro = False
        for linea in (Path.home() / ".config" / archivo).read_text(errors="ignore").splitlines():
            if linea.startswith("["):
                dentro = linea.strip() == f"[{grupo}]"
            elif dentro and linea.partition("=")[0].strip() == clave:
                return linea.partition("=")[2].strip()
    except OSError:
        pass
    return defecto


def abrir(orden, **k):
    """Abre un programa aparte (sin esperar) con el entorno limpio."""
    try:
        subprocess.Popen(orden, env=entorno_limpio(), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True, **k)
        return True
    except OSError:
        return False


# ---------------------------------------------------------------------------- categorías
# (nombre que se ve, categorías de freedesktop que entran en ella). El orden es el de la pantalla.
CATEGORIAS = [
    ("IA", set()),
    ("Internet", {"WebBrowser", "FileTransfer", "P2P", "RemoteAccess", "News", "Network"}),
    ("Social", {"Chat", "InstantMessaging", "Email", "Telephony", "VideoConference", "IRCClient"}),
    ("Productividad", {"Office", "WordProcessor", "Spreadsheet", "Presentation", "Calendar", "ContactManagement",
                       "Finance", "ProjectManagement", "Viewer", "Dictionary", "TextEditor"}),
    ("Creatividad", {"Graphics", "2DGraphics", "3DGraphics", "RasterGraphics", "VectorGraphics", "Photography",
                     "AudioVideoEditing", "Publishing", "Scanning"}),
    ("Entretenimiento", {"Game", "AudioVideo", "Audio", "Video", "Player", "Music", "Recorder", "TV"}),
    ("Desarrollo", {"Development", "IDE", "Debugger", "RevisionControl", "Database", "WebDevelopment"}),
    ("Utilidades", {"Utility", "Accessories", "FileManager", "TerminalEmulator", "Archiving", "Compression",
                    "Calculator", "Clock", "Core"}),
    ("Sistema", {"System", "Settings", "Monitor", "PackageManager", "Security", "HardwareSettings", "Emulator",
                 "DesktopSettings", "Filesystem"}),
]
# Apps conocidas que van mejor en otra categoría que la que dicen ellas
FORZADAS = {
    "auraxia": "IA", "claude": "IA", "com.anthropic": "IA", "ollama": "IA", "lmstudio": "IA", "chatgpt": "IA",
    "aurora-whatsapp": "Social", "telegram": "Social", "discord": "Social", "signal": "Social",
    "google-chrome": "Internet", "firefox": "Internet", "chromium": "Internet", "brave": "Internet",
    "spotify": "Entretenimiento", "steam": "Entretenimiento", "vlc": "Entretenimiento",
    "aurora-movil": "Utilidades", "aurora-dropbox": "Internet", "dropbox": "Internet", "kdeconnect": "Utilidades",
    "code": "Desarrollo", "vscode": "Desarrollo", "docker": "Desarrollo", "postman": "Desarrollo",
    "dbeaver": "Desarrollo", "filezilla": "Internet", "bottles": "Utilidades", "wine": "Utilidades",
    "org.kde.konsole": "Utilidades", "org.kde.dolphin": "Utilidades", "systemsettings": "Sistema", "aurora-ajustes": "Sistema",
    "aurora-aspecto": "Sistema",
}


# Apps que no pintan nada en el lanzador (terminales antiguos, versiones «consola», ayudas técnicas)
OCULTAS_NOMBRE = {"xterm", "uxterm", "scrcpy (console)", "texinfo", "how-to guides", "info"}
OCULTAS_ID = ("debian-xterm", "debian-uxterm", "scrcpy-console", "info", "ubuntu-advantage")


def icono_app(icono, ident):
    """Nombre del icono con alternativas separadas por «|» (las prueba en orden el lanzador).
    Las apps snap traen una ruta a un PNG suelto (/snap/firefox/123/default256.png): se prefiere
    el icono del tema con el nombre de la app (vectorial y con el estilo de Aurora)."""
    if not icono.startswith("/"):
        return icono
    alternativas = []
    if "_" in ident:                                  # snap: «firefox_firefox» -> «firefox»
        alternativas.append(ident.split("_", 1)[1])
    alternativas.append(ident.split("_")[0])
    alternativas.append(Path(icono).stem)
    alternativas.append(icono)
    vistas = []
    for a in alternativas:
        if a and a not in vistas and a not in ("default256", "icon"):
            vistas.append(a)
    return "|".join(vistas)


def categoria(ident, cats):
    i = ident.lower()
    for clave, cat in FORZADAS.items():
        if i.startswith(clave) or clave in i.split("."):
            return cat
    # gana la primera categoría «concreta» de la lista (Utility o System son muy generales)
    for nombre, grupo in CATEGORIAS:
        if nombre in ("Utilidades", "Sistema"):
            continue
        if cats & grupo:
            return nombre
    for nombre in ("Utilidades", "Sistema"):
        if cats & dict(CATEGORIAS)[nombre]:
            return nombre
    return "Utilidades"


# ---------------------------------------------------------------------------- apps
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


def leer_uso():
    try:
        return json.loads(USO.read_text())
    except (OSError, ValueError):
        return {}


def leer_apps():
    """Lee los .desktop visibles (sin duplicados), con su categoría, ordenados por nombre."""
    idioma = (os.environ.get("LANG") or "es").split(".")[0]
    corto = idioma.split("_")[0]
    nombres = [f"Name[{idioma}]", f"Name[{corto}]", "Name"]
    escritorio = os.environ.get("XDG_CURRENT_DESKTOP", "KDE").split(":")
    vistos, nombres_vistos, apps = set(), set(), []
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
            nombre = next((e[k] for k in nombres if k in e), None)
            if not nombre or not e.get("Exec"):
                continue
            if nombre.strip().lower() in OCULTAS_NOMBRE or ident[:-8] in OCULTAS_ID:
                continue
            if sin_acentos(nombre) in nombres_vistos:     # la misma app instalada dos veces (snap y flatpak...)
                continue
            nombres_vistos.add(sin_acentos(nombre))
            extra = " ".join(e.get(k, "") for k in (f"GenericName[{corto}]", "GenericName",
                                                     f"Keywords[{corto}]", "Keywords"))
            cats = {c for c in e.get("Categories", "").split(";") if c}
            apps.append({"nombre": nombre, "icono": icono_app(e.get("Icon", "") or "application-x-executable", ident[:-8]),
                         "archivo": str(f), "id": ident[:-8], "n": sin_acentos(nombre),
                         "cat": categoria(ident[:-8], cats),
                         "buscar": sin_acentos(nombre + " " + extra + " " + ident)})
    apps.sort(key=lambda a: a["n"])
    return apps


# ---------------------------------------------------------------------------- archivos
TIPOS = {
    "doc": {".odt", ".doc", ".docx", ".rtf", ".txt", ".md", ".ods", ".xls", ".xlsx", ".csv", ".odp", ".ppt", ".pptx"},
    "pdf": {".pdf"},
    "img": {".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg", ".heic", ".bmp", ".tiff"},
    "cod": {".py", ".js", ".ts", ".tsx", ".jsx", ".html", ".css", ".json", ".sh", ".yml", ".yaml", ".sql", ".php",
            ".c", ".cpp", ".rs", ".go", ".java", ".toml"},
    "media": {".mp3", ".flac", ".ogg", ".wav", ".m4a", ".mp4", ".mkv", ".webm", ".mov", ".avi"},
}


def tipo_de(ruta):
    p = Path(ruta)
    if p.is_dir():
        return "carpeta"
    ext = p.suffix.lower()
    for t, exts in TIPOS.items():
        if ext in exts:
            return t
    return "otro"


def icono_de_tipo(t, ruta):
    return {"carpeta": "folder", "doc": "x-office-document", "pdf": "application-pdf", "img": "image-x-generic",
            "cod": "text-x-script", "media": "audio-x-generic"}.get(t, "text-x-generic")


def ficha_archivo(ruta):
    p = Path(ruta)
    t = tipo_de(ruta)
    try:
        st = p.stat()
        cuando = st.st_mtime
    except OSError:
        return None
    carpeta = str(p.parent).replace(str(Path.home()), "~", 1)
    return {"ruta": str(p), "nombre": p.name or str(p), "carpeta": carpeta, "tipo": t,
            "icono": icono_de_tipo(t, ruta), "cuando": cuando}


def recientes():
    """Archivos usados hace poco (los que KDE y las apps GTK apuntan en recently-used.xbel)."""
    f = Path.home() / ".local/share/recently-used.xbel"
    salida, vistos = [], set()
    try:
        import xml.etree.ElementTree as ET
        marcas = ET.parse(f).getroot().findall("bookmark")
        marcas.sort(key=lambda b: b.get("visited") or b.get("modified") or "", reverse=True)
        for b in marcas:
            href = b.get("href", "")
            if not href.startswith("file://"):
                continue
            ruta = urllib.parse.unquote(href[7:])
            if ruta in vistos or not os.path.exists(ruta):
                continue
            vistos.add(ruta)
            ficha = ficha_archivo(ruta)
            if ficha:
                salida.append(ficha)
            if len(salida) >= 30:
                break
    except Exception:
        pass
    return salida


# ---------------------------------------------------------------------------- calculadora
_OPS = {ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul, ast.Div: operator.truediv,
        ast.Pow: operator.pow, ast.Mod: operator.mod, ast.USub: operator.neg, ast.UAdd: operator.pos,
        ast.FloorDiv: operator.floordiv}


def calcular(texto):
    """«2+2», «15% de 80», «(3,5*4)^2»... -> texto con el resultado, o "" si no es una cuenta."""
    t = texto.strip().lower().replace(" ", "")
    if not t or not re.search(r"\d", t) or not re.search(r"[-+*/x^%()]", t):
        return ""
    m = re.fullmatch(r"(\d+(?:[.,]\d+)?)%de(\d+(?:[.,]\d+)?)", t)
    if m:
        t = f"{m.group(1)}/100*{m.group(2)}"
    t = t.replace(",", ".").replace("x", "*").replace("^", "**").replace("÷", "/").replace("×", "*")
    if not re.fullmatch(r"[\d.+\-*/%() ]+", t):
        return ""
    try:
        nodo = ast.parse(t, mode="eval").body

        def ev(n):
            if isinstance(n, ast.Constant) and isinstance(n.value, (int, float)):
                return n.value
            if isinstance(n, ast.BinOp) and type(n.op) in _OPS:
                if isinstance(n.op, ast.Pow) and abs(ev(n.right)) > 100:
                    raise ValueError
                return _OPS[type(n.op)](ev(n.left), ev(n.right))
            if isinstance(n, ast.UnaryOp) and type(n.op) in _OPS:
                return _OPS[type(n.op)](ev(n.operand))
            raise ValueError
        v = ev(nodo)
    except Exception:
        return ""
    if isinstance(v, float):
        v = round(v, 10)
        if v.is_integer():
            v = int(v)
    s = f"{v:,}".replace(",", " ") if isinstance(v, int) else f"{v:,.10g}".replace(",", " ")
    return s.replace(".", ",")


# ---------------------------------------------------------------------------- acciones
ACCIONES_EJEMPLO = """# Acciones del Buscador de Aurora (Super+Espacio, pestaña «Acciones» o Ctrl+3).
# Una por línea:   atajo | nombre que se ve | orden
#   {texto} = lo que escribas después del atajo. Dentro de una dirección web va codificado;
#   en otras órdenes va ya entrecomillado (no le pongas comillas tú).
# Ejemplo: escribe «yt lofi» y Enter para buscar «lofi» en YouTube.
yt | Buscar en YouTube | xdg-open "https://www.youtube.com/results?search_query={texto}"
gh | Buscar en GitHub | xdg-open "https://github.com/search?q={texto}"
mapa | Buscar en Google Maps | xdg-open "https://www.google.com/maps/search/{texto}"
"""

# Las de serie: (atajo, nombre, icono, qué hace, ¿necesita texto?)
ACCIONES_SERIE = [
    ("ia", "Preguntar a Auraxia", "aurora-auraxia", "auraxia", True),
    ("co", "Escribir un correo con Auraxia", "mail-message-new", "correo", True),
    ("cmd", "Comando de Linux con Auraxia", "utilities-terminal", "comando", True),
    ("tr", "Traducir con Auraxia", "preferences-desktop-locale", "traducir", True),
    ("g", "Buscar en Google", "internet-web-browser", "google", True),
    ("wa", "Abrir WhatsApp", "aurora-whatsapp", "whatsapp", False),
    ("mv", "Abrir Mi móvil", "aurora-movil", "movil", False),
    ("nota", "Nueva nota de texto", "document-new", "nota", True),
    ("cap", "Captura de una zona de la pantalla", "spectacle", "captura", False),
    ("tema", "Cambiar entre modo claro y oscuro", "preferences-desktop-theme", "tema", False),
    ("asp", "Aspecto (modo, iconos y dock)", "preferences-desktop-color", "aspecto", False),
    ("des", "Abrir la carpeta Descargas", "folder-download", "descargas", False),
    ("vps", "Conectar con mi VPS (SSH)", "network-server", "vps", False),
    ("bl", "Bloquear la pantalla", "system-lock-screen", "bloquear", False),
    ("sus", "Suspender", "system-suspend", "suspender", False),
    ("rei", "Reiniciar", "system-reboot", "reiniciar", False),
    ("apa", "Apagar", "system-shutdown", "apagar", False),
]


def leer_acciones():
    lista = [{"atajo": a, "nombre": n, "icono": i, "que": q, "texto": t, "propia": False}
             for a, n, i, q, t in ACCIONES_SERIE]
    if not ACCIONES.exists():
        try:
            ACCIONES.parent.mkdir(parents=True, exist_ok=True)
            ACCIONES.write_text(ACCIONES_EJEMPLO)
        except OSError:
            pass
    try:
        for linea in ACCIONES.read_text().splitlines():
            if linea.strip().startswith("#") or linea.count("|") < 2:
                continue
            atajo, nombre, orden = (x.strip() for x in linea.split("|", 2))
            if atajo and orden:
                lista = [a for a in lista if a["atajo"] != atajo]     # la tuya manda
                lista.append({"atajo": atajo, "nombre": nombre or orden, "icono": "system-run", "que": orden,
                              "texto": "{texto}" in orden, "propia": True})
    except OSError:
        pass
    return lista


# ---------------------------------------------------------------------------- portapapeles
def tipo_texto(t):
    s = t.strip()
    if re.fullmatch(r"(https?://|www\.)\S+", s):
        return "enlace"
    if re.fullmatch(r"[\w.+-]+@[\w-]+\.[\w.]+", s):
        return "correo"
    if re.fullmatch(r"#[0-9a-fA-F]{3,8}|rgba?\([^)]*\)", s):
        return "color"
    if re.fullmatch(r"[+\-]?[\d\s.,]+[€$%]?", s):
        return "número"
    if s.startswith("/") or s.startswith("~/"):
        return "ruta"
    if "\n" in s and re.search(r"[{};=<>]|def |function |import |\$ ", s):
        return "código"
    return "texto"


def leer_portapapeles():
    """Lo copiado en las últimas 8 horas (lo apunta la isla), o el historial de Plasma."""
    ahora = time.time()
    try:
        datos = json.loads(PORTAPAPELES.read_text())
        lista = [d for d in datos if ahora - d.get("t", 0) < 8 * 3600]
        if lista:
            return [{"texto": d["texto"], "t": d["t"], "tipo": tipo_texto(d["texto"]), "app": d.get("app", "")}
                    for d in reversed(lista)]
    except (OSError, ValueError, KeyError):
        pass
    salida = []
    try:
        r = subprocess.run(["qdbus6", "org.kde.klipper", "/klipper",
                            "org.kde.klipper.klipper.getClipboardHistoryMenu"],
                           capture_output=True, text=True, timeout=1)
        # qdbus separa los elementos con saltos de línea: solo sirve bien para textos de una línea
        for linea in r.stdout.splitlines()[:30]:
            if linea.strip():
                salida.append({"texto": linea, "t": 0, "tipo": tipo_texto(linea), "app": ""})
    except Exception:
        pass
    return salida


# ---------------------------------------------------------------------------- ventana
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


def principal(oculto, primera=""):
    wayland = os.environ.get("XDG_SESSION_TYPE") == "wayland" or bool(os.environ.get("WAYLAND_DISPLAY"))
    if wayland:
        os.environ.setdefault("QT_WAYLAND_SHELL_INTEGRATION", "layer-shell")

    from PyQt6.QtCore import (QObject, QPointF, QProcess, QSize, QTimer, pyqtClassInfo, pyqtProperty, pyqtSignal,
                              pyqtSlot, QUrl)
    from PyQt6.QtDBus import QDBusConnection
    from PyQt6.QtGui import QGuiApplication, QIcon, QPixmap
    from PyQt6.QtNetwork import QLocalServer
    from PyQt6.QtQml import QQmlApplicationEngine
    from PyQt6.QtQuick import QQuickImageProvider

    app = QGuiApplication(sys.argv)
    app.setApplicationName("aurora-apps")
    app.setDesktopFileName("aurora-apps")
    app.setQuitOnLastWindowClosed(False)

    class Iconos(QQuickImageProvider):
        """Iconos del tema a la medida exacta que se piden (en SVG: siempre nítidos)."""
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Pixmap)

        def requestPixmap(self, ident, pedido):
            nombre = QUrl.fromPercentEncoding(ident.encode())
            lado = max(pedido.width(), pedido.height(), 16) if pedido.width() > 0 else 128
            pm = QPixmap()
            # «a|b|c»: alternativas en orden (la primera que exista gana)
            for opcion in [x for x in nombre.split("|") if x] + ["application-x-executable"]:
                if opcion.startswith("/"):
                    pm = QPixmap(opcion)
                    if not pm.isNull():
                        pm = pm.scaled(lado, lado, aspectRatioMode=1, transformMode=1)
                elif QIcon.hasThemeIcon(opcion):
                    pm = QIcon.fromTheme(opcion).pixmap(QSize(lado, lado))
                if not pm.isNull():
                    break
            if pm.isNull():
                pm = QPixmap(lado, lado)
                pm.fill()
            return pm, pm.size()

    @pyqtClassInfo("D-Bus Interface", "org.aurora.Apps")
    class Lanzador(QObject):
        cambioApps = pyqtSignal()
        cambioFondo = pyqtSignal()
        cambioArchivos = pyqtSignal()
        cambioPortapapeles = pyqtSignal()
        abrir = pyqtSignal(str, int)      # modo («apps» o «buscar»), pestaña
        cerrar = pyqtSignal()
        escribir = pyqtSignal(str)        # texto tecleado en el escritorio

        def __init__(self):
            super().__init__()
            self._apps = leer_apps()
            self._uso = leer_uso()
            self._acciones = leer_acciones()
            self._archivos = []
            self._portapapeles = []
            self._visible = False
            self._modo = ""
            self.busqueda = QProcess(self)
            self.busqueda.finished.connect(self._archivos_listos)
            self._pedido = ""

        # --- datos para QML
        @pyqtProperty("QVariantList", notify=cambioApps)
        def apps(self):
            return self._apps

        @pyqtProperty("QVariantList", notify=cambioApps)
        def categorias(self):
            hay = {a["cat"] for a in self._apps}
            return [n for n, _ in CATEGORIAS if n in hay]

        @pyqtProperty("QVariantList", notify=cambioApps)
        def frecuentes(self):
            """Las que más usas (o, al principio, las del dock)."""
            por_id = {a["id"]: a for a in self._apps}
            orden = sorted(self._uso.items(), key=lambda kv: (-kv[1].get("n", 0), -kv[1].get("t", 0)))
            lista = [por_id[i] for i, _ in orden if i in por_id][:8]
            if len(lista) < 8:
                for i in ("org.kde.dolphin", "auraxia", "google-chrome", "aurora-whatsapp", "com.spotify.Client",
                          "org.kde.konsole", "code", "aurora-ajustes", "libreoffice-startcenter", "steam"):
                    if i in por_id and por_id[i] not in lista:
                        lista.append(por_id[i])
                    if len(lista) >= 8:
                        break
            return lista

        @pyqtProperty("QVariantList", notify=cambioApps)
        def acciones(self):
            return self._acciones

        @pyqtProperty("QVariantList", notify=cambioArchivos)
        def archivos(self):
            return self._archivos

        @pyqtProperty("QVariantList", notify=cambioPortapapeles)
        def portapapeles(self):
            return self._portapapeles

        @pyqtProperty(bool, notify=cambioFondo)
        def oscuro(self):
            try:
                txt = (Path.home() / ".config/kdeglobals").read_text(errors="ignore")
                return bool(re.search(r"^ColorScheme=.*(Oscuro|Dark)", txt, re.M | re.I))
            except OSError:
                return False

        @pyqtProperty(str, notify=cambioFondo)
        def fondo(self):
            # fondo dinámico: el que se ve ahora en el escritorio (enlace que mantiene aurora-fondo)
            actual = Path.home() / ".cache/aurora/fondo.jpg"
            if actual.exists():
                return "file://" + str(actual.resolve())
            for carpeta in (["images_dark", "images"] if self.oscuro else ["images"]):
                for f in sorted((FONDOS / carpeta).glob("*.jpg"), reverse=True):
                    return "file://" + str(f)
            return ""

        @pyqtProperty(str, notify=cambioFondo)
        def fondoCristal(self):
            """El mismo fondo ya desenfocado (aurora-fondo), o nada si se usa el fondo clásico."""
            f = Path.home() / ".cache/aurora/fondo-cristal.png"
            try:
                return f"file://{f}?{int(f.stat().st_mtime)}"
            except OSError:
                return ""

        @pyqtProperty(bool, notify=cambioFondo)
        def animado(self):
            """Con las animaciones quitadas en Ajustes, Aplicaciones sale sin moverse."""
            return _ajuste_kde("kdeglobals", "KDE", "AnimationDurationFactor", "1") != "0"

        @pyqtSlot(float, float, float, float, result=QPointF)
        def origenApps(self, x0, y0, ancho, alto):
            """Centro del botón de Aplicaciones en el dock (lo apunta el dock) dentro de la pantalla."""
            iconos = _ajuste_kde("kwinrc", "Effect-aurora_ventanas", "Iconos", "")
            m = re.search(r"(?:^|;)aurora-apps:(-?\d+),(-?\d+)", iconos)
            if m:
                x, y = int(m[1]) - x0, int(m[2]) - y0
                if 0 <= x <= ancho and 0 <= y <= alto:
                    return QPointF(x, y)
            return QPointF(ancho / 2, alto - 41)

        # --- abrir y cerrar
        @pyqtSlot(result=bool)
        def visible(self):
            return self._visible

        @pyqtSlot(bool)
        def marcarVisible(self, v):
            self._visible = v

        def _preparar(self):
            self._apps = leer_apps()      # por si se ha instalado algo nuevo
            self._acciones = leer_acciones()
            self._portapapeles = leer_portapapeles()
            self.cambioApps.emit()
            self.cambioPortapapeles.emit()
            self.cambioFondo.emit()

        def _alternar(self, modo, pestana=0):
            if self._visible and (self._modo == modo and pestana == 0):
                self.cerrar.emit()
                return
            if not self._visible:
                self._preparar()
            self._modo = modo
            self.abrir.emit(modo, pestana)

        @pyqtSlot()
        def alternar(self):
            self._alternar("apps")

        @pyqtSlot()
        def buscador(self):
            self._alternar("buscar")

        @pyqtSlot(int)
        def buscadorEn(self, pestana):
            self._alternar("buscar", pestana)

        @pyqtSlot(str)
        def buscadorCon(self, texto):
            """Abre el Buscador (si no lo estaba) con ese texto ya escrito."""
            if not (self._visible and self._modo == "buscar"):
                if not self._visible:
                    self._preparar()
                self._modo = "buscar"
                self.abrir.emit("buscar", 0)
            if texto:
                self.escribir.emit(texto)

        @pyqtSlot()
        def alternarSiVisible(self):
            if self._visible:
                QTimer.singleShot(0, self.cerrar.emit)

        @pyqtSlot()
        def mostrar(self):
            if not self._visible:
                self.alternar()

        # --- lanzar cosas
        @pyqtSlot(str)
        def ejecutar(self, orden):
            partes = shlex.split(orden)
            if partes:
                abrir(partes)

        @pyqtSlot(str, str)
        def lanzar(self, archivo, ident=""):
            if ident:
                u = self._uso.setdefault(ident, {"n": 0, "t": 0})
                u["n"] += 1
                u["t"] = time.time()
                try:
                    ESTADO.mkdir(parents=True, exist_ok=True)
                    USO.write_text(json.dumps(self._uso))
                except OSError:
                    pass
            # kioclient (KDE) abre la app como si la pulsaras en el menú; si no, gio o el Exec tal cual
            if shutil.which("kioclient") and abrir(["kioclient", "exec", archivo]):
                return
            if shutil.which("gio") and abrir(["gio", "launch", archivo]):
                return
            cp = configparser.RawConfigParser(strict=False, interpolation=None)
            cp.read(archivo, encoding="utf-8")
            orden = [a for a in shlex.split(cp["Desktop Entry"]["Exec"]) if not (len(a) == 2 and a[0] == "%")]
            if orden:
                abrir(orden)

        @pyqtSlot(str)
        def abrirArchivo(self, ruta):
            abrir(["xdg-open", ruta])

        @pyqtSlot(str)
        def mostrarEnCarpeta(self, ruta):
            if shutil.which("dolphin"):
                abrir(["dolphin", "--select", ruta])
            else:
                abrir(["xdg-open", str(Path(ruta).parent)])

        @pyqtSlot(str)
        def copiar(self, texto):
            for orden in (["wl-copy"], ["xclip", "-selection", "clipboard"]):
                if shutil.which(orden[0]):
                    try:
                        subprocess.Popen(orden, stdin=subprocess.PIPE, env=entorno_limpio(),
                                         start_new_session=True).communicate(texto.encode(), timeout=2)
                        return
                    except Exception:
                        continue

        @pyqtSlot()
        def borrarPortapapeles(self):
            try:
                PORTAPAPELES.write_text("[]")
            except OSError:
                pass
            subprocess.run(["qdbus6", "org.kde.klipper", "/klipper", "org.kde.klipper.klipper.clearClipboardHistory"],
                           capture_output=True, timeout=2)
            self._portapapeles = []
            self.cambioPortapapeles.emit()

        @pyqtSlot(str)
        def preguntarAuraxia(self, texto):
            abrir(["auraxia", "--preguntar", texto] if texto.strip() else ["auraxia", "--mostrar"])

        @pyqtSlot(str, result=str)
        def calcular(self, texto):
            return calcular(texto)

        @pyqtSlot(str, str)
        def accion(self, que, texto):
            q = urllib.parse.quote(texto)
            fijas = {
                "auraxia": lambda: self.preguntarAuraxia(texto),
                "correo": lambda: self.preguntarAuraxia("Escríbeme un correo profesional para: " + texto),
                "comando": lambda: self.preguntarAuraxia("Necesito un comando de Linux para: " + texto),
                "traducir": lambda: self.preguntarAuraxia(
                    "Traduce esto (al inglés si está en español; si no, al español):\n\n" + texto),
                "google": lambda: abrir(["xdg-open", "https://www.google.com/search?q=" + q]),
                "whatsapp": lambda: abrir(["aurora-whatsapp"]),
                "movil": lambda: abrir(["aurora-movil"]),
                "nota": lambda: self._nota(texto),
                "captura": lambda: abrir(["spectacle", "-r"]),
                "tema": lambda: abrir(["aurora-tema", "alternar"]),
                "aspecto": lambda: abrir(["aurora-aspecto"]),
                "descargas": lambda: abrir(["xdg-open", str(Path.home() / "Descargas")]
                                           if (Path.home() / "Descargas").is_dir() else ["xdg-open", str(Path.home())]),
                "vps": self._vps,
                "bloquear": lambda: abrir(["loginctl", "lock-session"]),
                "suspender": lambda: abrir(["systemctl", "suspend"]),
                "reiniciar": lambda: abrir(["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "promptReboot"]),
                "apagar": lambda: abrir(["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "promptShutDown"]),
            }
            if que in fijas:
                fijas[que]()
            else:   # acción propia de acciones.conf
                # en una web, el texto va codificado para URL; si no, entrecomillado para la terminal
                valor = urllib.parse.quote(texto) if "://" in que else shlex.quote(texto)
                abrir(["sh", "-c", que.replace("{texto}", valor)])

        def _nota(self, texto):
            d = Path.home() / "Documentos" / "Notas"
            d.mkdir(parents=True, exist_ok=True)
            f = d / time.strftime("Nota %Y-%m-%d %H.%M.txt")
            f.write_text(texto + ("\n" if texto else ""))
            abrir(["xdg-open", str(f)])

        def _vps(self):
            try:
                for linea in (CONF / "servidores.conf").read_text().splitlines():
                    p = linea.split()
                    if p and not linea.lstrip().startswith("#"):
                        host = p[1] if len(p) > 1 else p[0]
                        abrir(["konsole", "-e", "ssh", host])
                        return
            except OSError:
                pass
            abrir(["konsole", "-e", "sh", "-c", "echo 'Añade tu VPS en ~/.config/aurora/servidores.conf "
                   "(o con el widget Servidores).'; read -r _"])

        # --- buscar archivos (con Baloo, el buscador de KDE; si no, con find)
        @pyqtSlot(str)
        def buscarArchivos(self, texto):
            texto = texto.strip()
            self._pedido = texto
            if self.busqueda.state() != QProcess.ProcessState.NotRunning:
                self.busqueda.kill()
                self.busqueda.waitForFinished(200)
            if not texto:
                self._archivos = recientes()
                self.cambioArchivos.emit()
                return
            if shutil.which("baloosearch6"):
                self.busqueda.start("baloosearch6", ["-l", "60", texto])
            else:
                patron = "*" + texto.replace("*", "") + "*"
                self.busqueda.start("sh", ["-c", 'find "$HOME" -maxdepth 6 -not -path "*/.*" -iname "$1" '
                                           '2>/dev/null | head -60', "buscar", patron])

        def _archivos_listos(self, *_):
            salida = bytes(self.busqueda.readAllStandardOutput()).decode(errors="ignore").splitlines()
            fichas = []
            for linea in salida:
                linea = linea.strip()
                if linea.startswith("/") and "/." not in linea:
                    f = ficha_archivo(linea)
                    if f:
                        fichas.append(f)
            # primero los que tienen lo buscado en el nombre, luego los más recientes
            b = sin_acentos(self._pedido)
            fichas.sort(key=lambda f: (b not in sin_acentos(f["nombre"]), -f["cuando"]))
            self._archivos = fichas[:40]
            self.cambioArchivos.emit()

    lanzador = Lanzador()
    lanzador.setParent(app)   # que lo guarde Qt (si no, a veces QML lo ve vacío al arrancar)
    motor = QQmlApplicationEngine()
    iconos = Iconos()       # guardado en una variable: si Python lo borra, los iconos no salen
    motor.addImageProvider("icono", iconos)
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):
        if (comun / "Aurora" / "qmldir").is_file():
            motor.addImportPath(str(comun))
            break
    motor.rootContext().setContextProperty("lanzador", lanzador)
    motor.load(QUrl.fromLocalFile(str(DIR / ("AppsWayland.qml" if wayland else "AppsX11.qml"))))
    if not motor.rootObjects():
        print("No se pudo cargar el lanzador", file=sys.stderr)
        return 1

    # Tecla Super y otras órdenes llegan por D-Bus...
    bus = QDBusConnection.sessionBus()
    if bus.registerService("org.aurora.Apps"):
        bus.registerObject("/Apps", lanzador, QDBusConnection.RegisterOption.ExportAllSlots)

    # Al escribir en el escritorio sin nada seleccionado, Plasma manda el texto a KRunner
    # (org.kde.krunner). Aurora se queda ese nombre para que salga su Buscador; Alt+Espacio,
    # que arranca KRunner, también acaba aquí (KRunner ve el nombre ocupado y nos lo pasa).
    @pyqtClassInfo("D-Bus Interface", "org.freedesktop.Application")
    class EnVezDeKRunner(QObject):
        @pyqtSlot("QVariantMap")
        def Activate(self, datos):
            lanzador.buscadorCon("")

        @pyqtSlot(str, "QVariantList", "QVariantMap")
        def ActivateAction(self, accion, args, datos):
            texto = str(args[0]) if args else ""
            lanzador.buscadorCon(texto if accion in ("Query", "RunClipboard") else "")

        @pyqtSlot("QStringList", "QVariantMap")
        def Open(self, uris, datos):
            lanzador.buscadorCon("")

    en_vez_de_krunner = EnVezDeKRunner(app)
    intentos = [0]

    def quedarse_krunner():
        if bus.registerService("org.kde.krunner"):
            bus.registerObject("/org/kde/krunner", en_vez_de_krunner,
                               QDBusConnection.RegisterOption.ExportAllSlots)
            return
        # KRunner ya estaba en marcha: se le cierra y se vuelve a probar
        subprocess.run(["qdbus6", "org.kde.krunner", "/MainApplication", "quit"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
        intentos[0] += 1
        if intentos[0] < 6:
            QTimer.singleShot(1500, quedarse_krunner)

    if os.environ.get("AURORA_KRUNNER", "1") != "0":
        quedarse_krunner()

    # ...o por el comando «aurora-apps»
    QLocalServer.removeServer(NOMBRE_SOCKET)
    servidor = QLocalServer()
    servidor.listen(NOMBRE_SOCKET)

    def orden_recibida(linea):
        if linea == "alternar":
            lanzador.alternar()
        elif linea == "mostrar":
            lanzador.mostrar()
        elif linea == "buscar":
            lanzador.buscador()
        elif linea.startswith("buscar:"):
            lanzador.buscadorEn(int(linea[7:] or 0))
        elif linea == "salir":
            app.quit()

    def nueva():
        c = servidor.nextPendingConnection()
        c.readyRead.connect(lambda: [orden_recibida(x) for x in bytes(c.readAll()).decode(errors="ignore").split()])
    servidor.newConnection.connect(nueva)

    if not oculto:
        QTimer.singleShot(0, lambda: orden_recibida(primera or "alternar"))
    return app.exec()


def main():
    args = sys.argv[1:]
    orden = args[0] if args else "alternar"
    if orden in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if orden == "buscar" and len(args) > 1 and args[1].isdigit():
        orden = "buscar:" + args[1]
    if orden == "--fondo":
        if enviar("nada"):
            return 0          # ya estaba en marcha
        return principal(oculto=True)
    if enviar(orden):
        return 0
    if orden == "salir":
        return 0
    return principal(oculto=False, primera=orden)


if __name__ == "__main__":
    sys.exit(main())
