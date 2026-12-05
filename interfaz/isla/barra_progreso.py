"""Datos para las barras de progreso con textura viva de la isla.

  - Porcentaje real de las apps que lo anuncian por D-Bus (com.canonical.Unity.LauncherEntry):
    Chrome, Chromium, Firefox, Brave... lo mandan al descargar; otras apps (instaladores, copias)
    también lo usan. Con eso la descarga de la isla deja de ser «no sé cuánto falta».
  - «Quieta»: en modo juego, en modo cine o con poca batería la textura deja de moverse
    (la barra sigue avanzando, solo se para la animación).

Ajustes (isla.conf): BARRA_ESTILO (aurora, brasas, hierba, electrica, brillo, pixel),
BARRA_MOVER, BARRA_RODAR y BARRA_QUIETA (1 / 0).
"""
import json
import os
import shutil
import subprocess
import time
from pathlib import Path

ESTILOS = ("aurora", "brasas", "hierba", "electrica", "brillo", "pixel")
NAVEGADORES = ("chrome", "chromium", "firefox", "brave", "edge", "vivaldi", "opera")
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/aurora-{os.getuid()}")
# apps que no hay que enseñar como «tarea» aunque anuncien progreso (ya salen por otro lado)
IGNORAR = ("spotify", "plasmashell", "aurora")


def ajustes(conf):
    estilo = conf.get("BARRA_ESTILO", "aurora")
    return {"estilo": estilo if estilo in ESTILOS else "aurora",
            "mover": conf.get("BARRA_MOVER", "1") != "0",
            "rodar": conf.get("BARRA_RODAR", "1") != "0",
            "quieta": False}


def nombre_app(uri):
    """application://google-chrome.desktop -> «Google Chrome» (del .desktop si se puede)."""
    ident = uri.split("://", 1)[-1].removesuffix(".desktop")
    for d in [Path.home() / ".local/share/applications", Path("/usr/local/share/applications"),
              Path("/usr/share/applications"), Path("/var/lib/flatpak/exports/share/applications")]:
        f = d / f"{ident}.desktop"
        try:
            for linea in f.read_text(errors="ignore").splitlines():
                if linea.startswith("Name="):
                    return linea[5:].strip()
        except OSError:
            continue
    return ident.split(".")[-1].replace("-", " ").capitalize()


def _modo_juego():
    if shutil.which("gamemoded"):
        try:
            r = subprocess.run(["gamemoded", "-s"], capture_output=True, text=True, timeout=1.5)
            if "is active" in r.stdout:
                return True
        except Exception:
            pass
    return False


def _modo_cine():
    try:
        return json.loads((RUN / "aurora-modo.json").read_text()).get("modo") == "cine"
    except (OSError, ValueError, AttributeError):
        return False


def _bateria_baja():
    for b in Path("/sys/class/power_supply").glob("BAT*"):
        try:
            pct = int((b / "capacity").read_text())
            estado = (b / "status").read_text().strip()
        except (OSError, ValueError):
            continue
        if estado == "Discharging" and pct <= 20:
            return True
    return False


def quieta():
    return _modo_cine() or _bateria_baja() or _modo_juego()


def arrancar(app, isla, conf):
    from PyQt6.QtCore import QObject, QTimer, pyqtSlot
    from PyQt6.QtDBus import QDBusConnection, QDBusMessage

    isla.lanzador = {}   # uri -> {"pct": 0..100, "visible": bool, "hora": time}

    class Oyente(QObject):
        @pyqtSlot(QDBusMessage)
        def update(self, msg):
            a = list(msg.arguments())
            if len(a) < 2 or not isinstance(a[1], dict):
                return
            uri, props = str(a[0]), a[1]
            e = isla.lanzador.setdefault(uri, {"pct": -1, "visible": False, "hora": 0})
            if "progress" in props:
                try:
                    e["pct"] = max(0.0, min(100.0, float(props["progress"]) * 100))
                except (TypeError, ValueError):
                    pass
            if "progress-visible" in props:
                e["visible"] = bool(props["progress-visible"])
            e["hora"] = time.time()
            revisar()

    oyente = Oyente(app)
    QDBusConnection.sessionBus().connect("", "", "com.canonical.Unity.LauncherEntry", "Update", oyente.update)

    def vivos():
        ahora = time.time()
        return {u: e for u, e in isla.lanzador.items()
                if e["visible"] and e["pct"] >= 0 and ahora - e["hora"] < 30}

    def revisar():
        v = vivos()
        # navegador descargando: el % va a la descarga de la isla
        nav = [e for u, e in v.items() if any(n in u.lower() for n in NAVEGADORES)]
        pct = round(nav[0]["pct"], 1) if nav else -1
        if isla.descargando and isla._descarga.get("porcentaje", -1) != pct:
            isla._descarga = dict(isla._descarga, porcentaje=pct)
            isla.cambio.emit()
        # otra app con progreso (instaladores, copias...) = tarea larga con porcentaje
        otras = [(u, e) for u, e in v.items()
                 if not any(n in u.lower() for n in NAVEGADORES + IGNORAR)]
        origen = isla._progreso.get("origen")
        if otras and conf.get("TAREAS", "1") != "0" and origen in (None, "lanzador", "tarea"):
            u, e = otras[0]
            antes = isla._progreso if origen == "lanzador" else {}
            isla.poner("progreso", {"activo": True, "texto": nombre_app(u), "porcentaje": round(e["pct"], 1),
                                    "icono": "caja", "desde": antes.get("desde") or time.time(),
                                    "origen": "lanzador"})
        elif not otras and origen == "lanzador":
            isla.poner("progreso", {})

    isla.revisar_lanzador = revisar
    # las apps no siempre avisan al terminar: lo que lleve 30 s sin noticias se da por acabado
    QTimer(app, interval=5000, timeout=revisar).start()

    # textura quieta en modo juego, cine o con poca batería (solo se mira si hay algo cargando)
    if conf.get("BARRA_QUIETA", "1") != "0":
        def mirar_quieta():
            if not (isla.descargando or isla._progreso.get("activo")):
                return
            q = quieta()
            if q != isla._barra.get("quieta"):
                isla._barra = dict(isla._barra, quieta=q)
                isla.cambio.emit()
        QTimer(app, interval=4000, timeout=mirar_quieta).start()
