#!/usr/bin/env python3
"""Contactos para Auraxia («manda un WhatsApp a mamá que…»).

Los saca, solo en este PC, de:
  1. tu móvil por «Mi móvil» (adb): los contactos que tienen WhatsApp, con su número
  2. los contactos que KDE Connect copia del móvil (~/.local/share/kpeoplevcard/)
  3. lo que Auraxia ha aprendido («Eric» = «Eric Hermano») en su memoria
y los guarda en ~/.cache/aurora/contactos.json (se renuevan cada 6 horas).

No hace falta decir el nombre tal cual: «mamá» encuentra «AaMama», «Eric» encuentra «Eric Hermano».

  python3 contactos.py buscar mama        prueba: a quién mandaría el mensaje
  python3 contactos.py renovar            vuelve a leerlos del móvil
"""
import difflib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import unicodedata
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "aurora" / "contactos.json"
RENOVAR = 6 * 3600
MIME_WHATSAPP = "vnd.android.cursor.item/vnd.com.whatsapp.profile"
# formas de decir lo mismo («mamá» = «mama» = «madre» = «mami»...)
SINONIMOS = [{"mama", "madre", "mami", "mamuchi", "ma"}, {"papa", "padre", "papi", "pa"},
             {"hermano", "hermana", "tete", "tata", "bro", "hermanito", "hermanita"},
             {"abuela", "abu", "yaya", "abuelita"}, {"abuelo", "abu", "yayo", "abuelito"},
             {"tio", "tito"}, {"tia", "tita"}, {"novia", "amor", "cari", "carino"}, {"novio", "amor", "cari", "carino"}]


def sin_acentos(t):
    return "".join(c for c in unicodedata.normalize("NFD", (t or "").lower()) if unicodedata.category(c) != "Mn")


def _compacto(t):
    return re.sub(r"[^a-z0-9]", "", sin_acentos(t))


def _palabras(t):
    # «AaMama» → «aa mama»; «EricHermano» → «eric hermano»; los emojis fuera
    t = re.sub(r"(?<=[a-záéíóúñ])(?=[A-ZÁÉÍÓÚÑ])", " ", t or "")
    return [p for p in re.split(r"[^a-z0-9]+", sin_acentos(t)) if p]


# ------------------------------------------------------------------------------------ leer
def _adb(*args, seg=15):
    if not shutil.which("adb"):
        return ""
    try:
        return subprocess.run(["adb", *args], capture_output=True, text=True, timeout=seg).stdout or ""
    except (OSError, subprocess.SubprocessError):
        return ""


def _del_movil():
    """Contactos del móvil por adb: [{nombre, telefonos, whatsapp}]"""
    out = _adb("devices", seg=5)
    series = [l.split()[0] for l in out.splitlines()[1:] if l.strip().endswith("\tdevice")]
    if not series:
        return []
    datos = _adb("-s", series[0], "shell", "content", "query", "--uri", "content://com.android.contacts/data",
                 "--projection", "display_name:data1:mimetype", seg=25)
    por_nombre = {}
    for linea in datos.splitlines():
        m = re.search(r"display_name=(.*?), data1=(.*?), mimetype=(\S+)", linea)
        if not m:
            continue
        nombre, dato, mime = m.group(1).strip(), m.group(2).strip(), m.group(3).strip()
        if not nombre or nombre == "NULL":
            continue
        c = por_nombre.setdefault(nombre, {"nombre": nombre, "telefonos": [], "whatsapp": False})
        if mime == "vnd.android.cursor.item/phone_v2" and dato != "NULL":
            num = _numero(dato)
            if num and num not in c["telefonos"]:
                c["telefonos"].append(num)
        elif mime == MIME_WHATSAPP:
            c["whatsapp"] = True
            num = _numero(dato.split("@")[0])       # data1 = 34600111222@s.whatsapp.net
            if num:
                c["telefonos"] = [num] + [t for t in c["telefonos"] if t != num]
    return list(por_nombre.values())


def _de_kdeconnect():
    """Los .vcf que copia el complemento «Contactos» de KDE Connect."""
    base = Path.home() / ".local/share/kpeoplevcard"
    lista = []
    for f in base.glob("**/*.vcf") if base.is_dir() else []:
        try:
            txt = f.read_text(errors="ignore")
        except OSError:
            continue
        for tarjeta in txt.split("BEGIN:VCARD")[1:]:
            fn = re.search(r"^FN[^:]*:(.+)$", tarjeta, re.M)
            if not fn:
                continue
            tels = [_numero(t) for t in re.findall(r"^TEL[^:]*:(.+)$", tarjeta, re.M)]
            lista.append({"nombre": fn.group(1).strip(), "telefonos": [t for t in tels if t], "whatsapp": False})
    return lista


def _numero(t):
    """«+34 600 11 22 33» / «600112233» → «34600112233» (como lo quiere WhatsApp)."""
    n = re.sub(r"\D", "", t or "")
    if (t or "").strip().startswith("00"):
        n = n[2:]
    if len(n) == 9 and n[0] in "6789":            # número español sin prefijo
        n = "34" + n
    return n if 8 <= len(n) <= 15 else ""


def cargar(renovar=False):
    try:
        d = json.loads(CACHE.read_text())
        if not renovar and time.time() - d.get("t", 0) < RENOVAR and d.get("contactos"):
            return d["contactos"]
    except (OSError, ValueError):
        d = {}
    lista = {}
    for c in _de_kdeconnect() + _del_movil():
        previo = lista.get(c["nombre"])
        if previo:
            previo["whatsapp"] = previo["whatsapp"] or c["whatsapp"]
            previo["telefonos"] += [t for t in c["telefonos"] if t not in previo["telefonos"]]
            if c["whatsapp"] and c["telefonos"]:
                previo["telefonos"] = [c["telefonos"][0]] + [t for t in previo["telefonos"] if t != c["telefonos"][0]]
        else:
            lista[c["nombre"]] = dict(c)
    contactos = list(lista.values())
    if not contactos and d.get("contactos"):
        return d["contactos"]                       # el móvil no está a mano: lo que había
    try:
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        CACHE.write_text(json.dumps({"t": time.time(), "contactos": contactos}, ensure_ascii=False))
        os.chmod(CACHE, 0o600)
    except OSError:
        pass
    return contactos


# ------------------------------------------------------------------------------------ buscar
def _expandir(palabras):
    sal = []
    for p in palabras:
        grupo = next((g for g in SINONIMOS if p in g), {p})
        sal.append(grupo)
    return sal


def nota(dicho, nombre):
    """0-100: cuánto se parece lo dicho al nombre guardado («mama» ~ «AaMama» = alto)."""
    dicho = re.sub(r"^(?:(?:a|al|a la|mi|mis|su|tu|el|la|de)\s+)+", "", sin_acentos(dicho).strip())
    d, n = _compacto(dicho), _compacto(nombre)
    if not d or not n:
        return 0
    if d == n:
        return 100
    pd, pn = _palabras(dicho), _palabras(nombre)
    grupos = _expandir(pd)
    # todas las palabras dichas (o un sinónimo) están en el nombre, como palabra o dentro de él
    def esta(grupo):
        return any(any(w == g or (len(g) >= 3 and (w.startswith(g) or g in w)) for w in pn) or (len(g) >= 3 and g in n)
                   for g in grupo)
    if grupos and all(esta(g) for g in grupos):
        sobra = max(0, len(n) - len(d))
        return max(70, 95 - sobra * 1.5) - (0 if any(w in grupos[0] for w in pn) or n.startswith(d) else 3)
    r = difflib.SequenceMatcher(None, d, n).ratio()
    parcial = max((difflib.SequenceMatcher(None, d, w).ratio() for w in pn), default=0)
    return round(max(r, parcial * 0.9) * 80)


def buscar(dicho, contactos=None, solo_whatsapp=False):
    """[(nota, contacto)] de mejor a peor. Lo aprendido («Eric» = «Eric Hermano») va primero."""
    contactos = contactos if contactos is not None else cargar()
    aprendido = alias(dicho)
    res = []
    for c in contactos:
        if solo_whatsapp and not c.get("whatsapp"):
            continue
        p = nota(dicho, c["nombre"])
        if aprendido and _compacto(c["nombre"]) == _compacto(aprendido):
            p = 101
        if c.get("whatsapp"):
            p += 2
        if p >= 55:
            res.append((p, c))
    res.sort(key=lambda x: (-x[0], len(x[1]["nombre"])))
    if aprendido and not any(p >= 101 for p, _ in res):
        res.insert(0, (101, {"nombre": aprendido, "telefonos": [], "whatsapp": True}))
    return res


def elegir(dicho, contactos=None):
    """El contacto al que se refiere (o None) y si hay dudas (otro casi igual de bueno)."""
    res = buscar(dicho, contactos)
    if not res:
        return None, False
    duda = len(res) > 1 and res[0][0] < 101 and res[0][0] - res[1][0] < 6
    return res[0][1], duda


# ------------------------------------------------------------------------------------ aprender
def _memoria():
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import memoria
    return memoria


def alias(dicho):
    try:
        return _memoria().leer()["aprendido"].get("contactos", {}).get(_compacto(dicho))
    except Exception:
        return None


def aprender_alias(dicho, nombre_guardado):
    """«Eric» → «Eric Hermano» para siempre (en la memoria de Auraxia)."""
    if not dicho or not nombre_guardado:
        return
    m = _memoria()
    try:
        with m._editar() as d:
            d["aprendido"].setdefault("contactos", {})[_compacto(dicho)] = nombre_guardado.strip()
    except OSError:
        pass


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["renovar"]:
        print(f"{len(cargar(True))} contactos")
    elif a[:1] == ["buscar"]:
        for p, c in buscar(" ".join(a[1:]))[:6]:
            print(f"{p:5.1f}  {c['nombre']}  {'WhatsApp' if c.get('whatsapp') else ''}  {' '.join(c['telefonos'][:1])}")
    else:
        print(__doc__)
