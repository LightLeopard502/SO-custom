#!/usr/bin/env python3
"""Tus tareas pendientes (las que salen en el resumen del día de la isla).

Una lista sencilla que se guarda solo en tu PC (~/.local/share/aurora/tareas.json).
Se apuntan diciéndoselo a Auraxia («Auraxia, apúntame entregar la práctica de VLAN para
el viernes») o desde aquí; se tachan tocándolas en el resumen de la isla.

  aurora-tareas                         las pendientes
  aurora-tareas añadir TEXTO [CUÁNDO]   CUÁNDO: hoy, mañana, lunes…domingo o 2026-12-05
  aurora-tareas hecha NÚMERO            la tacha
  aurora-tareas borrar NÚMERO           la quita
"""
import json
import os
import re
import sys
import time
import unicodedata
from datetime import date, timedelta
from pathlib import Path

ARCHIVO = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "aurora" / "tareas.json"
DIAS = ["lunes", "martes", "miercoles", "jueves", "viernes", "sabado", "domingo"]


def _sin_tildes(t):
    return "".join(c for c in unicodedata.normalize("NFD", t.lower()) if unicodedata.category(c) != "Mn")


def leer():
    try:
        datos = json.loads(ARCHIVO.read_text())
        return datos if isinstance(datos, list) else []
    except (OSError, ValueError):
        return []


def guardar(lista):
    ARCHIVO.parent.mkdir(parents=True, exist_ok=True)
    tmp = ARCHIVO.with_suffix(".tmp")
    tmp.write_text(json.dumps(lista, ensure_ascii=False, indent=1))
    tmp.replace(ARCHIVO)


def fecha_de(texto, hoy=None):
    """«hoy», «mañana», «pasado mañana», «el viernes», «2026-12-05», «5/12» → fecha ISO o ""."""
    hoy = hoy or date.today()
    t = _sin_tildes(texto or "").strip()
    if not t:
        return ""
    if re.search(r"\bpasado manana\b", t):
        return (hoy + timedelta(days=2)).isoformat()
    if re.search(r"\bmanana\b", t):
        return (hoy + timedelta(days=1)).isoformat()
    if re.search(r"\bhoy\b|\besta tarde\b|\besta noche\b", t):
        return hoy.isoformat()
    for i, d in enumerate(DIAS):
        if re.search(rf"\b{d}\b", t):
            falta = (i - hoy.weekday()) % 7 or 7
            return (hoy + timedelta(days=falta)).isoformat()
    m = re.search(r"\b(\d{4})-(\d{1,2})-(\d{1,2})\b", t)
    if m:
        try:
            return date(int(m[1]), int(m[2]), int(m[3])).isoformat()
        except ValueError:
            return ""
    m = re.search(r"\b(\d{1,2})/(\d{1,2})\b", t)
    if m:
        try:
            f = date(hoy.year, int(m[2]), int(m[1]))
            if f < hoy - timedelta(days=30):
                f = date(hoy.year + 1, f.month, f.day)
            return f.isoformat()
        except ValueError:
            return ""
    return ""


_CUANDO = re.compile(r"\s*(?:,\s*)?(?:para\s+(?:el\s+)?|el\s+)?(?:hoy|mañana|manana|pasado mañana|pasado manana|"
                     r"lunes|martes|miércoles|miercoles|jueves|viernes|sábado|sabado|domingo|\d{1,2}/\d{1,2}|"
                     r"\d{4}-\d{1,2}-\d{1,2})\s*[.!]?\s*$", re.I)


def separar(frase):
    """«entregar la práctica para el viernes» → («Entregar la práctica», fecha del viernes)."""
    frase = frase.strip().rstrip(".")
    m = _CUANDO.search(frase)
    if m and m.start() > 0:
        texto, cuando = frase[:m.start()], frase[m.start():]
    else:
        texto, cuando = frase, ""
    texto = texto.strip(" ,")
    return (texto[:1].upper() + texto[1:]) if texto else "", fecha_de(cuando)


def cuando_bonito(vence, hoy=None):
    """«2026-12-11» → «para el viernes» (o «para hoy», «para mañana», «para el 11/12»)."""
    if not vence:
        return ""
    hoy = hoy or date.today()
    try:
        d = date.fromisoformat(vence)
    except ValueError:
        return ""
    dias = (d - hoy).days
    if dias == 0:
        return "para hoy"
    if dias == 1:
        return "para mañana"
    if 1 < dias < 7:
        nombre = ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"][d.weekday()]
        return f"para el {nombre}"
    return f"para el {d.day}/{d.month}"


def anadir(texto, vence=""):
    lista = leer()
    nuevo = max((t.get("id", 0) for t in lista), default=0) + 1
    lista.append({"id": nuevo, "texto": texto.strip(), "vence": vence, "hecha": False, "creada": int(time.time())})
    guardar(lista)
    return nuevo


def marcar(ident, hecha=True):
    lista = leer()
    for t in lista:
        if t.get("id") == ident:
            t["hecha"] = hecha
            t["cuando"] = int(time.time())
    guardar(lista)


def borrar(ident):
    guardar([t for t in leer() if t.get("id") != ident])


def pendientes(hasta=None, maximo=None):
    """Sin tachar: primero las atrasadas y las de hoy (o hasta «hasta»), luego las sin fecha.
    Las que vencen más adelante no salen. Se limpian solas las tachadas hace más de una semana."""
    lista = leer()
    limite = time.time() - 7 * 86400
    limpia = [t for t in lista if not (t.get("hecha") and t.get("cuando", 0) < limite)]
    if len(limpia) != len(lista):
        guardar(limpia)
    hasta = (hasta or date.today()).isoformat()
    fuera = [t for t in limpia if not t.get("hecha") and (not t.get("vence") or t["vence"] <= hasta)]
    fuera.sort(key=lambda t: (0 if t.get("vence") else 1, t.get("vence") or "", t.get("creada", 0)))
    return fuera[:maximo] if maximo else fuera


def main():
    a = sys.argv[1:]
    if a and a[0] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if not a or a[0] in ("lista", "ver"):
        for t in pendientes(hasta=date.today() + timedelta(days=3650)):
            print(f"{t['id']:>3}. {t['texto']}" + (f"  ({t['vence']})" if t.get("vence") else ""))
        return 0
    if a[0] in ("añadir", "anadir", "apunta", "nueva") and len(a) > 1:
        texto, vence = separar(" ".join(a[1:]))
        if len(a) > 2 and fecha_de(a[-1]):
            texto, vence = " ".join(a[1:-1]), fecha_de(a[-1])
        print("Apuntada:", texto, f"({vence})" if vence else "")
        anadir(texto, vence)
        return 0
    if a[0] in ("hecha", "tachar") and len(a) > 1 and a[1].isdigit():
        marcar(int(a[1]))
        return 0
    if a[0] == "borrar" and len(a) > 1 and a[1].isdigit():
        borrar(int(a[1]))
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main())
