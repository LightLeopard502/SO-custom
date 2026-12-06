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

HOME = Path.home()
NULO = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL, "start_new_session": True}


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
    else:
        ruta.write_text(contenido or "")
    if abrir_luego:
        lanzar("xdg-open", str(ruta))
    return f"Archivo «{ruta.name}» creado en {bonito(base)}", ruta


def crear_carpeta(donde, nombre, abrir_luego=False):
    base = resolver_carpeta(donde)
    nombre = nombre_dicho(nombre) or "Carpeta nueva"
    ruta = base / nombre
    if ruta.is_dir():
        if abrir_luego:
            lanzar("xdg-open", str(ruta))
        return f"La carpeta «{nombre}» ya estaba en {bonito(base)}", ruta
    ruta = libre(ruta)
    ruta.mkdir(parents=True)
    if abrir_luego:
        lanzar("xdg-open", str(ruta))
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
    o = Path(os.path.expanduser(str(origen)))
    if not o.exists():
        hallados = buscar_archivos(str(origen), maximo=1, carpetas=True)
        if not hallados:
            raise RuntimeError(f"No encuentro «{origen}»")
        o = hallados[0]
    base = resolver_carpeta(destino) if destino else o.parent
    base.mkdir(parents=True, exist_ok=True)
    nombre = nombre_dicho(nuevo_nombre) if nuevo_nombre else o.name
    if nuevo_nombre and o.suffix and not Path(nombre).suffix:
        nombre += o.suffix                       # «renombra notas.txt a ideas» → ideas.txt
    final = libre(base / nombre)
    shutil.move(str(o), str(final))
    if nuevo_nombre and not destino:
        return f"«{o.name}» ahora se llama «{final.name}»", final
    return f"«{final.name}» movido a {bonito(base)}", final


def a_papelera(ruta):
    r = subprocess.run(["gio", "trash", str(ruta)], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip() or "No se ha podido mover a la papelera")
    return f"«{Path(ruta).name}» a la papelera"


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
