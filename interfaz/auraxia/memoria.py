#!/usr/bin/env python3
"""Memoria de Auraxia: lo que acaba de hacer, lo que habéis hablado y lo que va aprendiendo de ti.

Todo se guarda SOLO en este PC (~/.local/share/aurora/auraxia/memoria.json), nunca sale fuera.

  - recientes:     lo último que ha hecho (archivos creados, movidos, apps abiertas, comandos...).
                   Así entiende «en el archivo que acabas de crear escribe…», «ábrelo», «muévelo a…».
  - conversacion:  tus últimas órdenes y lo que respondió (para «eso», «lo de antes», «otra vez»).
  - aprendido:     lo que aprende con el tiempo:
                     · notas: cosas tuyas que le pides recordar o que deduce («mi cliente Ana es…»)
                     · correcciones: cuando le dices «no, me refería a…», la lección para la próxima vez
                     · aciertos: cómo hizo bien una orden (para repetirlo igual en órdenes parecidas)
                     · fallos: lo que salió mal (para no repetirlo)
                     · uso: las apps y carpetas que más usas

  python3 memoria.py ver           enseña lo que recuerda
  python3 memoria.py olvidar       empieza de cero (solo borra la memoria de Auraxia, no tus archivos)
"""
import difflib
import fcntl
import json
import os
import re
import sys
import time
import unicodedata
from contextlib import contextmanager
from pathlib import Path

MAX_RECIENTES = 60
MAX_CONVERSACION = 24
MAX_NOTAS = 60
MAX_ACIERTOS = 120
MAX_FALLOS = 30
MAX_CORRECCIONES = 40
# lo que cuenta como «reciente» para «el archivo que acabas de crear» (luego se va olvidando)
VIGENCIA_RECIENTES = 12 * 3600
VIGENCIA_CONVERSACION = 45 * 60


def ruta_memoria():
    base = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    return base / "aurora" / "auraxia" / "memoria.json"


def _vacia():
    return {"version": 1, "recientes": [], "conversacion": [],
            "aprendido": {"notas": [], "correcciones": [], "aciertos": [], "fallos": [], "uso": {"apps": {}, "carpetas": {}}}}


def leer():
    try:
        d = json.loads(ruta_memoria().read_text())
        base = _vacia()
        for k, v in base.items():
            d.setdefault(k, v)
        for k, v in base["aprendido"].items():
            d["aprendido"].setdefault(k, v)
        return d
    except (OSError, ValueError, AttributeError):
        return _vacia()


@contextmanager
def _editar():
    """Lee, deja cambiar y guarda (con candado: la voz, la isla y la ventana de Auraxia escriben a la vez)."""
    r = ruta_memoria()
    r.parent.mkdir(parents=True, exist_ok=True)
    with open(r.with_suffix(".lock"), "w") as candado:
        fcntl.flock(candado, fcntl.LOCK_EX)
        d = leer()
        yield d
        tmp = r.with_suffix(".tmp")
        tmp.write_text(json.dumps(d, ensure_ascii=False, indent=1))
        os.replace(tmp, r)
        try:
            os.chmod(r, 0o600)
        except OSError:
            pass


def sin_acentos(t):
    return "".join(c for c in unicodedata.normalize("NFD", (t or "").lower()) if unicodedata.category(c) != "Mn")


def _corto(t, n=160):
    t = re.sub(r"\s+", " ", str(t or "")).strip()
    return t if len(t) <= n else t[:n - 1] + "…"


# ------------------------------------------------------------------------------------ apuntar
def anotar(tipo, texto, **datos):
    """tipo: archivo_creado, carpeta_creada, movido, copiado, escrito, leido, abierto, app_abierta, web_abierta,
    comando, terminal, recordatorio, ventana, texto_escrito, buscado, error..."""
    try:
        with _editar() as d:
            ev = {"t": time.time(), "tipo": tipo, "texto": _corto(texto, 200)}
            ev.update({k: (str(v) if isinstance(v, Path) else v) for k, v in datos.items() if v not in (None, "")})
            d["recientes"].append(ev)
            del d["recientes"][:-MAX_RECIENTES]
            uso = d["aprendido"]["uso"]
            if tipo == "app_abierta" and datos.get("app"):
                uso["apps"][datos["app"]] = uso["apps"].get(datos["app"], 0) + 1
            ruta = datos.get("ruta")
            if ruta and tipo in ("archivo_creado", "carpeta_creada", "movido", "copiado", "abierto", "escrito"):
                carpeta = str(Path(ruta).parent if tipo != "carpeta_creada" else Path(ruta).parent)
                uso["carpetas"][carpeta] = uso["carpetas"].get(carpeta, 0) + 1
            for k in ("apps", "carpetas"):           # que no crezca sin fin
                if len(uso[k]) > 80:
                    uso[k] = dict(sorted(uso[k].items(), key=lambda x: -x[1])[:60])
    except OSError:
        pass


def anotar_orden(orden, respuesta, pasos=None, ok=True, via="ia"):
    """Cada orden: entra en la conversación y, si usó herramientas, se aprende cómo se hizo (o que falló)."""
    orden = (orden or "").split("\n\n(Te lo he pedido por voz")[0].strip()
    if not orden:
        return
    try:
        with _editar() as d:
            ahora = time.time()
            conv = d["conversacion"]
            anterior = conv[-1] if conv else None
            conv.append({"t": ahora, "orden": _corto(orden, 300), "respuesta": _corto(respuesta, 300), "ok": bool(ok),
                         "pasos": [_corto(p, 120) for p in (pasos or [])][:6]})
            del conv[:-MAX_CONVERSACION]
            ap = d["aprendido"]
            # ¿es una corrección de la orden anterior? («no, me refería a…», «eso no, …»)
            if anterior and ahora - anterior["t"] < 600 and es_correccion(orden):
                ap["correcciones"].append({"t": ahora, "antes": anterior["orden"], "queria": _corto(orden, 300),
                                           "hizo_mal": anterior["respuesta"]})
                del ap["correcciones"][:-MAX_CORRECCIONES]
                for a in ap["aciertos"]:                # lo de antes NO era un acierto
                    if a["orden"] == anterior["orden"] and ahora - a["t"] < 600:
                        a["mal"] = True
            if pasos:
                pasos = [_corto(p, 160) for p in pasos][:8]
                if ok:
                    clave = sin_acentos(orden)
                    ap["aciertos"] = [a for a in ap["aciertos"] if sin_acentos(a["orden"]) != clave]
                    ap["aciertos"].append({"t": ahora, "orden": _corto(orden, 200), "pasos": pasos, "via": via})
                    del ap["aciertos"][:-MAX_ACIERTOS]
                else:
                    ap["fallos"].append({"t": ahora, "orden": _corto(orden, 200), "pasos": pasos,
                                         "error": _corto(respuesta, 200)})
                    del ap["fallos"][:-MAX_FALLOS]
    except OSError:
        pass


CORRECCION = re.compile(r"^\s*(no\b[,.]?\s*(me referia|quiero decir|queria|era|eso no|ese no|esa no|lo que|te he dicho|digo)|"
                        r"me referia|quiero decir|queria decir|te has equivocado|te equivocaste|eso no es|no es eso|"
                        r"no era eso|mal[,.]|al reves|lo has hecho mal|eso esta mal|no,\s)", re.I)


def es_correccion(texto):
    return bool(CORRECCION.match(sin_acentos(texto)))


def aprender(nota):
    """Guarda algo para siempre («Mi cliente principal es Ana Ruiz», «Prefiere Chrome»). Devuelve el texto."""
    nota = _corto(nota, 240)
    if not nota:
        return "No hay nada que recordar."
    with _editar() as d:
        notas = d["aprendido"]["notas"]
        clave = sin_acentos(nota)
        # si ya sabía algo casi igual, lo sustituye (p. ej. «mi color favorito es azul» → «…verde»)
        for i, n in enumerate(notas):
            if difflib.SequenceMatcher(None, sin_acentos(n["texto"]), clave).ratio() > 0.8:
                notas[i] = {"t": time.time(), "texto": nota}
                break
        else:
            notas.append({"t": time.time(), "texto": nota})
        del notas[:-MAX_NOTAS]
    return f"Lo recordaré: {nota}"


def olvidar_nota(que):
    """Quita de lo aprendido las notas que contengan esas palabras (no toca ningún archivo del usuario)."""
    clave = sin_acentos(que).strip()
    with _editar() as d:
        antes = len(d["aprendido"]["notas"])
        d["aprendido"]["notas"] = [n for n in d["aprendido"]["notas"] if clave not in sin_acentos(n["texto"])]
        quitadas = antes - len(d["aprendido"]["notas"])
    return f"Olvidado ({quitadas})." if quitadas else "No recordaba nada de eso."


def olvidar_todo():
    try:
        ruta_memoria().unlink()
    except OSError:
        pass


# ------------------------------------------------------------------------------------ consultar
CON_RUTA = ("archivo_creado", "carpeta_creada", "movido", "copiado", "escrito", "leido", "abierto")


def _seguir(ruta, desde, d):
    """Si después se movió o renombró (pendientes.txt era tareas.txt), la ruta de ahora."""
    for ev in d["recientes"]:
        if ev["t"] >= desde and ev["tipo"] == "movido" and ev.get("antes") == ruta and ev.get("ruta"):
            ruta, desde = ev["ruta"], ev["t"]
    return ruta


def ultimo(tipos=None, con_ruta=False, existe=True, d=None):
    """El último evento reciente (de esos tipos). Con existe=True, solo si su ruta sigue estando
    (siguiéndola si después se movió o se le cambió el nombre)."""
    d = d or leer()
    limite = time.time() - VIGENCIA_RECIENTES
    for ev in reversed(d["recientes"]):
        if ev["t"] < limite:
            break
        if tipos and ev["tipo"] not in tipos:
            continue
        if con_ruta or existe:
            r = ev.get("ruta")
            if con_ruta and not r:
                continue
            if r and not Path(r).exists():
                ahora = _seguir(r, ev["t"], d)
                if ahora != r and Path(ahora).exists():
                    ev = dict(ev, ruta=ahora)
                elif existe:
                    continue
        return ev
    return None


# palabras que señalan algo de antes: «el archivo que acabas de crear», «ese archivo», «ábrelo»...
_ENCLITICOS = re.compile(r"\b(abre|mueve|lleva|copia|duplica|renombra|cambia|llama|guarda|escribe|edita|lee|cierra|"
                         r"comprime|manda|envia|ensena|muestra|anade|borra|elimina|ejecuta|descarga|imprime|comparte)"
                         r"(?:lo|la|le|melo|mela|selo|sela|los|las)\b")


def tiene_referencia(texto):
    if re.search(r"\b(?:en|dentro de|a|de|con)\s+(?:él|ella)\b|\b(?:eso|esto)\b", texto or "", re.I):
        return True
    t = sin_acentos(texto)
    return bool(re.search(r"\b(?:que acabas de|que has (?:creado|hecho|movido|copiado|abierto|descargado|escrito)|"
                          r"recien creado|de antes|el anterior|la anterior|lo de antes|lo mismo|otra vez|"
                          r"(?:ese|esa|este|esta|el|la|dicho) (?:archivo|fichero|documento|nota|carpeta)(?! (?:que se llam|llamad|de nombre)))\b", t)
                or _ENCLITICOS.search(t)
                or re.search(r"\b(?:en|dentro de) (?:el|ella)\s*$|\b(?:en|dentro de) (?:el|ella)\b(?! [a-z]{3,})", t))


def que_referencia(texto):
    """¿A qué se refiere? → evento (con «ruta») o None. «carpeta» → la última carpeta; si no, el último archivo."""
    t = sin_acentos(texto)
    d = leer()
    if re.search(r"\bcarpeta\b", t):
        ev = ultimo(("carpeta_creada",), con_ruta=True, d=d) or next(
            (e for e in reversed(d["recientes"]) if e.get("ruta") and Path(e["ruta"]).is_dir()), None)
        if ev:
            return ev
    if re.search(r"\bque acabas de crear|que has creado|recien creado|nuevo|nueva\b", t):
        return ultimo(("archivo_creado", "carpeta_creada"), con_ruta=True, d=d)
    if re.search(r"\bque acabas de mover|que has movido\b", t):
        return ultimo(("movido",), con_ruta=True, d=d)
    if re.search(r"\bque acabas de copiar|que has copiado\b", t):
        return ultimo(("copiado",), con_ruta=True, d=d)
    if re.search(r"\bque acabas de abrir|que has abierto\b", t):
        return ultimo(("abierto",), con_ruta=True, d=d)
    if re.search(r"\bque acabas de descargar|que has descargado\b", t):
        return ultimo(("descargado",), con_ruta=True, d=d)
    return ultimo(CON_RUTA + ("descargado",), con_ruta=True, d=d)


def ultima_app(d=None):
    ev = ultimo(("app_abierta",), existe=False, d=d)
    return ev.get("app") if ev else None


def _hace(t):
    s = int(time.time() - t)
    if s < 60:
        return "hace un momento"
    if s < 3600:
        return f"hace {s // 60} min"
    if s < 86400:
        return f"hace {s // 3600} h"
    return f"hace {s // 86400} días"


def _parecidas(orden, lista, n=3, minimo=0.55):
    o = sin_acentos(orden)
    pal = set(re.findall(r"[a-z0-9]{4,}", o))
    nota = []
    for a in lista:
        s = sin_acentos(a["orden"])
        r = difflib.SequenceMatcher(None, o, s).ratio()
        comun = len(pal & set(re.findall(r"[a-z0-9]{4,}", s))) / max(1, len(pal))
        p = max(r, comun * 0.9)
        if p >= minimo:
            nota.append((p, a))
    nota.sort(key=lambda x: (-x[0], -x[1]["t"]))
    return [a for _, a in nota[:n]]


def contexto(peticion=""):
    """Texto para la IA con lo que recuerda (va en su mensaje de sistema)."""
    d = leer()
    partes = []
    ahora = time.time()
    rec = [e for e in d["recientes"] if ahora - e["t"] < VIGENCIA_RECIENTES][-14:]
    if rec:
        lin = []
        for e in rec:
            extra = ""
            if e.get("ruta"):
                extra = f" → {e['ruta']}" + ("" if Path(e["ruta"]).exists() else " (ya no está ahí)")
            elif e.get("app"):
                extra = f" → app {e['app']}"
            lin.append(f"- {_hace(e['t'])}: [{e['tipo']}] {e['texto']}{extra}")
        partes.append("LO ÚLTIMO QUE HAS HECHO (de más antiguo a más nuevo; úsalo para entender «el archivo que acabas "
                      "de crear», «ábrelo», «eso», «el anterior»…; usa estas rutas EXACTAS):\n" + "\n".join(lin))
        ev = ultimo(CON_RUTA + ("descargado",), con_ruta=True, d=d)
        if ev:
            partes.append(f"El archivo/carpeta CON EL QUE ESTÁS TRABAJANDO AHORA (lo último que has tocado; «ábrelo», "
                          f"«eso», «haz una copia»… se refieren a este): {ev['ruta']}")
        ev = ultimo(("archivo_creado",), con_ruta=True, d=d)
        if ev:
            partes.append(f"El ÚLTIMO ARCHIVO que has creado está ahora en: {ev['ruta']}")
        ev = ultimo(("carpeta_creada",), con_ruta=True, d=d)
        if ev:
            partes.append(f"La ÚLTIMA CARPETA que has creado es: {ev['ruta']}")
    conv = [c for c in d["conversacion"] if ahora - c["t"] < VIGENCIA_CONVERSACION][-6:]
    if conv:
        partes.append("ÓRDENES ANTERIORES (para entender «eso», «otra vez», «lo de antes»; cada orden NUEVA hay que "
                      "hacerla otra vez con herramientas):\n" + "\n".join(
                          f"- {_hace(c['t'])}: «{c['orden']}» → " + (" ; ".join(c.get("pasos") or []) or "sin herramientas") +
                          f" → «{c['respuesta']}»" for c in conv))
    ap = d["aprendido"]
    if ap["notas"]:
        partes.append("LO QUE SABES DEL USUARIO (te lo pidió recordar o lo aprendiste):\n" +
                      "\n".join(f"- {n['texto']}" for n in ap["notas"][-25:]))
    if ap["correcciones"]:
        partes.append("CORRECCIONES QUE TE HA HECHO (aprende de ellas, no repitas el error):\n" +
                      "\n".join(f"- Pidió «{c['antes']}», hiciste «{c['hizo_mal']}» y te corrigió: «{c['queria']}»"
                                for c in ap["correcciones"][-8:]))
    buenos = [a for a in ap["aciertos"] if not a.get("mal")]
    par = _parecidas(peticion, buenos) if peticion else []
    if par:
        partes.append("ÓRDENES PARECIDAS QUE YA HICISTE BIEN (hazlo igual si encaja):\n" +
                      "\n".join(f"- «{a['orden']}» → " + " ; ".join(a["pasos"]) for a in par))
    malos = _parecidas(peticion, ap["fallos"], n=2) if peticion else []
    if malos:
        partes.append("ÓRDENES PARECIDAS QUE FALLARON (prueba otra forma):\n" +
                      "\n".join(f"- «{a['orden']}» → " + " ; ".join(a["pasos"]) + f" → {a['error']}" for a in malos))
    uso = ap["uso"]
    if uso["apps"]:
        top = sorted(uso["apps"].items(), key=lambda x: -x[1])[:6]
        partes.append("Apps que más usa: " + ", ".join(f"{k} ({v})" for k, v in top) +
                      " (si dice «el editor», «el navegador», «la música»… piensa primero en estas).")
    if uso["carpetas"]:
        top = sorted(uso["carpetas"].items(), key=lambda x: -x[1])[:5]
        partes.append("Carpetas en las que más trabaja: " + ", ".join(k for k, _ in top))
    return "\n\n".join(partes)


def conversacion():
    """Las órdenes de los últimos minutos como mensajes para la IA (para «eso», «otra vez», «el de antes»)."""
    d = leer()
    limite = time.time() - VIGENCIA_CONVERSACION
    msgs = []
    for c in d["conversacion"][-6:]:
        if c["t"] < limite:
            continue
        msgs.append({"role": "user", "content": c["orden"]})
        msgs.append({"role": "assistant", "content": c["respuesta"] or "Hecho."})
    return msgs


if __name__ == "__main__":
    que = sys.argv[1] if len(sys.argv) > 1 else "ver"
    if que == "olvidar":
        olvidar_todo()
        print("Memoria de Auraxia borrada (tus archivos no se tocan).")
    elif que == "aprender" and len(sys.argv) > 2:
        print(aprender(" ".join(sys.argv[2:])))
    else:
        print(contexto(" ".join(sys.argv[2:])) or "Auraxia todavía no recuerda nada.")
