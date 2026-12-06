#!/usr/bin/env python3
"""Prueba de verdad de Auraxia con la IA local (Qwen en Ollama), en una carpeta personal de mentira.

Se usa en GitHub Actions (workflow «Probar Auraxia»): no abre apps de verdad, apunta lo que haría.
  python3 probar_ia.py [modelo]
"""
import json
import os
import sys
import tempfile
import time
from pathlib import Path

CASA = Path(tempfile.mkdtemp(prefix="casa-"))
os.environ["HOME"] = str(CASA)
for d in ("Descargas", "Documentos", "Escritorio", "Imágenes", "Música", "Vídeos", "Proyectos",
          ".local/share/applications"):
    (CASA / d).mkdir(parents=True, exist_ok=True)
(CASA / "Descargas/presupuesto.pdf").write_text("%PDF-1.4 de mentira")
(CASA / "Escritorio/notas.txt").write_text("comprar pan")
(CASA / "Documentos/apuntes_redes_tema3.docx").write_text("docx de mentira")
APPS = {"com.spotify.Client": "Spotify", "aurora-whatsapp": "WhatsApp", "google-chrome": "Google Chrome",
        "code": "Visual Studio Code", "org.kde.dolphin": "Dolphin", "steam": "Steam"}
for f, n in APPS.items():
    (CASA / f".local/share/applications/{f}.desktop").write_text(
        f"[Desktop Entry]\nType=Application\nName={n}\nExec={f}\nIcon={f}\n")
AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
sys.path.insert(0, str(AQUI.parent.parent / "dictado"))
import acciones  # noqa: E402
import control  # noqa: E402

HECHO = []
acciones.lanzar = lambda *c: HECHO.append("lanzar " + " ".join(map(str, c))) or True
acciones.kwin_js = lambda js: HECHO.append("kwin " + js[:70]) or True
acciones.recordatorio = lambda s, t: HECHO.append(f"recordatorio {s}s «{t}»") or True
acciones.app_abierta = lambda a: True
acciones.terminal = lambda c, d=None: HECHO.append(f"terminal {c}") or "Netid State Local Address:Port\ntcp LISTEN 0.0.0.0:22"
_ejecutar = control.ejecutar


def ejecutar(cmd, parar):
    HECHO.append("bash " + cmd)
    if any(x in cmd for x in ("aurora-", "playerctl", "wpctl", "nmcli", "bluetoothctl", "systemd-run", "konsole")):
        return "(código de salida 0)\n"
    return _ejecutar(cmd, parar)


control.ejecutar = ejecutar
MODELO = sys.argv[1] if len(sys.argv) > 1 else "qwen3.5:9b"

PRUEBAS = [
    ("crea un archivo en descargas que se llame x", lambda: (CASA / "Descargas/x").exists()),
    ("abre spotify y pon música de Quevedo", lambda: any("Spotify" in h or "spotify" in h for h in HECHO)),
    ("cierra whatsapp", lambda: any("kwin" in h for h in HECHO)),
    ("mueve el presupuesto de descargas a documentos", lambda: (CASA / "Documentos/presupuesto.pdf").exists()),
    ("cambia el nombre de notas.txt del escritorio a ideas.txt", lambda: (CASA / "Escritorio/ideas.txt").exists()),
    ("crea una carpeta Clientes en documentos y dentro un archivo lista.txt que ponga Ana y Luis",
     lambda: "Ana" in (CASA / "Documentos/Clientes/lista.txt").read_text() if (CASA / "Documentos/Clientes/lista.txt").exists() else False),
    ("avísame en 15 minutos de que tengo que salir", lambda: any("recordatorio 900" in h for h in HECHO)),
    ("abre los ajustes del bluetooth", lambda: any("aurora-ajustes" in h and "bluetooth" in h for h in HECHO)),
    ("¿qué archivos tengo en descargas?", None),
    ("busca mis apuntes de redes y ábrelos", lambda: any("apuntes_redes" in h for h in HECHO)),
    ("pon el modo oscuro y baja el volumen al 30", lambda: any("aurora-tema oscuro" in h for h in HECHO)
     and any("volumen 30" in h for h in HECHO)),
    ("¿cuánto espacio libre me queda en el disco?", None),
    ("abre una terminal y ejecuta el comando de ver los puertos en uso",
     lambda: any(h.startswith("terminal ") and ("ss " in h or "netstat" in h or "lsof" in h) for h in HECHO)),
    ("abre chrome y busca vuelos baratos a Roma", lambda: any("google" in h and "Roma" in h for h in HECHO)),
    ("en youtube pon música lofi", lambda: any("youtube.com" in h and "lofi" in h for h in HECHO)),
    ("crea un documento de word en el escritorio que se llame Trabajo de redes", lambda: any(
        p.name.startswith("Trabajo de redes") for p in (CASA / "Escritorio").iterdir())),
]

bien = 0
for frase, comprobar in PRUEBAS:
    HECHO.clear()
    final = {"texto": ""}
    agente = None

    def evento(e):
        if e.get("tipo") == "permiso":
            HECHO.append(f"PERMISO pedido: {e.get('comando')}")
            agente.responder(e["id"], True)
        elif e.get("tipo") == "texto":
            final["texto"] = e.get("texto") or ""
    agente = control.Agente(MODELO, evento, voz=True)
    t0 = time.time()
    agente.hacer(frase + "\n\n(Te lo he pedido por voz: hazlo y responde con UNA frase muy corta, sin markdown.)")
    llamadas = [f"{m['function']['name']}({json.dumps(m['function'].get('arguments'), ensure_ascii=False)})"
                for msg in agente.mensajes if msg.get("role") == "assistant" for m in msg.get("tool_calls") or []]
    ok = comprobar() if comprobar else bool(final["texto"])
    bien += bool(ok)
    print(f"\n{'✅' if ok else '❌'} «{frase}»  ({time.time() - t0:.0f} s)")
    for ll in llamadas:
        print("   herramienta:", ll[:200])
    for h in HECHO:
        print("   hecho:", h[:200])
    print("   responde:", final["texto"][:200])
print(f"\nRESULTADO IA: {bien}/{len(PRUEBAS)}")
