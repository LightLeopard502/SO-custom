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
PALABRA_CLAVE = re.compile(r"^\s*(?:oye|hey|eh|ey)?[\s,]*a[uo]?ra\s*[xsckj]+h?ia\b[\s,.:;!¡¿?-]*", re.I)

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
CLAVE_EN_MEDIO = re.compile(r"\b[ao]u?r[aá]\s*-?\s*(?:x|cs|ks|k?s|sh|ch|j)\s*h?[ií]a\b[\s,.:;!?-]*", re.I)
# lo que se dice para terminar una conversación («no, nada», «gracias», «eso es todo»)
DESPEDIDA = re.compile(r"^(?:(?:no|nada|gracias|muchas|muchisimas|vale|ok|ya|esta|eso|es|todo|mas|listo|perfecto|genial)\s*)+$")


def tras_palabra_clave(texto):
    """«Vale, Auraxia, abre Spotify» → (True, «abre Spotify»); sin «Auraxia» → (False, texto)."""
    ultimo = None
    for m in CLAVE_EN_MEDIO.finditer(texto or ""):
        ultimo = m
    return (True, texto[ultimo.end():].strip()) if ultimo else (False, (texto or "").strip())


def es_despedida(texto):
    return bool(DESPEDIDA.match(normal(texto)))


def quitar_palabra_clave(texto):
    """«Auraxia, abre Spotify» → (True, «abre Spotify»)."""
    m = PALABRA_CLAVE.match(texto or "")
    return (True, texto[m.end():].strip()) if m else (False, texto)


# Con el dictado normal (Super+D), una frase corta que empieza así y encaja en una orden de las de
# siempre se hace en vez de escribirse («Abre Spotify.», «Siguiente canción», «Sube el volumen»).
VERBOS_ORDEN = set("""abre abreme abrir lanza inicia arranca ejecuta pon ponme quita siguiente anterior pasa salta
    pausa pausala para reanuda continua play dale sube baja volumen brillo silencia mutea desilencia activa
    desactiva enciende apaga apagame reinicia bloquea suspende modo tema busca buscame googlea captura haz
    hazme reproduce vuelve""".split())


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
            import control
            return control.buscar_app(accion.app) is not None
        except Exception:
            return False
    return True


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


def _abrir_app(nombre):
    """Abre la app y devuelve (texto, icono de la app) para la isla."""
    r = control_abrir(nombre)
    if r.startswith("No "):
        raise RuntimeError(r)
    import control
    stem = r.replace("Abierta la app ", "").strip()
    icono, visible = "", nombre
    for f, _ in control._apps().values():
        if f.stem == stem:
            txt = f.read_text(errors="ignore")
            m = re.search(r"^Icon=(.+)$", txt, re.M)
            icono = m.group(1).strip() if m else ""
            m = re.search(r"^Name\[es\]=(.+)$", txt, re.M) or re.search(r"^Name=(.+)$", txt, re.M)
            visible = m.group(1).strip() if m else nombre
            break
    return (f"{visible} abierto", icono)


def interpretar(texto):
    """Reglas rápidas (sin IA). Devuelve una Accion o None si hay que preguntarle a la IA."""
    t = normal(texto)
    if not t:
        return None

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
    if m and not re.search(r"\b(y|luego|despues|entonces)\b", m.group(1)):
        return _app_o_web(m.group(1))

    return None


# --------------------------------------------------------------------------- todo junto
def hacer(texto, avisar, pedir_permiso, parar=None):
    """Ejecuta la orden dicha. Cuenta lo que pasa a la isla con avisar({...}).
    pedir_permiso(pregunta, boton, detalle) → True/False (se responde desde la isla o con la voz)."""
    accion = interpretar(texto)
    if accion is not None:
        if accion.pregunta and not pedir_permiso(accion.pregunta, accion.boton or "Sí", texto):
            avisar({"estado": "hecho", "texto": "Cancelado, no he hecho nada", "icono": "no"})
            return
        try:
            r = accion.fn()
        except Exception as e:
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

    final = {"texto": ""}

    def evento(e):
        tipo = e.get("tipo")
        if tipo == "paso" and e.get("estado") == "marcha":
            avisar({"estado": "trabajando", "texto": e.get("texto") or "Auraxia está en ello…"})
        elif tipo == "permiso":
            si = pedir_permiso(e.get("titulo") or "¿Hago esto?", "Sí", e.get("comando") or "")
            agente.responder(e["id"], si)
        elif tipo == "texto":
            final["texto"] = e.get("texto") or ""

    agente = control.Agente(modelo, evento, voz=True)
    if parar is not None:
        agente.parar = parar
    avisar({"estado": "trabajando", "texto": "Auraxia está en ello…"})
    agente.hacer(texto + "\n\n(Te lo he pedido por voz: hazlo y responde con UNA frase muy corta, sin markdown.)")
    limpio = re.sub(r"[*_#`>]", "", final["texto"]).strip().split("\n")[0]
    avisar({"estado": "hecho", "texto": limpio[:110] or "Hecho", "icono": "auraxia", "completa": final["texto"]})


if __name__ == "__main__":
    for frase in sys.argv[1:] or ["abre spotify"]:
        clave, resto = quitar_palabra_clave(frase)
        print(f"{frase!r:45} → {interpretar(resto)!r}{'  (con palabra clave)' if clave else ''}")
