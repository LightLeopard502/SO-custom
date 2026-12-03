#!/usr/bin/env python3
"""Dictado por voz de Aurora (Super+D).

  aurora-dictado            empieza a escuchar; si ya está escuchando, termina y escribe
  aurora-dictado parar      termina y escribe lo que hayas dicho
  aurora-dictado cancelar   termina sin escribir nada
  aurora-dictado probar     transcribe 5 segundos y lo enseña en la terminal (para probar el micro)

Hablas y el texto aparece donde esté el cursor, en cualquier app (WhatsApp, Chrome, VS Code,
la terminal...). Termina solo cuando te callas 2 segundos. Funciona sin internet: el
reconocimiento de voz (Whisper) corre en tu gráfica NVIDIA; sin gráfica, en el procesador.
La isla enseña «Escuchando…» con la onda de tu voz, y luego «Escrito · N palabras».
El modelo se queda cargado 10 minutos tras el último uso (así la siguiente vez es al momento)
y luego se libera la memoria de la gráfica.
Configuración: ~/.config/aurora/dictado.conf (IDIOMA=es, MODELO=..., SILENCIO=2)
"""
import array
import json
import math
import os
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(DIR))
NOMBRE_SOCKET = f"aurora-dictado-{os.getuid()}"
CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "aurora" / "dictado.conf"
TASA = 16000
UMBRAL = 700            # volumen a partir del cual se considera que hablas (muestras de 16 bits)
SIN_HABLAR = 8.0        # si no dices nada en 8 s, se cierra sin escribir
MAXIMO = 180            # 3 minutos como mucho por dictado
LIBERAR = 600           # se libera la gráfica tras 10 minutos sin usarlo
# Frase de ejemplo: Whisper copia su estilo (con tildes, mayúsculas, comas y signos de pregunta)
PISTA = "Hola, ¿qué tal? Te escribo para confirmar la reunión de mañana. Perfecto, muchas gracias."


def leer_conf():
    c = {"IDIOMA": "es", "MODELO": "", "SILENCIO": "2"}
    try:
        for l in CONF.read_text().splitlines():
            if "=" in l and not l.lstrip().startswith("#"):
                k, v = l.split("=", 1)
                c[k.strip()] = v.strip()
    except OSError:
        pass
    return c


def hay_nvidia():
    return shutil.which("nvidia-smi") is not None and subprocess.run(
        ["nvidia-smi", "-L"], capture_output=True).returncode == 0


def enviar_isla(m):
    """Mensaje a la isla (si no está en marcha, no pasa nada)."""
    try:
        from PyQt6.QtNetwork import QLocalSocket
        s = QLocalSocket()
        s.connectToServer(f"aurora-isla-{os.getuid()}")
        if s.waitForConnected(100):
            s.write((json.dumps(m, ensure_ascii=False) + "\n").encode())
            s.flush()
            s.waitForBytesWritten(100)
            s.disconnectFromServer()
    except Exception:
        pass


class Reconocedor:
    """Carga Whisper una vez (en segundo plano, mientras ya estás hablando)."""

    def __init__(self):
        self.modelo = None
        self.error = ""
        self.listo = threading.Event()
        threading.Thread(target=self._cargar, daemon=True).start()

    def _cargar(self):
        try:
            from faster_whisper import WhisperModel
        except Exception:
            self.error = "Falta el reconocimiento de voz. Instálalo con: ./instalar.sh --solo interfaz"
            self.listo.set()
            return
        conf = leer_conf()
        gpu = hay_nvidia()
        nombre = conf.get("MODELO") or ("large-v3-turbo" if gpu else "small")
        intentos = [("cuda", "float16")] if gpu else []
        intentos.append(("cpu", "int8"))
        for dispositivo, tipo in intentos:
            try:
                if dispositivo == "cpu" and gpu:
                    nombre = conf.get("MODELO") or "small"      # sin CUDA, uno más ligero
                self.modelo = WhisperModel(nombre, device=dispositivo, compute_type=tipo,
                                           cpu_threads=max(2, (os.cpu_count() or 4) - 2))
                self.dispositivo = dispositivo
                break
            except Exception as e:
                self.error = f"No se pudo cargar el reconocimiento de voz: {e}"
        self.listo.set()

    def transcribir(self, muestras):
        # la primera vez puede estar aún descargando el modelo (con internet lento)
        if not self.listo.wait(600):
            raise RuntimeError("El reconocimiento de voz aún se está preparando. Prueba en un momento.")
        if self.modelo is None:
            raise RuntimeError(self.error or "No hay reconocimiento de voz")
        import numpy as np
        audio = np.frombuffer(muestras, dtype=np.int16).astype(np.float32) / 32768.0
        conf = leer_conf()
        try:
            return self._transcribir(audio, conf)
        except Exception as e:
            # la gráfica falló al usarse (p. ej. falta una librería de CUDA): se sigue con el procesador
            if getattr(self, "dispositivo", "cpu") != "cuda":
                raise
            print(f"Dictado: la gráfica falló ({e}); paso al procesador", file=sys.stderr)
            from faster_whisper import WhisperModel
            self.modelo = WhisperModel(conf.get("MODELO_CPU") or "small", device="cpu", compute_type="int8",
                                       cpu_threads=max(2, (os.cpu_count() or 4) - 2))
            self.dispositivo = "cpu"
            return self._transcribir(audio, conf)

    def _transcribir(self, audio, conf):
        trozos, _ = self.modelo.transcribe(
            audio, language=conf.get("IDIOMA") or "es", beam_size=5, vad_filter=True,
            initial_prompt=PISTA, condition_on_previous_text=False)
        return " ".join(t.text.strip() for t in trozos).strip()


def comando_grabar():
    if shutil.which("pw-record"):
        return ["pw-record", "--rate", str(TASA), "--channels", "1", "--format", "s16", "-"]
    if shutil.which("parecord"):
        return ["parecord", "--raw", f"--rate={TASA}", "--channels=1", "--format=s16le"]
    return None


def niveles(trozo, n=16):
    """Volumen de cada trozo del último fragmento (0..1) para la onda de la isla."""
    a = array.array("h")
    a.frombytes(trozo[: len(trozo) // 2 * 2])
    if not a:
        return [0] * n
    paso = max(1, len(a) // n)
    res = []
    for i in range(n):
        parte = a[i * paso:(i + 1) * paso]
        if not parte:
            res.append(0)
            continue
        rms = math.sqrt(sum(x * x for x in parte) / len(parte))
        res.append(round(min(1.0, math.sqrt(rms / 6000)), 2))
    return res


def rms(trozo):
    a = array.array("h")
    a.frombytes(trozo[: len(trozo) // 2 * 2])
    return math.sqrt(sum(x * x for x in a) / len(a)) if a else 0


# ------------------------------------------------------------------ servicio
def servicio():
    from PyQt6.QtCore import QCoreApplication, QProcess, QTimer
    from PyQt6.QtNetwork import QLocalServer

    app = QCoreApplication(sys.argv[:1])
    app.setApplicationName("aurora-dictado")
    reconocedor = Reconocedor()
    estado = {"grabando": False, "audio": bytearray(), "inicio": 0, "voz": 0, "silencio_desde": 0,
              "ultimo_uso": time.time(), "cancelar": False, "pendiente": b""}
    proc = QProcess(app)

    def empezar():
        cmd = comando_grabar()
        if not cmd:
            enviar_isla({"tipo": "aviso", "titulo": "Dictado", "texto": "No encuentro el micrófono (falta pw-record)"})
            return
        estado.update(grabando=True, audio=bytearray(), inicio=time.time(), voz=0, silencio_desde=0,
                      cancelar=False, pendiente=b"")
        enviar_isla({"tipo": "dictado", "estado": "escuchando", "niveles": [0] * 16, "seg": 0})
        proc.start(cmd[0], cmd[1:])

    def leer():
        datos = bytes(proc.readAllStandardOutput())
        if not estado["grabando"]:
            return
        estado["audio"] += datos
        estado["pendiente"] += datos

    def tic():
        if not estado["grabando"]:
            return
        trozo, estado["pendiente"] = estado["pendiente"], b""
        ahora = time.time()
        if trozo:
            fuerte = rms(trozo) > UMBRAL
            if fuerte:
                estado["voz"] = ahora
                estado["silencio_desde"] = 0
            elif estado["voz"] and not estado["silencio_desde"]:
                estado["silencio_desde"] = ahora
            enviar_isla({"tipo": "dictado", "estado": "escuchando", "niveles": niveles(trozo),
                         "seg": int(ahora - estado["inicio"])})
        silencio = float(leer_conf().get("SILENCIO") or 2)
        if estado["voz"] and estado["silencio_desde"] and ahora - estado["silencio_desde"] > silencio:
            terminar()
        elif not estado["voz"] and ahora - estado["inicio"] > SIN_HABLAR:
            terminar()
        elif ahora - estado["inicio"] > MAXIMO:
            terminar()

    def terminar(cancelar=False):
        if not estado["grabando"]:
            return
        estado["grabando"] = False
        estado["ultimo_uso"] = time.time()
        proc.terminate()
        if not proc.waitForFinished(800):
            proc.kill()
        audio = bytes(estado["audio"])
        if cancelar or not estado["voz"] or len(audio) < TASA * 2 * 0.4:
            enviar_isla({"tipo": "dictado", "estado": "hecho" if not cancelar else "nada", "palabras": 0})
            return
        enviar_isla({"tipo": "dictado", "estado": "escribiendo"})

        def trabajo():
            try:
                texto = reconocedor.transcribir(audio)
            except Exception as e:
                enviar_isla({"tipo": "dictado", "estado": "nada"})
                enviar_isla({"tipo": "aviso", "titulo": "Dictado", "texto": str(e)[:160]})
                return
            if texto:
                import escribir
                escribir.escribir(texto)
            enviar_isla({"tipo": "dictado", "estado": "hecho", "palabras": len(texto.split()), "texto": texto[:200]})
            estado["ultimo_uso"] = time.time()

        threading.Thread(target=trabajo, daemon=True).start()

    proc.readyReadStandardOutput.connect(leer)
    reloj = QTimer(app, interval=80, timeout=tic)
    reloj.start()
    # se libera la gráfica tras un rato sin usarlo
    QTimer(app, interval=30_000, timeout=lambda: (not estado["grabando"] and time.time() - estado["ultimo_uso"] > LIBERAR)
           and app.quit()).start()

    QLocalServer.removeServer(NOMBRE_SOCKET)
    servidor = QLocalServer(app)
    servidor.listen(NOMBRE_SOCKET)

    def conexion():
        c = servidor.nextPendingConnection()
        c.waitForReadyRead(300)
        orden = bytes(c.readAll()).decode(errors="ignore").strip()
        c.disconnectFromServer()
        if orden == "alternar":
            terminar() if estado["grabando"] else empezar()
        elif orden == "parar":
            terminar()
        elif orden == "cancelar":
            terminar(cancelar=True)
        elif orden == "salir":
            terminar(cancelar=True)
            app.quit()

    servidor.newConnection.connect(conexion)
    empezar()
    return app.exec()


def mandar(orden):
    from PyQt6.QtNetwork import QLocalSocket
    s = QLocalSocket()
    s.connectToServer(NOMBRE_SOCKET)
    if not s.waitForConnected(250):
        return False
    s.write(orden.encode())
    s.flush()
    s.waitForBytesWritten(250)
    s.disconnectFromServer()
    return True


def probar():
    cmd = comando_grabar()
    if not cmd:
        print("No encuentro pw-record ni parecord.")
        return 1
    print("Habla durante 5 segundos...")
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE)
    time.sleep(5)
    p.terminate()
    audio = p.stdout.read()
    print(f"Volumen medio: {int(rms(audio))} (se considera voz a partir de {UMBRAL})")
    r = Reconocedor()
    t = time.time()
    print("Texto:", r.transcribir(audio) or "(nada)")
    print(f"Tardó {time.time() - t:.1f} s en {getattr(r, 'dispositivo', '?')}")
    return 0


def main():
    a = sys.argv[1:]
    if a and a[0] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if a and a[0] == "probar":
        return probar()
    if a and a[0] in ("parar", "cancelar", "salir"):
        mandar(a[0])
        return 0
    if mandar("alternar"):
        return 0
    return servicio()


if __name__ == "__main__":
    sys.exit(main())
