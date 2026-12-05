#!/usr/bin/env python3
"""«Oye Auraxia»: dices «Auraxia» y lo que quieras, sin tocar el teclado.

  aurora-oyente               el servicio que escucha (arranca solo al entrar en la sesión)
  aurora-oyente alternar      lo enciende o lo apaga (Super+Mayús+A, Centro de control, Ajustes)
  aurora-oyente encender | apagar | estado
  aurora-oyente registro      lo último que ha oído (sin audio): para saber por qué no responde
  aurora-oyente probar        escucha el micro y enseña la nota de «Auraxia» en la terminal (para probar)
  aurora-oyente probar-archivo audio.wav   lo mismo con una grabación

Cómo funciona (todo en este PC, nada sale a internet y no se guarda audio):
  1. Un detector pequeñito (rasgos.py + modelos/auraxia.onnx) escucha el micro a trozos de 80 ms.
     Gasta ~2 % de un núcleo. Solo se queda con los últimos 3 s en memoria, que se van pisando.
  2. Cuando cree oír «Auraxia», Whisper (pequeño, en el procesador) escucha esos 2 s y confirma que
     de verdad dijiste «Auraxia». Si no, no pasa nada (ni sonido ni isla).
  3. Suena un «tin» suave, la isla enseña «Dime…» con la onda de tu voz y se graba lo que digas
     hasta que te calles. Ese trozo pasa al dictado (aurora-dictado voz …), que lo entiende con el
     Whisper grande y Auraxia lo hace, igual que con Super+Mayús+D.
  4. Se pone en pausa solo en modo juego, con música/vídeo muy altos y con la pantalla bloqueada
     (entonces ni siquiera abre el micro).
Configuración: ~/.config/aurora/oyente.conf (la cambian Ajustes → Auraxia y el Centro de control).
"""
import array
import fcntl
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import threading
import time
from collections import deque
from pathlib import Path

DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(DIR))
UID = os.getuid()
CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "aurora" / "oyente.conf"
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{UID}")
OCUPADO = RUN / "aurora-dictado-ocupado"       # lo crea el dictado mientras escucha o hace algo
ESTADO = RUN / "aurora-oyente.estado"          # «activo», «pausa · modo juego»... (para Ajustes y el Centro de control)
TASA = 16000
UMBRAL_VOZ = 700                               # igual que el dictado (muestras de 16 bits)
ESPERA_VOZ = 4.0                               # tras «Auraxia», si no dices nada en 4 s se cierra
SILENCIO = 1.2                                 # te callas 1,2 s → ya está
MAXIMO = 12.0
NOMBRE_STREAM = "aurora-oyente"                # la isla lo reconoce y enseña el puntito cian, no el naranja

POR_DEFECTO = {"ACTIVO": "1", "SENSIBILIDAD": "normal", "TIN": "1", "SEGUIR": "1", "VOZ": "0",
               "PAUSA_JUEGO": "1", "PAUSA_MUSICA": "1", "PAUSA_BLOQUEO": "1", "CONFIRMAR": "1",
               "VOLUMEN_ALTO": "60"}


# ----------------------------------------------------------------------------- configuración
def leer_conf():
    c = dict(POR_DEFECTO)
    try:
        for l in CONF.read_text().splitlines():
            if "=" in l and not l.lstrip().startswith("#"):
                k, v = l.split("=", 1)
                c[k.strip().upper()] = v.strip()
    except OSError:
        pass
    return c


def poner_conf(**valores):
    c = leer_conf()
    c.update({k.upper(): str(v) for k, v in valores.items()})
    CONF.parent.mkdir(parents=True, exist_ok=True)
    texto = ("# «Oye Auraxia» (lo cambian Ajustes → Auraxia, el Centro de control y Super+Mayús+A)\n"
             "# SENSIBILIDAD: baja | normal | alta · VOZ=1: contesta también en voz alta\n")
    texto += "".join(f"{k}={v}\n" for k, v in c.items())
    tmp = CONF.with_suffix(".tmp")
    tmp.write_text(texto)
    tmp.replace(CONF)
    return c


def si(c, clave):
    return str(c.get(clave, "0")).strip().lower() in ("1", "si", "sí", "true", "yes", "on")


def umbrales():
    try:
        u = json.loads((DIR / "modelos" / "auraxia.json").read_text())["umbrales"]
        return {k: float(v) for k, v in u.items()}
    except Exception:
        return {"baja": 0.85, "normal": 0.65, "alta": 0.45}


# ----------------------------------------------------------------------------- registro (sin audio)
LOG = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "aurora" / "oyente.log"


def registro(linea):
    """~/.cache/aurora/oyente.log: cuándo ha creído oír «Auraxia», qué ha entendido Whisper y qué ha hecho.
    Sirve para saber por qué no responde. Nunca se guarda audio."""
    try:
        LOG.parent.mkdir(parents=True, exist_ok=True)
        if LOG.exists() and LOG.stat().st_size > 300_000:
            LOG.write_text(LOG.read_text(errors="ignore")[-150_000:])
        with LOG.open("a") as f:
            f.write(time.strftime("%d/%m %H:%M:%S ") + linea + "\n")
    except OSError:
        pass
    print(linea, file=sys.stderr, flush=True)


# ----------------------------------------------------------------------------- isla y dictado
def enviar_isla(m):
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(0.2)
            s.connect(f"/tmp/aurora-isla-{UID}")
            s.sendall((json.dumps(m, ensure_ascii=False) + "\n").encode())
    except OSError:
        pass


def mandar_dictado(orden):
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(0.3)
            s.connect(f"/tmp/aurora-dictado-{UID}")
            s.sendall(orden.encode())
        return True
    except OSError:
        return False


def niveles(trozo, n=16):
    a = array.array("h", trozo[: len(trozo) // 2 * 2])
    if not a:
        return [0] * n
    paso = max(1, len(a) // n)
    salida = []
    for i in range(n):
        p = a[i * paso:(i + 1) * paso]
        salida.append(min(1.0, (sum(abs(x) for x in p) / max(1, len(p))) / 4000) if p else 0)
    return [round(x, 3) for x in salida]


def rms(muestras):
    import numpy as np
    if len(muestras) == 0:
        return 0.0
    return float(np.sqrt(np.mean(np.asarray(muestras, np.float32) ** 2)))


# ----------------------------------------------------------------------------- cuándo se pone en pausa
def _sale(cmd, t=1.5):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=t).stdout
    except Exception:
        return ""


def modo_juego():
    return bool(shutil.which("gamemoded")) and "is active" in _sale(["gamemoded", "-s"])


def musica_alta(limite):
    if not shutil.which("playerctl") or "Playing" not in _sale(["playerctl", "-a", "status"]):
        return False
    v = _sale(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]) if shutil.which("wpctl") else ""
    m = re.search(r"Volume:\s*([\d.]+)", v)
    if not m or "MUTED" in v:
        return False
    return float(m.group(1)) * 100 >= limite


def pantalla_bloqueada():
    for cmd in (["qdbus6", "org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver.GetActive"],
                ["gdbus", "call", "--session", "--dest", "org.freedesktop.ScreenSaver", "--object-path",
                 "/ScreenSaver", "--method", "org.freedesktop.ScreenSaver.GetActive"]):
        if shutil.which(cmd[0]):
            return "true" in _sale(cmd).lower()
    return False


def motivo_pausa(c):
    if si(c, "PAUSA_BLOQUEO") and pantalla_bloqueada():
        return "pantalla bloqueada"
    if si(c, "PAUSA_JUEGO") and modo_juego():
        return "modo juego"
    if si(c, "PAUSA_MUSICA") and musica_alta(float(c.get("VOLUMEN_ALTO") or 60)):
        return "música alta"
    return ""


# ----------------------------------------------------------------------------- sonido «tin»
def tin():
    f = DIR / "tin.wav"
    for cmd in (["pw-play", "--volume", "0.6", str(f)], ["paplay", str(f)], ["aplay", "-q", str(f)]):
        if shutil.which(cmd[0]) and f.exists():
            subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            return


# ----------------------------------------------------------------------------- confirmación con Whisper
class Confirmador:
    """Whisper pequeño en el procesador: solo se usa cuando el detector cree oír «Auraxia»."""

    PISTA = "Auraxia, abre Spotify. Oye Auraxia. Auraxia, sube el volumen."

    def __init__(self):
        self.modelo = None
        self.listo = threading.Event()
        threading.Thread(target=self._cargar, daemon=True).start()

    def _cargar(self):
        try:
            from faster_whisper import WhisperModel
            nombre = leer_conf().get("MODELO_CONFIRMAR") or self._elegido()
            self.modelo = WhisperModel(nombre, device="cpu", compute_type="int8", cpu_threads=4)
        except Exception as e:
            print(f"Oye Auraxia: sin confirmación con Whisper ({e})", file=sys.stderr)
        self.listo.set()

    @staticmethod
    def _elegido():
        try:
            return json.loads((DIR / "modelos" / "auraxia.json").read_text()).get("confirmar", "base")
        except Exception:
            return "base"

    def confirma(self, muestras):
        """(True = dijo «Auraxia» / False = no / None = no se puede comprobar, texto que ha entendido)"""
        if not self.listo.wait(0.05 if self.modelo is None else 2) or self.modelo is None:
            return None, ""
        import numpy as np
        import rasgos
        try:
            audio = np.asarray(muestras, np.float32) / 32768.0
            pico = float(np.abs(audio).max()) if len(audio) else 0.0
            if 0 < pico < 0.25:                      # micro bajito: se sube para que Whisper lo entienda mejor
                audio = audio * min(8.0, 0.5 / pico)
            trozos, _ = self.modelo.transcribe(audio, language="es", beam_size=2, initial_prompt=self.PISTA,
                                               condition_on_previous_text=False, without_timestamps=True,
                                               vad_filter=False, temperature=0.0)
            texto = " ".join(t.text for t in trozos).strip()
        except Exception as e:                       # nunca tumba el servicio
            registro(f"Whisper ha fallado al confirmar: {e}")
            return None, ""
        return rasgos.dice_auraxia(texto), texto


# ----------------------------------------------------------------------------- micro
def abrir_micro():
    if shutil.which("pw-record"):
        cmd = ["pw-record", "--rate", str(TASA), "--channels", "1", "--format", "s16",
               "-P", f"{{ media.name = \"{NOMBRE_STREAM}\" application.name = \"{NOMBRE_STREAM}\" "
                     f"node.name = \"{NOMBRE_STREAM}\" }}", "-"]
    elif shutil.which("parecord"):
        cmd = ["parecord", "--raw", f"--rate={TASA}", "--channels=1", "--format=s16le",
               f"--client-name={NOMBRE_STREAM}", f"--stream-name={NOMBRE_STREAM}"]
    else:
        return None
    return subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0)


# ----------------------------------------------------------------------------- el servicio
class Oyente:
    def __init__(self, fuente=None):
        import numpy as np
        import rasgos
        self.np = np
        self.detector = rasgos.Detector(DIR / "modelos" / "auraxia.onnx")
        self.fuente = fuente                  # para pruebas: un archivo en vez del micro
        self.conf = leer_conf()
        self.umbrales = umbrales()
        self.confirmador = Confirmador() if si(self.conf, "CONFIRMAR") else None
        self.historia = deque(maxlen=TASA * 3)     # los últimos 3 s (se van pisando; nunca se guardan)
        self.estado = ""
        self.ultimo_salto = 0.0
        self.desde = time.time()
        self.max_nota, self.max_volumen, self.ultimo_resumen = 0.0, 0, time.time()

    def avisar_estado(self, estado, motivo="", forzar=False):
        if estado != self.estado or forzar:
            if estado != self.estado:
                registro(f"estado: {estado}" + (f" · {motivo}" if motivo else ""))
            anterior, self.estado = self.estado, estado
            enviar_isla({"tipo": "oyente", "estado": estado, "motivo": motivo})
            try:
                ESTADO.write_text(estado + (f" · {motivo}" if motivo else ""))
            except OSError:
                pass
            if estado == "pausa" and anterior == "activo" and motivo == "modo juego":
                enviar_isla({"tipo": "aviso", "titulo": "Oye Auraxia", "texto": "En pausa · modo juego",
                             "icono": "micro", "color": "#5b5a70"})

    def umbral(self):
        return self.umbrales.get((self.conf.get("SENSIBILIDAD") or "normal").lower(), self.umbrales.get("normal", 0.6))

    # ---- después de oír «Auraxia»: grabar la orden hasta que te calles
    def escuchar_orden(self, leer, previo):
        np = self.np
        tin_hasta = time.time() + 0.35 if si(self.conf, "TIN") else 0
        if tin_hasta:
            tin()
        enviar_isla({"tipo": "orden", "estado": "escuchando", "niveles": [0] * 16, "seg": 0, "titulo": "Dime…",
                     "origen": "oyente"})
        audio = [previo]
        inicio = time.time()
        voz, silencio_desde, ultimo_aviso = 0.0, 0.0, 0.0
        # ¿siguió hablando sin pausa tras «Auraxia»? («Auraxia abre Spotify»)
        if rms(previo[-int(TASA * 0.25):]) > UMBRAL_VOZ:
            voz = inicio
        while True:
            t = leer()
            if t is None:
                break
            audio.append(t)
            ahora = time.time()
            fuerte = rms(t) > UMBRAL_VOZ and ahora > tin_hasta
            if fuerte:
                voz, silencio_desde = ahora, 0.0
            elif voz and not silencio_desde:
                silencio_desde = ahora
            if ahora - ultimo_aviso > 0.12:
                ultimo_aviso = ahora
                enviar_isla({"tipo": "orden", "estado": "escuchando", "niveles": niveles(t.tobytes()),
                             "seg": int(ahora - inicio), "titulo": "Dime…", "origen": "oyente"})
            if voz and silencio_desde and ahora - silencio_desde > SILENCIO:
                break
            if not voz and ahora - inicio > ESPERA_VOZ:
                enviar_isla({"tipo": "orden", "estado": "nada"})
                return
            if ahora - inicio > MAXIMO:
                break
        todo = np.concatenate(audio).astype(np.int16)
        ruta = RUN / f"aurora-oyente-{os.getpid()}.raw"     # en la memoria (tmpfs); el dictado lo borra al leerlo
        ruta.write_bytes(todo.tobytes())
        os.chmod(ruta, 0o600)
        if not mandar_dictado(f"voz {ruta}"):
            subprocess.Popen(["aurora-dictado", "voz", str(ruta)], stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL, start_new_session=True)

    def bucle(self):
        np = self.np
        proc = None
        ultima_revision, ultima_pausa, ultimo_latido, mtime = 0.0, 0.0, 0.0, None
        motivo = ""
        while True:
            ahora = time.time()
            # configuración: se mira si ha cambiado (barato) cada segundo
            if ahora - ultima_revision > 1.0:
                ultima_revision = ahora
                try:
                    m = CONF.stat().st_mtime
                except OSError:
                    m = 0
                if m != mtime:
                    mtime = m
                    self.conf = leer_conf()
                if not self.fuente and ahora - ultima_pausa > 3.0:
                    ultima_pausa = ahora
                    motivo = motivo_pausa(self.conf) if si(self.conf, "ACTIVO") else ""
            activo = si(self.conf, "ACTIVO")
            estado = "apagado" if not activo else ("pausa" if motivo else "activo")
            self.avisar_estado(estado, motivo)
            if ahora - ultimo_latido > 30:            # por si la isla se ha reiniciado
                ultimo_latido = ahora
                self.avisar_estado(estado, motivo, forzar=True)
            if estado != "activo":
                if proc:                              # micro cerrado de verdad
                    proc.terminate()
                    proc = None
                time.sleep(1.0)
                continue
            if proc is None:
                proc = abrir_micro() if not self.fuente else self.fuente()
                if proc is None:
                    registro("no hay pw-record ni parecord: no puedo abrir el micro")
                    enviar_isla({"tipo": "aviso", "titulo": "Oye Auraxia", "texto": "No encuentro el micrófono"})
                    time.sleep(10)
                    continue
                self.detector.reiniciar()
                self.historia.clear()
                self.desde = time.time()

            def leer(n=2560):
                datos = proc.stdout.read(n)
                if not datos:
                    return None
                t = np.frombuffer(datos[: len(datos) // 2 * 2], np.int16)
                self.historia.extend(t)
                return t
            t = leer()
            if t is None:
                if not self.fuente:
                    registro("el micro se ha cerrado; lo vuelvo a abrir")
                proc = None if self.fuente is None else proc
                if self.fuente:
                    return
                time.sleep(1)
                continue
            nota = self.detector.nota(t)
            self.max_nota = max(self.max_nota, nota)
            self.max_volumen = max(self.max_volumen, int(np.abs(t).max()) if len(t) else 0)
            if ahora - self.ultimo_resumen > 60:      # cada minuto: lo más alto que ha oído (para diagnosticar)
                if self.max_nota >= 0.05 or self.max_volumen > 0:
                    registro(f"último minuto: nota máx. {self.max_nota:.2f} · volumen máx. del micro {self.max_volumen}")
                self.ultimo_resumen, self.max_nota, self.max_volumen = ahora, 0.0, 0
            umbral = self.umbral()
            # Con Whisper para confirmar, basta con que el detector «sospeche» (nota más baja): así responde
            # también a voces reales que el detector puntúa menos que las de entrenamiento.
            puerta = umbral * 0.35 if (self.confirmador and self.confirmador.modelo is not None) else umbral
            if (nota >= puerta and time.time() - self.desde > 1.5 and time.time() - self.ultimo_salto > 1.2):
                if OCUPADO.exists():
                    if time.time() - OCUPADO.stat().st_mtime > 600:      # se quedó puesto (el dictado se cerró mal)
                        OCUPADO.unlink(missing_ok=True)
                    else:
                        continue
                self.ultimo_salto = time.time()
                # un poco más de audio para tener «Auraxia» entera y lo que venga justo detrás
                for _ in range(4 if nota < umbral else 2):
                    t2 = leer()
                    if t2 is not None:
                        nota = max(nota, self.detector.nota(t2))
                previo = np.fromiter(self.historia, np.int16)[-int(TASA * 2.5):]
                ok, oido = self.confirmador.confirma(previo) if self.confirmador else (None, "")
                registro(f"¿«Auraxia»? nota {nota:.2f} (salta con {umbral:.2f}) · Whisper: {ok} «{oido}»")
                if ok is False or (ok is None and nota < umbral):
                    self.detector.reiniciar()
                    continue
                registro("→ «Dime…»")
                self.escuchar_orden(leer, previo)
                self.detector.reiniciar()
                self.desde = time.time()


def un_solo_servicio():
    RUN.mkdir(parents=True, exist_ok=True)
    f = open(RUN / "aurora-oyente.lock", "w")
    try:
        fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return None
    return f


def servicio_en_marcha():
    try:
        with open(RUN / "aurora-oyente.lock", "w") as f:
            fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
            fcntl.flock(f, fcntl.LOCK_UN)
        return False
    except OSError:
        return True


def probar(archivo=None):
    import numpy as np
    import rasgos
    d = rasgos.Detector(DIR / "modelos" / "auraxia.onnx")
    u = umbrales()
    print(f"Umbrales: {u}. Di «Auraxia»… (Ctrl+C para salir)" if not archivo else f"Umbrales: {u}")
    if archivo:
        import wave
        with wave.open(archivo) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), np.int16)
            if w.getnchannels() > 1:
                x = x[::w.getnchannels()]
            if w.getframerate() != TASA:
                from scipy import signal
                x = signal.resample_poly(x.astype(np.float32), TASA, w.getframerate()).astype(np.int16)
        for i in range(0, len(x), 1280):
            n = d.nota(x[i:i + 1280])
            if n > 0.2:
                print(f"  {i / TASA:6.2f} s  nota {n:.2f} {'← AURAXIA' if n >= u['normal'] else ''}")
        return 0
    p = abrir_micro()
    try:
        while True:
            datos = p.stdout.read(2560)
            n = d.nota(np.frombuffer(datos, np.int16))
            barra = "█" * int(n * 30)
            print(f"\r  nota {n:.2f} {barra:<30} {'← AURAXIA' if n >= u['normal'] else '          '}", end="", flush=True)
    except KeyboardInterrupt:
        print()
    return 0


def main():
    a = sys.argv[1:]
    if a and a[0] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if a and a[0] in ("alternar", "encender", "apagar"):
        actual = si(leer_conf(), "ACTIVO")
        nuevo = {"alternar": not actual, "encender": True, "apagar": False}[a[0]]
        poner_conf(ACTIVO="1" if nuevo else "0")
        enviar_isla({"tipo": "aviso", "titulo": "Oye Auraxia",
                     "texto": "Escuchando su nombre" if nuevo else "Apagado: ya no escucha el micro",
                     "icono": "micro", "color": "#8b5cff" if nuevo else "#5b5a70"})
        return 0
    if a and a[0] == "estado":
        c = leer_conf()
        motivo = ""
        try:
            e = ESTADO.read_text().strip() if servicio_en_marcha() else ""
            motivo = e.split(" · ", 1)[1] if e.startswith("pausa · ") else ""
        except OSError:
            pass
        marcha = servicio_en_marcha()
        print(f"Oye Auraxia: {'encendido' if si(c, 'ACTIVO') else 'apagado'} · sensibilidad {c['SENSIBILIDAD']}"
              f" · {motivo or 'sin pausas'}" + ("" if marcha else " · detenido"))
        return 0
    if a and a[0] == "registro":
        print(LOG.read_text(errors="ignore")[-6000:] if LOG.exists() else "Todavía no hay registro.")
        return 0
    if a and a[0] == "probar":
        return probar()
    if a and a[0] == "probar-archivo" and len(a) > 1:
        return probar(a[1])
    if a:
        print(__doc__)
        return 2
    cerrojo = un_solo_servicio()
    if cerrojo is None:
        return 0                                  # ya está en marcha
    registro("servicio en marcha")
    fallos = 0
    try:
        while True:
            try:
                Oyente().bucle()
                break
            except KeyboardInterrupt:
                break
            except Exception as e:                    # un fallo no lo deja apagado: se recupera solo
                import traceback
                fallos += 1
                registro(f"fallo ({fallos}): {e}\n{traceback.format_exc()[-1500:]}")
                if fallos >= 20:
                    enviar_isla({"tipo": "aviso", "titulo": "Oye Auraxia", "texto": "No consigo escuchar el micro"})
                    break
                time.sleep(min(30, 2 * fallos))
    finally:
        enviar_isla({"tipo": "oyente", "estado": "apagado"})
        ESTADO.unlink(missing_ok=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
