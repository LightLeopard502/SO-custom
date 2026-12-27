"""Las automatizaciones: cómo son, cómo se entienden de una frase y cómo se cuentan en pantalla.

Una automatización es un «cuando» y unos pasos. Solo puede hacer lo que hay aquí: mover o copiar
archivos (nunca los borra ni los pisa), avisar, abrir algo, y poner un modo, el tema o el volumen.
La frase la entiende la IA del PC (Ollama); si no está, se entienden las formas más normales de decirlo.

  ~/.config/aurora/automatizaciones.json   la lista
"""
import fcntl
import json
import os
import re
import subprocess
import sys
import time
import unicodedata
import urllib.request
import uuid
from pathlib import Path

HOME = Path.home()
DIR = Path(__file__).resolve().parent
CONF = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config")) / "aurora" / "automatizaciones.json"

DIAS = ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"]
# clase de archivo: (cómo se dice, extensiones, nombre suelto)
CLASES = {
    "pdf": ("un PDF", "pdf", "PDF"),
    "imagen": ("una imagen", "jpg jpeg png webp heic gif avif svg bmp tiff", "Imagen"),
    "video": ("un vídeo", "mp4 mkv mov webm avi m4v", "Vídeo"),
    "audio": ("un audio", "mp3 wav flac m4a ogg opus", "Audio"),
    "documento": ("un documento", "pdf doc docx odt txt md rtf xls xlsx ods csv ppt pptx odp", "Documento"),
    "comprimido": ("un comprimido", "zip rar 7z gz xz bz2 tar tgz zst", "Comprimido"),
    "cualquiera": ("", "", "Archivo"),
}
MODOS = {"concentracion": "concentración", "examen": "examen", "cine": "cine"}
COLORES = {"archivo": "#2E8BFF", "hora": "#5B6CFF", "inicio": "#34C759", "usb": "#8E8EA0", "mover": "#7C4DFF", "copiar": "#7C4DFF",
           "copia": "#7C4DFF", "avisar": "#FF9F0A", "abrir": "#22B8E0", "modo": "#5B6CFF", "tema": "#5B5A72", "volumen": "#FF2D78"}
ICONOS = {"archivo": "descarga", "hora": "hora", "inicio": "energia", "usb": "externo", "mover": "carpeta", "copiar": "carpeta",
          "copia": "carpeta", "avisar": "campana", "abrir": "abrir", "modo": "luna", "tema": "aspecto", "volumen": "sonido"}


# ------------------------------------------------------------------ la lista
def leer():
    try:
        d = json.loads(CONF.read_text(encoding="utf-8"))
        return d if isinstance(d, list) else []
    except (OSError, ValueError):
        return []


def cambiar(fn):
    """Lee la lista, la cambia con fn(lista) -> lista y la guarda (la ventana y la isla no se pisan)."""
    CONF.parent.mkdir(parents=True, exist_ok=True)
    with open(CONF.with_suffix(".bloqueo"), "w") as llave:
        fcntl.flock(llave, fcntl.LOCK_EX)
        lista = fn(leer())
        tmp = CONF.with_suffix(".nuevo")
        tmp.write_text(json.dumps(lista, ensure_ascii=False, indent=1), encoding="utf-8")
        tmp.replace(CONF)
        return lista


def guardar(auto):
    def fn(lista):
        for i, a in enumerate(lista):
            if a["id"] == auto["id"]:
                lista[i] = auto
                return lista
        return [auto] + lista
    cambiar(fn)


def borrar(ident):
    cambiar(lambda lista: [a for a in lista if a["id"] != ident])


# ------------------------------------------------------------------ carpetas
def simple(t):
    t = unicodedata.normalize("NFD", str(t or "").lower())
    return "".join(c for c in t if unicodedata.category(c) != "Mn").strip()


_xdg = {}


def _propias():
    """Descargas, Documentos... (se llamen como se llamen en este PC)."""
    if not _xdg:
        for clave, nombre in (("DOWNLOAD", "Descargas"), ("DOCUMENTS", "Documentos"), ("DESKTOP", "Escritorio"),
                              ("PICTURES", "Imágenes"), ("VIDEOS", "Vídeos"), ("MUSIC", "Música")):
            try:
                r = subprocess.run(["xdg-user-dir", clave], capture_output=True, text=True).stdout.strip()
            except OSError:
                r = ""
            _xdg[simple(nombre)] = Path(r) if r and Path(r) != HOME else HOME / nombre
    return _xdg


def carpeta(texto, existe=False):
    """La carpeta de la que se habla («Facturas», «Documentos/Facturas», «~/webs»), siempre dentro de tu
    carpeta personal. Con «existe», None si no hay ninguna así."""
    partes = [p for p in re.split(r"\s*(?:/|›|>)\s*", re.sub(r"^(~|\$HOME|" + re.escape(str(HOME)) + r")(?=/|$)", "", str(texto or "").strip())) if p not in ("", ".", "..")]
    if not partes:
        return None
    propias = _propias()
    if simple(partes[0]) in propias:
        ruta = propias[simple(partes[0])]
        partes = partes[1:]
    else:
        ruta = None
        # ¿ya hay una carpeta con ese nombre? (en tu carpeta personal o dentro de las tuyas)
        for base in (HOME, propias["documentos"], propias["escritorio"], propias["imagenes"], HOME / "Proyectos"):
            try:
                ruta = next((d for d in sorted(base.iterdir()) if d.is_dir() and not d.name.startswith(".") and simple(d.name) == simple(partes[0])), None)
            except OSError:
                ruta = None
            if ruta:
                partes = partes[1:]
                break
        if not ruta:
            if existe:
                return None
            ruta = propias["documentos"]
    for p in partes:
        try:
            igual = next((d.name for d in ruta.iterdir() if d.is_dir() and simple(d.name) == simple(p)), p)
        except OSError:
            igual = p
        ruta = ruta / igual
    return ruta if not existe or ruta.is_dir() else None


def bonita(ruta):
    """/home/yo/Documentos/Facturas -> Documentos › Facturas"""
    try:
        r = Path(ruta).relative_to(HOME)
    except ValueError:
        return str(ruta)
    return " › ".join(r.parts) or "Tu carpeta personal"


# ------------------------------------------------------------------ dejarla en condiciones
def _hora(t):
    m = re.match(r"\s*(\d{1,2})(?:[:.h](\d{2}))?", str(t or ""))
    if not m or int(m[1]) > 23 or int(m[2] or 0) > 59:
        return ""
    return f"{int(m[1]):02d}:{int(m[2] or 0):02d}"


def _dias(ds):
    r = set()
    for d in ds if isinstance(ds, list) else [ds]:
        if isinstance(d, int) and 0 <= d <= 6:
            r.add(d)
        elif isinstance(d, str):
            r |= {i for i, n in enumerate(DIAS) if simple(n) == simple(d)}
    return sorted(r) if len(r) < 7 else []


def ordenar(bruto, frase):
    """Lo que ha entendido la IA (o las reglas) -> una automatización que se puede hacer, o ValueError."""
    c = bruto.get("cuando") or {}
    tipo = c.get("tipo")
    if tipo == "archivo":
        clase = c.get("clase") if c.get("clase") in CLASES else "cualquiera"
        cuando = {"tipo": "archivo", "carpeta": str(carpeta(c.get("carpeta") or "Descargas")), "clase": clase,
                  "contiene": str(c.get("contiene") or "").strip()[:60]}
    elif tipo == "hora":
        cuando = {"tipo": "hora", "hora": _hora(c.get("hora")) or "18:00", "dias": _dias(c.get("dias") or [])}
    elif tipo in ("inicio", "usb"):
        cuando = {"tipo": tipo}
    else:
        raise ValueError("No he entendido cuándo tiene que pasar. Empieza por «cuando…», «cada…» o «a las…»")
    pasos = []
    for p in (bruto.get("pasos") or [])[:6]:
        t = p.get("tipo")
        if t in ("mover", "copiar") and tipo == "archivo":
            d = carpeta(p.get("carpeta"))
            if not d or str(d) == cuando["carpeta"] and not p.get("nombre"):
                continue
            nombre = re.sub(r"[/\\\0]", "-", str(p.get("nombre") or "")).strip()[:80]
            nombre = re.sub(r"\.\w{2,4}$", "", nombre)          # la extensión la pone el archivo
            nombre = re.sub(r"\{(?!(?:fecha|nombre|hora)\})[^}]*\}", "", nombre).strip()
            pasos.append({"tipo": t, "carpeta": str(d), "nombre": nombre})
        elif t in ("mover", "copiar", "copia") and tipo != "archivo":
            origen = str(p.get("origen") or p.get("carpeta") or "")
            if origen:
                o = carpeta(origen, existe=True)
                d = carpeta(p.get("carpeta")) if p.get("carpeta") and p.get("origen") else HOME / "Copias"
                pasos.append({"tipo": "copia", "origen": str(o or origen), "carpeta": str(d)})
        elif t == "avisar":
            pasos.append({"tipo": "avisar", "texto": str(p.get("texto") or "Hecho").strip().strip("«»\"").rstrip(".")[:60]})
        elif t == "abrir" and p.get("que"):
            pasos.append({"tipo": "abrir", "que": str(p["que"]).strip()[:200]})
        elif t == "modo" and simple(p.get("que")) in MODOS:
            pasos.append({"tipo": "modo", "que": simple(p["que"]), "minutos": max(0, min(600, int(p.get("minutos") or 0)))})
        elif t == "tema" and simple(p.get("que")) in ("claro", "oscuro"):
            pasos.append({"tipo": "tema", "que": simple(p["que"])})
        elif t == "volumen":
            pasos.append({"tipo": "volumen", "valor": max(0, min(100, int(p.get("valor") or 0)))})
    if not pasos:
        raise ValueError("No sé hacer eso todavía. Puedo guardar o copiar archivos, avisarte, abrir algo y poner un modo, el tema o el volumen")
    auto = {"id": uuid.uuid4().hex[:8], "frase": frase, "encendida": False, "cuando": cuando, "pasos": pasos, "veces": 0, "ultima": 0}
    nombre = str(bruto.get("nombre") or "").strip().strip("«»\".")
    auto["nombre"] = (nombre[:1].upper() + nombre[1:])[:40] if nombre else titulo(auto)
    return auto


def titulo(a):
    """Un nombre corto para la lista."""
    c, p = a["cuando"], a["pasos"][0]
    dias = c.get("dias") or []
    cada = f" cada {DIAS[dias[0]]}" if len(dias) == 1 else f" a las {int(c['hora'][:2])}{c['hora'][2:]}" if c["tipo"] == "hora" else ""
    if p["tipo"] in ("mover", "copiar"):
        que = c.get("contiene") or {"cualquiera": "archivo", "video": "vídeo", "imagen": "imagen"}.get(c.get("clase"), c.get("clase") or "archivo")
        que = "PDF" if que == "pdf" else que
        plural = que if que == "PDF" or que.endswith("s") else "imágenes" if que == "imagen" else que + ("s" if que[-1] in "aeiouáéíóú" else "es")
        return f"{plural[:1].upper()}{plural[1:]} a {'su carpeta' if simple(Path(p['carpeta']).name) == simple(plural) else Path(p['carpeta']).name}"
    if p["tipo"] == "copia":
        return f"Copiar {Path(p['origen']).name}{cada}"
    if p["tipo"] == "modo":
        return MODOS[p["que"]].capitalize() + cada
    if p["tipo"] == "tema":
        return f"Modo {p['que']}{cada}"
    if p["tipo"] == "volumen":
        return f"Volumen al {p['valor']} %{cada}"
    if p["tipo"] == "abrir":
        return f"Abrir {_nombre_de(p['que'])}{cada}"
    return f"Aviso{cada}" if cada else p["texto"]


def icono(a):
    c, p = a["cuando"], a["pasos"][0]
    if c["tipo"] == "archivo":
        return {"imagen": "fondo", "video": "cine", "audio": "sonido", "cualquiera": "descarga", "comprimido": "carpeta"}.get(c["clase"], "documento")
    return {"modo": "luna", "tema": "aspecto", "volumen": "sonido", "avisar": "campana", "abrir": "abrir"}.get(p["tipo"], "hora")


# ------------------------------------------------------------------ cómo se cuenta
def nombre_final(patron, original, contiene=""):
    f = Path(original)
    base = patron or "{nombre}"
    base = base.replace("{fecha}", time.strftime("%Y-%m-%d")).replace("{hora}", time.strftime("%H.%M")).replace("{nombre}", f.stem)
    return base.strip() + f.suffix


def _nombre_de(que):
    if re.match(r"https?://", que):
        return re.sub(r"^https?://(www\.)?", "", que).split("/")[0]
    return que[:1].upper() + que[1:]


def _lista_dias(ds):
    if not ds:
        return "Todos los días"
    if ds == [0, 1, 2, 3, 4]:
        return "De lunes a viernes"
    n = [DIAS[d] for d in ds]
    return "Cada " + (n[0] if len(n) == 1 else ", ".join(n[:-1]) + " y " + n[-1])


def tarjetas(a):
    """Los pasos tal como se leen: [{icono, color, titulo, texto, mal, campos: [{clave, titulo, valor}]}]."""
    c = a["cuando"]
    clase = CLASES.get(c.get("clase"), CLASES["cualquiera"])
    if c["tipo"] == "archivo":
        existe = Path(c["carpeta"]).is_dir()
        partes = ([f"es {clase[0]}"] if clase[0] else []) + ([f"dentro pone «{c['contiene']}»"] if c.get("contiene") else [])
        t = {"titulo": f"Cuando llega un archivo a {bonita(c['carpeta'])}", "mal": not existe,
             "texto": "No encuentro esa carpeta" if not existe else "Solo si " + " y ".join(partes) if partes else "Sea lo que sea",
             "campos": [("carpeta", "Carpeta", bonita(c["carpeta"])), ("contiene", "Dentro pone", c.get("contiene", ""))]}
    elif c["tipo"] == "hora":
        t = {"titulo": f"{_lista_dias(c['dias'])} a las {int(c['hora'][:2])}{c['hora'][2:]}", "texto": "Si el PC está encendido",
             "campos": [("hora", "Hora", c["hora"]), ("dias", "Días", ", ".join(DIAS[d] for d in c["dias"]) or "todos")]}
        if any(p["tipo"] == "copia" for p in a["pasos"]):
            t["texto"] = "Si el PC está apagado, al encenderlo ese día"
    elif c["tipo"] == "usb":
        t = {"titulo": "Cuando conectas un USB", "texto": "Un pendrive o un disco", "campos": []}
    else:
        t = {"titulo": "Cuando enciendes el PC", "texto": "Al entrar en tu escritorio", "campos": []}
    r = [dict(t, tipo=c["tipo"])]
    for p in a["pasos"]:
        k = p["tipo"]
        if k in ("mover", "copiar"):
            ejemplo = nombre_final(p["nombre"], "Factura mayo." + (clase[1].split() or ["pdf"])[0])
            t = {"titulo": ("Moverlo a " if k == "mover" else "Copiarlo en ") + bonita(p["carpeta"]),
                 "texto": f"Con el nombre «{ejemplo}»" if p["nombre"] else "Con su mismo nombre",
                 "campos": [("carpeta", "Carpeta", bonita(p["carpeta"])), ("nombre", "Nombre", p["nombre"] or "{nombre}")]}
        elif k == "copia":
            hay = Path(p["origen"]).is_dir()
            t = {"titulo": f"Copiar {bonita(p['origen'])}", "mal": not hay,
                 "texto": f"En {bonita(p['carpeta'])}, en una carpeta con la fecha" if hay else "No encuentro esa carpeta",
                 "campos": [("origen", "Copiar", bonita(p["origen"])), ("carpeta", "En", bonita(p["carpeta"]))]}
        elif k == "avisar":
            t = {"titulo": "Avisarte en la isla", "texto": f"«{p['texto']}»", "campos": [("texto", "Aviso", p["texto"])]}
        elif k == "abrir":
            t = {"titulo": f"Abrir {_nombre_de(p['que'])}", "texto": "En el navegador" if p["que"].startswith("http") else "", "campos": [("que", "Abrir", p["que"])]}
        elif k == "modo":
            t = {"titulo": f"Poner el modo {MODOS[p['que']]}", "texto": f"Durante {p['minutos']} minutos" if p["minutos"] else "Hasta que lo quites",
                 "campos": [("minutos", "Minutos", str(p["minutos"] or ""))]}
        elif k == "tema":
            t = {"titulo": f"Poner el modo {p['que']}", "texto": "", "campos": []}
        else:
            t = {"titulo": f"Poner el volumen al {p['valor']} %", "texto": "", "campos": [("valor", "Volumen", str(p["valor"]))]}
        r.append(dict(t, tipo=k))
    for t in r:
        t.update(icono=ICONOS[t["tipo"]], color=COLORES[t["tipo"]], mal=bool(t.get("mal")),
                 campos=[{"clave": x, "titulo": y, "valor": z} for x, y, z in t["campos"]])
    return r


def retocar(a, cual, clave, valor):
    """Cambia un dato de un paso (0 = el «cuando»). Lo que no valga se deja como estaba."""
    p = a["cuando"] if cual == 0 else a["pasos"][cual - 1]
    valor = valor.strip()
    if clave in ("carpeta", "origen"):
        d = carpeta(valor, existe=clave == "origen")
        p[clave] = str(d) if d else valor or p[clave]
    elif clave == "hora":
        p["hora"] = _hora(valor) or p["hora"]
    elif clave == "dias":
        p["dias"] = _dias([d for d in re.split(r"[,\s]+", valor)])
    elif clave in ("minutos", "valor"):
        n = int(re.sub(r"\D", "", valor) or 0)
        p[clave] = min(n, 100 if clave == "valor" else 600)
    elif clave == "nombre":
        p["nombre"] = "" if valor == "{nombre}" else re.sub(r"[/\\\0]", "-", re.sub(r"\.\w{2,4}$", "", valor))[:80]
    elif clave == "texto":
        p["texto"] = valor[:60] or p["texto"]
    else:
        p[clave] = valor[:200]
    return a


# ------------------------------------------------------------------ entender la frase
TEXTO = {"type": "string"}
ESQUEMA = {
    "type": "object", "required": ["nombre", "cuando", "pasos"],
    "properties": {
        "nombre": TEXTO,
        "cuando": {"type": "object", "required": ["tipo"], "properties": {
            "tipo": {"type": "string", "enum": ["archivo", "hora", "inicio", "usb", "nada"]}, "carpeta": TEXTO,
            "clase": {"type": "string", "enum": list(CLASES)}, "contiene": TEXTO, "hora": TEXTO,
            "dias": {"type": "array", "items": {"type": "string", "enum": DIAS}}}},
        "pasos": {"type": "array", "items": {"type": "object", "required": ["tipo"], "properties": {
            "tipo": {"type": "string", "enum": ["mover", "copiar", "copia", "avisar", "abrir", "modo", "tema", "volumen"]},
            "carpeta": TEXTO, "origen": TEXTO, "nombre": TEXTO, "texto": TEXTO, "que": TEXTO,
            "minutos": {"type": "integer"}, "valor": {"type": "integer"}}}}}}
SISTEMA = """Conviertes lo que pide una persona en una automatización de su PC, en JSON. No inventes nada que no pida.
«nombre»: 2 a 5 palabras, como «Facturas a su carpeta» o «Concentración a las 9:00».
«cuando.tipo»:
- archivo: al llegar o descargarse un archivo. «carpeta» (Descargas si no lo dice), «clase» (una factura, un recibo o un contrato son pdf) y «contiene»: la palabra que debe poner dentro, en singular, o "" si vale cualquiera.
- hora: «hora» HH:MM (18:00 si no lo dice) y «dias» (vacío = todos).
- inicio: al encender el PC. usb: al conectar un pendrive. nada: no dice cuándo.
«pasos», en orden:
- mover o copiar: el archivo que ha llegado. «carpeta» de destino y «nombre» nuevo sin extensión, con {fecha}, {hora} o {nombre} (el que traía); "" si no pide cambiarlo. «con la fecha» en una factura es "{fecha} Factura".
- copia: copia de seguridad de una carpeta entera. «origen» y «carpeta» ("" si no dice dónde).
- avisar: «texto» muy corto de lo que ha pasado, como «Factura guardada».
- abrir: «que», el nombre de una app, una carpeta o una web con https://.
- modo: «que» concentracion, examen o cine, y «minutos» (0 si no lo dice). tema: «que» claro u oscuro. volumen: «valor» de 0 a 100.
Si pide algo que no está en la lista (borrar, enviar correos...), no pongas ese paso."""


def _ia(frase):
    sys.path.insert(0, str(DIR.parent / "traductor"))
    import motor
    cuerpo = {"model": motor._modelo_ollama(), "stream": False, "think": False, "keep_alive": "5m", "format": ESQUEMA,
              "messages": [{"role": "system", "content": SISTEMA}, {"role": "user", "content": frase}], "options": {"temperature": 0}}
    req = urllib.request.Request(motor.OLLAMA + "/api/chat", data=json.dumps(cuerpo).encode(), headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=90) as r:
        return json.loads(json.load(r)["message"]["content"])


def _reglas(frase):
    """Las formas más normales de decirlo, sin IA."""
    s = simple(frase)           # mismas letras y mismo largo, sin tildes: lo encontrado se copia de la frase
    c = {"tipo": "nada"}
    pasos = []
    clases = {"factura": "pdf", "recibo": "pdf", "contrato": "pdf", "nomina": "pdf", "presupuesto": "pdf", "pdf": "pdf", "foto": "imagen",
              "imagen": "imagen", "captura": "imagen", "video": "video", "cancion": "audio", "audio": "audio", "zip": "comprimido", "documento": "documento"}
    # al trocear por palabras se conservan las mayúsculas y las tildes de los nombres
    corta = r"(?=,|\.|;| y | con | cuando | cada | a las |$)"
    m = re.search(r"\b(guard\w+|muev\w+|mete\w*|pas\w+|copi\w+|ponl[oa]s?)\s+(?:.{0,30}?\s)?(?:en|a)\s+(?:la carpeta\s+(?:de\s+)?)?(.+?)" + corta, s)
    llega = re.search(r"\b(?:llegue|llega|descargue|descarga|baje|baja|entre|aparezca|haya|caiga)\b\s*(?:un[ao]?s?\s+)?(\w+)?", s)
    if re.search(r"\bcuando\b", s) and llega and not re.search(r"cuando (?:encienda|arranque|inicie)", s):
        que = (llega[1] or "").rstrip("s") if llega[1] else ""
        clase = clases.get(que) or clases.get(que.rstrip("e")) or "cualquiera"
        donde = re.search(r"\b(?:a|en)\s+(?:la carpeta\s+(?:de\s+)?)?((?!las?\b)[A-ZÁÉÍÓÚÑ][\wÀ-ÿ/]*)", re.split(",", frase[:m.start()] if m else frase)[0])
        c = {"tipo": "archivo", "carpeta": donde[1] if donde else "Descargas", "clase": clase,
             "contiene": que if que in ("factura", "recibo", "contrato", "nomina", "presupuesto") else ""}
    elif re.search(r"\bcuando\b.*\b(encienda|enciendo|arranque|inicie|entre)\b", s):
        c = {"tipo": "inicio"}
    elif re.search(r"\bcuando\b.*\b(usb|pendrive|pincho|disco)\b", s):
        c = {"tipo": "usb"}
    else:
        h = re.search(r"\ba las? (\d{1,2}(?:[:.]\d{2})?)(?:\s*(?:y (media|cuarto)))?(?:\s*(?:de la|por la)?\s*(manana|tarde|noche))?", s)
        dias = [d for d in DIAS if re.search(r"\b" + simple(d).rstrip("s") + r"s?\b", s)]
        if re.search(r"lunes a viernes|entre semana|laborables", s):
            dias = DIAS[:5]
        elif "fin de semana" in s or "fines de semana" in s:
            dias = DIAS[5:]
        if h or dias or re.search(r"\b(cada|todos los) dias?\b|\bcada noche\b|\bcada manana\b", s):
            hora = _hora(h[1].replace(".", ":")) if h else "09:00" if "cada manana" in s else "21:00" if "cada noche" in s else ""
            if h and hora:
                hh, mm = int(hora[:2]), {"media": 30, "cuarto": 15}.get(h[2], int(hora[3:]))
                hora = f"{hh + 12 if h[3] in ('tarde', 'noche') and hh < 12 else hh:02d}:{mm:02d}"
            c = {"tipo": "hora", "hora": hora, "dias": dias}
    copia = re.search(r"\b(?:copi\w+|haz(?:me)? una copia (?:de|a))\s+(?:de\s+)?(?:l[ao]s?|mis?|el)?\s*(?:carpeta\s+(?:de\s+)?)?(.+?)" + corta, s)
    if c["tipo"] == "archivo" and m:
        n = CLASES[c["clase"]][2]
        nombre = c["contiene"].capitalize() or n
        pasos.append({"tipo": "copiar" if m[1].startswith("copi") else "mover", "carpeta": frase[m.start(2):m.end(2)],
                      "nombre": "{fecha} " + (nombre if c["contiene"] else "{nombre}") if re.search(r"con (?:la|su) fecha|por fecha", s) else ""})
    elif c["tipo"] != "archivo" and copia:
        a, _, b = re.sub(r"\s+(?:en|a)\s+", "\0", frase[copia.start(1):copia.end(1)], count=1).partition("\0")
        pasos.append({"tipo": "copia", "origen": a, "carpeta": b})
    mo = re.search(r"\b(concentracion|examen|cine)\b", s)
    if mo:
        mi = re.search(r"(\d+)\s*(min|hora)", s)
        pasos.append({"tipo": "modo", "que": mo[1], "minutos": int(mi[1]) * (60 if mi[2] == "hora" else 1) if mi else 0})
    te = re.search(r"\b(?:modo|tema)\s+(claro|oscuro)\b", s)
    if te:
        pasos.append({"tipo": "tema", "que": te[1]})
    vo = re.search(r"\bvolumen\s+(?:al?\s+)?(\d+)", s)
    if vo:
        pasos.append({"tipo": "volumen", "valor": int(vo[1])})
    ab = re.search(r"\b(?:abre|abreme|abrir|abra|lanza)\s+(?:la (?:web|carpeta) (?:de\s+)?|el |la )?(.+?)" + corta.replace(r"\.|", r"\.(?:\s|$)|"), frase, re.I)
    if ab:
        q = ab[1].strip()
        pasos.append({"tipo": "abrir", "que": q if q.startswith("http") or not re.match(r"[\w-]+\.(com|es|org|net|io|dev|app)\b", q) else "https://" + q})
    av = re.search(r"\b(?:avisame|avisa|recuerdame|notificame|dime)\b(?:\s+(?:de\s+)?(?:que\s+)?(.+?)" + corta + ")?", s)
    if av:
        trozo = frase[av.start(1):av.end(1)] if av[1] else ""
        texto = trozo[:1].upper() + trozo[1:]
        if not texto:
            texto = (c.get("contiene") or "archivo").capitalize() + (" guardada" if c.get("contiene") in ("factura", "nomina") else " guardado") if c["tipo"] == "archivo" \
                else "Copia hecha" if pasos else "USB conectado" if c["tipo"] == "usb" else "Es la hora"
        pasos.append({"tipo": "avisar", "texto": texto})
    return {"cuando": c, "pasos": pasos}


def entender(frase):
    """La frase -> una automatización lista para enseñar. ValueError con el porqué si no se puede."""
    frase = re.sub(r"\s+", " ", frase).strip()[:400]
    try:
        bruto = _ia(frase)
    except Exception as e:  # noqa: BLE001  (sin Ollama, sin modelo, respuesta rara...: las reglas)
        print("automatizaciones, sin IA:", e, file=sys.stderr)
        bruto = None
    if bruto:
        try:
            return ordenar(bruto, frase)
        except (ValueError, TypeError, AttributeError):
            pass
    try:
        return ordenar(_reglas(frase), frase)
    except (TypeError, AttributeError):
        raise ValueError("No lo he entendido. Prueba a decirlo de otra forma") from None
