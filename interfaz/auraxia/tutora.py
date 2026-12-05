"""Auraxia tutora: contesta con TUS apuntes de clase y te ayuda a estudiar.

Eliges una carpeta por asignatura (PDF, Word, PowerPoint, LibreOffice, texto, Markdown y fotos
de la pizarra o del cuaderno) y Auraxia la lee una vez: la parte en trocitos y los guarda en un
índice en tu PC (~/.local/share/auraxia/apuntes.sqlite). Al preguntar, busca los trozos que
tienen que ver y la IA contesta con ellos, diciendo de qué archivo y página lo saca. Si no viene
en tus apuntes, lo avisa.

Búsqueda: por palabras (SQLite FTS5, sin tildes) + por significado si está el modelo de
«embeddings» de Ollama (qwen3-embedding:0.6b, ~640 MB; lo baja el instalador). Sin él, solo por
palabras. Si añades apuntes a la carpeta, se leen solos al abrir la tutora.
Todo en el PC: los apuntes no salen de él (salvo que tú pases Auraxia a «Nube»).
"""
import hashlib
import json
import os
import re
import shutil
import sqlite3
import subprocess
import threading
import time
import unicodedata
import urllib.request
import zipfile
from pathlib import Path
from xml.etree import ElementTree

DIR_CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "auraxia"
FICH = DIR_CONF / "apuntes.json"
BD = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "auraxia" / "apuntes.sqlite"
OLLAMA = os.environ.get("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
if not OLLAMA.startswith("http"):
    OLLAMA = "http://" + OLLAMA
MODELO_EMB = "qwen3-embedding:0.6b"
COLORES = ["#3F8CFF", "#8B5CFF", "#FF4D8D", "#FFA51F", "#22C58B", "#2EC4D6", "#F2554B", "#9AA0B4"]
EXTENSIONES = {".pdf", ".docx", ".pptx", ".odt", ".odp", ".txt", ".md", ".markdown",
               ".jpg", ".jpeg", ".png", ".webp", ".heic"}
IMAGENES = {".jpg", ".jpeg", ".png", ".webp", ".heic"}
TROZO, SOLAPE = 900, 150
MAX_ARCHIVO = 80 * 1024 * 1024

SISTEMA_TUTORA = (
    "Eres Auraxia en modo tutora: ayudas a un estudiante de 2º de SMR (Sistemas Microinformáticos y Redes) "
    "a entender y repasar SUS apuntes. Responde en español de España, claro y con ejemplos sencillos.\n"
    "Reglas:\n"
    "1. Usa sobre todo los fragmentos de apuntes que te doy. Cuando uses uno, pon su número entre corchetes, "
    "por ejemplo [1] o [2][3].\n"
    "2. Si la respuesta NO está en los apuntes, empieza diciendo exactamente: «Esto no viene en tus apuntes.» "
    "y luego da una explicación general corta.\n"
    "3. Si comparas cosas, usa una tabla en Markdown. Si hay un truco o frase del profesor en los apuntes, recuérdalo.\n"
    "4. No te inventes páginas ni archivos."
)


def _sin_tildes(t):
    return "".join(c for c in unicodedata.normalize("NFD", t) if unicodedata.category(c) != "Mn")


# ------------------------------------------------------------------ configuración
def leer():
    try:
        c = json.loads(FICH.read_text())
    except (OSError, ValueError):
        c = {}
    c.setdefault("asignaturas", [])
    c.setdefault("actual", "todas")
    return c


def guardar(c):
    DIR_CONF.mkdir(parents=True, exist_ok=True)
    FICH.write_text(json.dumps(c, indent=2, ensure_ascii=False))


def anadir_asignatura(nombre, carpeta):
    c = leer()
    ident = hashlib.sha1(str(Path(carpeta).resolve()).encode()).hexdigest()[:10]
    if any(a["id"] == ident for a in c["asignaturas"]):
        return ident
    c["asignaturas"].append({"id": ident, "nombre": nombre.strip() or Path(carpeta).name, "carpeta": str(carpeta),
                             "color": COLORES[len(c["asignaturas"]) % len(COLORES)]})
    c["actual"] = ident
    guardar(c)
    return ident


def quitar_asignatura(ident):
    c = leer()
    c["asignaturas"] = [a for a in c["asignaturas"] if a["id"] != ident]
    if c["actual"] == ident:
        c["actual"] = "todas"
    guardar(c)
    with _bd() as bd:
        bd.execute("DELETE FROM trozos WHERE asignatura=?", (ident,))
        bd.execute("DELETE FROM archivos WHERE asignatura=?", (ident,))


# ------------------------------------------------------------------ índice
_cerrojo = threading.Lock()


def _bd():
    BD.parent.mkdir(parents=True, exist_ok=True)
    bd = sqlite3.connect(str(BD), timeout=30)
    bd.execute("CREATE TABLE IF NOT EXISTS archivos(ruta TEXT PRIMARY KEY, asignatura TEXT, mtime REAL, tam INTEGER, trozos INTEGER)")
    bd.execute("CREATE TABLE IF NOT EXISTS trozos(id INTEGER PRIMARY KEY, asignatura TEXT, ruta TEXT, pagina TEXT, texto TEXT, vector BLOB)")
    bd.execute("CREATE INDEX IF NOT EXISTS t_asig ON trozos(asignatura)")
    bd.execute("CREATE INDEX IF NOT EXISTS t_ruta ON trozos(ruta)")
    try:
        bd.execute("CREATE VIRTUAL TABLE IF NOT EXISTS busca USING fts5(texto, content='trozos', content_rowid='id', "
                    "tokenize='unicode61 remove_diacritics 2')")
        bd.execute("CREATE TRIGGER IF NOT EXISTS t_ai AFTER INSERT ON trozos BEGIN "
                   "INSERT INTO busca(rowid, texto) VALUES (new.id, new.texto); END")
        bd.execute("CREATE TRIGGER IF NOT EXISTS t_ad AFTER DELETE ON trozos BEGIN "
                   "INSERT INTO busca(busca, rowid, texto) VALUES ('delete', old.id, old.texto); END")
    except sqlite3.OperationalError:
        pass    # SQLite sin FTS5: se busca con LIKE
    return bd


def _xml_texto(datos, etiqueta_parrafo):
    raiz = ElementTree.fromstring(datos)
    trozos = []
    for el in raiz.iter():
        if el.tag.endswith(etiqueta_parrafo):
            t = "".join(x for x in el.itertext()).strip()
            if t:
                trozos.append(t)
    return "\n".join(trozos)


def _ocr(ruta):
    if not shutil.which("tesseract"):
        return ""
    try:
        r = subprocess.run(["tesseract", str(ruta), "-", "-l", "spa+eng"], capture_output=True, text=True, timeout=120)
        return r.stdout
    except Exception:
        return ""


def extraer(ruta):
    """Lista de (página, texto) de un archivo. Página: «pág. 3», «diapositiva 4» o ""."""
    ext = ruta.suffix.lower()
    try:
        if ext == ".pdf":
            if not shutil.which("pdftotext"):
                return []
            r = subprocess.run(["pdftotext", "-layout", "-enc", "UTF-8", str(ruta), "-"],
                               capture_output=True, text=True, timeout=180)
            paginas = r.stdout.split("\f")
            salida = [(f"pág. {i + 1}", p) for i, p in enumerate(paginas) if p.strip()]
            # PDF escaneado (fotos): se lee con OCR página a página (como mucho 40)
            if len("".join(p for _, p in salida)) < 40 * max(1, len(paginas) - 1) and shutil.which("pdftoppm"):
                import tempfile
                salida = []
                with tempfile.TemporaryDirectory() as tmp:
                    subprocess.run(["pdftoppm", "-r", "200", "-l", "40", "-png", str(ruta), f"{tmp}/p"],
                                   capture_output=True, timeout=600)
                    for i, img in enumerate(sorted(Path(tmp).glob("p*.png"))):
                        t = _ocr(img)
                        if t.strip():
                            salida.append((f"pág. {i + 1}", t))
            return salida
        if ext in (".docx", ".odt"):
            with zipfile.ZipFile(ruta) as z:
                if ext == ".docx":
                    return [("", _xml_texto(z.read("word/document.xml"), "}p"))]
                return [("", _xml_texto(z.read("content.xml"), "}p") + "\n" + _xml_texto(z.read("content.xml"), "}h"))]
        if ext == ".pptx":
            with zipfile.ZipFile(ruta) as z:
                diapos = sorted((n for n in z.namelist() if re.match(r"ppt/slides/slide\d+\.xml$", n)),
                                key=lambda n: int(re.findall(r"\d+", n)[-1]))
                return [(f"diapositiva {int(re.findall(r'[0-9]+', n)[-1])}", _xml_texto(z.read(n), "}p")) for n in diapos]
        if ext == ".odp":
            with zipfile.ZipFile(ruta) as z:
                raiz = ElementTree.fromstring(z.read("content.xml"))
                salida = []
                for i, pag in enumerate(e for e in raiz.iter() if e.tag.endswith("}page")):
                    t = "\n".join(x.strip() for x in pag.itertext() if x.strip())
                    salida.append((f"diapositiva {i + 1}", t))
                return salida
        if ext in (".txt", ".md", ".markdown"):
            return [("", ruta.read_text(errors="ignore"))]
        if ext in IMAGENES:
            return [("foto", _ocr(ruta))]
    except Exception as e:
        print("Tutora: no he podido leer", ruta, e)
    return []


def trocear(texto):
    texto = re.sub(r"[ \t]+", " ", texto)
    texto = re.sub(r"\n{3,}", "\n\n", texto).strip()
    if len(texto) <= TROZO:
        return [texto] if len(texto) > 30 else []
    salida, i = [], 0
    while i < len(texto):
        fin = min(len(texto), i + TROZO)
        if fin < len(texto):           # cortar en un final de frase o de párrafo si se puede
            corte = max(texto.rfind("\n", i + TROZO // 2, fin), texto.rfind(". ", i + TROZO // 2, fin))
            if corte > i:
                fin = corte + 1
        t = texto[i:fin].strip()
        if len(t) > 30:
            salida.append(t)
        if fin >= len(texto):
            break
        i = max(fin - SOLAPE, i + 1)
    return salida


def vectores(textos, modelo=MODELO_EMB):
    """Embeddings con Ollama (o None si no está el modelo). Se descarga de la gráfica enseguida."""
    if not textos:
        return []
    try:
        cuerpo = {"model": modelo, "input": textos, "keep_alive": "20s", "truncate": True}
        req = urllib.request.Request(OLLAMA + "/api/embed", data=json.dumps(cuerpo).encode(),
                                     headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=180) as r:
            v = json.load(r).get("embeddings")
        return v if v and len(v) == len(textos) else None
    except Exception:
        return None


def archivos_de(carpeta):
    base = Path(carpeta).expanduser()
    if not base.is_dir():
        return []
    salida = []
    for raiz, dirs, nombres in os.walk(base):
        dirs[:] = [d for d in dirs if not d.startswith(".")]
        for n in nombres:
            p = Path(raiz) / n
            if p.suffix.lower() in EXTENSIONES and not n.startswith((".", "~$")):
                try:
                    if p.stat().st_size <= MAX_ARCHIVO:
                        salida.append(p)
                except OSError:
                    pass
    return sorted(salida)


def pendientes(asig):
    """Archivos nuevos o cambiados de una asignatura, y los que ya no están."""
    lista = archivos_de(asig["carpeta"])
    with _bd() as bd:
        vistos = {r: m for r, m in bd.execute("SELECT ruta, mtime FROM archivos WHERE asignatura=?", (asig["id"],))}
    nuevos = [p for p in lista if vistos.get(str(p)) != p.stat().st_mtime]
    actuales = {str(p) for p in lista}
    borrados = [r for r in vistos if r not in actuales]
    return nuevos, borrados


def leer_asignatura(asig, avisar=None, parar=None):
    """Lee lo nuevo de una asignatura. avisar(hechos, total, archivo)."""
    with _cerrojo:
        nuevos, borrados = pendientes(asig)
        with _bd() as bd:
            for r in borrados:
                bd.execute("DELETE FROM trozos WHERE ruta=?", (r,))
                bd.execute("DELETE FROM archivos WHERE ruta=?", (r,))
        con_vectores = None
        for i, p in enumerate(nuevos):
            if parar is not None and parar.is_set():
                return
            if avisar:
                avisar(i, len(nuevos), p.name)
            filas = []
            for pagina, texto in extraer(p):
                for t in trocear(texto):
                    filas.append((pagina, t))
            vecs = None
            if filas and con_vectores is not False:
                vecs = vectores([f"{p.stem}: {t}" for _, t in filas])
                con_vectores = vecs is not None
            with _bd() as bd:
                bd.execute("DELETE FROM trozos WHERE ruta=?", (str(p),))
                for j, (pagina, t) in enumerate(filas):
                    blob = None
                    if vecs:
                        import array
                        blob = array.array("f", vecs[j]).tobytes()
                    bd.execute("INSERT INTO trozos(asignatura, ruta, pagina, texto, vector) VALUES (?,?,?,?,?)",
                               (asig["id"], str(p), pagina, t, blob))
                bd.execute("INSERT OR REPLACE INTO archivos VALUES (?,?,?,?,?)",
                           (str(p), asig["id"], p.stat().st_mtime, p.stat().st_size, len(filas)))
        if avisar:
            avisar(len(nuevos), len(nuevos), "")


def resumen_indice():
    """{asignatura: archivos leídos} y el total."""
    with _bd() as bd:
        por = {a: n for a, n in bd.execute("SELECT asignatura, COUNT(*) FROM archivos GROUP BY asignatura")}
    return por, sum(por.values())


# ------------------------------------------------------------------ buscar
_VACIAS = set(("el la los las un una unos unas de del al a y o u e que en es son por para con sin se lo le "
               "les su sus me mi mis tu tus te nos qué que cual cuál cómo como cuando cuándo donde dónde hay "
               "diferencia diferencias entre explica explícame dime sobre este esta estos estas eso esa ese "
               "muy mas más pero ya si no ni también tema apuntes examen pregunta preguntas").split())


def _palabras(pregunta):
    p = [w for w in re.findall(r"[\wñ]+", _sin_tildes(pregunta.lower())) if len(w) > 2 and w not in _VACIAS]
    return list(dict.fromkeys(p))[:12]


def buscar(pregunta, asignatura="todas", n=6):
    """Los n trozos que más tienen que ver: [{id, ruta, archivo, pagina, texto, asignatura}]."""
    filtro, args = ("", []) if asignatura in ("todas", "", None) else (" AND t.asignatura=?", [asignatura])
    puntos = {}
    with _bd() as bd:
        palabras = _palabras(pregunta)
        if palabras:
            consulta = " OR ".join(f'"{w}"*' if len(w) > 4 else f'"{w}"' for w in palabras)
            try:
                filas = bd.execute(f"SELECT t.id FROM busca b JOIN trozos t ON t.id=b.rowid WHERE busca MATCH ?{filtro} "
                                   f"ORDER BY bm25(busca) LIMIT 30", [consulta] + args).fetchall()
            except sqlite3.OperationalError:
                cond = " OR ".join("t.texto LIKE ?" for _ in palabras)
                filas = bd.execute(f"SELECT t.id FROM trozos t WHERE ({cond}){filtro} LIMIT 30",
                                   [f"%{w}%" for w in palabras] + args).fetchall()
            for i, (ident,) in enumerate(filas):
                puntos[ident] = puntos.get(ident, 0) + 1 / (60 + i)
        # por significado (si hay vectores guardados y el modelo responde)
        hay_vec = bd.execute(f"SELECT COUNT(*) FROM trozos t WHERE t.vector IS NOT NULL{filtro}", args).fetchone()[0]
        if hay_vec:
            q = vectores([pregunta])
            if q:
                import numpy as np
                ids, mats = [], []
                for ident, blob in bd.execute(f"SELECT t.id, t.vector FROM trozos t WHERE t.vector IS NOT NULL{filtro}", args):
                    ids.append(ident)
                    mats.append(np.frombuffer(blob, dtype=np.float32))
                if ids:
                    m = np.vstack(mats)
                    v = np.asarray(q[0], dtype=np.float32)
                    sim = (m @ v) / (np.linalg.norm(m, axis=1) * np.linalg.norm(v) + 1e-9)
                    for i, k in enumerate(np.argsort(-sim)[:30]):
                        if sim[k] > 0.25:
                            puntos[ids[k]] = puntos.get(ids[k], 0) + 1 / (60 + i)
        mejores = sorted(puntos, key=puntos.get, reverse=True)[:n]
        salida = []
        for ident in mejores:
            r = bd.execute("SELECT id, ruta, pagina, texto, asignatura FROM trozos WHERE id=?", (ident,)).fetchone()
            if r:
                salida.append({"id": r[0], "ruta": r[1], "archivo": Path(r[1]).name, "pagina": r[2] or "",
                               "texto": r[3], "asignatura": r[4]})
    return salida


def trozos_de_archivo(ruta, n=14):
    with _bd() as bd:
        filas = bd.execute("SELECT id, ruta, pagina, texto, asignatura FROM trozos WHERE ruta=? ORDER BY id", (ruta,)).fetchall()
    if len(filas) > n:      # repartidos por todo el archivo
        paso = len(filas) / n
        filas = [filas[int(i * paso)] for i in range(n)]
    return [{"id": r[0], "ruta": r[1], "archivo": Path(r[1]).name, "pagina": r[2] or "", "texto": r[3], "asignatura": r[4]}
            for r in filas]


def trozos_al_azar(asignatura, n=8):
    filtro, args = ("", []) if asignatura in ("todas", "", None) else (" WHERE asignatura=?", [asignatura])
    with _bd() as bd:
        filas = bd.execute(f"SELECT id, ruta, pagina, texto, asignatura FROM trozos{filtro} ORDER BY RANDOM() LIMIT ?",
                           args + [n]).fetchall()
    return [{"id": r[0], "ruta": r[1], "archivo": Path(r[1]).name, "pagina": r[2] or "", "texto": r[3], "asignatura": r[4]}
            for r in filas]


def contexto(trozos):
    """El texto de los apuntes que se le da a la IA, numerado para que cite [n]."""
    partes = []
    for i, t in enumerate(trozos, 1):
        donde = t["archivo"] + (f" · {t['pagina']}" if t["pagina"] else "")
        partes.append(f"[{i}] ({donde})\n{t['texto']}")
    return "\n\n".join(partes)


def mensaje_pregunta(pregunta, trozos):
    if not trozos:
        return (f"No he encontrado nada en sus apuntes sobre esto.\n\nPregunta del estudiante: {pregunta}")
    return f"Fragmentos de sus apuntes:\n\n{contexto(trozos)}\n\n---\nPregunta del estudiante: {pregunta}"


def pedido_test(trozos, n=5):
    return (f"Con estos fragmentos de los apuntes, prepara un test de {n} preguntas de opción múltiple (4 opciones, "
            "una correcta) para repasar para el examen. Devuelve SOLO un JSON válido con esta forma, sin nada más:\n"
            '{"preguntas":[{"pregunta":"...","opciones":["...","...","...","..."],"correcta":0,'
            '"explicacion":"por qué (una frase)","fuente":1}]}\n'
            "«correcta» es el índice (0-3) y «fuente» el número del fragmento.\n\n" + contexto(trozos))


def pedido_tarjetas(trozos, n=8):
    return (f"Con estos fragmentos de los apuntes, haz {n} tarjetas de repaso. Formato Markdown: para cada una, "
            "una línea «**P:** pregunta corta» y debajo «**R:** respuesta corta». Cita la fuente con [n].\n\n"
            + contexto(trozos))


def pedido_resumen(trozos, archivo):
    return (f"Haz un resumen para estudiar del tema «{archivo}» con estos fragmentos de los apuntes: ideas clave en "
            "viñetas, conceptos en negrita, y al final 3 cosas que seguro caen en el examen. Cita con [n].\n\n"
            + contexto(trozos))


def leer_test(texto):
    """Saca el JSON del test de la respuesta de la IA (aunque venga con texto alrededor)."""
    texto = re.sub(r"<think>.*?</think>", "", texto, flags=re.S)
    m = re.search(r"\{.*\}", texto, re.S)
    if not m:
        return []
    try:
        d = json.loads(m.group(0))
    except ValueError:
        return []
    salida = []
    for p in d.get("preguntas", []):
        ops = [str(o) for o in p.get("opciones", [])][:4]
        try:
            c = int(p.get("correcta", 0))
        except (TypeError, ValueError):
            c = 0
        if p.get("pregunta") and len(ops) >= 2 and 0 <= c < len(ops):
            salida.append({"pregunta": str(p["pregunta"]), "opciones": ops, "correcta": c,
                           "explicacion": str(p.get("explicacion", "")), "fuente": p.get("fuente"), "elegida": None})
    return salida


def citadas(respuesta, trozos):
    """Los trozos que la respuesta cita con [n] (si no cita ninguno, los dos primeros)."""
    nums = sorted({int(n) for n in re.findall(r"\[(\d{1,2})\]", respuesta) if 0 < int(n) <= len(trozos)})
    if "no viene en tus apuntes" in respuesta.lower() and not nums:
        return []
    elegidos = [trozos[n - 1] for n in nums] or trozos[:2]
    vistos, salida = set(), []
    for t in elegidos:
        clave = (t["ruta"], t["pagina"])
        if clave not in vistos:
            vistos.add(clave)
            salida.append(t)
    return salida


if __name__ == "__main__":
    import sys
    c = leer()
    if len(sys.argv) > 2 and sys.argv[1] == "añadir":
        anadir_asignatura(sys.argv[3] if len(sys.argv) > 3 else Path(sys.argv[2]).name, sys.argv[2])
    elif len(sys.argv) > 1 and sys.argv[1] == "leer":
        for a in leer()["asignaturas"]:
            leer_asignatura(a, lambda i, n, f: print(f"{a['nombre']}: {i}/{n} {f}"))
    elif len(sys.argv) > 2 and sys.argv[1] == "buscar":
        for t in buscar(" ".join(sys.argv[2:])):
            print(t["archivo"], t["pagina"], "|", t["texto"][:100].replace("\n", " "))
    else:
        print(__doc__)
