"""Motor de traducción de Aurora: sin internet y en el procesador (no usa la gráfica).

Usa modelos pequeños de traducción (los de Argos Translate, unos 100 MB por idioma) con
CTranslate2, la misma librería que ya usa el dictado (Whisper). Traduce un párrafo en
menos de un segundo.

  - Idiomas: inglés, francés, alemán, italiano y portugués → español; español → inglés.
    Lo que no es inglés pasa por el inglés si no hay modelo directo (francés → inglés → español).
  - El idioma se detecta solo (palabras típicas de cada idioma; sin modelos ni internet).
  - Si faltan los modelos, traduce con la IA local (Ollama), más lenta pero igual de privada.

Modelos en /usr/local/share/aurora/traductor-modelos/<origen>_<destino>/ (los descarga el instalador).
"""
import json
import os
import re
import threading
import unicodedata
import urllib.request
from pathlib import Path

MODELOS = Path(os.environ.get("AURORA_TRADUCTOR_MODELOS", "/usr/local/share/aurora/traductor-modelos"))
OLLAMA = os.environ.get("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
if not OLLAMA.startswith("http"):
    OLLAMA = "http://" + OLLAMA

NOMBRES = {"es": "Español", "en": "Inglés", "fr": "Francés", "de": "Alemán", "it": "Italiano", "pt": "Portugués"}

# palabras muy frecuentes de cada idioma (las que casi no comparten entre sí)
_PALABRAS = {
    "es": "el la los las de del que y en un una es por con para no se lo su al como más pero sus le ya o este sí porque esta "
          "entre cuando muy sin sobre también me hasta hay donde quien desde todo nos durante todos uno les ni contra "
          "otros ese eso ante ellos e esto mí antes algunos qué unos yo otro otras otra él tanto esa estos mucho "
          "quienes nada muchos cual poco ella estar estas algunas algo nosotros tengo tienes hola gracias puedes",
    "en": "the of and to in is that for it as was with be by on not he this are or his from at which but have an they "
          "you were her she there been one all we their has would when if will what can more so about out up into "
          "do your them some could these than other then its only my how our should just because does don't it's "
          "i'm you're we're can't won't there's",
    "fr": "le la les de des du et est un une que qui dans en pour pas sur au aux ce cette il elle ils elles nous vous "
          "sont avec mais ou où par plus ne se son sa ses leur être avoir fait c'est je tu très aussi comme",
    "de": "der die das und ist nicht ein eine zu den von mit sich des auf für im dem auch es an als nach wie aber "
          "noch wird bei oder nur um vor zur bis mehr durch man sein wurde sind ich du wir ihr sie kann über",
    "it": "il lo la gli le di del della che e è un una per non in con su da sono come anche ma più questo questa "
          "ci si ha hanno essere al alla dei delle nel nella io tu lui lei noi voi loro molto perché",
    "pt": "o a os as de do da dos das que e é um uma para não em com por se mais mas como no na nos nas ao à seu sua "
          "foi são ser ter está muito também ele ela eles você vocês isso este esta já quando porque",
}
_SETS = {k: set(v.split()) for k, v in _PALABRAS.items()}


def _sin_tildes(t):
    return "".join(c for c in unicodedata.normalize("NFD", t) if unicodedata.category(c) != "Mn")


def detectar(texto):
    """Idioma del texto: es, en, fr, de, it o pt (por defecto en)."""
    t = texto.lower()
    palabras = re.findall(r"[a-zà-ÿ']+", t)
    if not palabras:
        return "en"
    puntos = {k: 0.0 for k in _SETS}
    for p in palabras:
        for k, s in _SETS.items():
            if p in s:
                puntos[k] += 1
    # letras que delatan
    if re.search(r"[ñ¿¡]", t):
        puntos["es"] += 3
    if re.search(r"[ãõ]|ção|ções", t):
        puntos["pt"] += 3
    if re.search(r"[ßäöü]", t):
        puntos["de"] += 3
    if re.search(r"[èêëç]|\b(l|d|qu|n|c|j)'", t):
        puntos["fr"] += 1.5
    mejor = max(puntos, key=puntos.get)
    return mejor if puntos[mejor] > 0 else "en"


def destino_para(origen, preferido="es"):
    """Al español; si ya está en español, al inglés."""
    return "en" if origen == preferido else preferido


# ------------------------------------------------------------------ modelos (CTranslate2)
class _Modelo:
    def __init__(self, carpeta):
        import ctranslate2
        import sentencepiece
        self.dir_modelo = carpeta
        hilos = max(1, min(4, (os.cpu_count() or 2) // 2))
        self.traductor = ctranslate2.Translator(str(carpeta / "model"), device="cpu",
                                                inter_threads=1, intra_threads=hilos)
        self.sp = sentencepiece.SentencePieceProcessor(model_file=str(carpeta / "sentencepiece.model"))
        self.prefijo = None
        try:
            meta = json.loads((carpeta / "metadata.json").read_text())
            if meta.get("target_prefix"):
                self.prefijo = meta["target_prefix"]
        except (OSError, ValueError):
            pass

    def traducir(self, frases):
        if not frases:
            return []
        trozos = [self.sp.encode(f, out_type=str) for f in frases]
        prefijo = [[self.prefijo]] * len(trozos) if self.prefijo else None
        res = self.traductor.translate_batch(trozos, target_prefix=prefijo, beam_size=2, max_batch_size=32,
                                            replace_unknowns=True, max_decoding_length=256, length_penalty=0.2)
        salida = []
        for r in res:
            toks = r.hypotheses[0]
            if self.prefijo and toks and toks[0] == self.prefijo:
                toks = toks[1:]
            salida.append(self.sp.decode(toks).strip())
        return salida


_cache = {}
_cerrojo = threading.Lock()


def carpeta_par(origen, destino):
    """Carpeta del modelo origen→destino (la de dentro del paquete que tiene «model/»)."""
    base = MODELOS / f"{origen}_{destino}"
    if (base / "model" / "model.bin").is_file():
        return base
    if base.is_dir():
        for d in base.iterdir():
            if (d / "model" / "model.bin").is_file() and (d / "sentencepiece.model").is_file():
                return d
    return None


def _modelo(origen, destino):
    clave = (origen, destino)
    with _cerrojo:
        if clave not in _cache:
            c = carpeta_par(origen, destino)
            _cache[clave] = _Modelo(c) if c else None
        return _cache[clave]


def ruta(origen, destino):
    """Lista de pares a usar: directo o pasando por el inglés. None si no hay modelos."""
    if origen == destino:
        return []
    if carpeta_par(origen, destino):
        return [(origen, destino)]
    if origen != "en" and destino != "en" and carpeta_par(origen, "en") and carpeta_par("en", destino):
        return [(origen, "en"), ("en", destino)]
    return None


def hay_modelos():
    try:
        import ctranslate2  # noqa: F401
        import sentencepiece  # noqa: F401
    except ImportError:
        return False
    return carpeta_par("en", "es") is not None


# ------------------------------------------------------------------ frases
_FIN = re.compile(r"(?<=[.!?…:;])\s+(?=[\"«“¿¡(\[]?[A-ZÁÉÍÓÚÑÀ-Ý0-9])")


def frases(texto):
    """Divide en frases conservando los saltos de línea (cada línea se traduce aparte)."""
    salida = []   # (frase, separador que va detrás)
    for linea in texto.split("\n"):
        partes = [p for p in _FIN.split(linea.strip()) if p.strip()]
        for i, p in enumerate(partes):
            salida.append((p.strip(), " " if i < len(partes) - 1 else "\n"))
        if not partes:
            salida.append(("", "\n"))
    return salida


def traducir(texto, origen=None, destino=None, usar_ia=True):
    """Devuelve (traducción, origen, destino, motor). motor: «local», «ia» o «»."""
    texto = (texto or "").strip()
    if not texto:
        return "", origen or "en", destino or "es", ""
    origen = origen or detectar(texto)
    destino = destino or destino_para(origen)
    if origen == destino:
        return texto, origen, destino, ""
    pares = None
    try:
        import ctranslate2  # noqa: F401
        import sentencepiece  # noqa: F401
        pares = ruta(origen, destino)
    except ImportError:
        pares = None
    if pares:
        trozos = frases(texto)
        actual = [f for f, _ in trozos]
        for o, d in pares:
            m = _modelo(o, d)
            indices = [i for i, f in enumerate(actual) if f]
            hechas = m.traducir([actual[i] for i in indices])
            for i, t in zip(indices, hechas):
                actual[i] = t
        res = "".join(f + sep for f, (_, sep) in zip(actual, trozos)).strip()
        return res, origen, destino, "local"
    if usar_ia:
        r = traducir_ia(texto, origen, destino)
        if r:
            return r, origen, destino, "ia"
    return "", origen, destino, ""


def traducir_ia(texto, origen, destino, modelo=None):
    """Plan B: la IA local (Ollama). Más lenta; libera la gráfica en cuanto acaba."""
    modelo = modelo or _modelo_ollama()
    cuerpo = {
        "model": modelo, "stream": False, "think": False, "keep_alive": "30s",
        "messages": [
            {"role": "system", "content": "Eres un traductor. Devuelve SOLO la traducción, sin comillas ni explicaciones, "
                                          "conservando los saltos de línea, los comandos y el código tal cual."},
            {"role": "user", "content": f"Traduce del {NOMBRES.get(origen, origen).lower()} al "
                                        f"{NOMBRES.get(destino, destino).lower()}:\n\n{texto}"},
        ],
        "options": {"temperature": 0.1},
    }
    try:
        req = urllib.request.Request(OLLAMA + "/api/chat", data=json.dumps(cuerpo).encode(),
                                     headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=60) as r:
            return (json.load(r).get("message", {}).get("content") or "").strip()
    except Exception:
        return ""


def _modelo_ollama():
    try:
        conf = json.loads((Path.home() / ".config" / "auraxia" / "config.json").read_text())
        return conf.get("modelo_local") or "qwen3.5:9b"
    except (OSError, ValueError):
        return "qwen3.5:9b"


if __name__ == "__main__":
    import sys
    t = " ".join(sys.argv[1:]) or sys.stdin.read()
    res, o, d, m = traducir(t)
    print(f"[{o}→{d} · {m or 'sin modelo'}]\n{res}")
