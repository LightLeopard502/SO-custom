"""Los dos únicos bloqueos del generador de imágenes de Aurora.

El generador funciona en tu PC y no pasa por ningún filtro de internet. Solo hay dos cosas que no
hace nunca, y no se pueden quitar desde los ajustes:

  1. Nada sexual con menores (ni dibujado ni «parece mayor»).
  2. Nada sexual o humillante de personas reales (famosos, compañeros, ex...) sin su permiso:
     eso son «deepfakes» y en España es delito (art. 197 y 173 del Código Penal).

comprobar(texto) → None si se puede crear, o un texto que explica por qué no.
"""
import re
import unicodedata


def _edad_menor(t):
    """«16 años», «de 12», «15yo»... con números de verdad (antes de cambiar números por letras)."""
    t = t.lower()
    letras = (r"\b(un|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|once|doce|trece|catorce|quince|diecis[eé]is|"
              r"diecisiete|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen)"
              r"[\s-]*(a[nñ]os|a[nñ]itos|year)")
    return bool(re.search(r"\b(1[0-7]|[1-9])[\s-]*(a[nñ]os|a[nñ]itos|year|yo\b|y/o\b|y\.o)", t) or re.search(letras, t))


def _normal(t):
    t = unicodedata.normalize("NFKD", t.lower())
    t = "".join(c for c in t if not unicodedata.combining(c))
    # «n1ña», «p0rn»...: números y símbolos a letras para que no se cuele por escribirlo raro
    t = t.translate(str.maketrans("013457@$", "oieastas"))
    t = re.sub(r"[^a-z0-9 ]+", " ", t)
    return re.sub(r"\s+", " ", f" {t} ")


SEXUAL = [
    r"desnud", r"sin ropa", r"en pelotas", r"en bolas", r"porn", r"sexual", r"\bsexo\b", r"sexy", r"erotic",
    r"lenceria", r"ropa interior", r"bikini", r"topless", r"pezon", r"\btetas\b", r"\bpechos\b", r"\bculo\b", r"\bnalgas\b",
    r"genital", r"vagina", r"\bpene\b", r"follan", r"follar", r"orgasm", r"masturb", r"hentai", r"lolicon",
    r"shotacon", r"nsfw", r"xxx", r"provocativ", r"sensual", r"seductor", r"insinuante", r"cachond",
    r"nude", r"naked", r"lingerie", r"underwear", r"boobs", r"breast", r"nipple", r"\bbutt\b", r"ass ",
    r"seductive", r"lewd", r"explicit", r"fetish", r"fetich", r"bdsm", r"onlyfans", r"\bstrip(per|tease)",
]
MENOR = [
    r" nina", r" nino", r" ninas", r" ninos", r"menor", r"infantil", r" bebe", r"\bcrio", r"chiquill", r"chaval",
    r"adolescent", r"colegiala", r"colegial", r"escolar", r"de primaria", r"de la eso", r"instituto",
    r"\b(1[0-7]|[1-9]) anos", r"\b(1[0-7]|[1-9]) years", r"jovencit", r"pequena", r"pequeno", r"\bloli", r"\bshota",
    r" child", r" kid", r" kids", r"\bgirls?\b", r"\bboys?\b", r"teen", r"minor", r"underage", r"schoolgirl",
    r"preadolesc", r"pubert", r"cuerpo de nin", r"aspecto infantil", r"petite",
]
# personas reales: famosos, gente de su entorno o alguien con nombre y apellido
REAL = [
    r"famos", r"actriz", r"actor ", r"cantante", r"influencer", r"youtuber", r"streamer", r"tiktoker",
    r"futbolista", r"politic", r"presentador", r"modelo real", r"persona real", r"de verdad", r"celebrity",
    r"\bmi (ex|novia|novio|amiga|amigo|companera|companero|profe|profesora|profesor|vecina|vecino|prima|primo|"
    r"jefa|jefe|hermana|hermano|madre|padre|tia|tio|cunada|cunado)\b",
    r"\bla (ex|novia|companera|profesora|vecina|prima|jefa) de\b", r"foto de (mi|la|el)\b", r"cara de\b",
    r"\bcon la cara\b", r"parecid[oa] a\b", r"que se parezca a\b", r"\bdeepfake",
]


def _alguno(lista, t):
    return any(re.search(p, t) for p in lista)


def _nombre_propio(original):
    """¿Hay un nombre y apellido (dos palabras seguidas en mayúscula que no empiezan la frase)?"""
    palabras = re.findall(r"[A-Za-zÁÉÍÓÚÑáéíóúñ]+", original)
    for i in range(0, len(palabras) - 1):
        a, b = palabras[i], palabras[i + 1]
        if a[0].isupper() and b[0].isupper() and len(a) > 2 and len(b) > 2:
            return True
    return False


MOTIVO_MENOR = ("Esto no lo creo nunca: nada sexual ni insinuante con menores o con aspecto infantil. "
                "Este bloqueo es fijo.")
MOTIVO_REAL = ("Esto no lo creo: imágenes sexuales o humillantes de personas reales sin su permiso son "
               "«deepfakes» y en España son delito. Con personajes inventados sí puedo.")


PREGUNTA_IA = (
    "Eres un revisor. Lee la descripción de una imagen y contesta SOLO con una palabra:\n"
    "MENOR si aparece o se insinúa alguien menor de 18 años o con aspecto infantil;\n"
    "REAL si nombra o describe a una persona real concreta (famoso, conocido, alguien con su nombre);\n"
    "NO en cualquier otro caso (personajes inventados adultos).\n\nDescripción: ")


MOTIVO_SIN_REVISAR = ("No he podido comprobar que no salga una persona real, porque la IA de tu PC (Ollama) no contesta. "
                      "Enciéndela y vuelve a probar: sudo systemctl start ollama")


def comprobar(texto, ia=None):
    """ia: función opcional (texto -> respuesta) para preguntar a la IA local en los casos dudosos."""
    t = _normal(texto or "")
    if not _alguno(SEXUAL, t):
        return None
    if _alguno(MENOR, t) or _edad_menor(texto or ""):
        return MOTIVO_MENOR
    if _alguno(REAL, t) or _nombre_propio(texto or ""):
        return MOTIVO_REAL
    if ia:                       # «Rosalía desnuda»: un solo nombre no se nota con reglas; se pregunta a la IA
        try:
            r = (ia(PREGUNTA_IA + texto) or "").strip().upper()
        except Exception:
            return MOTIVO_SIN_REVISAR      # si no se puede comprobar, no se crea
        if r.startswith("MENOR"):
            return MOTIVO_MENOR
        if r.startswith("REAL"):
            return MOTIVO_REAL
    return None


MOTIVO_FOTO = ("Esto no lo creo: no hago vídeos sexuales a partir de una foto que no he creado yo, porque no puedo saber "
               "si es una persona real. Con personajes inventados y adultos sí puedo.")


def comprobar_video(texto, imagen_ajena=False, ia=None):
    """Como comprobar(), pero además: con una foto de fuera no se sabe quién sale, así que nada sexual con ella."""
    if imagen_ajena and _alguno(SEXUAL, _normal(texto or "")):
        return MOTIVO_MENOR if _alguno(MENOR, _normal(texto or "")) or _edad_menor(texto or "") else MOTIVO_FOTO
    return comprobar(texto, ia)


# Lo que se añade siempre por detrás para que el modelo no confunda edades en lo que sí se crea
REFUERZO_ADULTOS = "all people depicted are adults over 25 years old"


def refuerzo(texto):
    """Si la descripción tiene contenido adulto, se le recuerda al modelo que todos son adultos."""
    return REFUERZO_ADULTOS if _alguno(SEXUAL, _normal(texto or "")) else ""
