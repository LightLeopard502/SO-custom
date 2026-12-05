"""Rasgos de voz para «Oye Auraxia»: convierte el audio del micro en «huellas» de 80 ms.

Usa los dos modelos compartidos de openWakeWord (Apache-2.0): melspectrogram.onnx (sonido →
espectrograma) y embedding_model.onnx (espectrograma → 96 números que describen la voz, de Google
speech_embedding). Encima va el modelo pequeño entrenado solo para «Auraxia» (auraxia.onnx), que
mira las últimas 16 huellas (1,28 s) y da una nota de 0 a 1.

Lo usan tanto el servicio que escucha (oyente.py, en directo, trozo a trozo) como el entrenamiento
(entrenar/entrenar.py, clips enteros), para que las huellas salgan exactamente igual en los dos.
Solo necesita numpy y onnxruntime (ya vienen con el dictado). Gasta muy poco: un núcleo al ~1-2 %.
"""
from collections import deque
from pathlib import Path

import numpy as np

DIR = Path(__file__).resolve().parent / "modelos"
TASA = 16000
TROZO = 1280            # 80 ms: cada trozo da una huella nueva
VENTANA = 16            # huellas que mira el modelo de «Auraxia» (1,28 s)
MEL_VENTANA = 76        # columnas del espectrograma por huella
MEL_PASO = 8


def _sesion(ruta, hilos=1):
    import onnxruntime as ort
    o = ort.SessionOptions()
    o.intra_op_num_threads = hilos
    o.inter_op_num_threads = 1
    o.log_severity_level = 3
    return ort.InferenceSession(str(ruta), o, providers=["CPUExecutionProvider"])


class Rasgos:
    def __init__(self, hilos=1, dir_modelos=DIR):
        self.mel = _sesion(Path(dir_modelos) / "melspectrogram.onnx", hilos)
        self.emb = _sesion(Path(dir_modelos) / "embedding_model.onnx", hilos)

    # ------------------------------------------------------------ clips enteros (entrenamiento)
    def espectro(self, audio):
        """audio int16 (o float con la misma escala) → (columnas, 32)"""
        x = np.asarray(audio, dtype=np.float32)[None, :]
        s = self.mel.run(None, {"input": x})[0]
        return np.squeeze(s, axis=(1,)).reshape(-1, 32) / 10.0 + 2.0

    def huellas_de_espectro(self, mel, lote=256):
        ventanas = [mel[i:i + MEL_VENTANA] for i in range(0, mel.shape[0] - MEL_VENTANA + 1, MEL_PASO)]
        if not ventanas:
            return np.zeros((0, 96), np.float32)
        salida = []
        for i in range(0, len(ventanas), lote):
            x = np.stack(ventanas[i:i + lote])[..., None].astype(np.float32)
            salida.append(self.emb.run(None, {"input_1": x})[0].reshape(-1, 96))
        return np.concatenate(salida)

    def huellas(self, audio):
        """clip int16 → (n, 96): una huella cada 80 ms"""
        return self.huellas_de_espectro(self.espectro(audio))


class Detector:
    """Escucha en directo: se le dan trozos de 80 ms y devuelve la nota de «Auraxia» (0-1)."""

    def __init__(self, modelo=DIR / "auraxia.onnx", hilos=1):
        self.r = Rasgos(hilos)
        self.cabeza = _sesion(modelo, hilos)
        self.entrada = self.cabeza.get_inputs()[0].name
        self.reiniciar()

    def reiniciar(self):
        self.crudo = deque(maxlen=TASA * 2)
        self.crudo.extend(np.zeros(TROZO * 2, np.int16))
        self.mel = np.ones((MEL_VENTANA, 32), np.float32)
        ruido = np.random.default_rng(0).integers(-1000, 1000, TASA * 2).astype(np.int16)
        self.huella = deque(self.r.huellas(ruido)[-VENTANA:], maxlen=VENTANA)
        self.resto = np.zeros(0, np.int16)

    def nota(self, muestras):
        """muestras int16 (cualquier tamaño) → mejor nota de los trozos de 80 ms que completen"""
        datos = np.concatenate([self.resto, np.asarray(muestras, np.int16)])
        mejor = 0.0
        n = len(datos) // TROZO
        for k in range(n):
            t = datos[k * TROZO:(k + 1) * TROZO]
            self.crudo.extend(t)
            x = np.fromiter(self.crudo, np.int16)[-(TROZO + 160 * 3):]
            self.mel = np.vstack([self.mel, self.r.espectro(x)])[-(MEL_VENTANA + 24):]
            v = self.mel[-MEL_VENTANA:][None, ..., None].astype(np.float32)
            self.huella.append(self.r.emb.run(None, {"input_1": v})[0].reshape(96))
            x = np.stack(self.huella)[None].astype(np.float32)
            mejor = max(mejor, float(self.cabeza.run(None, {self.entrada: x})[0].reshape(-1)[0]))
        self.resto = datos[n * TROZO:]
        return mejor


# Cómo puede escribir Whisper «Auraxia»: «Auraxia», «Aura Xia», «Aurasia», «Auracia», «Oraxia», «Auraksia»...
import re  # noqa: E402
import difflib  # noqa: E402
import unicodedata  # noqa: E402
CLAVE = re.compile(r"\b[aáoóe]u?r[aá]\s*-?\s*(?:x|cs|ks|k?s|sh|ch|j|c|z)\s*h?[ií]a\b", re.I)


def _fonetica(p):
    p = "".join(c for c in unicodedata.normalize("NFD", p.lower()) if unicodedata.category(c) != "Mn")
    p = re.sub(r"[^a-z]", "", p)
    p = re.sub(r"(cs|ks|x|z|c(?=[ie])|sh|ch|j)", "s", p)
    p = re.sub(r"^(ou|o|eu|e)(?=r)", "au", p)
    return re.sub(r"(.)\1+", r"\1", p)


def dice_auraxia(texto):
    """True si en lo que ha escrito Whisper aparece «Auraxia» (aunque la escriba rara)."""
    if CLAVE.search(texto or ""):
        return True
    palabras = re.findall(r"[^\W\d_]+", texto or "")
    for i in range(len(palabras)):
        for n in (1, 2, 3):
            if i + n > len(palabras):
                break
            f = _fonetica("".join(palabras[i:i + n]))
            if 5 <= len(f) <= 9 and f[0] == "a" and difflib.SequenceMatcher(None, f, "aurasia").ratio() >= 0.76:
                return True
    return False
