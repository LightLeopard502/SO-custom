#!/usr/bin/env python3
"""Prueba «Oye Auraxia» y las órdenes con voces de verdad sintetizadas (Piper) y Whisper real.

  python3 probar_voz.py carpeta_de_voces
Para cada voz y frase: nota del detector, si Whisper base confirma «Auraxia» y qué orden se haría.
"""
import sys
import wave
from pathlib import Path

import numpy as np

AQUI = Path(__file__).resolve().parent
RAIZ = AQUI.parent.parent
sys.path.insert(0, str(RAIZ / "oyente"))
sys.path.insert(0, str(RAIZ / "dictado"))
sys.path.insert(0, str(RAIZ / "auraxia"))
import rasgos  # noqa: E402
import ordenes  # noqa: E402
from faster_whisper import WhisperModel  # noqa: E402
from piper import PiperVoice, SynthesisConfig  # noqa: E402

FRASES = ["Auraxia, abre Spotify", "Auraxia, crea un archivo en descargas que se llame x", "Oye Auraxia, cierra WhatsApp",
          "Auraxia, recuérdame en diez minutos sacar la ropa", "Auraxia, abre los ajustes del wifi",
          "Auraxia, sube el volumen y pon la siguiente canción"]
NEGATIVAS = ["Ahora sí que vamos a la aurora boreal", "Hay que ver qué gracia tiene Asia", "Abre la puerta que ya voy",
             "Mañana tengo examen de redes"]
confirma = WhisperModel("base", device="cpu", compute_type="int8")
grande = WhisperModel("small", device="cpu", compute_type="int8")
PISTA = "Auraxia, abre Spotify. Oye Auraxia. Auraxia, sube el volumen."
voces = sorted(Path(sys.argv[1]).glob("*.onnx"))
det = rasgos.Detector()
total = {"oye": 0, "conf": 0, "orden": 0, "n": 0, "falsas": 0, "nn": 0}


def sintetizar(voz, texto, velocidad):
    v = PiperVoice.load(str(voz))
    sal = Path("/tmp") / "frase.wav"
    with wave.open(str(sal), "wb") as w:
        v.synthesize_wav(texto, w, syn_config=SynthesisConfig(length_scale=velocidad))
    with wave.open(str(sal)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), np.int16)
        tasa = w.getframerate()
    if tasa != 16000:
        from scipy import signal
        x = signal.resample_poly(x.astype(np.float32), 16000, tasa).astype(np.int16)
    return x


for voz in voces:
    for frase in FRASES + NEGATIVAS:
        for vel in (0.9, 1.15):
            x = sintetizar(voz, frase, vel)
            x = np.concatenate([np.zeros(16000, np.int16), (x * 0.5).astype(np.int16), np.zeros(16000, np.int16)])
            x = (x + np.random.default_rng(1).normal(0, 120, len(x))).clip(-32768, 32767).astype(np.int16)
            det.reiniciar()
            notas = [det.nota(x[i:i + 2560]) for i in range(0, len(x), 2560)]
            k = int(np.argmax(notas))
            trozo = x[max(0, (k + 3) * 2560 - 40000):(k + 3) * 2560].astype(np.float32) / 32768
            t1 = " ".join(s.text for s in confirma.transcribe(trozo, language="es", beam_size=2, initial_prompt=PISTA,
                                                             without_timestamps=True)[0]).strip()
            ok = rasgos.dice_auraxia(t1)
            t2 = " ".join(s.text for s in grande.transcribe(x.astype(np.float32) / 32768, language="es", beam_size=5,
                                                            initial_prompt=PISTA)[0]).strip()
            clave, resto = ordenes.tras_palabra_clave(t2)
            accion = ordenes.interpretar_varias(resto) or ordenes.interpretar(resto) if resto else None
            negativa = frase in NEGATIVAS
            if negativa:
                total["nn"] += 1
                total["falsas"] += bool(max(notas) >= 0.18 and ok)
            else:
                total["n"] += 1
                total["oye"] += max(notas) >= 0.18
                total["conf"] += bool(ok)
                total["orden"] += bool(clave or ordenes.parece_orden(t2))
            print(f"{voz.stem[:22]:22} {vel:4} {'NEG ' if negativa else ''}nota {max(notas):.2f} · base «{t1}» → {ok} · "
                  f"small «{t2}» → {accion if accion else ('IA: ' + resto if resto else '-')}", flush=True)
print(f"\nRESULTADO VOZ: detector (puerta alta 0,18) {total['oye']}/{total['n']} · Whisper confirma {total['conf']}/{total['n']}"
      f" · llega como orden {total['orden']}/{total['n']} · saltos falsos {total['falsas']}/{total['nn']}")
