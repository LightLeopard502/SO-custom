"""Ritmo de la música para la onda de cristal de la isla (y el widget de música del dock).

Escucha lo que sale por los altavoces (el «monitor» de la salida de audio, no el micrófono) a
11 kHz y en mono, y busca los golpes: bombo (graves) y palmas/caja (agudos). Solo está encendido
mientras suena la música; en pausa o sin música no hay ningún proceso escuchando.

Gasta muy poco: una FFT de 1024 puntos cada 23 ms (≈ 0,3 % de un núcleo del Ryzen 5 5600G).

Cada golpe sale por la señal golpe(tipo, fuerza):  tipo = "bombo" | "palma", fuerza 0..1.
Además deja el tempo en $XDG_RUNTIME_DIR/aurora-ritmo.json para el widget del dock, que no
puede recibir los golpes uno a uno y los lleva él al compás.
"""
import json
import os
import shutil
import time
from collections import deque

from PyQt6.QtCore import QObject, QProcess, pyqtSignal

FREC = 11025
SALTO = 256                    # muestras entre análisis (23 ms)
VENTANA = 1024
ARCHIVO = os.path.join(os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/aurora-{os.getuid()}", "aurora-ritmo.json")
# «peak» en el nombre: así la isla no cree que alguien está usando el micrófono (vigilantes.py)
NOMBRE = "Aurora ritmo (peak)"


def orden_captura():
    """parec (PipeWire con capa de Pulse) o pw-record, leyendo el monitor de la salida."""
    if shutil.which("parec"):
        return "parec", ["-d", "@DEFAULT_MONITOR@", "--format=s16le", f"--rate={FREC}", "--channels=1",
                         "--latency-msec=30", "--client-name=aurora-ritmo", f"--stream-name={NOMBRE}",
                         "--property=stream.monitor=true"]
    if shutil.which("pw-record"):
        return "pw-record", ["-P", '{ stream.capture.sink=true stream.monitor=true media.name="%s" }' % NOMBRE,
                             "--rate", str(FREC), "--channels", "1", "--format", "s16", "-"]
    return None, None


class Ritmo(QObject):
    golpe = pyqtSignal(str, float)

    def __init__(self, padre=None):
        super().__init__(padre)
        try:
            import numpy as np
        except ImportError:          # sin numpy no hay ondas, pero la isla sigue igual
            np = None
        self.np = np
        self.proc = None
        self.resto = b""
        self.reiniciar_estado()

    def reiniciar_estado(self):
        np = self.np
        self.muestras = np.zeros(VENTANA, dtype=np.float32) if np else None
        self.previo = None
        self.flujo = {"bombo": deque(maxlen=48), "palma": deque(maxlen=48)}
        self.ultimo = {"bombo": 0.0, "palma": 0.0}
        self.intervalos = deque(maxlen=10)
        self.ultimo_tempo = 0.0
        if np:
            frec = np.fft.rfftfreq(VENTANA, 1 / FREC)
            self.banda_bombo = (frec >= 40) & (frec <= 150)
            self.banda_palma = (frec >= 2000) & (frec <= 5000)
            self.hann = np.hanning(VENTANA).astype(np.float32)

    # ------------------------------------------------------------------ encender / apagar
    def poner(self, sonando):
        if sonando:
            self.encender()
        else:
            self.apagar()

    def encender(self):
        if self.proc or not self.np:
            return
        prog, args = orden_captura()
        if not prog:
            return
        self.reiniciar_estado()
        self.proc = QProcess(self)
        self.proc.setProcessChannelMode(QProcess.ProcessChannelMode.SeparateChannels)
        self.proc.readyReadStandardOutput.connect(self.leer)
        self.proc.finished.connect(self._terminado)
        self.proc.start(prog, args)

    def apagar(self):
        p, self.proc = self.proc, None
        if p:
            try:
                p.finished.disconnect()
            except TypeError:
                pass
            p.kill()
            p.waitForFinished(300)
            p.deleteLater()
        try:
            os.remove(ARCHIVO)
        except OSError:
            pass

    def _terminado(self, *a):
        self.proc = None

    # ------------------------------------------------------------------ análisis
    def leer(self):
        if not self.proc:
            return
        datos = self.resto + bytes(self.proc.readAllStandardOutput())
        n = (len(datos) // (SALTO * 2)) * SALTO * 2
        self.resto = datos[n:]
        if not n:
            return
        np = self.np
        bloque = np.frombuffer(datos[:n], dtype="<i2").astype(np.float32) / 32768.0
        # si se ha atascado (PC muy ocupado), solo se miran los últimos 4 trozos: mejor perder un
        # golpe que lanzarlos todos de golpe con retraso
        trozos = bloque.reshape(-1, SALTO)[-4:]
        for t in trozos:
            self.analizar(t)

    def analizar(self, trozo):
        np = self.np
        self.muestras = np.concatenate((self.muestras[SALTO:], trozo))
        if float(np.abs(trozo).max()) < 0.004:          # silencio: nada que hacer
            self.previo = None
            return
        espectro = np.log1p(40 * np.abs(np.fft.rfft(self.muestras * self.hann)))
        if self.previo is None:
            self.previo = espectro
            return
        sube = np.maximum(espectro - self.previo, 0)    # solo lo que aumenta (el ataque del golpe)
        self.previo = espectro
        ahora = time.monotonic()
        # cuánto sobresale cada banda de lo normal en el último segundo (en desviaciones)
        z = {}
        for tipo, banda in (("bombo", self.banda_bombo), ("palma", self.banda_palma)):
            f = float(sube[banda].mean())
            hist = self.flujo[tipo]
            if len(hist) >= 12:
                media = sum(hist) / len(hist)
                desv = (sum((x - media) ** 2 for x in hist) / len(hist)) ** 0.5
                z[tipo] = (f - media) / (desv + 0.01)
            hist.append(f)
        if len(z) < 2:
            return
        # un golpe de ruido (palmas, caja) también mueve los graves: si los agudos sobresalen
        # tanto como los graves, es palma; si solo los graves, bombo
        if z["palma"] > 1.8 and z["palma"] >= 0.7 * z["bombo"]:
            tipo, valor, hueco = "palma", z["palma"], 0.14
        elif z["bombo"] > 1.8:
            tipo, valor, hueco = "bombo", z["bombo"], 0.22
        else:
            return
        if ahora - self.ultimo[tipo] < hueco or ahora - max(self.ultimo.values()) < 0.06:
            return
        self.ultimo[tipo] = ahora
        self.golpe.emit(tipo, max(0.3, min(1.0, valor / 5)))
        if tipo == "bombo":
            self.tempo(ahora)

    def tempo(self, ahora):
        """Tempo aproximado (pulsos por minuto) para el widget del dock."""
        if self.ultimo_tempo:
            d = ahora - self.ultimo_tempo
            while d > 0 and d < 0.33:       # doblado: se lleva a 70-180 ppm
                d *= 2
            while d > 0.86:
                d /= 2
            if 0.33 <= d <= 0.86:
                self.intervalos.append(d)
        self.ultimo_tempo = ahora
        if len(self.intervalos) >= 4:
            iv = sorted(self.intervalos)[len(self.intervalos) // 2]
            try:
                with open(ARCHIVO + ".tmp", "w") as f:
                    json.dump({"ppm": round(60 / iv, 1), "golpe": round(time.time() * 1000)}, f)
                os.replace(ARCHIVO + ".tmp", ARCHIVO)
            except OSError:
                pass
