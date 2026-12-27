#!/usr/bin/env python3
"""Órdenes por voz para Auraxia (Super+Mayús+D, o empezando el dictado con «Auraxia, ...»).

Lo que dices se convierte en una acción en vez de escribirse:
  «abre Spotify», «siguiente canción», «pausa», «sube el volumen», «volumen al 40»,
  «brillo al 70», «modo oscuro», «abre YouTube», «busca recetas de pasta», «escribe hola qué tal»,
  «bloquea el PC», «apaga el ordenador» (esta te la pregunta antes)...

Las órdenes de siempre se entienden al momento, sin IA (reglas de abajo). Lo que no encaja se le pasa
a la IA local de Auraxia (control del PC, control.py), que hace los pasos y te pregunta antes de lo
peligroso. Lo que necesita tu permiso se pregunta SIEMPRE en la isla: «Sí» / «Cancelar» (o di «sí»).

  python3 ordenes.py "abre spotify"     prueba: dice qué haría, sin hacerlo
"""
import os
import re
import shutil
import subprocess
import sys
import time
import unicodedata
import urllib.parse
from pathlib import Path

DIR = Path(__file__).resolve().parent
NULO = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL, "start_new_session": True}

# Whisper escribe «Auraxia» de muchas formas: «Auraxia», «Aura Xia», «Aurasia», «Oye, Auraxia»...
PALABRA_CLAVE = re.compile(r"^\s*(?:oye|hey|eh|ey)?[\s,]*[aáo][uo]?r[aá]\s*[xsckjz]+h?[ií]a\b[\s,.:;!¡¿?-]*", re.I)

# Webs que se abren por su nombre («abre YouTube»)
WEBS = {
    "youtube": "https://www.youtube.com", "gmail": "https://mail.google.com", "correo": "https://mail.google.com",
    "google": "https://www.google.com", "github": "https://github.com", "drive": "https://drive.google.com",
    "google drive": "https://drive.google.com", "calendario": "https://calendar.google.com",
    "google calendar": "https://calendar.google.com", "maps": "https://maps.google.com",
    "google maps": "https://maps.google.com", "netflix": "https://www.netflix.com",
    "instagram": "https://www.instagram.com", "facebook": "https://www.facebook.com",
    "twitter": "https://x.com", "x": "https://x.com", "linkedin": "https://www.linkedin.com",
    "amazon": "https://www.amazon.es", "wikipedia": "https://es.wikipedia.org", "chatgpt": "https://chatgpt.com",
    "claude": "https://claude.ai", "twitch": "https://www.twitch.tv", "reddit": "https://www.reddit.com",
    "canva": "https://www.canva.com", "supabase": "https://supabase.com/dashboard",
}
# Nombres dichos → nombre de la app tal y como se busca (Whisper a veces los escribe raro)
APPS = {
    "spoti": "Spotify", "spotify": "Spotify", "espotify": "Spotify", "chrome": "Google Chrome",
    "google chrome": "Google Chrome", "navegador": "Google Chrome", "visual studio code": "Visual Studio Code",
    "visual studio": "Visual Studio Code", "vs code": "Visual Studio Code", "code": "Visual Studio Code",
    "terminal": "Konsole", "consola": "Konsole", "archivos": "Dolphin", "explorador de archivos": "Dolphin",
    "carpetas": "Dolphin", "ajustes": "Ajustes", "configuracion": "Ajustes", "whatsapp": "WhatsApp",
    "wasap": "WhatsApp", "guasap": "WhatsApp", "steam": "Steam", "obs": "OBS Studio", "dropbox": "Dropbox",
    "calculadora": "Calculadora", "auraxia": "Auraxia", "mi movil": "Mi móvil", "docker": "Docker",
    "libreoffice": "LibreOffice", "word": "LibreOffice Writer", "excel": "LibreOffice Calc",
    "powerpoint": "LibreOffice Impress", "discord": "Discord", "vlc": "VLC",
}
CARPETAS = {"descargas": "Descargas", "documentos": "Documentos", "imagenes": "Imágenes", "fotos": "Imágenes",
            "videos": "Vídeos", "musica": "Música", "escritorio": "Escritorio", "proyectos": "Proyectos",
            "carpeta personal": "", "inicio": ""}
NUMEROS = {"cero": 0, "diez": 10, "veinte": 20, "treinta": 30, "cuarenta": 40, "cincuenta": 50, "sesenta": 60,
           "setenta": 70, "ochenta": 80, "noventa": 90, "cien": 100, "ciento": 100, "tope": 100, "maximo": 100,
           "minimo": 5, "la mitad": 50, "medio": 50}

# respuestas a «¿lo hago?» dichas en voz alta
SI = re.compile(r"^(si|vale|venga|dale|hazlo|adelante|ok|okay|de acuerdo|claro|confirmo|confirmar|apagalo|reinicialo|envialo|borralo)\b", re.I)
NO = re.compile(r"^(no|cancela|cancelar|para|dejalo|espera|nada|mejor no)\b", re.I)


def normal(t):
    """minúsculas, sin tildes ni signos: «¡Abre Spotify, por favor!» → «abre spotify»"""
    t = "".join(c for c in unicodedata.normalize("NFD", t.lower()) if unicodedata.category(c) != "Mn")
    t = re.sub(r"[¡!¿?.,;:«»\"']", " ", t)
    t = re.sub(r"\b(por favor|porfa|porfavor|anda|venga|oye|puedes|podrias|quiero que|me|te importa)\b", " ", t)
    return re.sub(r"\s+", " ", t).strip()


# «Auraxia» en cualquier sitio de la frase (con «Oye Auraxia» el audio trae lo de antes): «vale, Auraxia, abre…»
CLAVE_EN_MEDIO = re.compile(r"\b[aáoóe]u?r[aá]\s*-?\s*(?:x|cs|ks|k?s|sh|ch|j|c|z)\s*h?[ií]a\b[\s,.:;!?-]*", re.I)


def _fonetica(p):
    """Cómo suena una palabra: «Auraxia», «Aurasia», «Auracia», «Oraxia» → parecidas a «aurasia»."""
    p = "".join(c for c in unicodedata.normalize("NFD", p.lower()) if unicodedata.category(c) != "Mn")
    p = re.sub(r"[^a-z]", "", p)
    p = re.sub(r"(cs|ks|x|z|c(?=[ie])|sh|ch|j)", "s", p)
    p = re.sub(r"^(ou|o|eu|e)(?=r)", "au", p)
    return re.sub(r"(.)\1+", r"\1", p)


def dice_auraxia(texto):
    """¿Aparece «Auraxia» (aunque Whisper la escriba rara)? Devuelve dónde acaba o None."""
    import difflib
    ultimo = None
    for m in CLAVE_EN_MEDIO.finditer(texto or ""):
        ultimo = m.end()
    if ultimo is not None:
        return ultimo
    palabras = list(re.finditer(r"[^\W\d_]+", texto or ""))
    for i in range(len(palabras)):
        for n in (1, 2, 3):                       # «Aura Xia», «Au ra xia»
            if i + n > len(palabras):
                break
            trozo = "".join(w.group(0) for w in palabras[i:i + n])
            f = _fonetica(trozo)
            if 5 <= len(f) <= 9 and f[0] == "a" and difflib.SequenceMatcher(None, f, "aurasia").ratio() >= 0.76:
                fin = palabras[i + n - 1].end()
                resto = re.match(r"[\s,.:;!?¡¿-]*", (texto or "")[fin:])
                ultimo = fin + (resto.end() if resto else 0)
    return ultimo


# lo que se dice para terminar una conversación («no, nada», «gracias», «eso es todo»)
DESPEDIDA = re.compile(r"^(?:(?:no|nada|gracias|muchas|muchisimas|vale|ok|ya|esta|eso|es|todo|mas|listo|perfecto|genial)\s*)+$")


def tras_palabra_clave(texto):
    """«Vale, Auraxia, abre Spotify» → (True, «abre Spotify»); sin «Auraxia» → (False, texto)."""
    fin = dice_auraxia(texto)
    return (True, texto[fin:].strip()) if fin is not None else (False, (texto or "").strip())


def es_despedida(texto):
    return bool(DESPEDIDA.match(normal(texto)))


def quitar_palabra_clave(texto):
    """«Auraxia, abre Spotify» → (True, «abre Spotify»)."""
    m = PALABRA_CLAVE.match(texto or "")
    if m:
        return True, texto[m.end():].strip()
    fin = dice_auraxia(" ".join((texto or "").split()[:3]))     # «Aurasia, abre…» al principio
    if fin is not None:
        cabeza = " ".join((texto or "").split()[:3])
        return True, (cabeza[fin:] + " " + " ".join((texto or "").split()[3:])).strip()
    return False, texto


# Con el dictado normal (Super+D), una frase corta que empieza así y encaja en una orden de las de
# siempre se hace en vez de escribirse («Abre Spotify.», «Siguiente canción», «Sube el volumen»).
VERBOS_ORDEN = set("""abre abreme abrir lanza inicia arranca ejecuta pon ponme quita siguiente anterior pasa salta
    pausa pausala para reanuda continua play dale sube baja volumen brillo silencia mutea desilencia activa
    desactiva enciende apaga apagame reinicia bloquea suspende modo tema busca buscame googlea captura haz
    hazme reproduce vuelve crea creame cierra cierrame minimiza maximiza borra elimina recuerdame avisame
    temporizador cuenta calcula mueve renombra vacia""".split())


def es_orden_clara(texto):
    """True si lo dictado es claramente una orden corta (y no un texto para escribir)."""
    t = normal(texto)
    pal = t.split()
    if not pal or len(pal) > 7 or pal[0] not in VERBOS_ORDEN:
        return False
    if re.match(r"^\s*(escribe|escribeme|teclea)\b", t):
        return False
    try:
        accion = interpretar(texto)
    except Exception:
        return False
    if accion is None:
        return False
    if accion.icono == "app" and not getattr(accion, "conocida", False):
        # «Abre la puerta que ya voy» es texto: solo es orden si esa app existe de verdad
        try:
            _cargar_control()
            import acciones
            return acciones.buscar_app(accion.app, minimo=70)[0] is not None
        except Exception:
            return False
    return True


def parece_orden(texto):
    """Para «Oye Auraxia» (que ya ha oído su nombre): ¿lo transcrito es algo que hacer?"""
    t = normal(texto)
    if not t:
        return False
    if es_orden_clara(texto):
        return True
    try:
        if frase_crear(texto) or interpretar(texto) is not None:
            return True
    except Exception:
        pass
    return t.split()[0] in VERBOS_ORDEN


def registro(linea):
    """~/.cache/aurora/oyente.log: qué ha oído y qué ha hecho (para ver por qué no responde). Sin audio."""
    try:
        f = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "aurora" / "oyente.log"
        f.parent.mkdir(parents=True, exist_ok=True)
        if f.exists() and f.stat().st_size > 300_000:
            f.write_text(f.read_text(errors="ignore")[-150_000:])
        with f.open("a") as a:
            a.write(time.strftime("%d/%m %H:%M:%S ") + linea + "\n")
    except OSError:
        pass


def es_respuesta(texto):
    """«sí» → True, «no» → False, otra cosa → None"""
    t = normal(texto)
    if NO.match(t):
        return False
    if SI.match(t):
        return True
    return None


def numero(t):
    m = re.search(r"(\d{1,3})", t)
    if m:
        return max(0, min(100, int(m.group(1))))
    for palabra, n in sorted(NUMEROS.items(), key=lambda x: -len(x[0])):
        if re.search(rf"\b{palabra}\b", t):
            return n
    return None


# --------------------------------------------------------------------------- acciones
def sh(*cmd, t=5):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=t).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def lanzar(*cmd):
    try:
        subprocess.Popen(cmd, **NULO)
        return True
    except OSError:
        return False


# como la isla: primero Spotify y, si no está abierto, el reproductor que haya
JUGADOR = ["--player", "spotify,%any"]


def musica(que):
    lanzar("playerctl", *JUGADOR, *que.split())


def cancion_tras(que, palabra):
    """Pasa de canción y devuelve «Siguiente · Título — Artista» (lo que suena ahora)."""
    antes = sh("playerctl", *JUGADOR, "metadata", "--format", "{{title}}")
    musica(que)
    for _ in range(12):
        time.sleep(0.1)
        ahora = sh("playerctl", *JUGADOR, "metadata", "--format", "{{title}}")
        if ahora and ahora != antes:
            artista = sh("playerctl", *JUGADOR, "metadata", "--format", "{{artist}}")
            return f"{palabra} · {ahora}" + (f" — {artista}" if artista else "")
    return f"{palabra}"


def volumen_actual():
    s = sh("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@")
    m = re.search(r"([\d.]+)", s)
    return round(float(m.group(1)) * 100) if m else 50


def poner_volumen(v):
    lanzar("aurora-control", "volumen", str(max(0, min(100, v))))


def brillo_actual():
    try:
        import json
        return int(json.loads(sh("aurora-control", "estado") or "{}").get("brillo", 60))
    except (ValueError, TypeError):
        return 60


def _cargar_control():
    for d in ("/usr/local/share/aurora/auraxia", str(DIR.parent / "auraxia")):
        if d not in sys.path:
            sys.path.insert(0, d)


def control_abrir(que):
    """Abre una app, carpeta o web con la misma función que usa Auraxia."""
    _cargar_control()
    import control
    return control.abrir(que)


def apagar(como):
    """Pide a Plasma que apague / reinicie / cierre sesión (guarda la sesión como el botón de apagar)."""
    qdbus = shutil.which("qdbus6") or shutil.which("qdbus")
    metodo = {"apagar": "logoutAndShutdown", "reiniciar": "logoutAndReboot", "sesion": "logout"}[como]
    if qdbus and subprocess.run([qdbus, "org.kde.Shutdown", "/Shutdown", metodo], **{k: v for k, v in NULO.items()
                                if k != "start_new_session"}).returncode == 0:
        return
    lanzar("systemctl", {"apagar": "poweroff", "reiniciar": "reboot", "sesion": "poweroff"}[como]) if como != "sesion" \
        else lanzar("loginctl", "terminate-session", os.environ.get("XDG_SESSION_ID", ""))


class Accion:
    """Lo que se va a hacer: texto para la isla, función y si hay que preguntar antes."""

    def __init__(self, hecho, fn, icono="ok", pregunta=None, boton=None):
        self.hecho, self.fn, self.icono = hecho, fn, icono
        self.pregunta, self.boton = pregunta, boton

    def __repr__(self):
        return f"<{self.hecho}{' · pregunta: ' + self.pregunta if self.pregunta else ''}>"


def _app_o_web(objetivo):
    """«spotify» → app; «youtube» → web; «descargas» → carpeta; «google.com» → web."""
    o = objetivo.strip()
    o = re.sub(r"^(el|la|los|las|un|una|mi|mis|app( de)?|aplicacion( de)?|programa( de)?|pagina( de)?|web( de)?)\s+", "", o)
    o = re.sub(r"^(la carpeta( de)?|carpeta( de)?)\s+", "", o)
    o = re.sub(r"\s+(en (el )?(navegador|chrome))$", "", o)
    if o in CARPETAS:
        ruta = Path.home() / CARPETAS[o]
        return Accion(f"Carpeta {CARPETAS[o] or 'personal'} abierta", lambda: lanzar("xdg-open", str(ruta)), "carpeta")
    if o in WEBS:
        url = WEBS[o]
        bonito = {"youtube": "YouTube", "github": "GitHub", "chatgpt": "ChatGPT", "linkedin": "LinkedIn", "x": "X",
                  "correo": "Gmail"}.get(o) or o[:1].upper() + o[1:]
        return Accion(f"{bonito} abierto", lambda: lanzar("xdg-open", url), "web")
    m = re.match(r"^([a-z0-9-]+)\s*(?:punto\s*|\s)(com|es|org|net|io|dev|ai|app)$", o)
    if m:
        url = f"https://{m.group(1)}.{m.group(2)}"
        return Accion(f"{m.group(1)}.{m.group(2)} abierta", lambda: lanzar("xdg-open", url), "web")
    nombre = APPS.get(o) or o
    acc = Accion(f"{nombre[:1].upper() + nombre[1:]} abierto", lambda: _abrir_app(nombre), "app")
    acc.app = nombre
    acc.conocida = o in APPS
    return acc


def _acciones():
    _cargar_control()
    import acciones
    return acciones


def _abrir_app(nombre):
    """Abre la app (o, si no hay app con ese nombre, un archivo que se llame así) → (texto, icono)."""
    ac = _acciones()
    info, _ = ac.buscar_app(nombre, minimo=45)
    if info:
        if not ac.abrir_app(info):
            raise RuntimeError(f"No he podido abrir {info['nombre']}")
        return (f"{info['nombre']} abierto", info["icono"])
    hallados = ac.buscar_archivos(nombre, maximo=1, carpetas=True)
    if hallados:
        lanzar("xdg-open", str(hallados[0]))
        return (f"Abierto «{hallados[0].name}»", "")
    raise RuntimeError(f"No encuentro «{nombre}» en este PC")


# --------------------------------------------------------------------------- frases con nombres
def _alineado(texto):
    """minúsculas y sin tildes, MISMA longitud que el original (para recortar nombres sin perder mayúsculas)."""
    sal = []
    for i, c in enumerate(unicodedata.normalize("NFC", texto)):
        b = "".join(x for x in unicodedata.normalize("NFD", c.lower()) if unicodedata.category(x) != "Mn")[:1] or " "
        if b in "¡!¿?,;:«»\"“”" or (b == "." and not (i + 1 < len(texto) and texto[i + 1].isalnum())):
            b = " "
        sal.append(b)
    return "".join(sal)


_LUGARES = r"(descargas|descarga|documentos|escritorio|imagenes|fotos|videos|musica|proyectos|plantillas|carpeta personal)"
_LUGAR = re.compile(r"\s+(?:en|dentro de|a)\s+(?:la\s+carpeta\s+(?:de\s+)?|el\s+|la\s+|mis\s+|mi\s+)?" + _LUGARES + r"\b")
_ABRIR_LUEGO = re.compile(r"\s+y\s+(?:abrelo|abrela|abrirlo|abrirla|lo abres|la abres|abre(?:lo|la)?|ensename(?:lo|la)?)\b.*$")
_CONTENIDO = re.compile(r"\s+(?:que ponga|que diga|que dice|que pone|con el texto|con texto|y escribe(?: dentro)?|y pon dentro|con)\s*:?\s+(.+)$")
_NOMBRE = re.compile(r"^(?:que se llame|que se llama|llamad[oa]|con (?:el )?nombre(?: de)?|de nombre|con (?:el )?titulo|nombre)\s+")
_CREAR = re.compile(r"^\s*(?:crea|creame|crear|haz|hazme|genera|generame|anade|nuevo|nueva)\s+(?:un\s+|una\s+)?(?:nuevo\s+|nueva\s+)?"
                    r"(archivo|arquivo|fichero|documento|carpeta|directorio|nota|hoja de calculo|excel|word|presentacion|powerpoint|txt)"
                    r"(?:\s+(?:de|en)\s+(texto|word|excel|calculo|python|html|markdown))?\b")


def frase_crear(texto):
    """«Crea un archivo en Descargas que se llame X» → {"tipo", "carpeta", "nombre", "contenido", "abrir"}"""
    al = _alineado(texto)
    m = _CREAR.match(al)
    if not m:
        return None
    tipo, clase = m.group(1), m.group(2) or ""
    resto_al, resto = al[m.end():], texto[m.end():]
    abrir = False
    a = _ABRIR_LUEGO.search(resto_al)
    if a:
        abrir = True
        resto_al, resto = resto_al[:a.start()], resto[:a.start()]
    lugar = None
    l = _LUGAR.search(resto_al)
    if l:
        lugar = l.group(1)
        resto_al, resto = resto_al[:l.start()] + " " * (l.end() - l.start()) + resto_al[l.end():], resto
    contenido = ""
    c = _CONTENIDO.search(resto_al)
    if c and tipo not in ("carpeta", "directorio"):
        contenido = resto[c.start(1):].strip()
        resto_al, resto = resto_al[:c.start()], resto[:c.start()]
    # el nombre es lo que queda (sin «que se llame»), quitando el hueco del lugar
    trozos = [(resto[i], resto_al[i]) for i in range(len(resto_al)) if not (l and l.start() <= i < l.end())]
    resto = "".join(x for x, _ in trozos)
    resto_al = "".join(y for _, y in trozos)
    lstrip = len(resto_al) - len(resto_al.lstrip())
    resto, resto_al = resto[lstrip:], resto_al[lstrip:]
    n = _NOMBRE.match(resto_al)
    if n:
        resto = resto[n.end():]
    nombre = resto.strip().strip(".,;: ")
    ext = {"texto": "txt", "txt": "txt", "nota": "txt", "word": "docx", "excel": "xlsx", "calculo": "xlsx",
           "hoja de calculo": "xlsx", "python": "py", "html": "html", "markdown": "md",
           "presentacion": "pptx", "powerpoint": "pptx"}.get(clase or tipo)
    if tipo == "arquivo":
        tipo = "archivo"
    if tipo == "documento" and not clase:
        ext = "docx" if not contenido else "txt"
    return {"tipo": "carpeta" if tipo in ("carpeta", "directorio") else "archivo", "carpeta": lugar or "escritorio",
            "nombre": nombre, "ext": ext, "contenido": contenido, "abrir": abrir}


def _crear(d):
    ac = _acciones()
    base = ac.carpeta(d["carpeta"])
    if d["tipo"] == "carpeta":
        return ac.crear_carpeta(base, d["nombre"] or "Carpeta nueva", d["abrir"])[0]
    nombre = ac.nombre_dicho(d["nombre"]) or "Sin título"
    if d["ext"] == "pptx":
        lanzar("libreoffice", "--impress")
        return "Presentación nueva abierta en LibreOffice"
    if d["ext"] and not re.search(r"\.[A-Za-z0-9]{1,5}$", nombre):
        nombre += "." + d["ext"]
    return ac.crear_archivo(base, nombre, d["contenido"], d["abrir"])[0]


def frase_archivo_existente(t):
    """«abre el archivo X de descargas», «borra la foto X», «abre mi última descarga»"""
    m = re.match(r"^(abre|abreme|ensename|muestrame|borra|elimina|quita|manda a la papelera|tira)\s+(?:el |la |mi |los |las )?"
                 r"(archivo|fichero|documento|pdf|foto|imagen|video|cancion|carpeta|presentacion|excel|word)s?\s+"
                 r"(?:que se llama |llamad[oa] |de nombre )?(.+?)(?:\s+(?:de|en|que esta en)\s+(?:la carpeta (?:de )?|mis |el |la )?"
                 + _LUGARES + r")?$", t)
    if not m:
        return None
    if re.fullmatch(r"(?:de |la |mis? )*" + _LUGARES, m.group(3)) and not m.group(4):
        return None                           # «abre la carpeta de descargas»: es la carpeta, no un archivo
    return {"borrar": m.group(1) not in ("abre", "abreme", "ensename", "muestrame"), "clase": m.group(2),
            "nombre": m.group(3), "carpeta": m.group(4)}


# --------------------------------------------------------------------------- memoria: «ábrelo», «el archivo que acabas de crear»
def _memoria():
    _cargar_control()
    import memoria
    return memoria


_REFOBJ = (r"(?:(?:el|ese|este|dicho|la|esa|esta|mi)\s+(?:ultim[oa]\s+)?(?:archivo|fichero|documento|nota|txt|word|excel|texto|lista|script|pdf)"
           r"(?:\s+(?:que (?:acabas de|has) (?:crear|creado|hacer|hecho|mover|movido|copiar|copiado|abrir|abierto|renombrar|renombrado)|"
           r"de antes|anterior|nuev[oa]|recien creado))?|el|ella|eso|esto|lo que acabas de crear)")
_PONER = r"(?:escribe|escribeme|pon|ponme|anade|anademe|apunta|mete|agrega|copia)"


def _ruta_ref(texto, carpeta=False):
    """El archivo/carpeta al que se refiere, sacado de la memoria (o error claro)."""
    ev = _memoria().que_referencia(texto + (" carpeta" if carpeta else ""))
    if not ev:
        raise RuntimeError("No sé a qué archivo te refieres: no he creado ni tocado ninguno hace poco")
    return Path(ev["ruta"])


def _orig(texto, al, m, g):
    """El trozo del grupo g con mayúsculas y tildes del original (al y texto tienen la misma longitud)."""
    return texto[m.start(g):m.end(g)].strip().strip("«»\"'“”")


def interpretar_referencia(texto):
    """Órdenes que hablan de algo de antes. Devuelve una Accion, o None si no es de este tipo."""
    texto = unicodedata.normalize("NFC", texto)
    al = _alineado(texto)                    # misma longitud que el original (para sacar el contenido tal cual)
    ini = len(al) - len(al.lstrip())
    fin = len(al.rstrip())
    texto, al = texto[ini:fin], al[ini:fin]
    t = al
    mem = _memoria()
    if not mem.tiene_referencia(texto) and not re.match(r"^(?:y\s+)?(?:dentro|ahi dentro|en ella)\b|^(?:y\s+)?" + _PONER +
                                                     r"(?:le)?\s+(?:dentro|ahi dentro)\b", t):
        return None
    ac = _acciones()

    # borrar: nunca
    if re.match(r"^(?:borra|borrame|elimina|eliminame|quita|tira|manda a la papelera)(?:lo|la|los|las)?\b", t):
        def no():
            raise RuntimeError(ac.NO_BORRO)
        return Accion("", no, "no")

    # escribir dentro: «en el archivo que acabas de crear escribe X», «escribe X en él», «escribe dentro: X»
    for patron, g in ((r"^(?:y\s+)?(?:en|dentro de)\s+(" + _REFOBJ + r")\s*,?\s*" + _PONER + r"(?:le)?(?:\s+dentro)?\s*:?\s+(.+)$", 2),
                      (r"^(?:y\s+)?" + _PONER + r"(?:le)?\s+(?:en|dentro de)\s+(" + _REFOBJ + r")\s*:?\s+(.+)$", 2),
                      (r"^(?:y\s+)?(?:dentro|ahi dentro|ahi)\s*,?\s*" + _PONER + r"\s*:?\s+(.+)$", 1),
                      (r"^(?:y\s+)?" + _PONER + r"(?:le)?\s+(?:dentro|ahi dentro|ahi)\s*:?\s+(.+)$", 1),
                      (r"^(?:y\s+)?(?:escribele|ponle|anadele|apuntale)\s+(?:dentro\s+)?(?:que\s+)?:?\s*(.+)$", 1)):
        m = re.match(patron, al)
        if m:
            contenido = _orig(texto, al, m, g)
            ref = m.group(1) if g == 2 else "el archivo que acabas de crear"
            return Accion(f"Escrito en el archivo",
                          lambda: ac.escribir_en_archivo(_ruta_ref(ref), contenido)[0], "escribir")
    m = re.match(r"^(?:y\s+)?" + _PONER + r"(?:le)?\s+(.+?)\s+(?:en|dentro de)\s+(" + _REFOBJ + r")\s*$", al)
    if m:
        contenido = _orig(texto, al, m, 1)
        ref = m.group(2)
        return Accion("Escrito en el archivo", lambda: ac.escribir_en_archivo(_ruta_ref(ref), contenido)[0], "escribir")
    m = re.match(r"^(?:y\s+)?(?:cambia|reemplaza|sustituye)\s+(?:todo\s+)?(?:lo que pone|el contenido|el texto)(?:\s+(?:de|en)\s+(" + _REFOBJ + r"))?"
                 r"\s+(?:por|a)\s*:?\s+(.+)$", al)
    if m:
        contenido = _orig(texto, al, m, 2)
        ref = m.group(1) or "el archivo"
        return Accion("Contenido cambiado", lambda: ac.escribir_en_archivo(_ruta_ref(ref), contenido, "reemplazar")[0], "escribir")

    # abrir
    m = re.match(r"^(?:y\s+)?(?:abrelo|abrela|abremelo|abremela|ensenamelo|ensenamela|muestramelo|muestramela|"
                 r"(?:abre|abreme|ensename|muestrame)\s+(" + _REFOBJ + r"|la carpeta(?: que acabas de crear| de antes| nueva)?))$", t)
    if m:
        carpeta = "carpeta" in t
        return Accion("", lambda: ac.abrir_ruta(_ruta_ref(t, carpeta)), "carpeta")

    # leer: «¿qué pone en él?», «léemelo»
    m = re.match(r"^(?:y\s+)?(?:que pone|que hay|que tiene|que contiene|lee|leeme|leelo|leemelo|leela|leemela|dime que pone)"
                 r"(?:\s+(?:en|dentro de|de))?\s*(" + _REFOBJ + r")?$", t)
    if m and (m.group(1) or re.search(r"(lo|la)$", t)):
        def leer():
            contenido, ruta = ac.leer_archivo(_ruta_ref(t))
            return f"{ruta.name}: " + re.sub(r"\s+", " ", contenido)[:150]
        return Accion("", leer, "ok")

    # mover: «muévelo a documentos», «mueve el archivo que acabas de crear a proyectos»
    m = re.match(r"^(?:y\s+)?(?:muevelo|muevela|llevalo|llevala|pasalo|pasala|guardalo|guardala|"
                 r"(?:mueve|lleva|pasa)\s+(" + _REFOBJ + r"|la carpeta(?: que acabas de crear| de antes| nueva)?))\s+"
                 r"(?:a|al|a la|en|en la|dentro de)\s+(?:la carpeta (?:de )?|mis |mi )?(.+)$", al)
    if m:
        destino = _orig(texto, al, m, 2)
        carpeta = "carpeta" in (m.group(1) or "")
        ref = t
        return Accion(f"Movido a {destino}", lambda: ac.mover(_ruta_ref(ref, carpeta), destino)[0], "carpeta")

    # copiar: «cópialo en el escritorio», «haz una copia de eso»
    m = re.match(r"^(?:y\s+)?(?:copialo|copiala|duplicalo|duplicala|haz(?:me)? una copia(?:\s+de\s+(?:" + _REFOBJ + r"))?|"
                 r"copia\s+(?:" + _REFOBJ + r"))(?:\s+(?:a|al|a la|en|en la)\s+(?:la carpeta (?:de )?|mis |mi )?(.+))?$", al)
    if m:
        destino = _orig(texto, al, m, 1) if m.group(1) else None
        return Accion("Copia hecha", lambda: ac.copiar(_ruta_ref(t), destino)[0], "carpeta")

    # renombrar: «cámbiale el nombre a ideas», «renómbralo como final.txt», «llámalo informe»
    m = re.match(r"^(?:y\s+)?(?:renombralo|renombrala|llamalo|llamala|ponle (?:de |como )?nombre|cambiale el nombre|"
                 r"(?:renombra|cambia el nombre (?:de|a))\s+(?:" + _REFOBJ + r"))\s*(?:a|por|como|:)?\s+(.+)$", al)
    if m:
        nuevo = _orig(texto, al, m, 1)
        return Accion("Nombre cambiado", lambda: ac.mover(_ruta_ref(t), None, nuevo)[0], "ok")

    # cerrar lo que acaba de abrir: «ciérralo»
    if re.fullmatch(r"(?:y\s+)?(?:cierralo|cierrala|cierra eso|cierra esto)", t):
        app = mem.ultima_app()
        if app:
            return Accion(f"{app} cerrado", lambda: ac.ventana("cerrar", app) and None, "cerrar")
        return Accion("Ventana cerrada", lambda: ac.ventana("cerrar") and None, "cerrar")
    return None


VERBOS_CADENA = (r"(?:abre|abrelo|abrela|abreme|cierra|cierralo|cierrala|crea|creame|haz|hazme|escribe|escribele|pon|ponle|"
                 r"anade|anadele|apunta|mueve|muevelo|muevela|lleva|llevalo|llevala|copia|copialo|copiala|duplica|duplicalo|"
                 r"renombra|renombralo|renombrala|cambia|cambiale|llamalo|llamala|busca|buscame|lee|leelo|leemelo|"
                 r"minimiza|maximiza|sube|baja|silencia|recuerdame|avisame|guarda|guardalo|dentro|ahi dentro|en el|en ella|"
                 r"ensenamelo|muestramelo|ejecuta|descarga|instala|borra|borralo|elimina|eliminalo|que pone)")
_CORTE = re.compile(r"(?:\s*,\s*(?:y\s+)?(?:luego|despues|entonces)?\s*|\s+y\s+(?:luego\s+|despues\s+|entonces\s+)?|"
                    r"\s+(?:luego|despues|entonces)\s+)(?=" + VERBOS_CADENA + r"\b)")


def dividir_cadena(texto):
    """«crea un archivo x en descargas y luego escribe en él hola» → ["crea un archivo x en descargas", "escribe en él hola"].
    Solo corta si algún trozo de después habla de algo de antes (si no, se deja como antes)."""
    al = _alineado(texto)
    al = "".join("," if texto[i] == "," else c for i, c in enumerate(al))     # las comas sí cuentan aquí
    cortes = [m for m in _CORTE.finditer(al)]
    if not cortes:
        return None
    partes, ini = [], 0
    for m in cortes:
        partes.append(texto[ini:m.start()])
        ini = m.end()
    partes.append(texto[ini:])
    partes = [p.strip(" ,.") for p in partes if p.strip(" ,.")]
    if len(partes) < 2:
        return None
    mem = _memoria()
    if not any(mem.tiene_referencia(p) or re.match(r"^(?:dentro|ahi dentro|en el|en ella)\b", _alineado(p).strip())
               for p in partes[1:]):
        return None
    # lo que va tras «que ponga», «que diga», «escribe…» es contenido, no otra orden (salvo «y ábrelo» y similares)
    juntas = [partes[0]]
    for p in partes[1:]:
        anterior = _alineado(juntas[-1])
        if re.search(r"\b(que ponga|que diga|con el texto|y escribe|escribe|apunta|pon dentro)\b", anterior) and \
                not (mem.tiene_referencia(p) or re.match(r"^(?:dentro|ahi dentro|en el|en ella)\b", _alineado(p).strip())):
            juntas[-1] += " y " + p
        else:
            juntas.append(p)
    return juntas if len(juntas) >= 2 else None


# --------------------------------------------------------------------------- WhatsApp
_PERMISO = [None]          # pedir_permiso de la orden en marcha (para «¿Envío a AaMama: …?»)
_WA = re.compile(
    r"^\s*(?:oye\s+)?(?:envia|enviale|enviame|manda|mandale|mandame|escribe|escribele|pon|ponle|dile|dejale)\s+"
    r"(?:un\s+|una\s+)?(?:mensaje|mensajito|whatsapp|wasap|guasap|wassap|whatsap|wsp|nota)?\s*"
    r"(?:(?:de|por|al|en)\s+(?:whatsapp|wasap|guasap|wassap|whatsap)\s+)?"
    r"(?:a|al|a la|para)\s+(.+?)\s*"
    r"(?:\(?\s*(?:que\s+)?(?:yo\s+)?(?:lo|la|le)\s+tengo(?:\s+guardad[oa])?(?:\s+como|\s+de nombre)\s+(.+?)\s*\)?\s*)?"
    r"(?:(?:por|en|de)\s+(?:whatsapp|wasap|guasap|wassap|whatsap)\s*)?"
    r"(?:que ponga|que diga|que le diga|que pone|diciendole|diciendo|con el texto|y dile|y ponle|que|:)\s*:?\s*(.+)$", re.S)


def frase_whatsapp(texto):
    """«Envía un mensaje en WhatsApp a Eric (lo tengo como Eric Hermano) que ponga Hola» → (contacto, guardado, mensaje)"""
    texto = unicodedata.normalize("NFC", texto).strip()
    al = _alineado(texto)
    al = "".join(":" if texto[i] == ":" else c for i, c in enumerate(al))
    m = _WA.match(al)
    if not m:
        return None
    if not re.search(r"\b(mensaje|mensajito|whatsapp|wasap|guasap|wassap|whatsap|wsp)\b", al) and not al.lstrip().startswith(("dile", "dejale")):
        return None
    contacto = texto[m.start(1):m.end(1)].strip(" ,.")
    guardado = texto[m.start(2):m.end(2)].strip(" ,.()") if m.group(2) else ""
    mensaje = texto[m.start(3):m.end(3)].strip().strip("«»\"“”")
    mensaje = re.sub(r"^(?:que|:)\s+", "", mensaje, flags=re.I) if re.match(r"(?i)diciendo|diciendole", al[m.end(1):].strip()) else mensaje
    if not contacto or not mensaje or len(contacto.split()) > 5:
        return None
    return contacto, guardado, mensaje[:1].upper() + mensaje[1:]


def _whatsapp(contacto, guardado, mensaje):
    ac = _acciones()
    if guardado:                              # «lo tengo como Eric Hermano»: aprendido para siempre
        import contactos
        contactos.aprender_alias(contacto, guardado)
    perm = _PERMISO[0]
    confirmar = (lambda pregunta, detalle: perm(pregunta, "Enviar", detalle)) if perm else None
    return ac.whatsapp(contacto, mensaje, confirmar)


def interpretar(texto):
    """Reglas rápidas (sin IA). Devuelve una Accion o None si hay que preguntarle a la IA."""
    t = normal(texto)
    if not t:
        return None

    # --- WhatsApp («manda un whatsapp a mamá que llego tarde»)
    w = frase_whatsapp(texto)
    if w:
        return Accion("", lambda: _whatsapp(*w), "whatsapp")

    # --- lo de antes («en el archivo que acabas de crear escribe…», «ábrelo», «muévelo a…»)
    try:
        r = interpretar_referencia(texto)
    except Exception:
        r = None
    if r is not None:
        return r

    # --- música
    if re.fullmatch(r"(pon |pasa a )?(la )?(siguiente|proxima)( cancion| tema| pista)?|pasa(la)?( (de|la) cancion)?|"
                    r"salta(la| esta)?( cancion)?|otra cancion|cambia (de|la) cancion|next", t):
        return Accion("Siguiente canción", lambda: cancion_tras("next", "Siguiente"), "siguiente")
    if re.fullmatch(r"(pon |vuelve a )?(la )?(cancion )?(anterior|de antes)( cancion)?|atras|previous", t):
        return Accion("Canción anterior", lambda: cancion_tras("previous", "Anterior"), "anterior")
    if re.fullmatch(r"(pausa|pausala|para|parala|deten|detén|stop|quita)( la)?( musica| cancion| spotify)?|"
                    r"pon(la)? (en )?pausa|para (de sonar|la musica)", t):
        return Accion("Música en pausa", lambda: musica("pause"), "pausa")
    if re.fullmatch(r"(reanuda|continua|sigue|play|dale al play|dale)( la)?( musica| cancion)?|"
                    r"pon (la )?musica|vuelve a poner(la| la musica)?|que suene( la musica)?", t):
        return Accion("Reproduciendo", lambda: musica("play"), "play")
    if re.search(r"\b(reinicia|vuelve a empezar|empieza de nuevo|desde el principio)\b.*\bcancion\b|\bcancion desde el principio\b", t):
        return Accion("Desde el principio", lambda: musica("position 0"), "anterior")
    m = re.fullmatch(r"(?:pon|reproduce|ponme|busca en spotify)\s+(?:musica de |canciones de |la cancion |el disco |algo de )?"
                     r"(.+?)(?:\s+en spotify)?", t)
    if m and m.group(1) != "spotify" and ("spotify" in t or re.match(r"^(pon|reproduce|ponme)\s+(musica|canciones|algo) de ", t)):
        busca = m.group(1)
        url = "spotify:search:" + urllib.parse.quote(busca)
        return Accion(f"Buscando «{busca}» en Spotify", lambda: lanzar("xdg-open", url), "musica")
    if re.search(r"\b(que|cual) (cancion|tema) (es|suena|esta sonando)|como se llama (esta|la) cancion", t):
        def que_suena():
            tit = sh("playerctl", *JUGADOR, "metadata", "--format", "{{title}} · {{artist}}")
            if not tit:
                raise RuntimeError("No está sonando nada")
            return tit
        return Accion("", que_suena, "musica")

    # --- volumen
    if re.search(r"\b(silencia|silencio|mutea|mute|quita el (sonido|volumen)|sin sonido)\b", t):
        return Accion("Sonido silenciado", lambda: sh("wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "1"), "mudo")
    if re.search(r"\b(activa|pon|quita el silencio|devuelve)( el)? sonido\b|\bdesilencia\b", t):
        return Accion("Sonido activado", lambda: sh("wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"), "volumen")
    if "volumen" in t or re.fullmatch(r"(sube|baja|mas|menos)( un poco| mucho)?( el sonido| la musica)?", t):
        n = numero(t)
        if n is not None and re.search(r"\b(al?|en|a el)\s+(\d|[a-z]+)", t) and not re.search(r"\b(sube|baja)\b.*\b(un|una)\b", t):
            return Accion(f"Volumen al {n} %", lambda: poner_volumen(n), "volumen")
        paso = 25 if "mucho" in t else 5 if "poco" in t else 10
        if re.search(r"\b(sube|subir|mas|aumenta|alto)\b", t):
            return Accion(f"Volumen +{paso}", lambda: poner_volumen(volumen_actual() + paso), "volumen")
        if re.search(r"\b(baja|bajar|menos|reduce|bajo)\b", t):
            return Accion(f"Volumen −{paso}", lambda: poner_volumen(volumen_actual() - paso), "volumen")

    # --- brillo
    if "brillo" in t or re.search(r"\b(pantalla mas|mas) (clara|luminosa)\b|\b(pantalla mas|mas) oscura\b", t):
        n = numero(t)
        if n is not None and "brillo" in t:
            return Accion(f"Brillo al {n} %", lambda: lanzar("aurora-control", "brillo", str(max(1, n))), "brillo")
        if re.search(r"\b(sube|mas|aumenta|clara|luminosa)\b", t):
            return Accion("Brillo +15", lambda: lanzar("aurora-control", "brillo", str(min(100, brillo_actual() + 15))), "brillo")
        if re.search(r"\b(baja|menos|reduce|oscura)\b", t):
            return Accion("Brillo −15", lambda: lanzar("aurora-control", "brillo", str(max(1, brillo_actual() - 15))), "brillo")

    # --- modos de Aurora: examen, cine, concentración («modo examen una hora», «quita el modo cine»...)
    m = re.search(r"\b(modo )?(examen|cine|concentracion|concentrarme)\b", t)
    if m and re.search(r"\bmodo\b|\bconcentrarme\b", t):
        modo = {"concentrarme": "concentracion"}.get(m.group(2), m.group(2))
        nombre = {"examen": "examen", "cine": "cine", "concentracion": "concentración"}[modo]
        if re.search(r"\b(quita|quitar|termina|terminar|sal|salir|apaga|desactiva|acaba|fin)\b", t):
            return Accion(f"Fin del modo {nombre}", lambda: lanzar("aurora-modo", "fin"), "ok")
        minutos = None
        d = re.search(r"\b(\d+|un|una|media|dos|tres|cuarto de)\s*(hora|horas|h|minutos|min)\b", t)
        if d:
            n = {"un": 1, "una": 1, "dos": 2, "tres": 3, "media": 0.5, "cuarto de": 0.25}.get(d.group(1))
            n = float(d.group(1)) if n is None else n
            minutos = int(n * 60) if d.group(2).startswith("h") else int(n)
            if "y media" in t and d.group(2).startswith("h"):
                minutos += 30
        if minutos is None and re.search(r"\bhora y media\b", t):
            minutos = 90
        extra = [str(minutos)] if minutos and modo != "cine" else []
        return Accion(f"Modo {nombre}" + (f" · {minutos} min" if extra else ""),
                      lambda: lanzar("aurora-modo", modo, *extra), "ok")

    # --- modo claro / oscuro
    if re.search(r"\b(modo|tema) (oscuro|noche|nocturno)\b|\bpon(lo)? oscuro\b", t):
        return Accion("Modo oscuro", lambda: lanzar("aurora-tema", "oscuro"), "oscuro")
    if re.search(r"\b(modo|tema) (claro|dia)\b|\bpon(lo)? claro\b", t):
        return Accion("Modo claro", lambda: lanzar("aurora-tema", "claro"), "claro")
    if re.search(r"\b(modo|tema) (automatico|auto)\b", t):
        return Accion("Tema automático", lambda: lanzar("aurora-tema", "auto"), "claro")

    # --- wifi, bluetooth, no molestar
    m = re.search(r"\b(activa|enciende|conecta|desactiva|apaga|quita|desconecta)( el| la)? (wifi|wi fi|bluetooth|blutu)\b", t)
    if m:
        on = m.group(1) in ("activa", "enciende", "conecta")
        if "wi" in m.group(3):
            return Accion(f"Wi-Fi {'activado' if on else 'desactivado'}", lambda: sh("nmcli", "radio", "wifi", "on" if on else "off"), "wifi")
        return Accion(f"Bluetooth {'activado' if on else 'desactivado'}", lambda: sh("bluetoothctl", "power", "on" if on else "off"), "bluetooth")
    if re.search(r"\bno molestar\b", t):
        return Accion("No molestar", lambda: lanzar("aurora-control", "no-molestar"), "luna")

    # --- apagar, reiniciar, cerrar sesión (SIEMPRE se pregunta), bloquear, suspender
    if re.search(r"\b(apaga|apagar|apagame)( el| la)? (ordenador|pc|equipo|sistema|maquina|portatil)\b|^apaga(lo|te)?$", t):
        return Accion("Apagando…", lambda: apagar("apagar"), "apagar", "¿Apago el ordenador?", "Apagar")
    if re.fullmatch(r"(reinicia|reiniciar|reinicie)(( el| la)? (ordenador|pc|equipo|sistema|maquina|portatil))?", t):
        return Accion("Reiniciando…", lambda: apagar("reiniciar"), "reiniciar", "¿Reinicio el ordenador?", "Reiniciar")
    if re.search(r"\bcierra (la )?sesion\b", t):
        return Accion("Cerrando sesión…", lambda: apagar("sesion"), "salir", "¿Cierro la sesión?", "Cerrar sesión")
    if re.search(r"\b(bloquea|bloquear)( el| la)? (ordenador|pc|pantalla|equipo|sesion)?\b", t) and len(t.split()) <= 4:
        return Accion("Bloqueado", lambda: lanzar("loginctl", "lock-session"), "candado")
    if re.search(r"\b(suspende|suspender|pon(lo)? en reposo)\b", t) and len(t.split()) <= 5:
        return Accion("Suspendiendo…", lambda: lanzar("systemctl", "suspend"), "luna")

    # --- crear archivos y carpetas («crea un archivo en Descargas que se llame x»)
    d = frase_crear(texto)
    if d:
        donde = {"descarga": "Descargas"}.get(d["carpeta"], d["carpeta"].capitalize())
        que = "Carpeta creada" if d["tipo"] == "carpeta" else "Archivo creado"
        return Accion(f"{que} en {donde}", lambda: _crear(d), "carpeta" if d["tipo"] == "carpeta" else "ok")

    # --- archivos que ya existen: abrir / borrar (a la papelera, preguntando)
    if re.match(r"^(abre|abreme|ensename)\s+(?:la |mi )?(ultima descarga|ultimo (?:archivo )?descargado|lo ultimo que (?:he )?descargado)$", t):
        def ultima():
            p = _acciones().ultimo_de("descargas")
            if not p:
                raise RuntimeError("No hay nada en Descargas")
            lanzar("xdg-open", str(p))
            return f"Abierto «{p.name}»"
        return Accion("", ultima, "carpeta")
    d = frase_archivo_existente(t)
    if d and d["borrar"]:
        def no_borro():
            raise RuntimeError(_acciones().NO_BORRO)
        return Accion("", no_borro, "no")
    if d:
        ac = _acciones()
        hallados = ac.buscar_archivos(d["nombre"], d["carpeta"], maximo=1, carpetas=d["clase"] == "carpeta")
        if not hallados:
            def no_esta():
                raise RuntimeError(f"No encuentro «{d['nombre']}»" + (f" en {d['carpeta'].capitalize()}" if d["carpeta"] else ""))
            return Accion("", no_esta, "no")
        ruta = hallados[0]
        if d["borrar"]:                         # Auraxia no borra nada (decisión del usuario)
            return Accion("", lambda: ac.a_papelera(ruta), "no")
        return Accion(f"Abierto «{ruta.name}»", lambda: ac.abrir_ruta(ruta), "carpeta")
    # --- mover y cambiar el nombre («renombra notas a ideas», «mueve el presupuesto a documentos»)
    al = _alineado(texto)
    m = re.match(r"^\s*(?:renombra|cambia(?:le)? el nombre (?:de|a)|ponle de nombre)\s+(?:el |la |al |a la )?(?:archivo |fichero |carpeta |documento )?"
                 r"(.+?)\s+(?:a|por|como)\s+(.+?)\s*$", al)
    if m:
        origen, nuevo = texto[m.start(1):m.end(1)].strip(), texto[m.start(2):m.end(2)].strip()
        return Accion("Nombre cambiado", lambda: _acciones().mover(origen, None, nuevo)[0], "ok")
    m = re.match(r"^\s*(?:mueve|mueveme|lleva|pasa)\s+(?:el |la |los |las |mi |mis )?(?:archivo |fichero |carpeta |documento )?(.+?)"
                 r"(?:\s+(?:de|desde)\s+" + _LUGARES + r")?\s+(?:a|al|a la)\s+(?:la carpeta (?:de )?|mis )?(.+?)\s*$", al)
    if m and not re.search(r"\b(cancion|volumen|musica|ventana)\b", al):
        origen = texto[m.start(1):m.end(1)].strip()
        lugar = m.group(2)
        destino = texto[m.start(3):m.end(3)].strip()
        ac = _acciones()
        hallados = ac.buscar_archivos(origen, lugar, maximo=1, carpetas=True)
        if hallados:
            ruta = hallados[0]
            return Accion(f"Movido a {destino}", lambda: ac.mover(ruta, destino)[0], "carpeta")

    if re.search(r"\bvacia(r)? (la )?papelera\b|^(borra|elimina|borrame|eliminame)\b", t):
        def no_borro():
            raise RuntimeError(_acciones().NO_BORRO)
        return Accion("", no_borro, "no")

    if re.search(r"\b(pon|ponme)\b.*\b(ventana|esto)\b.*\bpantalla completa\b", t):
        return Accion("Pantalla completa", lambda: _acciones().ventana("completa") and None, "ok")

    # --- el tiempo («qué tiempo hace», «va a llover en Sevilla»)
    m = re.search(r"\b(?:que tiempo hace|tiempo hace|que temperatura hace|hace frio|hace calor|va a llover|el tiempo)"
                  r"(?:\s+(?:hoy|manana|ahora))?(?:\s+en\s+([a-z ]{2,30}))?$", t)
    if m:
        ciudad = (m.group(1) or "").strip()

        def tiempo():
            url = "https://es.wttr.in/" + urllib.parse.quote(ciudad) + "?format=%C,+%t"
            r = sh("curl", "-s", "-m", "8", url, t=10)
            if not r or "<" in r or "Unknown" in r:
                raise RuntimeError("No he podido mirar el tiempo")
            return (ciudad.title() + ": " if ciudad else "") + r.replace("+", "")
        return Accion("", tiempo, "web")

    # --- ventanas: cerrar / minimizar / maximizar («cierra Spotify», «minimiza esto»)
    m = re.match(r"^(cierra|cierrame|cerrar|quita|sal de|minimiza|minimizar|maximiza|maximizar|pon a pantalla completa|"
                 r"pantalla completa|trae|traeme|cambia a|ve a la ventana de)\s*(?:el |la |los |las |de )?(.*)$", t)
    if m and not re.search(r"\b(sesion|modo|musica|sonido|volumen|silencio|pausa)\b", t):
        verbo, app = m.group(1), m.group(2).strip()
        accion = ("cerrar" if verbo.startswith(("cierr", "cerr", "quita", "sal")) else "minimizar" if verbo.startswith("minim")
                  else "maximizar" if verbo.startswith("maxim") else "completa" if "completa" in verbo else "traer")
        if accion == "cerrar" and re.fullmatch(r"(esta |la )?pestana", app):
            def pestana():
                import escribir
                escribir.pulsar("ctrl+w")
            return Accion("Pestaña cerrada", pestana, "ok")
        if re.fullmatch(r"(esto|esta|esta ventana|la ventana|ventana|eso|todo)?", app):
            if accion == "traer":
                return None
            app = None
        elif re.fullmatch(r"(ventanas?|aplicacion|app)\s+(de\s+)?(.+)", app):
            app = re.sub(r"^(ventanas?|aplicacion|app)\s+(de\s+)?", "", app)
        if app is not None:
            app = re.sub(r"^(app|aplicacion|programa)\s+(de\s+)?", "", app)
            app = APPS.get(app, app)
            if accion == "cerrar" and app.lower() in WEBS:
                return None
        if app:
            nombre = app[:1].upper() + app[1:]
            hecho = {"cerrar": f"{nombre} cerrado", "minimizar": f"{nombre} minimizado", "maximizar": f"{nombre} maximizado",
                     "completa": f"{nombre} a pantalla completa", "traer": f"{nombre} al frente"}[accion]
        else:
            hecho = {"cerrar": "Ventana cerrada", "minimizar": "Ventana minimizada", "maximizar": "Ventana maximizada",
                     "completa": "Pantalla completa", "traer": ""}[accion]

        def win():
            ac = _acciones()
            if app and accion == "cerrar" and not ac.app_abierta(app):
                return f"{app} no estaba abierto"
            if not ac.ventana(accion, app):
                raise RuntimeError("No he podido hablar con el gestor de ventanas")
        return Accion(hecho, win, "cerrar" if accion == "cerrar" else "ok")

    # --- recordatorios y temporizadores
    m = re.match(r"^(?:recuerdame|recordarme|recuerda(?:me)?|avisame|avisa(?:me)?|pon(?:me)? un (?:recordatorio|aviso))\s+"
                 r"(?:(?:en|dentro de)\s+)?(.+)$", t)
    t_temp = re.match(r"^(?:pon(?:me)?|crea|activa)\s+(?:un |una )?(?:temporizador|alarma|cuenta atras)\s+(?:de|para dentro de|en|dentro de)\s+(.+)$", t)
    if m or t_temp:
        ac = _acciones()
        frase = (m or t_temp).group(1)
        seg = ac.duracion_dicha(frase)
        if seg:
            texto_aviso = re.sub(r"^.*?\b(horas?|h|minutos?|min|segundos?|seg|media hora|cuarto de hora)\b(\s+y media)?\s*", "", frase)
            texto_aviso = re.sub(r"^(que|de|para)\s+", "", texto_aviso).strip()
            texto_aviso = (texto_aviso[:1].upper() + texto_aviso[1:]) if texto_aviso else "¡Se acabó el tiempo!"
            h, mnt = divmod(seg // 60, 60)
            cuando = (f"{h} h" + (f" {mnt} min" if mnt else "")) if h else f"{mnt} min" if mnt else f"{seg} s"
            return Accion(f"Te aviso en {cuando}", lambda: ac.recordatorio(seg, texto_aviso) and None, "reloj")

    # --- ajustes por página («abre los ajustes del wifi»)
    m = re.match(r"^(?:abre|abreme|ve a|ensename|muestrame)\s+(?:los |las )?(?:ajustes|configuracion|preferencias|opciones)"
                 r"(?:\s+(?:de(?:l)?|de la|de los|el|la|para)\s+(.+))?$", t)
    if m:
        que = re.sub(r"^(la |el |los |las )+", "", (m.group(1) or "").strip())
        return Accion("Ajustes abiertos" + (f" · {que}" if que else ""), lambda: _acciones().abrir_ajustes(que) and None, "ajustes")

    # --- cuentas («cuánto es 25 por 4»)
    if re.match(r"^(cuanto|cuantos|calcula|cuanta)\b", t):
        r = _acciones().calcular(t)
        if r is not None:
            return Accion("", lambda: f"Son {r}" if r else "", "ok")

    # --- escribir lo que digo
    m = re.match(r"^\s*(?:escribe|escribeme|teclea|pon por escrito)[\s,:]+(.+)$", texto, re.I)
    if m:
        dicho = m.group(1).strip()

        def esc():
            import escribir
            escribir.escribir(dicho)
        return Accion(f"Escrito · {len(dicho.split())} palabras", esc, "escribir")

    # --- buscar en Google / YouTube
    m = re.match(r"^(?:busca(?:me)?|buscar|googlea)\s+(.+?)(?:\s+en\s+(google|youtube|internet|la web|el navegador))?$", t)
    if m:
        q = urllib.parse.quote_plus(m.group(1))
        if m.group(2) == "youtube":
            url = "https://www.youtube.com/results?search_query=" + q
            return Accion(f"Buscando en YouTube", lambda: lanzar("xdg-open", url), "web")
        url = "https://www.google.com/search?q=" + q
        return Accion("Buscando en Google", lambda: lanzar("xdg-open", url), "web")

    # --- tareas («apúntame entregar la práctica para el viernes»): salen en el resumen del día
    m = re.match(r"^\s*(?:ap[uú]ntame|apunta(?:r)?|an[oó]tame|anota(?:r)?|a[ñn][aá]de(?:me)? a (?:mis |las )?tareas|"
                 r"pon(?:me)? en (?:mis |las )?tareas)(?:\s+que)?[\s,:]+(.+)$", texto, re.I)
    if m:
        import importlib.util
        for d in (Path(__file__).resolve().parent.parent / "isla", Path("/usr/local/share/aurora/isla")):
            if (d / "tareas.py").exists():
                spec = importlib.util.spec_from_file_location("tareas", d / "tareas.py")
                tareas = importlib.util.module_from_spec(spec)
                spec.loader.exec_module(tareas)
                tarea, vence = tareas.separar(m.group(1))
                if tarea:
                    cuando = tareas.cuando_bonito(vence)
                    return Accion(f"Apuntado: {tarea}" + (f" {cuando}" if cuando else ""), lambda: tareas.anadir(tarea, vence) and None, "ok")
                break

    # --- captura, hora
    if re.search(r"\b(haz|hazme|saca)( una)? captura( de pantalla)?\b|^captura( de pantalla)?$", t):
        return Accion("Captura guardada en Imágenes", lambda: lanzar("spectacle", "-b", "-n", "-f"), "captura")
    if re.search(r"\bque hora es\b|\bhora es\b", t):
        return Accion("", lambda: "Son las " + time.strftime("%H:%M"), "reloj")

    if re.fullmatch(r"pon(me)? (el |la )?(" + "|".join(map(re.escape, APPS)) + ")", t):
        return _app_o_web(re.sub(r"^pon(me)? (el |la )?", "", t))

    # --- abrir apps, webs y carpetas («abre X», «lanza X»...). Varias: «abre spotify y chrome» → IA
    m = re.match(r"^(?:abre|abreme|abrir|lanza|inicia|ejecuta|arranca|entra en|ve a|vete a|llevame a)\s+(.+)$", t)
    if m and re.match(r"^(el |un |este |ese )?(comando|script|programa para|codigo)\b", m.group(1)):
        return None                                   # «ejecuta el comando de…»: eso lo hace la IA
    if m and not re.search(r"\b(y|luego|despues|entonces)\b", m.group(1)):
        return _app_o_web(m.group(1))

    return None


def interpretar_varias(texto):
    """«abre Spotify y Chrome» / «sube el volumen y pon la siguiente» → [Accion, Accion] (o None)."""
    t = normal(texto)
    if not re.search(r"\b(y|luego|despues|y despues|y luego)\b", t) and "," not in texto:
        return None
    partes = [p for p in re.split(r"\s*,\s*(?:y\s+)?|\s+(?:y luego|y despues|luego|despues|y)\s+", texto) if p.strip()]
    if len(partes) < 2 or len(partes) > 4:
        return None
    verbo = normal(partes[0]).split()[0] if normal(partes[0]) else ""
    acciones = []
    for i, p in enumerate(partes):
        a = interpretar(p)
        if a is None and i and verbo in ("abre", "abreme", "cierra", "lanza", "inicia"):
            a = interpretar(f"{verbo} {p}")              # «abre Spotify y Chrome»
        if a is None or a.pregunta:
            return None
        if a.icono == "app" and not getattr(a, "conocida", False):
            try:                                       # «abre una terminal y en ella…»: si no es una app de verdad, IA
                if _acciones().buscar_app(a.app, minimo=60)[0] is None:
                    return None
            except Exception:
                return None
        acciones.append(a)
    # «abre chrome y busca X»: la búsqueda ya se abre en Chrome, no hace falta una ventana vacía antes
    if len(acciones) >= 2 and getattr(acciones[0], "app", "") == "Google Chrome" and acciones[1].icono == "web":
        acciones = acciones[1:]
    # «…y escribe X» / «…en ella / en esa…» después de abrir algo: hacerlo dentro de la app → IA
    if re.search(r"\b(en ella|en el|en esa|en ese|en la misma|ahi|dentro)\b", t) and any(a.icono == "app" for a in acciones):
        return None
    return acciones


# --------------------------------------------------------------------------- todo junto
def hacer(texto, avisar, pedir_permiso, parar=None):
    """Ejecuta la orden dicha. Cuenta lo que pasa a la isla con avisar({...}).
    pedir_permiso(pregunta, boton, detalle) → True/False (se responde desde la isla o con la voz)."""
    def contar(e):                           # lo que se dice a la isla también queda en la memoria
        if e.get("estado") in ("hecho", "error") and e.get("icono") != "auraxia":
            try:
                _memoria().anotar_orden(texto, e.get("texto") or "", ok=e.get("estado") == "hecho" and e.get("icono") != "no",
                                        via="regla")
            except Exception:
                pass
        avisar(e)
    _PERMISO[0] = pedir_permiso
    try:
        _hacer(texto, contar, pedir_permiso, parar)
    finally:
        _PERMISO[0] = None


def _hacer(texto, avisar, pedir_permiso, parar=None):
    # «crea un archivo x y luego escribe en él hola» / «…y ábrelo»: por partes, con la memoria entre medias
    try:
        cadena = None if frase_whatsapp(texto) else dividir_cadena(texto)
    except Exception:
        cadena = None
    if cadena:
        pasos = [interpretar(p) for p in cadena]
        if all(a is not None and not a.pregunta for a in pasos):
            hechos, app = [], ""
            for i, a in enumerate(pasos):
                if i and pasos[i - 1].icono == "app" and a.icono == "escribir":
                    time.sleep(2.5)
                try:
                    r = a.fn()
                except Exception as e:
                    hechos.append(str(e)[:70])
                    break                             # si falla un paso, los siguientes dependen de él
                if isinstance(r, tuple):
                    r, app = r
                hechos.append(r if isinstance(r, str) and r else a.hecho)
            avisar({"estado": "hecho", "texto": " · ".join(h for h in hechos if h)[:110] or "Hecho", "icono": "ok", "app": app})
            return
        _con_ia(texto, avisar, pedir_permiso, parar)   # alguna parte no es de las de siempre: todo a la IA
        return
    varias = None if frase_crear(texto) else interpretar_varias(texto)
    if varias:
        hechos, app = [], ""
        for i, a in enumerate(varias):
            if i and varias[i - 1].icono == "app" and a.icono == "escribir":
                time.sleep(2.5)                        # que la app recién abierta esté delante
            try:
                r = a.fn()
            except Exception as e:
                hechos.append(str(e)[:60])
                continue
            if isinstance(r, tuple):
                r, app = r
            hechos.append(r if isinstance(r, str) and r else a.hecho)
        avisar({"estado": "hecho", "texto": " · ".join(h for h in hechos if h)[:110] or "Hecho", "icono": "ok", "app": app})
        return
    accion = interpretar(texto)
    if accion is not None:
        if accion.pregunta and not pedir_permiso(accion.pregunta, accion.boton or "Sí", texto):
            avisar({"estado": "hecho", "texto": "Cancelado, no he hecho nada", "icono": "no"})
            return
        try:
            r = accion.fn()
        except Exception as e:
            if accion.icono == "app":            # no hay app con ese nombre: que lo intente la IA
                _con_ia(texto, avisar, pedir_permiso, parar)
                return
            avisar({"estado": "error", "texto": str(e)[:90] or "No he podido hacerlo"})
            return
        app = ""
        if isinstance(r, tuple):
            r, app = r
        avisar({"estado": "hecho", "texto": (r if isinstance(r, str) and r else accion.hecho), "icono": accion.icono,
                "app": app})
        return
    _con_ia(texto, avisar, pedir_permiso, parar)


def _con_ia(texto, avisar, pedir_permiso, parar):
    """Lo que no son órdenes de siempre: la IA local de Auraxia hace los pasos (control.py)."""
    for d in (DIR.parent / "auraxia", Path("/usr/local/share/aurora/auraxia")):
        if (d / "control.py").exists():
            sys.path.insert(0, str(d))
            break
    import control
    try:
        import auraxia
        modelo = auraxia.leer_conf()["modelo_local"]
    except Exception:
        modelo = "qwen3.5:9b"

    final = {"texto": "", "imagenes": False}

    def evento(e):
        tipo = e.get("tipo")
        if tipo == "paso" and e.get("estado") == "marcha":
            avisar({"estado": "trabajando", "texto": e.get("texto") or "Auraxia está en ello…"})
        elif tipo == "permiso":
            si = pedir_permiso(e.get("titulo") or "¿Hago esto?", "Sí", e.get("comando") or "")
            agente.responder(e["id"], si)
        elif tipo == "texto":
            final["texto"] = e.get("texto") or ""
        elif tipo == "imagenes-fin":
            final["imagenes"] = bool(e.get("rutas"))

    agente = control.Agente(modelo, evento, voz=True)
    if parar is not None:
        agente.parar = parar
    avisar({"estado": "trabajando", "texto": "Auraxia está en ello…"})
    agente.hacer(texto + "\n\n(Te lo he pedido por voz: hazlo y responde con UNA frase muy corta, sin markdown.)")
    if final["imagenes"]:
        avisar({"estado": "nada"})           # la isla ya enseña la imagen con sus botones
        return
    limpio = re.sub(r"[*_#`>]", "", final["texto"]).strip().split("\n")[0]
    avisar({"estado": "hecho", "texto": limpio[:110] or "Hecho", "icono": "auraxia", "completa": final["texto"]})


if __name__ == "__main__":
    for frase in sys.argv[1:] or ["abre spotify"]:
        clave, resto = quitar_palabra_clave(frase)
        print(f"{frase!r:45} → {interpretar(resto)!r}{'  (con palabra clave)' if clave else ''}")
