#!/usr/bin/env python3
"""Dictado por voz de Aurora (Super+D) y órdenes por voz para Auraxia (Super+Mayús+D).

  aurora-dictado            empieza a escuchar; si ya está escuchando, termina y escribe
  aurora-dictado orden      escucha una ORDEN («abre Spotify», «siguiente canción») y Auraxia la hace
  aurora-dictado permiso N si|no   responde a «¿Lo hago?» (lo usan los botones de la isla)
  aurora-dictado parar      termina y escribe lo que hayas dicho
  aurora-dictado cancelar   termina sin escribir nada
  aurora-dictado probar     transcribe 5 segundos y lo enseña en la terminal (para probar el micro)

Hablas y el texto aparece donde esté el cursor, en cualquier app (WhatsApp, Chrome, VS Code,
la terminal...). Termina solo cuando te callas 2 segundos. Funciona sin internet: el
reconocimiento de voz (Whisper) corre en tu gráfica NVIDIA; sin gráfica, en el procesador.
La isla enseña «Escuchando…» con la onda de tu voz, y luego «Escrito · N palabras».
Si empiezas el dictado diciendo «Auraxia, ...» («Auraxia, abre Spotify») se toma como orden.
Las órdenes cortas y claras («Abre Spotify», «Siguiente canción», «Sube el volumen») también se hacen
sin decir «Auraxia» (se puede quitar con ORDENES_AUTO=0 en dictado.conf).
Lo peligroso (apagar, borrar, enviar...) se pregunta en la isla: pulsa «Sí» o di «sí».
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
# Para órdenes: nombres de apps y webs bien escritos (Whisper copia cómo se escriben)
PISTA_ORDEN = ("Auraxia, abre Spotify. Siguiente canción. Pausa. Sube el volumen. Abre YouTube. "
               "Abre Visual Studio Code. Pon el modo oscuro. Abre WhatsApp. Abre Chrome. Sí.")
ESPERA_PERMISO = 20     # segundos para responder a «¿Lo hago?» (si no, no se hace)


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

    def transcribir(self, muestras, pista=PISTA):
        # la primera vez puede estar aún descargando el modelo (con internet lento)
        if not self.listo.wait(600):
            raise RuntimeError("El reconocimiento de voz aún se está preparando. Prueba en un momento.")
        if self.modelo is None:
            raise RuntimeError(self.error or "No hay reconocimiento de voz")
        import numpy as np
        audio = np.frombuffer(muestras, dtype=np.int16).astype(np.float32) / 32768.0
        conf = leer_conf()
        try:
            return self._transcribir(audio, conf, pista)
        except Exception as e:
            # la gráfica falló al usarse (p. ej. falta una librería de CUDA): se sigue con el procesador
            if getattr(self, "dispositivo", "cpu") != "cuda":
                raise
            print(f"Dictado: la gráfica falló ({e}); paso al procesador", file=sys.stderr)
            from faster_whisper import WhisperModel
            self.modelo = WhisperModel(conf.get("MODELO_CPU") or "small", device="cpu", compute_type="int8",
                                       cpu_threads=max(2, (os.cpu_count() or 4) - 2))
            self.dispositivo = "cpu"
            return self._transcribir(audio, conf, pista)

    def _transcribir(self, audio, conf, pista=PISTA):
        trozos, _ = self.modelo.transcribe(
            audio, language=conf.get("IDIOMA") or "es", beam_size=5, vad_filter=True,
            initial_prompt=pista, condition_on_previous_text=False)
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
def servicio(modo_inicial="texto"):
    from PyQt6.QtCore import QCoreApplication, QProcess, QTimer
    from PyQt6.QtNetwork import QLocalServer
    import ordenes

    app = QCoreApplication(sys.argv[:1])
    app.setApplicationName("aurora-dictado")
    reconocedor = Reconocedor()
    # modo: «texto» (se escribe), «orden» (Auraxia lo hace) o «respuesta» (sí/no a «¿Lo hago?»)
    estado = {"grabando": False, "audio": bytearray(), "inicio": 0, "voz": 0, "silencio_desde": 0,
              "ultimo_uso": time.time(), "cancelar": False, "pendiente": b"", "modo": "texto",
              "escuchar_respuesta": False, "ocupado": False}
    permisos = {"n": 0, "id": None, "si": None, "ev": threading.Event()}
    parar = threading.Event()
    proc = QProcess(app)

    def isla_orden(m):
        enviar_isla({"tipo": "orden", **m})

    def empezar(modo="texto"):
        cmd = comando_grabar()
        if not cmd:
            enviar_isla({"tipo": "aviso", "titulo": "Dictado", "texto": "No encuentro el micrófono (falta pw-record)"})
            return
        estado.update(grabando=True, audio=bytearray(), inicio=time.time(), voz=0, silencio_desde=0,
                      cancelar=False, pendiente=b"", modo=modo)
        if modo == "texto":
            enviar_isla({"tipo": "dictado", "estado": "escuchando", "niveles": [0] * 16, "seg": 0})
        elif modo == "orden":
            isla_orden({"estado": "escuchando", "niveles": [0] * 16, "seg": 0})
        proc.start(cmd[0], cmd[1:])

    def leer():
        datos = bytes(proc.readAllStandardOutput())
        if not estado["grabando"]:
            return
        estado["audio"] += datos
        estado["pendiente"] += datos

    def tic():
        # «¿Lo hago?» pedido desde el hilo de la orden: se escucha la respuesta (sí / no) aquí
        if estado["escuchar_respuesta"] and not estado["grabando"]:
            estado["escuchar_respuesta"] = False
            empezar("respuesta")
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
            m = {"estado": "escuchando", "niveles": niveles(trozo), "seg": int(ahora - estado["inicio"])}
            if estado["modo"] == "texto":
                enviar_isla({"tipo": "dictado", **m})
            elif estado["modo"] == "orden":
                isla_orden(m)
        silencio = float(leer_conf().get("SILENCIO") or 2)
        if estado["modo"] != "texto":
            silencio = min(silencio, 1.2)          # las órdenes son cortas: se responde antes
        sin_hablar = 6 if estado["modo"] == "respuesta" else SIN_HABLAR
        if estado["voz"] and estado["silencio_desde"] and ahora - estado["silencio_desde"] > silencio:
            terminar()
        elif not estado["voz"] and ahora - estado["inicio"] > sin_hablar:
            terminar()
        elif ahora - estado["inicio"] > (15 if estado["modo"] != "texto" else MAXIMO):
            terminar()

    def pedir_permiso(pregunta, boton, detalle):
        """Lo llama el hilo de la orden: la isla pregunta y se espera a «Sí»/«Cancelar» o a la voz."""
        permisos["n"] += 1
        permisos.update(id=permisos["n"], si=None)
        permisos["ev"].clear()
        isla_orden({"estado": "confirmar", "id": permisos["id"], "pregunta": pregunta, "boton": boton,
                    "detalle": detalle[:80], "segundos": ESPERA_PERMISO})
        estado["escuchar_respuesta"] = True
        permisos["ev"].wait(ESPERA_PERMISO)
        estado["escuchar_respuesta"] = False
        if estado["grabando"] and estado["modo"] == "respuesta":
            estado["cancelar"] = True
        si = bool(permisos["si"])
        permisos["id"] = None
        return si

    def responder(ident, si):
        if permisos["id"] is not None and (ident is None or ident == permisos["id"]):
            permisos["si"] = si
            permisos["ev"].set()
            if estado["grabando"] and estado["modo"] == "respuesta":
                terminar(cancelar=True)

    def hacer_orden(texto):
        estado["ocupado"] = True
        parar.clear()
        isla_orden({"estado": "pensando", "texto": texto[:80]})

        def avisar(m):
            isla_orden(m)
        try:
            ordenes.hacer(texto, avisar, pedir_permiso, parar)
        except Exception as e:
            isla_orden({"estado": "error", "texto": f"No he podido: {e}"[:100]})
        finally:
            estado["ocupado"] = False
            estado["ultimo_uso"] = time.time()

    def terminar(cancelar=False):
        if not estado["grabando"]:
            return
        estado["grabando"] = False
        estado["ultimo_uso"] = time.time()
        proc.terminate()
        if not proc.waitForFinished(800):
            proc.kill()
        modo = estado["modo"]
        audio = bytes(estado["audio"])
        cancelar = cancelar or estado["cancelar"]
        if cancelar or not estado["voz"] or len(audio) < TASA * 2 * 0.3:
            if modo == "texto":
                enviar_isla({"tipo": "dictado", "estado": "hecho" if not cancelar else "nada", "palabras": 0})
            elif modo == "orden":
                isla_orden({"estado": "nada" if cancelar else "error", "texto": "No te he oído"})
            return                      # «respuesta» sin oír nada: se sigue esperando al botón
        if modo == "texto":
            enviar_isla({"tipo": "dictado", "estado": "escribiendo"})
        elif modo == "orden":
            isla_orden({"estado": "pensando", "texto": ""})

        def trabajo():
            try:
                texto = reconocedor.transcribir(audio, PISTA if modo == "texto" else PISTA_ORDEN)
            except Exception as e:
                if modo == "texto":
                    enviar_isla({"tipo": "dictado", "estado": "nada"})
                else:
                    isla_orden({"estado": "nada"})
                enviar_isla({"tipo": "aviso", "titulo": "Dictado", "texto": str(e)[:160]})
                return
            if modo == "respuesta":
                r = ordenes.es_respuesta(texto)
                if r is not None:
                    responder(None, r)
                return
            es_orden, resto = ordenes.quitar_palabra_clave(texto)
            # «Abre Spotify», «Siguiente canción»... dichas con Super+D también se hacen
            if (not es_orden and modo == "texto" and leer_conf().get("ORDENES_AUTO", "1") != "0"
                    and ordenes.es_orden_clara(texto)):
                es_orden, resto = True, texto
            if modo == "orden" or es_orden:
                if not resto:
                    isla_orden({"estado": "error", "texto": "No te he oído"})
                    return
                if modo == "texto":
                    enviar_isla({"tipo": "dictado", "estado": "nada"})
                hacer_orden(resto)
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
    QTimer(app, interval=30_000, timeout=lambda: (not estado["grabando"] and not estado["ocupado"]
           and time.time() - estado["ultimo_uso"] > LIBERAR) and app.quit()).start()

    QLocalServer.removeServer(NOMBRE_SOCKET)
    servidor = QLocalServer(app)
    servidor.listen(NOMBRE_SOCKET)

    def conexion():
        c = servidor.nextPendingConnection()
        c.waitForReadyRead(300)
        orden = bytes(c.readAll()).decode(errors="ignore").strip()
        c.disconnectFromServer()
        partes = orden.split()
        if orden in ("alternar", "orden"):
            modo = "texto" if orden == "alternar" else "orden"
            if estado["grabando"] and estado["modo"] != "respuesta":
                terminar()
            elif permisos["id"] is not None:
                pass                    # esperando «¿Lo hago?»: se responde con la voz o los botones
            else:
                if estado["grabando"]:
                    terminar(cancelar=True)
                empezar(modo)
        elif orden == "parar":
            terminar()
        elif orden == "cancelar":
            terminar(cancelar=True)
        elif orden == "parar-orden":
            parar.set()
            responder(None, False)
        elif partes and partes[0] == "permiso" and len(partes) == 3:
            responder(int(partes[1]) if partes[1].isdigit() else None, partes[2] in ("si", "sí", "1", "true"))
        elif orden == "salir":
            parar.set()
            responder(None, False)
            terminar(cancelar=True)
            app.quit()

    servidor.newConnection.connect(conexion)
    empezar(modo_inicial)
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
    if a and a[0] in ("parar", "cancelar", "salir", "parar-orden"):
        mandar(a[0])
        return 0
    if a and a[0] == "permiso" and len(a) == 3:
        mandar(" ".join(a))
        return 0
    modo = "orden" if a and a[0] == "orden" else "texto"
    if mandar("alternar" if modo == "texto" else "orden"):
        return 0
    return servicio(modo)


if __name__ == "__main__":
    sys.exit(main())
