"""Resumen del día en la isla (y «Repaso de mañana» por la noche, si lo activas).

La primera vez que usas el PC a partir de las 6:00, la isla se abre con tu día: el tiempo,
lo que tienes en Google Calendar, tus tareas pendientes (aurora-tareas) y una frase de
Auraxia. A los 20 segundos (o al pulsar «Listo») se recoge en una pastilla pequeña; un clic
en ella lo vuelve a abrir. Lo que no tengas conectado simplemente no sale.

isla.conf:
  RESUMEN=1          resumen por la mañana (una vez al día)
  RESUMEN_NOCHE=0    repaso de mañana a partir de las 21:00 (apagado de serie)
  RESUMEN_FRASE=1    la frase de Auraxia (la escribe la IA local en un par de segundos y
                     libera la gráfica justo después)
  aurora-isla resumen [noche]   lo enseña ahora (para probar)
"""
import json
import os
import re
import sys
import threading
import time
import urllib.parse
import urllib.request
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

ESTADO = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "aurora" / "resumen.json"
OLLAMA = os.environ.get("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
if not OLLAMA.startswith("http"):
    OLLAMA = "http://" + OLLAMA
DIAS = ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"]
MESES = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre",
         "octubre", "noviembre", "diciembre"]
COLORES = ["#3F8CFF", "#FFA51F", "#22C58B", "#FF4D8D", "#8B5CFF"]


def _leer_estado():
    try:
        return json.loads(ESTADO.read_text())
    except (OSError, ValueError):
        return {}


def _guardar_estado(e):
    try:
        ESTADO.parent.mkdir(parents=True, exist_ok=True)
        ESTADO.write_text(json.dumps(e))
    except OSError:
        pass


def fecha_larga(d):
    return f"{DIAS[d.weekday()]}, {d.day} de {MESES[d.month - 1]}"


# ------------------------------------------------------------------ datos
def tiempo(ciudad, dia=0):
    """{temp, max, min, texto, icono, lluvia} del día (0 hoy, 1 mañana) o {}."""
    if not ciudad:
        return {}
    try:
        from vigilantes import _icono_clima
        url = "https://wttr.in/" + urllib.parse.quote(ciudad) + "?format=j1&lang=es"
        req = urllib.request.Request(url, headers={"User-Agent": "curl/8"})
        with urllib.request.urlopen(req, timeout=10) as r:
            d = json.load(r)
        w = d["weather"][dia]
        horas = w.get("hourly") or []
        # el «cómo será el día»: a mediodía (si no, la hora que haya)
        h = next((x for x in horas if x.get("time") in ("1200", "1500")), horas[len(horas) // 2] if horas else {})
        lluvia = max((int(x.get("chanceofrain", 0) or 0) for x in horas), default=0)
        texto = ""
        for k in ("lang_es", "weatherDesc"):
            if h.get(k):
                texto = h[k][0].get("value", "")
                break
        temp = d["current_condition"][0].get("temp_C") if dia == 0 else h.get("tempC")
        return {"temp": str(temp or w.get("maxtempC", "")), "max": str(w.get("maxtempC", "")),
                "min": str(w.get("mintempC", "")), "texto": texto.strip().capitalize(),
                "icono": _icono_clima(int(h.get("weatherCode", 113) or 113)), "lluvia": lluvia}
    except Exception as e:
        print("Resumen (tiempo):", e, file=sys.stderr)
        return {}


def eventos(url, dia):
    """Eventos con hora del día «dia» (date), desde ahora si es hoy."""
    if not url:
        return []
    try:
        from vigilantes import proximos_eventos
        req = urllib.request.Request(url, headers={"User-Agent": "Aurora"})
        with urllib.request.urlopen(req, timeout=15) as r:
            datos = r.read()
        fin = datetime.combine(dia + timedelta(days=1), datetime.min.time()).astimezone()
        horas = max(1, (fin - datetime.now().astimezone()).total_seconds() / 3600)
        salida = []
        for e in proximos_eventos(datos, horas=horas):
            local = e["inicio"].astimezone()
            if local.date() != dia:
                continue
            salida.append({"hora": local.strftime("%-H:%M"), "titulo": e["titulo"], "lugar": e.get("lugar", ""),
                           "enlace": e.get("enlace", ""), "inicio": e["inicio"].timestamp(),
                           "color": COLORES[len(salida) % len(COLORES)]})
        return salida
    except Exception as e:
        print("Resumen (calendario):", e, file=sys.stderr)
        return []


def tareas_de(dia):
    try:
        import tareas
        hoy = date.today()
        lista = tareas.pendientes(hasta=dia)
        salida = []
        for t in lista:
            v = t.get("vence") or ""
            nota = ""
            if v and v < hoy.isoformat():
                nota = "Atrasada"
            elif v == hoy.isoformat():
                nota = "Vence hoy"
            elif v == (hoy + timedelta(days=1)).isoformat():
                nota = "Para mañana"
            salida.append({"id": t["id"], "texto": t["texto"], "nota": nota, "urgente": nota in ("Atrasada", "Vence hoy")})
        return salida
    except Exception as e:
        print("Resumen (tareas):", e, file=sys.stderr)
        return []


def _modelo_ollama():
    try:
        conf = json.loads((Path.home() / ".config" / "auraxia" / "config.json").read_text())
        return conf.get("modelo_local") or "qwen3.5:9b"
    except (OSError, ValueError):
        return "qwen3.5:9b"


def frase(datos, noche):
    """Un consejo corto de Auraxia (IA local). Se descarga de la gráfica al terminar."""
    ev = "; ".join(f"{e['hora']} {e['titulo']}" for e in datos["eventos"]) or "nada"
    ta = "; ".join(t["texto"] + (f" ({t['nota']})" if t["nota"] else "") for t in datos["tareas"]) or "nada"
    ti = datos.get("tiempo") or {}
    clima = f"{ti.get('texto', '')}, máx {ti.get('max', '?')}°, prob. lluvia {ti.get('lluvia', 0)} %" if ti else "sin datos"
    cuando = "mañana" if noche else "hoy"
    ahora = datetime.now().strftime("%H:%M")
    pedido = (f"Son las {ahora}. Agenda de {cuando}: {ev}. Tareas pendientes: {ta}. Tiempo: {clima}.\n"
              f"Escribe UNA sola frase (máximo 28 palabras), en español de España, cercana y útil, con un consejo "
              f"práctico para organizar {cuando} (por ejemplo un hueco libre para una tarea, o coger paraguas). "
              f"Sin saludo, sin emojis, sin comillas.")
    cuerpo = {"model": _modelo_ollama(), "stream": False, "think": False, "keep_alive": 0,
              "messages": [{"role": "user", "content": pedido}], "options": {"temperature": 0.4, "num_predict": 80}}
    try:
        req = urllib.request.Request(OLLAMA + "/api/chat", data=json.dumps(cuerpo).encode(),
                                     headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=40) as r:
            t = (json.load(r).get("message", {}).get("content") or "").strip()
        t = re.sub(r"<think>.*?</think>", "", t, flags=re.S).strip().strip('"«»').split("\n")[0]
        return t[:220]
    except Exception:
        return ""


def preparar(conf, noche=False):
    dia = date.today() + timedelta(days=1 if noche else 0)
    from vigilantes import _ciudad_por_zona
    ciudad = conf.get("CIUDAD") or _ciudad_por_zona()
    datos = {"noche": noche, "fecha": fecha_larga(dia),
             "tiempo": tiempo(ciudad, 1 if noche else 0) if conf.get("CLIMA", "1") != "0" else {},
             "eventos": eventos((conf.get("CALENDARIO_URL") or "").strip(), dia)[:4],
             "tareas": tareas_de(dia)[:4], "frase": "", "nombre": _nombre(), "test": "",
             "_cuando": time.time(), "calendario": bool((conf.get("CALENDARIO_URL") or "").strip())}
    for e in datos["eventos"]:
        if re.search(r"\bexamen\b|\bprueba\b|\bcontrol\b", e["titulo"], re.I):
            datos["test"] = e["titulo"]
            break
    if conf.get("RESUMEN_FRASE", "1") != "0" and (datos["eventos"] or datos["tareas"] or datos["tiempo"]):
        datos["frase"] = frase(datos, noche)
    return datos


def _nombre():
    try:
        import pwd
        n = (pwd.getpwuid(os.getuid()).pw_gecos or "").split(",")[0].strip()
        return n.split()[0] if n else ""
    except Exception:
        return ""


# ------------------------------------------------------------------ cuándo sale
def arrancar(app, isla, conf):
    from PyQt6.QtCore import QTimer
    activo = lambda k, d="1": conf.get(k, d) != "0"   # noqa: E731
    arranque = time.time()

    def mostrar(noche=False, forzar=False):
        def trabajo():
            datos = preparar(conf, noche)
            isla.listoResumen.emit(json.dumps(datos))
        threading.Thread(target=trabajo, daemon=True).start()

    isla.pedir_resumen = mostrar

    def revisar():
        # no en los primeros 20 s tras entrar (que el escritorio y la red estén listos)
        if time.time() - arranque < 20:
            return
        ahora = datetime.now()
        hoy = date.today().isoformat()
        e = _leer_estado()
        if activo("RESUMEN") and ahora.hour >= 6 and e.get("dia") != hoy and ahora.hour < 21:
            e["dia"] = hoy
            _guardar_estado(e)
            mostrar(False)
        elif activo("RESUMEN_NOCHE", "0") and ahora.hour >= 21 and e.get("noche") != hoy:
            e["noche"] = hoy
            _guardar_estado(e)
            mostrar(True)

    t = QTimer(app, interval=60_000, timeout=revisar)
    t.start()
    QTimer.singleShot(21_000, revisar)
    return t
