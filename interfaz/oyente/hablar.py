#!/usr/bin/env python3
"""Auraxia contesta en voz alta (Ajustes → Auraxia → «Contestar también en voz alta»).

Voz española de Piper hecha en tu PC (sin internet). La voz la descarga el instalador en
/usr/local/share/aurora/voz/. El audio se crea en la memoria, suena y se borra.
  python3 hablar.py "Hecho, Spotify abierto"
"""
import json
import os
import shutil
import subprocess
import sys
import wave
from pathlib import Path

VOCES = [Path("/usr/local/share/aurora/voz"), Path.home() / ".local/share/aurora/voz"]
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")


def buscar_voz():
    for d in VOCES:
        for f in sorted(d.glob("*.onnx")) if d.is_dir() else []:
            return f
    return None


def hablante(ruta):
    """en las voces con varias personas, la voz femenina si la hay"""
    try:
        mapa = json.loads(Path(str(ruta) + ".json").read_text()).get("speaker_id_map") or {}
    except Exception:
        return None
    for nombre, i in mapa.items():
        if nombre.lower() in ("f", "female", "mujer"):
            return int(i)
    return None if not mapa else int(next(iter(mapa.values())))


def decir(texto):
    ruta = buscar_voz()
    if not ruta or not texto.strip():
        return 1
    try:
        from piper_tts import PiperVoice, SynthesisConfig
    except ImportError:
        from piper import PiperVoice, SynthesisConfig
    voz = PiperVoice.load(str(ruta))
    salida = RUN / f"aurora-voz-{os.getpid()}.wav"
    try:
        with wave.open(str(salida), "wb") as w:
            voz.synthesize_wav(texto, w, syn_config=SynthesisConfig(speaker_id=hablante(ruta), length_scale=0.95))
        for cmd in (["pw-play", str(salida)], ["paplay", str(salida)], ["aplay", "-q", str(salida)]):
            if shutil.which(cmd[0]):
                subprocess.run(cmd, timeout=30)
                break
    finally:
        salida.unlink(missing_ok=True)
    return 0


if __name__ == "__main__":
    sys.exit(decir(" ".join(sys.argv[1:])))
