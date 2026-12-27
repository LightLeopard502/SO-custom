#!/usr/bin/env python3
"""Vista rápida de Aurora: la tecla espacio en el explorador enseña el archivo sin abrir su app.

  aurora-vista ARCHIVO...   enseña esos archivos (o cierra la vista si ya estaba abierta)
  aurora-vista cerrar       la cierra
  aurora-vista servicio     se queda esperando (lo arranca D-Bus solo, la primera vez que hace falta)

Enseña PDF, fotos, vídeo, música, código, texto, Markdown, documentos de Office y carpetas.
El explorador (estilo «aurora», interfaz/estilo) sigue teniendo el teclado: por eso las flechas
cambian de archivo como siempre y la vista va detrás. Espacio o Esc la cierran.
KWin (script «aurora_colocar») dice dónde está la ventana del explorador, para que la vista salga
de su icono. Se cierra sola a los 10 minutos sin usarse, si no hay ningún explorador abierto.
"""
import hashlib
import html
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

DIR = Path(__file__).resolve().parent
SERVICIO, OBJETO, INTERFAZ = "org.aurora.Vista", "/Vista", "org.aurora.Vista"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "aurora" / "vista"
REPOSO = 600                    # segundos sin usarse antes de cerrarse
TOPE_TEXTO = 400_000            # de un archivo de texto muy largo solo se enseña el principio
TOPE_LINEAS = 3000
OFICINA = {".doc", ".docx", ".odt", ".rtf", ".xls", ".xlsx", ".ods", ".ppt", ".pptx", ".odp"}
MARKDOWN = {".md", ".markdown", ".mkd"}


def oscuro_ahora():
    """El esquema de colores activo es el oscuro."""
    try:
        for linea in (Path.home() / ".config" / "kdeglobals").read_text(errors="ignore").splitlines():
            if linea.startswith("ColorScheme="):
                return any(p in linea.lower() for p in ("oscuro", "dark"))
    except OSError:
        pass
    return False


def tamano(n):
    for u in ("bytes", "KB", "MB", "GB", "TB"):
        if n < 1000 or u == "TB":
            return f"{n:.0f} {u}" if u == "bytes" or n >= 100 else f"{n:.1f} {u}".replace(".", ",")
        n /= 1000


def salida(*orden, espera=20):
    try:
        r = subprocess.run(orden, capture_output=True, timeout=espera)
        return r.stdout if r.returncode == 0 else b""
    except (OSError, subprocess.SubprocessError):
        return b""


# ---------------------------------------------------------------------------- Markdown
def en_linea(t, oscuro):
    """Negrita, cursiva, código y enlaces de una línea, en HTML sencillo."""
    guardado = []

    def guarda(m):
        guardado.append(m.group(1))
        return f"\0{len(guardado) - 1}\0"
    t = re.sub(r"`([^`]+)`", guarda, t)
    t = html.escape(t, quote=False)
    t = re.sub(r"!\[([^\]]*)\]\([^)]*\)", r"\1", t)
    acento = "#A58BFF" if oscuro else "#6A3DF0"
    t = re.sub(r"\[([^\]]+)\]\(([^)\s]+)[^)]*\)",
               lambda m: f'<a href="{html.escape(html.unescape(m.group(2)))}" '
                         f'style="color:{acento};text-decoration:none">{m.group(1)}</a>', t)
    t = re.sub(r"\*\*(.+?)\*\*|__(.+?)__", lambda m: f"<b>{m.group(1) or m.group(2)}</b>", t)
    t = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?!\w)|(?<!\w)_(?!\s)(.+?)(?<!\s)_(?!\w)",
               lambda m: f"<i>{m.group(1) or m.group(2)}</i>", t)
    t = re.sub(r"~~(.+?)~~", r"<s>\1</s>", t)
    fondo = "#2E2C44" if oscuro else "#ECEAF5"
    return re.sub("\0(\\d+)\0", lambda m: f'<span style="font-family:JetBrains Mono;font-size:13px;'
                  f'background-color:{fondo}">&nbsp;{html.escape(guardado[int(m.group(1))])}&nbsp;</span>', t)


def markdown(texto, oscuro, carpeta):
    """Trozos del documento: cada uno lo dibuja VistaMarkdown.qml con las letras de Aurora."""
    trozos, lineas, i = [], texto.replace("\r\n", "\n").split("\n"), 0
    if lineas and lineas[0].strip() == "---":            # cabecera YAML
        for j in range(1, min(len(lineas), 60)):
            if lineas[j].strip() == "---":
                i = j + 1
                break
    parrafo = []

    def cierra():
        if parrafo:
            trozos.append({"t": "p", "x": en_linea(" ".join(parrafo), oscuro)})
            parrafo.clear()
    while i < len(lineas) and len(trozos) < 600:
        cruda = lineas[i]
        s = cruda.strip()
        i += 1
        if m := re.match(r"(```+|~~~+)\s*([\w+-]*)", s):
            cierra()
            codigo = []
            while i < len(lineas) and not lineas[i].strip().startswith(m.group(1)):
                codigo.append(lineas[i])
                i += 1
            i += 1
            trozos.append({"t": "codigo", "x": colorear("\n".join(codigo), "", m.group(2), True)})
        elif not s:
            cierra()
        elif m := re.match(r"(#{1,6})\s+(.*?)\s*#*$", s):
            cierra()
            trozos.append({"t": "h", "n": len(m.group(1)), "x": en_linea(m.group(2), oscuro)})
        elif re.fullmatch(r"([-*_])(\s*\1){2,}", s):
            cierra()
            trozos.append({"t": "raya", "x": ""})
        elif m := re.match(r"(\s*)([-*+]|\d+[.)])\s+(.*)", cruda):
            cierra()
            nivel, marca, x = len(m.group(1).expandtabs(4)) // 2, m.group(2), m.group(3)
            while i < len(lineas) and re.match(r"\s{2,}\S", lineas[i]) and not re.match(
                    r"\s*([-*+]|\d+[.)])\s", lineas[i]) and not lineas[i].strip().startswith(("```", "~~~")):
                x += " " + lineas[i].strip()
                i += 1
            tarea = re.match(r"\[([ xX])\]\s+(.*)", x)
            trozos.append({"t": "punto", "n": min(nivel, 5), "marca": marca if marca[0].isdigit() else "",
                           "hecho": -1 if not tarea else int(tarea.group(1) != " "),
                           "x": en_linea(tarea.group(2) if tarea else x, oscuro)})
        elif s.startswith(">"):
            cierra()
            cita = [s.lstrip("> ")]
            while i < len(lineas) and lineas[i].strip().startswith(">"):
                cita.append(lineas[i].strip().lstrip("> "))
                i += 1
            trozos.append({"t": "cita", "x": en_linea(" ".join(cita), oscuro)})
        elif "|" in s and i < len(lineas) and re.fullmatch(r"\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*", lineas[i]):
            cierra()

            def celdas(fila):
                return [en_linea(c.strip(), oscuro) for c in fila.strip().strip("|").split("|")]
            filas = [celdas(s)]
            i += 1
            while i < len(lineas) and "|" in lineas[i]:
                filas.append(celdas(lineas[i]))
                i += 1
            n = len(filas[0])
            trozos.append({"t": "tabla", "n": n, "filas": [(f + [""] * n)[:n] for f in filas]})
        elif m := re.fullmatch(r"!\[[^\]]*\]\(([^)\s]+)[^)]*\)", s):
            cierra()
            # solo imágenes del disco: ver un archivo no debe conectarse a internet
            ruta = carpeta / m.group(1)
            if "://" not in m.group(1) and ruta.is_file():
                trozos.append({"t": "imagen", "x": ruta.resolve().as_uri()})
        else:
            parrafo.append(re.sub(r"</?[a-zA-Z][^>]*>", "", s))
    cierra()
    return trozos


# ---------------------------------------------------------------------------- código
PRE = "<pre style=\"margin:0;line-height:120%;font-family:'JetBrains Mono'\">"


def colorear(codigo, nombre, lenguaje, oscuro):
    """El código en HTML con colores (sin python3-pygments, sin colores)."""
    colores = {"Keyword": "#C4A3FF", "Name.Function": "#7FC4FF", "Name.Class": "#7FC4FF", "Name.Tag": "#C4A3FF",
               "Name.Attribute": "#7FC4FF", "Literal.String": "#8FD6A8", "Literal.Number": "#F2B07A",
               "Comment": "#7D7A99", "Name.Builtin": "#7FC4FF", "Name.Decorator": "#F2B07A"} if oscuro else {
               "Keyword": "#7A3FE0", "Name.Function": "#1F6FC4", "Name.Class": "#1F6FC4", "Name.Tag": "#7A3FE0",
               "Name.Attribute": "#1F6FC4", "Literal.String": "#1E8449", "Literal.Number": "#B8590F",
               "Comment": "#8A879F", "Name.Builtin": "#1F6FC4", "Name.Decorator": "#B8590F"}
    partes = []
    try:
        from pygments import lex
        from pygments.lexers import get_lexer_by_name, get_lexer_for_filename
        from pygments.util import ClassNotFound
        try:
            lexer = get_lexer_by_name(lenguaje, stripnl=False) if lenguaje else get_lexer_for_filename(nombre, stripnl=False)
            for tipo, valor in lex(codigo, lexer):
                clave = str(tipo).removeprefix("Token.")
                while clave and clave not in colores:
                    clave = clave.rpartition(".")[0]
                v = html.escape(valor, quote=False)
                partes.append(f'<span style="color:{colores[clave]}">{v}</span>' if clave else v)
        except ClassNotFound:
            pass
    except ImportError:
        pass
    cuerpo = "".join(partes) or html.escape(codigo, quote=False)
    return PRE + cuerpo.rstrip() + "</pre>"


# ---------------------------------------------------------------------------- qué es cada archivo
def app_de(mime):
    """Nombre de la app con la que se abre ese tipo («Okular»)."""
    ident = salida("xdg-mime", "query", "default", mime, espera=4).decode().strip()
    if not ident:
        return ""
    idioma = (os.environ.get("LANG") or "es")[:2]
    carpetas = [Path.home() / ".local/share"] + [Path(p) for p in (
        os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if p]
    for c in carpetas:
        try:
            texto = (c / "applications" / ident).read_text(errors="ignore")
        except OSError:
            continue
        for clave in (f"Name[{idioma}]", "Name"):
            if m := re.search(rf"^{re.escape(clave)}=(.+)$", texto, re.M):
                return m.group(1).strip()
    return ""


def datos_pdf(ruta):
    info = salida("pdfinfo", str(ruta)).decode(errors="ignore")
    paginas = re.search(r"^Pages:\s+(\d+)", info, re.M)
    medida = re.search(r"^Page size:\s+([\d.]+) x ([\d.]+)", info, re.M)
    if not paginas or not medida:
        return None
    w, h = float(medida.group(1)), float(medida.group(2))
    giro = re.search(r"^Page rot:\s+(\d+)", info, re.M)
    if giro and int(giro.group(1)) % 180:
        w, h = h, w
    return {"tipo": "pdf", "paginas": int(paginas.group(1)), "ancho": w, "alto": h}


def oficina_a_pdf(ruta):
    """Documento de Office convertido a PDF (se guarda para la próxima vez)."""
    if not shutil.which("soffice"):
        return None
    st = ruta.stat()
    clave = hashlib.sha256(f"{ruta}|{st.st_mtime_ns}|{st.st_size}".encode()).hexdigest()[:24]
    listo = CACHE / f"{clave}.pdf"
    if listo.exists():
        listo.touch()
        return listo
    CACHE.mkdir(parents=True, exist_ok=True, mode=0o700)
    for viejo in sorted(CACHE.glob("*.pdf"), key=lambda p: p.stat().st_mtime)[:-40]:
        viejo.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(dir=CACHE) as d:
        # perfil propio: así funciona aunque LibreOffice esté abierto
        salida("soffice", f"-env:UserInstallation=file://{CACHE}/perfil", "--headless", "--norestore",
               "--convert-to", "pdf", "--outdir", d, str(ruta), espera=60)
        for p in Path(d).glob("*.pdf"):
            p.replace(listo)
            return listo
    return None


def describir(ruta, mimes, oscuro):
    """Todo lo que la vista necesita saber de un archivo."""
    from PyQt6.QtCore import QMimeDatabase, QSize
    from PyQt6.QtGui import QImageReader
    ruta = Path(ruta)
    base = {"ruta": str(ruta), "nombre": ruta.name, "url": ruta.as_uri(), "tipo": "ficha", "app": "", "icono": "unknown"}
    try:
        st = ruta.stat()
    except OSError:
        return {**base, "detalle": "Este archivo ya no está"}
    tipo = (mimes or QMimeDatabase()).mimeTypeForFile(str(ruta))
    mime, ext = tipo.name(), ruta.suffix.lower()
    fecha = time.strftime("%d/%m/%Y, %H:%M", time.localtime(st.st_mtime))
    base.update(icono=tipo.iconName(), detalle=f"{tipo.comment()}\n{tamano(st.st_size)} · {fecha}")
    if ruta.is_dir():
        try:
            n = sum(1 for p in os.scandir(ruta) if not p.name.startswith("."))
            cuantos = "Carpeta vacía" if not n else "1 elemento" if n == 1 else f"{n} elementos"
        except OSError:
            cuantos = "No tienes permiso para verla"
        return {**base, "icono": "folder", "detalle": f"{cuantos}\n{fecha}"}
    base["app"] = app_de(mime)
    if not st.st_size:
        return {**base, "detalle": f"Archivo vacío\n{fecha}"}
    if not os.access(ruta, os.R_OK):
        return {**base, "detalle": "No tienes permiso para verlo"}
    if mime == "application/pdf":
        return {**base, **(datos_pdf(ruta) or {})}
    if ext in OFICINA:
        pdf = oficina_a_pdf(ruta)
        d = pdf and datos_pdf(pdf)
        return {**base, **d, "ruta_pdf": str(pdf)} if d else base
    if mime.startswith("image/"):
        lector = QImageReader(str(ruta))
        lector.setAutoTransform(True)
        t = lector.size() if lector.canRead() else QSize()
        if t.isValid():
            w, h = t.width(), t.height()
            if lector.transformation().value & 4:       # foto de móvil girada
                w, h = h, w
            return {**base, "tipo": "imagen", "ancho": w, "alto": h, "vector": "svg" in mime,
                    "animada": lector.supportsAnimation() and lector.imageCount() != 1}
        return base
    if mime.startswith("video/"):
        return {**base, "tipo": "video"}
    if mime.startswith("audio/"):
        return {**base, "tipo": "audio"}
    if tipo.inherits("text/plain") or mime.startswith("text/") or mime in (
            "application/json", "application/xml", "application/x-desktop", "application/x-yaml", "application/toml"):
        with open(ruta, "rb") as f:
            crudo = f.read(TOPE_TEXTO)
        texto = crudo.decode("utf-8", "replace") if b"\0" not in crudo[:4000] else ""
        if texto.count("�") > 20:
            texto = crudo.decode("latin-1")
        if not texto:
            return base
        if ext in MARKDOWN:
            return {**base, "tipo": "markdown", "trozos": markdown(texto, oscuro, ruta.parent)}
        lineas = texto.expandtabs(4).split("\n")
        cortado = len(lineas) > TOPE_LINEAS or st.st_size > TOPE_TEXTO
        lineas = lineas[:TOPE_LINEAS]
        while lineas and not lineas[-1].strip():
            lineas.pop()
        prosa = mime == "text/plain" and ext in ("", ".txt")
        return {**base, "tipo": "prosa" if prosa else "codigo",
                "lineas": len(lineas), "numeros": PRE + "\n".join(
                    str(n).rjust(len(str(len(lineas)))) for n in range(1, len(lineas) + 1)) + "</pre>", "cortado": cortado, "largo": max(map(len, lineas), default=0),
                "x": "\n".join(lineas) if prosa else colorear("\n".join(lineas), ruta.name, "", oscuro)}
    return base


# ---------------------------------------------------------------------------- servicio
def servicio(primeros=()):
    wayland = os.environ.get("XDG_SESSION_TYPE") == "wayland" or bool(os.environ.get("WAYLAND_DISPLAY"))
    if wayland:
        os.environ.setdefault("QT_WAYLAND_SHELL_INTEGRATION", "layer-shell")
    limpio = {k: v for k, v in os.environ.items() if k != "QT_WAYLAND_SHELL_INTEGRATION"}

    from PyQt6.QtCore import (QMimeDatabase, QObject, QRect, QRunnable, QSize, QThreadPool, QTimer, QUrl,
                              pyqtClassInfo, pyqtProperty, pyqtSignal, pyqtSlot)
    from PyQt6.QtDBus import QDBusConnection
    from PyQt6.QtGui import QGuiApplication, QIcon, QImage, QRegion
    from PyQt6.QtQml import QQmlApplicationEngine
    from PyQt6.QtQuick import QQuickImageProvider

    app = QGuiApplication(sys.argv[:1])
    app.setApplicationName("aurora-vista")
    app.setQuitOnLastWindowClosed(False)
    bus = QDBusConnection.sessionBus()
    if not bus.registerService(SERVICIO):
        return 0                    # ya hay otra en marcha
    mimes = QMimeDatabase()

    class Paginas(QQuickImageProvider):
        """image://pagina/N/RUTA: una página del PDF al tamaño justo en que se ve (nítida)."""
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Image,
                             QQuickImageProvider.Flag.ForceAsynchronousImageLoading)

        def requestImage(self, ident, pedido):  # noqa: N802
            n, _, ruta = ident.partition("/")
            ancho = pedido.width() if pedido.width() > 0 else 900
            img = QImage.fromData(salida("pdftoppm", "-f", n, "-l", n, "-singlefile", "-scale-to-x", str(ancho),
                                         "-scale-to-y", "-1", "-png", QUrl.fromPercentEncoding(ruta.encode())))
            return img, img.size()

    class Iconos(QQuickImageProvider):
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Pixmap)

        def requestPixmap(self, ident, pedido):  # noqa: N802
            lado = pedido.width() if pedido.width() > 0 else 128
            pm = QIcon.fromTheme(ident, QIcon.fromTheme("unknown")).pixmap(QSize(lado, lado), 1.0)
            return pm, pm.size()

    class Tarea(QRunnable):
        def __init__(self, vez, ruta, oscuro):
            super().__init__()
            self.vez, self.ruta, self.oscuro = vez, ruta, oscuro

        def run(self):
            try:
                d = describir(self.ruta, None, self.oscuro)
            except Exception as e:          # un archivo raro no puede cerrar la vista
                print(f"Vista: {self.ruta}: {e}", file=sys.stderr)
                d = {"ruta": self.ruta, "nombre": Path(self.ruta).name, "url": "", "tipo": "ficha", "app": "",
                     "icono": "unknown", "detalle": "No se puede enseñar"}
            motor_vista.preparado.emit(self.vez, d)

    class Vista(QObject):
        cambio = pyqtSignal()
        preparado = pyqtSignal(int, dict)
        abrir = pyqtSignal("QVariantMap", arguments=["datos"])      # primer archivo: sale de su icono
        pasar = pyqtSignal("QVariantMap", arguments=["datos"])      # otro archivo con la vista abierta
        cerrar = pyqtSignal()

        def __init__(self):
            super().__init__()
            self.archivos, self.i, self.vez = [], 0, 0
            self.visible = False
            self.ventana_explorador = QRect()
            self.icono_rect = QRect()
            self.uso = time.time()
            self._oscuro = oscuro_ahora()
            self.preparado.connect(self._listo)

        @pyqtProperty(bool, notify=cambio)
        def oscuro(self):
            return self._oscuro

        @pyqtProperty("QVariantMap", notify=cambio)
        def origen(self):
            """Centro del icono en la pantalla (vacío: no se sabe, sale del centro)."""
            v, r = self.ventana_explorador, self.icono_rect
            if v.isNull() or r.isNull():
                return {}
            return {"x": v.x() + r.x() + r.width() / 2, "y": v.y() + r.y() + r.height() / 2}

        @pyqtProperty(bool, constant=True)
        def animado(self):
            try:
                t = (Path.home() / ".config" / "kdeglobals").read_text(errors="ignore")
                return not re.search(r"^AnimationDurationFactor=0(\.0*)?\s*$", t, re.M)
            except OSError:
                return True

        def ver(self, archivos, i=0):
            archivos = [a for a in archivos if a]
            if not archivos:
                return self.quitar()
            self.uso = time.time()
            self._oscuro = oscuro_ahora()
            self.archivos, self.i = archivos, max(0, min(i, len(archivos) - 1))
            self.cambio.emit()
            self.vez += 1
            QThreadPool.globalInstance().start(Tarea(self.vez, self.archivos[self.i], self._oscuro))
            if not self.visible:
                self.visible = True
                avisar(True)

        def _listo(self, vez, datos):
            if vez != self.vez or not self.visible:
                return                      # mientras se preparaba se eligió otro o se cerró
            datos["cuenta"] = f"{self.i + 1} de {len(self.archivos)}" if len(self.archivos) > 1 else ""
            if self.mostrada:
                self.pasar.emit(datos)
            else:
                self.mostrada = True
                self.abrir.emit(datos)

        mostrada = False

        @pyqtSlot()
        def quitar(self):
            if self.visible:
                self.visible = self.mostrada = False
                self.uso = time.time()
                self.cerrar.emit()
                avisar(False)

        @pyqtSlot()
        def abrirConApp(self):  # noqa: N802
            subprocess.Popen(["xdg-open", self.archivos[self.i]], env=limpio, start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.quitar()

        @pyqtSlot(str)
        def enlace(self, url):
            if re.match(r"https?://|mailto:", url):
                subprocess.Popen(["xdg-open", url], env=limpio, start_new_session=True,
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        @pyqtSlot(QObject, float, float, float, float)
        def zona(self, ventana, x, y, w, h):
            """Solo el panel recibe el ratón: el resto de la pantalla sigue siendo del explorador."""
            ventana.setMask(QRegion(int(x), int(y), max(1, int(w)), max(1, int(h))))

    motor_vista = Vista()

    @pyqtClassInfo("D-Bus Interface", INTERFAZ)
    class Bus(QObject):
        Abierta = pyqtSignal(bool)

        @pyqtSlot(str)
        def Alternar(self, que):  # noqa: N802
            motor_vista.quitar() if motor_vista.visible else self.Ver(que)

        @pyqtSlot(str)
        def Ver(self, que):  # noqa: N802
            try:
                m = json.loads(que)
                motor_vista.icono_rect = QRect(*[int(n) for n in m.get("icono") or (0, 0, 0, 0)])
                motor_vista.ver([str(a) for a in m["archivos"]], int(m.get("i", 0)))
            except (ValueError, KeyError, TypeError) as e:
                print(f"Vista: mensaje que no entiendo: {e}", file=sys.stderr)

        @pyqtSlot()
        def Cerrar(self):  # noqa: N802
            motor_vista.quitar()

        @pyqtSlot(str)
        def Ventana(self, medidas):  # noqa: N802
            """«x y ancho alto» de la ventana del explorador (lo dice KWin)."""
            try:
                motor_vista.ventana_explorador = QRect(*[int(n) for n in medidas.split()])
            except (ValueError, TypeError):
                pass

    puente = Bus(app)

    def avisar(abierta):
        puente.Abierta.emit(abierta)

    bus.registerObject(OBJETO, puente, QDBusConnection.RegisterOption.ExportAllSlots
                       | QDBusConnection.RegisterOption.ExportAllSignals)

    motor = QQmlApplicationEngine()
    motor.addImportPath(str(DIR.parent / "comun"))
    motor.addImageProvider("pagina", Paginas())
    motor.addImageProvider("icono", Iconos())
    motor.rootContext().setContextProperty("vista", motor_vista)
    motor.load(QUrl.fromLocalFile(str(DIR / ("VistaWayland.qml" if wayland else "VistaX11.qml"))))
    if not motor.rootObjects():
        return 1

    def reposo():
        # con el explorador abierto se queda, para que el espacio responda al momento
        if not motor_vista.visible and time.time() - motor_vista.uso > REPOSO and not any(
                n.startswith("org.kde.dolphin") for n in bus.interface().registeredServiceNames().value()):
            app.quit()
    reloj = QTimer(app, interval=60_000, timeout=reposo)
    reloj.start()
    if primeros:
        QTimer.singleShot(0, lambda: motor_vista.ver(list(primeros)))
    return app.exec()


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if args[0] == "servicio":
        return servicio()
    if args[0] == "cerrar":
        metodo, dato = "Cerrar", []
    else:
        archivos = [str(Path(a).absolute()) for a in args]
        metodo, dato = "Alternar", ["s", json.dumps({"archivos": archivos})]
    r = subprocess.run(["busctl", "--user", "call", SERVICIO, OBJETO, INTERFAZ, metodo, *dato],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if r.returncode and args[0] != "cerrar":
        return servicio(archivos)       # sin instalar el arranque por D-Bus
    return 0


if __name__ == "__main__":
    sys.exit(main())
