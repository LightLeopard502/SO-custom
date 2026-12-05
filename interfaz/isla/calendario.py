"""Eventos de tu Google Calendar para el calendario de la barra (widget org.aurora.reloj).

  aurora-isla eventos 2026-12   -> JSON: {"hay": true, "dias": {"2026-12-05": [eventos...]}}

Usa la misma dirección secreta (.ics) que la isla (CALENDARIO_URL en ~/.config/aurora/isla.conf).
El archivo se guarda 10 minutos en ~/.cache/aurora/calendario.ics para no pedirlo a cada rato.
"""
import json
import os
import sys
import time
import urllib.request
from datetime import date, datetime, timedelta
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "aurora" / "calendario.ics"
COLORES = ["#7B4DFF", "#30C85A", "#FF9F0A", "#3F8CFF", "#FF4D8D"]


def ics(url):
    try:
        if CACHE.is_file() and time.time() - CACHE.stat().st_mtime < 600:
            return CACHE.read_bytes()
    except OSError:
        pass
    req = urllib.request.Request(url, headers={"User-Agent": "Aurora"})
    with urllib.request.urlopen(req, timeout=12) as r:
        datos = r.read()
    try:
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        CACHE.write_bytes(datos)
        os.chmod(CACHE, 0o600)
    except OSError:
        pass
    return datos


def mes(texto, url):
    a, m = (int(x) for x in texto.split("-")[:2])
    ini = date(a, m, 1)
    fin = date(a + (m == 12), m % 12 + 1, 1)
    if not url:
        return {"hay": False, "dias": {}}
    from vigilantes import proximos_eventos
    desde = datetime.combine(ini - timedelta(days=7), datetime.min.time()).astimezone()
    horas = ((fin - ini).days + 14) * 24
    dias = {}
    ahora = time.time()
    for e in proximos_eventos(ics(url), horas=horas, desde=desde):
        local = e["inicio"].astimezone()
        clave = local.date().isoformat()
        lista = dias.setdefault(clave, [])
        lista.append({"hora": local.strftime("%-H:%M"), "titulo": e["titulo"], "lugar": e.get("lugar", ""),
                      "enlace": e.get("enlace", ""), "color": COLORES[len(lista) % len(COLORES)],
                      "pasado": e["inicio"].timestamp() < ahora - 1800})
    return {"hay": True, "dias": dias}


def main(args):
    sys.path.insert(0, str(Path(__file__).parent))
    from isla import leer_conf
    texto = args[0] if args else date.today().strftime("%Y-%m")
    try:
        print(json.dumps(mes(texto, (leer_conf().get("CALENDARIO_URL") or "").strip()), ensure_ascii=False))
    except Exception as e:
        print(json.dumps({"hay": True, "error": str(e)[:120], "dias": {}}, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
