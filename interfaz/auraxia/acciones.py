#!/usr/bin/env python3
"""Acciones del PC que Auraxia sabe hacer sola, sin depender de que la IA acierte el comando.

Las usan las órdenes por voz (dictado/ordenes.py, al momento y sin IA) y el control del PC
(control.py, como «herramientas» de la IA local). Así «crea un archivo en Descargas que se llame x»,
«cierra Spotify» o «recuérdame en 10 minutos sacar la ropa» funcionan siempre igual.

  python3 acciones.py apps spotify        prueba: qué app abriría y con qué nota
"""
import difflib
import os
import re
import shlex
import shutil
import subprocess
import tempfile
import time
import unicodedata
from pathlib import Path

try:
    import memoria                      # lo que Auraxia acaba de hacer (para «ábrelo», «el archivo que acabas de crear»)
except ImportError:                     # pragma: no cover
    memoria = None
HOME = Path.home()
NULO = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL, "start_new_session": True}


def anotar(tipo, texto, **datos):
    if memoria is not None:
        try:
            memoria.anotar(tipo, texto, **datos)
        except Exception:
            pass


def sin_acentos(t):
    return "".join(c for c in unicodedata.normalize("NFD", (t or "").lower()) if unicodedata.category(c) != "Mn")


def lanzar(*cmd):
    try:
        subprocess.Popen(cmd, **NULO)
        return True
    except OSError:
        return False


def sh(*cmd, t=8):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=t).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


# ------------------------------------------------------------------------------------ carpetas
_XDG = {"descargas": "DOWNLOAD", "documentos": "DOCUMENTS", "escritorio": "DESKTOP", "imagenes": "PICTURES",
        "musica": "MUSIC", "videos": "VIDEOS", "plantillas": "TEMPLATES", "publico": "PUBLICSHARE"}
_NOMBRES = {"descargas": "Descargas", "descarga": "Descargas", "downloads": "Descargas",
            "documentos": "Documentos", "documents": "Documentos", "escritorio": "Escritorio", "desktop": "Escritorio",
            "imagenes": "Imágenes", "fotos": "Imágenes", "imagen": "Imágenes", "musica": "Música", "videos": "Vídeos",
            "video": "Vídeos", "proyectos": "Proyectos", "plantillas": "Plantillas",
            "personal": "", "carpeta personal": "", "inicio": "", "home": "", "casa": ""}
PALABRAS_CARPETA = sorted(_NOMBRES, key=len, reverse=True)


def carpeta(nombre):
    """«descargas» → /home/jose/Descargas (la de verdad, aunque esté en inglés). None si no es una conocida."""
    n = sin_acentos(nombre).strip()
    n = re.sub(r"^(la |el |mis? |carpeta (de )?)+", "", n).strip()
    if n not in _NOMBRES:
        return None
    clave = sin_acentos(_NOMBRES[n])
    if clave in _XDG and shutil.which("xdg-user-dir"):
        r = sh("xdg-user-dir", _XDG[clave], t=2)
        if r and Path(r).is_dir() and Path(r) != HOME:
            return Path(r)
    p = HOME / _NOMBRES[n]
    if _NOMBRES[n] and not p.exists():
        for alt in HOME.iterdir() if HOME.is_dir() else []:          # «Imagenes», «Downloads»...
            if alt.is_dir() and sin_acentos(alt.name) == clave:
                return alt
    return p


def resolver_carpeta(donde):
    """«Descargas» → la de verdad; «Clientes» → la carpeta Clientes que ya exista (p. ej. Documentos/Clientes);
    «Documentos/Clientes» → esa ruta; una ruta absoluta o con ~ → tal cual."""
    if isinstance(donde, Path):
        return donde
    d = (donde or "").strip()
    if not d:
        return HOME / "Escritorio"
    c = carpeta(d)
    if c is not None:
        return c
    p = Path(os.path.expanduser(d))
    if p.is_absolute():
        return p
    primera, _, resto = d.replace("\\", "/").partition("/")
    c = carpeta(primera)
    if c is not None and resto:
        return c / resto
    if (HOME / d).is_dir():
        return HOME / d
    hallados = [h for h in buscar_archivos(d, maximo=3, carpetas=True) if h.is_dir()]
    return hallados[0] if hallados else HOME / d


def bonito(ruta):
    """/home/jose/Descargas/x.txt → «Descargas»; /home/jose → «tu carpeta personal»"""
    ruta = Path(ruta)
    try:
        rel = ruta.relative_to(HOME)
    except ValueError:
        return str(ruta)
    return str(rel) if str(rel) != "." else "tu carpeta personal"


# ------------------------------------------------------------------------------------ nombres dichos
EXT_DICHAS = {"texto": "txt", "txt": "txt", "te equis te": "txt", "word": "docx", "doc": "docx", "docx": "docx",
              "excel": "xlsx", "xlsx": "xlsx", "pdf": "pdf", "pe de efe": "pdf", "python": "py", "py": "py",
              "pi": "py", "html": "html", "hache te eme ele": "html", "css": "css", "js": "js", "javascript": "js",
              "json": "json", "markdown": "md", "md": "md", "csv": "csv", "odt": "odt", "ods": "ods",
              "sh": "sh", "jpg": "jpg", "png": "png", "zip": "zip", "mp3": "mp3", "mp4": "mp4"}


def nombre_dicho(texto):
    """«notas de clase punto txt» → «notas de clase.txt»; quita comillas y lo que no vale en un nombre."""
    t = (texto or "").strip().strip("«»\"'“”.,;: ")
    t = re.sub(r"\s+(?:punto|\.)\s*([a-zA-Z0-9]{1,5}|[a-z ]{2,18}?)\s*$",
               lambda m: "." + EXT_DICHAS.get(sin_acentos(m.group(1)).strip(), m.group(1).strip().replace(" ", "")), t)
    t = re.sub(r"\s*\.\s*([A-Za-z0-9]{1,5})$", r".\1", t)
    t = t.replace("/", "-").replace("\\", "-").replace("\0", "")
    t = re.sub(r"\s+", " ", t).strip()
    return t[:120] or None


def libre(ruta):
    """Si ya existe «x.txt», devuelve «x (2).txt» (nunca se pisa nada)."""
    ruta = Path(ruta)
    if not ruta.exists():
        return ruta
    base, ext = (ruta.stem, ruta.suffix) if ruta.suffix else (ruta.name, "")
    for i in range(2, 200):
        p = ruta.with_name(f"{base} ({i}){ext}")
        if not p.exists():
            return p
    return ruta.with_name(f"{base} {int(time.time())}{ext}")


# ------------------------------------------------------------------------------------ archivos
def _ofimatica(ruta, ext):
    """Crea un .docx/.xlsx/.odt/.ods vacío pero válido con LibreOffice (tarda ~2 s)."""
    soffice = shutil.which("soffice") or shutil.which("libreoffice")
    if not soffice:
        return False
    with tempfile.TemporaryDirectory() as tmp:
        origen = Path(tmp) / (ruta.stem + (".csv" if ext in ("xlsx", "ods", "xls") else ".txt"))
        origen.write_text("")
        filtro = {"docx": "docx:MS Word 2007 XML", "odt": "odt", "xlsx": "xlsx:Calc MS Excel 2007 XML", "ods": "ods"}[ext]
        try:
            subprocess.run([soffice, "--headless", "--convert-to", filtro, "--outdir", tmp, str(origen)],
                           capture_output=True, timeout=60)
        except (OSError, subprocess.SubprocessError):
            return False
        hecho = Path(tmp) / (ruta.stem + "." + ext)
        if hecho.exists():
            shutil.move(str(hecho), str(ruta))
            return True
    return False


def crear_archivo(donde, nombre, contenido="", abrir_luego=False):
    """Crea un archivo nuevo (nunca pisa uno que ya exista). Devuelve (texto para la isla, ruta)."""
    base = resolver_carpeta(donde)
    base.mkdir(parents=True, exist_ok=True)
    nombre = nombre_dicho(nombre) or "Sin título.txt"
    ruta = libre(base / nombre)
    ext = ruta.suffix.lower().lstrip(".")
    if ext in ("docx", "odt", "xlsx", "ods") and not contenido:
        if not _ofimatica(ruta, ext):
            ruta.touch()
    elif ext in ("docx", "xlsx") and contenido:          # un Word/Excel de verdad, con el texto dentro
        ruta.touch()
        try:
            (_escribir_docx if ext == "docx" else _escribir_xlsx)(ruta, contenido, True)
        except RuntimeError:
            ruta.write_text(contenido)
    else:
        ruta.write_text(contenido or "")
    if abrir_luego:
        lanzar("xdg-open", str(ruta))
    anotar("archivo_creado", f"Archivo «{ruta.name}» creado en {bonito(base)}", ruta=ruta)
    return f"Archivo «{ruta.name}» creado en {bonito(base)}", ruta


def crear_carpeta(donde, nombre, abrir_luego=False):
    base = resolver_carpeta(donde)
    nombre = nombre_dicho(nombre) or "Carpeta nueva"
    ruta = base / nombre
    if ruta.is_dir():
        if abrir_luego:
            lanzar("xdg-open", str(ruta))
        anotar("carpeta_creada", f"Carpeta «{nombre}» (ya existía) en {bonito(base)}", ruta=ruta)
        return f"La carpeta «{nombre}» ya estaba en {bonito(base)}", ruta
    ruta = libre(ruta)
    ruta.mkdir(parents=True)
    if abrir_luego:
        lanzar("xdg-open", str(ruta))
    anotar("carpeta_creada", f"Carpeta «{ruta.name}» creada en {bonito(base)}", ruta=ruta)
    return f"Carpeta «{ruta.name}» creada en {bonito(base)}", ruta


OCULTAS = {".cache", ".local", ".config", ".var", ".mozilla", "node_modules", "__pycache__", ".git", "snap",
           ".steam", ".npm", ".cargo", ".rustup", "venv", ".venv", ".ollama", "SO-custom"}


def buscar_archivos(nombre, donde=None, maximo=8, carpetas=False):
    """Archivos cuyo nombre se parece a lo dicho, los más nuevos primero. Mira hasta 5 niveles."""
    base = donde if isinstance(donde, Path) else (resolver_carpeta(donde) if donde else None) or HOME
    buscado = sin_acentos(nombre_dicho(nombre) or "")
    if not buscado:                    # sin nombre: lo que hay en esa carpeta, lo más nuevo primero
        try:
            todo = [p for p in base.iterdir() if not p.name.startswith(".")]
        except OSError:
            return []
        return sorted(todo, key=lambda p: -p.stat().st_mtime)[:max(maximo, 30)]
    sep = lambda x: re.sub(r"[\s_.\-]+", " ", x).strip()
    sin_ext = sep(re.sub(r"\.[a-z0-9]{1,5}$", "", buscado))
    palabras = sin_ext.split()
    hallados = []
    limite = time.time() + 3
    for raiz, dirs, archivos in os.walk(base):
        prof = len(Path(raiz).relative_to(base).parts)
        dirs[:] = [d for d in dirs if not d.startswith(".") and d not in OCULTAS] if prof < 5 else []
        for n in (dirs if carpetas else []) + archivos:
            s = sin_acentos(n)
            s_sin = sep(re.sub(r"\.[a-z0-9]{1,5}$", "", s))
            if s == buscado or s_sin == sin_ext:
                nota = 3
            elif sin_ext in s_sin or (len(palabras) > 1 and all(p in s_sin for p in palabras)):
                nota = 2
            elif difflib.SequenceMatcher(None, s_sin, sin_ext).ratio() >= 0.8:
                nota = 1
            else:
                continue
            p = Path(raiz) / n
            try:
                hallados.append((nota, p.stat().st_mtime, p))
            except OSError:
                pass
        if time.time() > limite:
            break
    hallados.sort(key=lambda x: (-x[0], -x[1]))
    return [p for _, _, p in hallados[:maximo]]


def ultimo_de(donde="descargas"):
    base = carpeta(donde) or HOME / "Descargas"
    try:
        archivos = [p for p in base.iterdir() if p.is_file() and not p.name.startswith(".")
                    and not p.name.endswith((".part", ".crdownload"))]
    except OSError:
        return None
    return max(archivos, key=lambda p: p.stat().st_mtime) if archivos else None


def mover(origen, destino=None, nuevo_nombre=None):
    """Mueve y/o cambia el nombre de un archivo o carpeta. Nunca pisa nada (si existe, «x (2)»).
    destino: carpeta («Documentos», «Documentos/Clientes», ruta) o None para dejarlo donde está."""
    o = origen if isinstance(origen, Path) and origen.exists() else ruta_de(origen)
    if o is None or not o.exists():
        raise RuntimeError(f"No encuentro «{origen}»")
    base = resolver_carpeta(destino) if destino else o.parent
    base.mkdir(parents=True, exist_ok=True)
    nombre = nombre_dicho(nuevo_nombre) if nuevo_nombre else o.name
    if nuevo_nombre and o.suffix and not Path(nombre).suffix:
        nombre += o.suffix                       # «renombra notas.txt a ideas» → ideas.txt
    final = libre(base / nombre)
    shutil.move(str(o), str(final))
    if nuevo_nombre and not destino:
        anotar("movido", f"«{o.name}» renombrado a «{final.name}»", ruta=final, antes=o)
        return f"«{o.name}» ahora se llama «{final.name}»", final
    anotar("movido", f"«{final.name}» movido a {bonito(base)}", ruta=final, antes=o)
    return f"«{final.name}» movido a {bonito(base)}", final


NO_BORRO = ("Borrar no lo hago yo: por seguridad, Auraxia no elimina nada. "
            "Si quieres quitarlo, mándalo tú a la papelera desde el explorador (tecla Supr).")


def a_papelera(ruta):
    """Auraxia NO borra nada (decisión del usuario): solo lo explica."""
    raise RuntimeError(NO_BORRO)


# ------------------------------------------------------------------------------------ terminal a la vista
INTERACTIVOS = re.compile(r"^\s*(sudo\s+)?(htop|btop|top|nano|vim?|nvim|less|more|man|ssh|python3?|node|mc|ranger|"
                          r"watch|tail\s+-f|journalctl\s+-f|ollama\s+run|mysql|psql|docker\s+(exec|attach|run\s+-it))\b")


def terminal(comando, carpeta_=None):
    """Abre Konsole, ejecuta el comando a la vista y deja la ventana abierta. Devuelve lo que ha salido
    (espera hasta 8 s); con programas interactivos (htop, nano, ssh…) no se recoge la salida."""
    donde = resolver_carpeta(carpeta_) if carpeta_ else HOME
    term = shutil.which("konsole") or shutil.which("x-terminal-emulator")
    if not term:
        raise RuntimeError("No hay terminal instalada")
    if INTERACTIVOS.match(comando):
        dentro = f"{comando}; exec bash"
        sal = None
    else:
        sal = Path(tempfile.mkstemp(prefix="aurora-terminal-", suffix=".txt")[1])
        dentro = (f"echo -e '\\e[2m$ '{shlex.quote(comando)}'\\e[0m'; {{ {comando} ; }} 2>&1 | tee {shlex.quote(str(sal))}; "
                  f"echo '__AURORA_FIN__' >> {shlex.quote(str(sal))}; exec bash")
    anotar("terminal", f"Terminal abierta con: {comando}", carpeta=str(donde))
    if os.path.basename(term) == "konsole":
        lanzar(term, "--workdir", str(donde), "-e", "bash", "-lc", dentro)
    else:
        lanzar(term, "-e", "bash", "-lc", dentro)
    if sal is None:
        return ""
    fin = time.time() + 8
    texto = ""
    while time.time() < fin:
        time.sleep(0.25)
        try:
            texto = sal.read_text(errors="ignore")
        except OSError:
            texto = ""
        if "__AURORA_FIN__" in texto:
            break
    try:
        sal.unlink()
    except OSError:
        pass
    texto = texto.replace("__AURORA_FIN__", "").strip()
    return texto[:3000] + ("\n[...]" if len(texto) > 3000 else "") if texto else "(sigue funcionando en la terminal)"


# ------------------------------------------------------------------------------------ apps
_UTILIDADES = re.compile(r"^aurora-(ordenes|dictado|oyente|oyente-alternar|apps-inicio|modo-restaurar|atajos|exe|"
                         r"pegar-movil|isla)\.desktop$")


def _leer_desktop(f):
    try:
        txt = f.read_text(errors="ignore")
    except OSError:
        return None
    if "[Desktop Entry]" not in txt:
        return None
    cab = txt.split("[Desktop Action", 1)[0]
    if re.search(r"^(NoDisplay|Hidden)=true", cab, re.M) or re.search(r"^Type=(?!Application)", cab, re.M):
        return None

    def campo(*claves):
        for k in claves:
            m = re.search(rf"^{re.escape(k)}=(.*)$", cab, re.M)
            if m and m.group(1).strip():
                return m.group(1).strip()
        return ""
    return {"archivo": f, "nombre": campo("Name[es]", "Name[es_ES]", "Name"), "nombre_en": campo("Name"),
            "generico": campo("GenericName[es]", "GenericName"),
            "claves": campo("Keywords[es]", "Keywords") + ";" + campo("Keywords"),
            "exec": campo("Exec"), "icono": campo("Icon")}


def apps():
    dirs = [HOME / ".local/share/applications", Path("/usr/local/share/applications"), Path("/usr/share/applications"),
            HOME / ".local/share/flatpak/exports/share/applications", Path("/var/lib/flatpak/exports/share/applications"),
            Path("/var/lib/snapd/desktop/applications")]
    vistas = {}
    for d in dirs:
        for f in sorted(d.glob("*.desktop")) if d.is_dir() else []:
            if f.name in vistas:
                continue
            info = _leer_desktop(f)
            if info:
                vistas[f.name] = info
    return vistas


def _compacto(t):
    return re.sub(r"[^a-z0-9]", "", sin_acentos(t))


def nota_app(buscado, info):
    """0-100: cuánto se parece lo dicho («espotifai», «whats app», «el vs code») a esta app."""
    b = _compacto(buscado)
    if not b:
        return 0
    nombres = [n for n in (info["nombre"], info["nombre_en"]) if n]
    mejor = 0
    for n in nombres:
        c = _compacto(n)
        if not c:
            continue
        if c == b:
            mejor = max(mejor, 100)
        elif (len(b) >= 3 and c.startswith(b)) or (len(c) >= 4 and b.startswith(c)):
            mejor = max(mejor, 85)
        elif len(b) >= 4 and b in c:
            mejor = max(mejor, 75)
        primera = _compacto(n.split()[0]) if n.split() else ""
        for cand in {c, primera}:
            r = difflib.SequenceMatcher(None, cand, b).ratio()
            if r >= 0.75 and len(b) >= 4:
                mejor = max(mejor, int(50 + r * 30))
    archivo = _compacto(info["archivo"].stem)
    if len(b) >= 4 and b in archivo:                      # com.spotify.Client, org.kde.dolphin
        mejor = max(mejor, 70)
    if mejor < 60 and info["generico"]:
        g = sin_acentos(info["generico"])
        if sin_acentos(buscado).strip() and re.search(rf"\b{re.escape(sin_acentos(buscado).strip())}\b", g):
            mejor = max(mejor, 50)
    if mejor < 50:
        palabras = [_compacto(k) for k in info["claves"].split(";") if k.strip()]
        if b in palabras:
            mejor = max(mejor, 40)
    if mejor and _UTILIDADES.match(info["archivo"].name):
        mejor -= 30                       # «Órdenes por voz» tiene «spotify» entre sus palabras: nunca gana a Spotify
    return mejor


# cómo se dicen (o cómo las escribe Whisper) → cómo se llaman de verdad
ALIAS = {"guasap": "whatsapp", "wasap": "whatsapp", "wasa": "whatsapp", "whatsap": "whatsapp", "watsap": "whatsapp",
         "espotify": "spotify", "spoti": "spotify", "vscode": "visual studio code", "vs code": "visual studio code",
         "bs code": "visual studio code", "visual": "visual studio code", "visual code": "visual studio code",
         "code": "visual studio code", "navegador": "google chrome", "crom": "google chrome", "cromo": "google chrome",
         "explorador de archivos": "dolphin", "archivos": "dolphin", "explorador": "dolphin", "carpetas": "dolphin",
         "terminal": "konsole", "consola": "konsole", "calculadora": "kcalc", "editor de texto": "kate",
         "bloc de notas": "kate", "notas": "kate", "word": "libreoffice writer", "excel": "libreoffice calc",
         "powerpoint": "libreoffice impress", "power point": "libreoffice impress", "obs": "obs studio",
         "configuracion": "ajustes", "preferencias": "ajustes", "tienda": "discover", "tienda de aplicaciones": "discover",
         "monitor del sistema": "monitor del sistema", "administrador de tareas": "monitor del sistema",
         "gestor de tareas": "monitor del sistema", "capturas": "spectacle", "visor de fotos": "gwenview",
         "fotos": "gwenview", "reproductor de video": "vlc", "contrasenas": "contraseñas"}


def buscar_app(que, minimo=40):
    """(info de la app que mejor encaja, nota) o (None, 0)."""
    q = re.sub(r"^(la |el |app |aplicacion |programa )+", "", sin_acentos(que).strip())
    if q in ALIAS:
        info, nota = buscar_app(ALIAS[q], minimo)
        if info:
            return info, max(nota, 90)
    mejor, nota = None, 0
    for info in apps().values():
        n = nota_app(que, info)
        if n > nota:
            mejor, nota = info, n
    return (mejor, nota) if nota >= minimo else (None, 0)


def abrir_app(info):
    anotar("app_abierta", f"App {info['nombre']} abierta", app=info["nombre"])
    f = str(info["archivo"])
    for lanz in ("gtk-launch", "kioclient6", "kioclient", "gio"):
        exe = shutil.which(lanz)
        if not exe:
            continue
        if lanz == "gtk-launch":
            return lanzar(exe, info["archivo"].stem)
        if lanz == "gio":
            return lanzar(exe, "launch", f)
        return lanzar(exe, "exec", f)
    return False


# ------------------------------------------------------------------------------------ ventanas (KWin)
def kwin_js(js):
    """Ejecuta un script de KWin de un solo uso (cerrar, minimizar, maximizar ventanas...)."""
    qdbus = shutil.which("qdbus6") or shutil.which("qdbus")
    if not qdbus:
        return False
    with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as f:
        f.write(js)
        ruta = f.name
    nombre = f"aurora-auraxia-{os.getpid()}-{int(time.time() * 1000)}"
    try:
        n = sh(qdbus, "org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting.loadScript", ruta, nombre, t=4)
        if not n.lstrip("-").isdigit() or int(n) < 0:
            return False
        for obj in (f"/Scripting/Script{n}", f"/{n}"):
            if subprocess.run([qdbus, "org.kde.KWin", obj, "org.kde.kwin.Script.run"], capture_output=True,
                              timeout=4).returncode == 0:
                break
        time.sleep(0.3)
        sh(qdbus, "org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting.unloadScript", nombre, t=4)
        return True
    finally:
        try:
            os.unlink(ruta)
        except OSError:
            pass


def _js_texto(t):
    return "'" + re.sub(r"[^a-z0-9._ -]", "", sin_acentos(t)) + "'"


def ventana(accion, app=None):
    """accion: cerrar | minimizar | maximizar | completa | traer. app=None → la ventana activa."""
    hacer = {"cerrar": "w.closeWindow();", "minimizar": "w.minimized = true;",
             "maximizar": "w.setMaximize(true, true);", "restaurar": "w.setMaximize(false, false); w.minimized = false;",
             "completa": "w.fullScreen = !w.fullScreen;",
             "traer": "w.minimized = false; workspace.activeWindow = w;"}[accion]
    if app is None:
        js = f"var w = workspace.activeWindow; if (w && w.normalWindow) {{ {hacer} }}"
        return kwin_js(js)
    claves = {_compacto(app)}
    info, nota = buscar_app(app, minimo=60)
    if info:
        claves |= {_compacto(info["nombre"]), _compacto(info["archivo"].stem)}
        m = re.search(r"(?:^|\s)(?:flatpak run\s+(?:\S+\s+)*)?([\w.-]+)", info["exec"] or "")
        if m:
            claves.add(_compacto(Path(m.group(1)).name))
    claves = [c for c in claves if len(c) >= 3]
    lista = ", ".join(f"'{c}'" for c in claves)
    js = (f"var claves = [{lista}]; var n = 0;"
          "var ws = workspace.windowList ? workspace.windowList() : workspace.clientList();"
          "for (var i = 0; i < ws.length; i++) { var w = ws[i]; if (!w.normalWindow) continue;"
          " var t = (String(w.resourceClass) + String(w.resourceName) + String(w.desktopFileName) + String(w.caption))"
          ".toLowerCase().replace(/[^a-z0-9]/g, '');"
          " for (var j = 0; j < claves.length; j++) { if (t.indexOf(claves[j]) >= 0) { " + hacer + " n++; break; } } }")
    return kwin_js(js)


def app_abierta(app):
    """¿Hay un proceso de esa app? (para decir «Spotify no estaba abierto»)"""
    info, _ = buscar_app(app, minimo=60)
    nombres = {_compacto(app)}
    if info:
        nombres.add(_compacto(info["nombre"]))
        nombres.add(_compacto(info["archivo"].stem.split(".")[-2] if info["archivo"].stem.count(".") >= 2
                              else info["archivo"].stem))
    procesos = _compacto(sh("ps", "-eo", "args", t=3))
    return any(n and len(n) >= 3 and n in procesos for n in nombres)


# ------------------------------------------------------------------------------------ avisos y recordatorios
def aviso_isla(titulo, texto):
    lanzar("aurora-isla", "aviso", titulo, texto)


def recordatorio(segundos, texto):
    """Aviso en la isla (y notificación) dentro de N segundos, aunque cierres todo."""
    texto = (texto or "¡Tiempo!").strip()[:120]
    segundos = max(5, int(segundos))
    cmd = ["systemd-run", "--user", "--collect", f"--on-active={segundos}s", "--unit",
           f"aurora-recordatorio-{int(time.time())}", "sh", "-c",
           f"aurora-isla aviso {shlex.quote('Recordatorio')} {shlex.quote(texto)}; "
           f"notify-send -a Auraxia -i auraxia {shlex.quote('Recordatorio')} {shlex.quote(texto)}; "
           "pw-play /usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga 2>/dev/null || true"]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError("No he podido poner el recordatorio")
    anotar("recordatorio", f"Recordatorio dentro de {segundos // 60} min: {texto}")
    return True


def duracion_dicha(t):
    """«10 minutos», «una hora y media», «media hora», «30 segundos» → segundos (o None)."""
    t = sin_acentos(t)
    nums = {"un": 1, "una": 1, "uno": 1, "dos": 2, "tres": 3, "cuatro": 4, "cinco": 5, "seis": 6, "siete": 7,
            "ocho": 8, "nueve": 9, "diez": 10, "once": 11, "doce": 12, "quince": 15, "veinte": 20,
            "veinticinco": 25, "treinta": 30, "cuarenta": 40, "cuarenta y cinco": 45, "cincuenta": 50, "noventa": 90}
    if re.search(r"\bmedia hora\b", t):
        return 1800
    if re.search(r"\bcuarto de hora\b", t):
        return 900
    total = 0
    for m in re.finditer(r"(\d+(?:[.,]\d+)?|" + "|".join(sorted(nums, key=len, reverse=True)) +
                         r")\s*(horas?|h|minutos?|min|segundos?|seg|s)\b", t):
        n = m.group(1)
        n = float(n.replace(",", ".")) if n[0].isdigit() else nums[n]
        u = m.group(2)
        total += n * (3600 if u.startswith("h") else 60 if u.startswith("m") else 1)
    if total and re.search(r"\bhoras? y media\b", t):
        total += 1800
    return int(total) or None



# ------------------------------------------------------------------------------------ dentro de los archivos
COPIAS = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "aurora" / "auraxia" / "copias"


def ruta_de(que):
    """Ruta exacta de lo dicho: una ruta, «el archivo que acabas de crear»/«eso» (memoria) o un nombre a buscar."""
    q = str(que or "").strip().strip('"\'«»')
    if q:
        p = Path(os.path.expanduser(q))
        if p.is_absolute() and p.exists():
            return p
        if p.is_absolute() and not p.exists() and len(p.parts) > 2:
            hallados = buscar_archivos(p.name, maximo=1, carpetas=True)
            if hallados:
                return hallados[0]
    if memoria is not None and (not q or memoria.tiene_referencia(q) or
                                re.fullmatch(r"(?:eso|esto|el|ella|lo|la|ultimo|anterior)", sin_acentos(q))):
        ev = memoria.que_referencia(q)
        if ev:
            return Path(ev["ruta"])
    if q:
        primero, _, resto = q.replace("\\", "/").rpartition("/")
        if primero:
            p = resolver_carpeta(primero) / resto
            if p.exists():
                return p
        hallados = buscar_archivos(q, maximo=1, carpetas=True)
        if hallados:
            return hallados[0]
    return None


def _copia_seguridad(ruta):
    """Antes de cambiar lo que pone un archivo, guarda cómo estaba (nada se pierde)."""
    try:
        COPIAS.mkdir(parents=True, exist_ok=True)
        dest = COPIAS / f"{time.strftime('%Y%m%d-%H%M%S')}-{ruta.name}"
        shutil.copy2(ruta, dest)
        viejas = sorted(COPIAS.iterdir(), key=lambda p: p.stat().st_mtime)
        for v in viejas[:-200]:               # solo las copias de Auraxia, nunca archivos del usuario
            v.unlink()
        return dest
    except OSError:
        return None


def escribir_en_archivo(que, texto, modo="anadir"):
    """Escribe texto DENTRO de un archivo que ya existe (txt, md, py, docx, xlsx…).
    modo: «anadir» (al final, por defecto) o «reemplazar» (cambia todo; antes guarda una copia)."""
    ruta = ruta_de(que)
    if ruta is None or not ruta.exists():
        raise RuntimeError(f"No encuentro el archivo «{que}»")
    if ruta.is_dir():
        raise RuntimeError(f"«{ruta.name}» es una carpeta, no un archivo")
    texto = str(texto or "")
    reemplazar = sin_acentos(modo).startswith(("reempl", "sustit", "cambi", "sobre"))
    ext = ruta.suffix.lower()
    if ruta.stat().st_size and reemplazar:
        _copia_seguridad(ruta)
    if ext == ".docx":
        _escribir_docx(ruta, texto, reemplazar)
    elif ext == ".xlsx":
        _escribir_xlsx(ruta, texto, reemplazar)
    elif ext in (".pdf", ".odt", ".ods", ".pptx", ".png", ".jpg", ".jpeg", ".zip", ".mp3", ".mp4"):
        raise RuntimeError(f"No sé escribir dentro de un {ext}: ábrelo y escribo en la app")
    else:
        previo = "" if reemplazar else ruta.read_text(errors="ignore")
        sep = "\n" if previo and not previo.endswith("\n") else ""
        ruta.write_text(previo + sep + texto + ("" if texto.endswith("\n") else "\n"))
    que_hizo = "cambiado el contenido de" if reemplazar else "escrito en"
    anotar("escrito", f"He {que_hizo} «{ruta.name}»: {texto[:80]}", ruta=ruta)
    return f"Escrito en «{ruta.name}»" if not reemplazar else f"Contenido de «{ruta.name}» cambiado", ruta


def _escribir_docx(ruta, texto, reemplazar):
    try:
        import docx                                   # python3-docx
    except ImportError:
        docx = None
    if docx is not None:
        try:
            doc = docx.Document(str(ruta)) if ruta.stat().st_size and not reemplazar else docx.Document()
        except Exception:
            doc = docx.Document()
        for linea in texto.split("\n"):
            doc.add_paragraph(linea)
        doc.save(str(ruta))
        return
    # sin python3-docx: con LibreOffice (pierde el formato que tuviera, que en uno nuevo no hay)
    soffice = shutil.which("soffice") or shutil.which("libreoffice")
    if not soffice:
        raise RuntimeError("Falta python3-docx para escribir en documentos de Word")
    with tempfile.TemporaryDirectory() as tmp:
        previo = ""
        if ruta.stat().st_size and not reemplazar:
            subprocess.run([soffice, "--headless", "--convert-to", "txt:Text", "--outdir", tmp, str(ruta)],
                           capture_output=True, timeout=60)
            t = Path(tmp) / (ruta.stem + ".txt")
            previo = t.read_text(errors="ignore") if t.exists() else ""
        f = Path(tmp) / (ruta.stem + ".txt")
        f.write_text((previo.rstrip("\n") + "\n" if previo.strip() else "") + texto)
        subprocess.run([soffice, "--headless", "--convert-to", "docx:MS Word 2007 XML", "--outdir", tmp, str(f)],
                       capture_output=True, timeout=60)
        hecho = Path(tmp) / (ruta.stem + ".docx")
        if not hecho.exists():
            raise RuntimeError("LibreOffice no ha podido guardar el documento")
        shutil.move(str(hecho), str(ruta))


def _escribir_xlsx(ruta, texto, reemplazar):
    try:
        import openpyxl                               # python3-openpyxl
    except ImportError:
        raise RuntimeError("Falta python3-openpyxl para escribir en hojas de Excel")
    try:
        libro = openpyxl.load_workbook(str(ruta)) if ruta.stat().st_size and not reemplazar else openpyxl.Workbook()
    except Exception:
        libro = openpyxl.Workbook()
    hoja = libro.active
    if reemplazar:
        hoja.delete_rows(1, hoja.max_row)
    vacia = hoja.max_row == 1 and all(c.value is None for c in hoja[1])
    for i, linea in enumerate(l for l in texto.split("\n") if l.strip()):
        celdas = [c.strip() for c in re.split(r"\t|;|\s*,\s*|\s*\|\s*", linea)]
        celdas = [float(c.replace(",", ".")) if re.fullmatch(r"-?\d+(?:[.,]\d+)?", c) else c for c in celdas]
        if vacia and i == 0:
            for j, v in enumerate(celdas, 1):
                hoja.cell(row=1, column=j, value=v)
        else:
            hoja.append(celdas)
    libro.save(str(ruta))


def leer_archivo(que, maximo=6000):
    """Lo que pone un archivo (texto, código, docx, xlsx, pdf…). Devuelve (texto, ruta)."""
    ruta = ruta_de(que)
    if ruta is None or not ruta.exists():
        raise RuntimeError(f"No encuentro el archivo «{que}»")
    if ruta.is_dir():
        hijos = sorted(ruta.iterdir(), key=lambda p: p.name.lower())
        return "Carpeta con: " + ", ".join(p.name + ("/" if p.is_dir() else "") for p in hijos[:80]) or "(vacía)", ruta
    ext = ruta.suffix.lower()
    texto = ""
    if ext == ".docx":
        try:
            import docx
            texto = "\n".join(p.text for p in docx.Document(str(ruta)).paragraphs)
        except Exception:
            texto = ""
    elif ext == ".xlsx":
        try:
            import openpyxl
            hoja = openpyxl.load_workbook(str(ruta), read_only=True, data_only=True).active
            texto = "\n".join(" | ".join("" if v is None else str(v) for v in fila)
                              for fila in hoja.iter_rows(values_only=True))
        except Exception:
            texto = ""
    elif ext == ".pdf" and shutil.which("pdftotext"):
        texto = sh("pdftotext", "-l", "15", str(ruta), "-", t=20)
    else:
        try:
            datos = ruta.read_bytes()[:200000]
            if b"\0" in datos[:4000]:
                return f"«{ruta.name}» no es un archivo de texto ({ruta.stat().st_size // 1024} KB)", ruta
            texto = datos.decode("utf-8", errors="ignore")
        except OSError as e:
            raise RuntimeError(str(e))
    anotar("leido", f"He leído «{ruta.name}»", ruta=ruta)
    texto = texto.strip()
    if len(texto) > maximo:
        texto = texto[:maximo] + "\n[...]"
    return texto or "(está vacío)", ruta


def copiar(que, destino=None, nuevo_nombre=None):
    """Copia un archivo o carpeta (nunca pisa nada). Devuelve (texto, ruta de la copia)."""
    o = ruta_de(que)
    if o is None or not o.exists():
        raise RuntimeError(f"No encuentro «{que}»")
    base = resolver_carpeta(destino) if destino else o.parent
    base.mkdir(parents=True, exist_ok=True)
    nombre = nombre_dicho(nuevo_nombre) if nuevo_nombre else o.name
    if nuevo_nombre and o.suffix and not Path(nombre).suffix:
        nombre += o.suffix
    final = libre(base / nombre)
    if o.is_dir():
        shutil.copytree(o, final)
    else:
        shutil.copy2(o, final)
    anotar("copiado", f"Copia de «{o.name}» en {bonito(base)} como «{final.name}»", ruta=final, antes=o)
    return f"Copia de «{o.name}» en {bonito(base)}", final


def portapapeles(texto=None):
    """Sin texto: lo que hay copiado. Con texto: lo copia para pegarlo con Ctrl+V."""
    if texto is None:
        return sh("wl-paste", "--no-newline", t=3) or sh("xclip", "-o", "-selection", "clipboard", t=3)
    for cmd in (["wl-copy"], ["xclip", "-selection", "clipboard"]):
        if shutil.which(cmd[0]):
            try:
                subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                 start_new_session=True).communicate(texto.encode(), timeout=3)
                anotar("portapapeles", f"Copiado al portapapeles: {texto[:60]}")
                return "Copiado: ya puedes pegarlo con Ctrl+V"
            except (OSError, subprocess.SubprocessError):
                continue
    raise RuntimeError("No he podido usar el portapapeles")


def abrir_ruta(ruta):
    """Abre un archivo o carpeta con su app y lo apunta en la memoria."""
    ruta = Path(ruta)
    lanzar("xdg-open", str(ruta))
    anotar("abierto", f"Abierto «{ruta.name}»", ruta=ruta)
    return f"Abierto «{ruta.name}»"



# ------------------------------------------------------------------------------------ WhatsApp
def _escribir_mod():
    import importlib.util
    for d in (Path("/usr/local/share/aurora/dictado"), Path(__file__).resolve().parent.parent / "dictado"):
        f = d / "escribir.py"
        if f.exists():
            spec = importlib.util.spec_from_file_location("escribir", f)
            m = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(m)
            return m
    return None


def _confirmar_envios():
    """Ajuste «confirmar_envios» de Auraxia (por defecto sí: te enseña a quién y qué antes de enviar)."""
    try:
        import json
        c = json.loads((Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "auraxia" / "config.json").read_text())
        return bool(c.get("confirmar_envios", True))
    except Exception:
        return True


def _whatsapp_delante(esc, segundos):
    """Espera a que la ventana de WhatsApp esté delante (para no pulsar Intro en otra app)."""
    fin = time.time() + segundos
    while time.time() < fin:
        try:
            if "whatsapp" in (esc.clase_ventana_activa() or "").lower():
                return True
        except Exception:
            return False
        time.sleep(0.5)
    return False


def whatsapp(dicho, mensaje, confirmar=None):
    """Manda un WhatsApp. dicho = como lo dices tú («mamá», «Eric»); se busca el contacto que más se parece
    («AaMama», «Eric Hermano») entre los del móvil y lo aprendido. confirmar(pregunta, detalle) → bool.
    Devuelve el texto para la isla."""
    import urllib.parse
    import contactos
    mensaje = (mensaje or "").strip()
    if not mensaje:
        raise RuntimeError("¿Qué le pongo en el mensaje?")
    candidatos = [c for p, c in contactos.buscar(dicho)[:3]]
    preguntar = confirmar is not None and (_confirmar_envios() or len(candidatos) > 1 and contactos.elegir(dicho)[1])
    elegido = None
    if not candidatos:
        # no hay lista de contactos (móvil sin conectar): se busca en WhatsApp tal cual
        candidatos = [{"nombre": dicho.strip(), "telefonos": [], "whatsapp": True}]
    for i, c in enumerate(candidatos):
        if not preguntar:
            elegido = c
            break
        otros = [x["nombre"] for x in candidatos[i + 1:]]
        extra = f" (si no, te pregunto por {otros[0]})" if otros else ""
        if confirmar(f"¿Envío a {c['nombre']}: «{mensaje[:60]}»?{extra}", f"WhatsApp a {c['nombre']}"):
            elegido = c
            break
    if elegido is None:
        return "Vale, no he enviado nada"
    esc = _escribir_mod()
    if esc is None:
        raise RuntimeError("Falta el teclado virtual para enviar")
    nombre = elegido["nombre"]
    if elegido.get("telefonos"):
        url = (f"https://web.whatsapp.com/send?phone={elegido['telefonos'][0]}&text=" +
               urllib.parse.quote(mensaje))
        lanzar("aurora-whatsapp", url)
        if not _whatsapp_delante(esc, 25):
            raise RuntimeError("WhatsApp no se ha abierto a tiempo; el mensaje está escrito, pulsa Intro tú")
        time.sleep(7)                          # que cargue el chat con el mensaje ya escrito
        for _ in range(3):                     # Intro con la caja vacía no hace nada: así no se pierde si tarda
            if not _whatsapp_delante(esc, 2):
                break
            esc.pulsar("enter")
            time.sleep(2.5)
    else:
        abierto = app_abierta("WhatsApp")
        lanzar("aurora-whatsapp")
        if not _whatsapp_delante(esc, 25):
            raise RuntimeError("WhatsApp no se ha abierto a tiempo")
        time.sleep(1.5 if abierto else 9)
        esc.pulsar("ctrl+alt+n")              # «Nuevo chat»: buscar contacto
        time.sleep(1.2)
        esc.escribir(nombre)
        time.sleep(2)
        esc.pulsar("enter")
        time.sleep(1.5)
        if not _whatsapp_delante(esc, 2):
            raise RuntimeError("WhatsApp ya no está delante: no envío nada")
        esc.escribir(mensaje)
        time.sleep(0.6)
        esc.pulsar("enter")
    if contactos._compacto(dicho) != contactos._compacto(nombre):
        contactos.aprender_alias(dicho, nombre)    # la próxima vez «mamá» ya es «AaMama» sin dudar
    anotar("mensaje", f"WhatsApp a {nombre}: {mensaje[:80]}", contacto=nombre)
    return f"WhatsApp enviado a {nombre}"


# ------------------------------------------------------------------------------------ ajustes
PAGINAS = {"wifi": "wifi", "wi fi": "wifi", "internet": "red", "red": "red", "bluetooth": "bluetooth", "blutu": "bluetooth",
           "sonido": "sonido", "audio": "sonido", "volumen": "sonido", "pantalla": "pantalla", "monitor": "pantalla",
           "aspecto": "aspecto", "tema": "aspecto", "fondo": "fondo", "fondo de pantalla": "fondo", "dock": "dock",
           "barra": "dock", "isla": "isla", "auraxia": "auraxia", "teclado": "teclado", "atajos": "teclado",
           "raton": "raton", "notificaciones": "notificaciones", "energia": "energia", "bateria": "energia",
           "usuarios": "usuarios", "cuenta": "usuarios", "contrasena": "usuarios", "fecha": "hora", "hora": "hora",
           "impresoras": "impresoras", "impresora": "impresoras", "privacidad": "privacidad", "modos": "modos",
           "movil": "movil", "servidores": "servidores", "vps": "servidores", "actualizaciones": "actualizaciones",
           "general": "general"}


def abrir_ajustes(que=""):
    q = re.sub(r"^(de |del |de la |de los |la |el |los |las )+", "", sin_acentos(que).replace("-", "").strip())
    pagina = PAGINAS.get(q, "") or next((v for k, v in PAGINAS.items() if re.search(rf"\b{k}\b", q)), "")
    return lanzar("aurora-ajustes", *([pagina] if pagina else [])), pagina


# ------------------------------------------------------------------------------------ cuentas
def calcular(t):
    """«cuánto es 25 por 4 más 3» → 103"""
    e = sin_acentos(t)
    e = re.sub(r"\b(cuanto|cuantos|es|son|calcula|dime|resultado de|el|la)\b", " ", e)
    for a, b in ((r"\bpor ciento de\b", "/100*"), (r"%\s*de\b", "/100*"), (r"\bmas\b", "+"), (r"\bmenos\b", "-"), (r"\b(por|multiplicado por|x)\b", "*"),
                 (r"\b(entre|dividido entre|dividido por|partido por)\b", "/"), (r"\belevado a\b", "**"),
                 (r"\bal cuadrado\b", "**2"), (r"(\d),(\d)", r"\1.\2"), (r"\bpor ciento de\b", "/100*"),
                 (r"%\s*de\b", "/100*")):
        e = re.sub(a, b, e)
    e = re.sub(r"\s+", "", e).replace("×", "*").replace("÷", "/")
    if not e or not re.fullmatch(r"[\d.+\-*/()]+", e) or not re.search(r"\d[+\-*/]", e) or "**" in e and len(e) > 12:
        return None
    try:
        r = eval(compile(e, "<cuenta>", "eval"), {"__builtins__": {}}, {})
    except Exception:
        return None
    if isinstance(r, float):
        r = round(r, 4)
        if r == int(r):
            r = int(r)
    return str(r).replace(".", ",")


if __name__ == "__main__":
    import sys
    a = sys.argv[1:]
    if a[:1] == ["apps"]:
        q = " ".join(a[1:])
        res = sorted(((nota_app(q, i), i["nombre"], i["archivo"].name) for i in apps().values()), reverse=True)[:8]
        for r in res:
            print(r)
    elif a[:1] == ["buscar"]:
        for p in buscar_archivos(" ".join(a[1:])):
            print(p)
