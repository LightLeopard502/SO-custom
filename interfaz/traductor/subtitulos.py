#!/usr/bin/env python3
"""Subtítulos en directo de todo lo que suena en el PC (Super + Mayús + T).

Escucha el sonido de los altavoces (no el micrófono): YouTube, cursos, Teams, Meet, Discord,
películas... y pone subtítulos en español en una barra de cristal encima de todo. Si lo que
suena ya está en español, lo subtitula igual (sin traducir). Va con ~1 segundo de retraso.

  aurora-subtitulos            los pone o los quita (lo mismo que Super + Mayús + T)
  aurora-subtitulos quitar     los quita si están puestos

Cómo: Whisper (el mismo modelo del dictado) en la gráfica mientras están puestos; al
quitarlos se libera. Sin gráfica NVIDIA usa uno más ligero en el procesador. La traducción
es la del traductor de Aurora (motor.py, en el procesador). Nada sale del PC y no se guarda
nada: «Ver todo lo dicho» abre un archivo temporal que se borra al quitar los subtítulos.
Ajustes: ~/.config/aurora/subtitulos.conf
"""
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(DIR))
import motor  # noqa: E402

TASA = 16000
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/aurora-{os.getuid()}")
PID = RUN / "aurora-subtitulos.pid"
CONF = Path.home() / ".config" / "aurora" / "subtitulos.conf"
DEFECTO = {"TRADUCIR_A": "es", "ORIGINAL": "1", "TAMANO": "1", "MODELO": "", "MODELO_CPU": "small",
           "IDIOMA": "", "POS_X": "", "POS_Y": ""}
VENTANA_MAX = 12.0      # segundos de audio que se vuelven a escuchar como mucho
CONFIRMAR = 5.0         # a partir de aquí, lo ya entendido se da por bueno y se pasa a lo siguiente
SILENCIO_RMS = 0.006


def leer_conf():
    c = dict(DEFECTO)
    try:
        for l in CONF.read_text().splitlines():
            if "=" in l and not l.lstrip().startswith("#"):
                k, v = l.split("=", 1)
                c[k.strip().upper()] = v.strip()
    except OSError:
        pass
    return c


def guardar_conf(c):
    CONF.parent.mkdir(parents=True, exist_ok=True)
    CONF.write_text("# Subtítulos en directo de Aurora (Super + Mayús + T)\n"
                    "# TRADUCIR_A: es | en | no (sin traducir) · ORIGINAL: 1 = enseña también lo que dicen\n"
                    "# TAMANO: 0 pequeño · 1 normal · 2 grande · MODELO: modelo de Whisper (vacío = el del dictado)\n"
                    + "".join(f"{k}={v}\n" for k, v in c.items()))


def enviar_isla(m):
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


def hay_nvidia():
    return shutil.which("nvidia-smi") is not None and subprocess.run(
        ["nvidia-smi", "-L"], capture_output=True).returncode == 0


def comando_altavoces():
    """Graba lo que sale por los altavoces (el «monitor» de la salida de sonido)."""
    if os.environ.get("AURORA_SUBTITULOS_AUDIO"):           # para pruebas: un archivo .raw
        return ["cat", os.environ["AURORA_SUBTITULOS_AUDIO"]]
    if shutil.which("pw-record"):
        return ["pw-record", "-P", "{ stream.capture.sink = true }", "--rate", str(TASA),
                "--channels", "1", "--format", "s16", "-"]
    if shutil.which("parec"):
        return ["parec", "-d", "@DEFAULT_MONITOR@", "--raw", f"--rate={TASA}", "--channels=1", "--format=s16le"]
    return None


def ya_en_marcha():
    try:
        pid = int(PID.read_text())
        os.kill(pid, 0)
        return pid
    except (OSError, ValueError):
        return None


# ------------------------------------------------------------------ oído (Whisper)
class Oido:
    def __init__(self, conf):
        self.modelo = None
        self.error = ""
        self.dispositivo = "cpu"
        self.listo = threading.Event()
        threading.Thread(target=self._cargar, args=(conf,), daemon=True).start()

    def _cargar(self, conf):
        try:
            from faster_whisper import WhisperModel
        except Exception:
            self.error = "Falta el reconocimiento de voz (se instala con Aurora)"
            self.listo.set()
            return
        gpu = hay_nvidia()
        intentos = []
        if gpu:
            # el mismo modelo que el dictado (ya descargado); int8 en la gráfica: ~1 GB
            intentos.append((conf.get("MODELO") or "large-v3-turbo", "cuda", "int8_float16"))
        intentos.append((conf.get("MODELO_CPU") or "small", "cpu", "int8"))
        for nombre, disp, tipo in intentos:
            try:
                self.modelo = WhisperModel(nombre, device=disp, compute_type=tipo,
                                           cpu_threads=max(2, (os.cpu_count() or 4) // 2))
                self.dispositivo = disp
                self.error = ""
                break
            except Exception as e:
                self.error = f"No se pudo cargar el reconocimiento de voz: {e}"
        self.listo.set()

    def escuchar(self, audio, idioma=None):
        """Devuelve (trozos [(inicio, fin, texto)], idioma, seguridad)."""
        trozos, info = self.modelo.transcribe(
            audio, language=idioma or None, beam_size=1, best_of=1, vad_filter=False,
            condition_on_previous_text=False, without_timestamps=False, temperature=0.0,
            no_speech_threshold=0.6)
        lista = [(t.start, t.end, t.text.strip()) for t in trozos
                 if t.text.strip() and getattr(t, "no_speech_prob", 0) < 0.7]
        return lista, info.language, getattr(info, "language_probability", 1.0)


# ------------------------------------------------------------------ el programa
def main():
    a = sys.argv[1:]
    if a and a[0] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    viejo = ya_en_marcha()
    if viejo and viejo != os.getpid():
        os.kill(viejo, signal.SIGTERM)          # pulsar el atajo otra vez = quitarlos
        return 0
    if a and a[0] == "quitar":
        return 0
    cmd = comando_altavoces()
    if not cmd:
        enviar_isla({"tipo": "aviso", "titulo": "Subtítulos", "texto": "No puedo escuchar el sonido del PC (falta pw-record)"})
        return 1
    RUN.mkdir(parents=True, exist_ok=True)
    PID.write_text(str(os.getpid()))

    wayland = os.environ.get("XDG_SESSION_TYPE") == "wayland" or bool(os.environ.get("WAYLAND_DISPLAY"))
    if wayland:
        os.environ.setdefault("QT_WAYLAND_SHELL_INTEGRATION", "layer-shell")
    limpio = {k: v for k, v in os.environ.items() if k != "QT_WAYLAND_SHELL_INTEGRATION"}

    import numpy as np
    from PyQt6.QtCore import QObject, QRect, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QGuiApplication, QRegion
    from PyQt6.QtQml import QQmlApplicationEngine

    app = QGuiApplication(sys.argv)
    app.setApplicationName("aurora-subtitulos")
    app.setDesktopFileName("aurora-subtitulos")
    conf = leer_conf()
    oido = Oido(conf)
    fin = threading.Event()
    signal.signal(signal.SIGTERM, lambda *_: app.quit())
    signal.signal(signal.SIGINT, lambda *_: app.quit())
    vigia = QTimer(interval=300, timeout=lambda: None)
    vigia.start()

    class Subtitulos(QObject):
        cambio = pyqtSignal()
        nuevo = pyqtSignal(str, str, str)       # original, traducción, idioma

        def __init__(self):
            super().__init__()
            self._original = ""
            self._traduccion = ""
            self._idioma = conf.get("IDIOMA") or ""
            self._estado = "cargando"           # cargando → escuchando → error
            self._mensaje = ""
            self._tam = int(conf.get("TAMANO") or 1)
            self._con_original = conf.get("ORIGINAL", "1") != "0"
            self._traducir_a = conf.get("TRADUCIR_A") or "es"
            self.ultimo_habla = 0.0
            self.historial = []                  # (original, traducción) de todo lo dicho (solo en memoria)
            self.archivo = None
            self.ventana = None
            self.nuevo.connect(self._nuevo)
            self.limpiar = QTimer(self, interval=500, timeout=self._quizas_limpiar)
            self.limpiar.start()

        def _nuevo(self, o, t, idioma):
            if idioma and idioma != self._idioma:
                self._idioma = idioma
                self._avisar_isla()
            self._original, self._traduccion = o, t
            if self._estado != "escuchando":
                self._estado = "escuchando"
            self.ultimo_habla = time.time()
            self.cambio.emit()

        def _quizas_limpiar(self):
            # tras 4 s sin que nadie hable, la barra se vacía (se queda solo la pastilla de controles)
            if (self._original or self._traduccion) and time.time() - self.ultimo_habla > 4:
                self._original = self._traduccion = ""
                self.cambio.emit()

        def poner_estado(self, e, mensaje=""):
            self._estado, self._mensaje = e, mensaje
            self.cambio.emit()

        def _avisar_isla(self):
            enviar_isla({"tipo": "subtitulos", "estado": "marcha", "texto": self.idiomas})

        @pyqtProperty(str, notify=cambio)
        def original(self):
            return self._original

        @pyqtProperty(str, notify=cambio)
        def traduccion(self):
            return self._traduccion

        @pyqtProperty(str, notify=cambio)
        def estado(self):
            return self._estado

        @pyqtProperty(str, notify=cambio)
        def mensaje(self):
            return self._mensaje

        @pyqtProperty(int, notify=cambio)
        def tam(self):
            return self._tam

        @pyqtProperty(bool, notify=cambio)
        def conOriginal(self):
            return self._con_original

        @pyqtProperty(bool, notify=cambio)
        def traduce(self):
            return self.destino() is not None

        @pyqtProperty(str, notify=cambio)
        def idiomas(self):
            o = (self._idioma or "?").upper()
            d = self.destino()
            return f"{o}→{d.upper()}" if d else o

        @pyqtProperty(str, notify=cambio)
        def idiomasLargo(self):
            o = motor.NOMBRES.get(self._idioma, "Detectando idioma…" if not self._idioma else self._idioma)
            d = self.destino()
            return f"{o} → {motor.NOMBRES.get(d, d)}" if d else (o + " · sin traducir")

        @pyqtProperty(bool, constant=True)
        def oscuro(self):
            return True

        def destino(self):
            if self._traducir_a == "no" or not self._idioma:
                return None
            return None if self._idioma == self._traducir_a else self._traducir_a

        @pyqtSlot(int, int, int, int)
        def zona(self, x, y, w, h):
            """Solo la barra recibe el ratón; el resto deja pasar los clics al vídeo."""
            if self.ventana is not None:
                self.ventana.setMask(QRegion(QRect(x, y, max(1, w), max(1, h))))

        @pyqtSlot(int, int)
        def guardarSitio(self, x, y):
            conf["POS_X"], conf["POS_Y"] = str(x), str(y)
            guardar_conf(conf)

        @pyqtProperty("QVariantList", constant=True)
        def sitio(self):
            try:
                return [int(conf.get("POS_X")), int(conf.get("POS_Y"))]
            except (TypeError, ValueError):
                return [-1, -1]

        @pyqtSlot(str)
        def accion(self, que):
            if que == "cerrar":
                app.quit()
            elif que == "tam":
                self._tam = (self._tam + 1) % 3
                conf["TAMANO"] = str(self._tam)
                guardar_conf(conf)
            elif que == "original":
                self._con_original = not self._con_original
                conf["ORIGINAL"] = "1" if self._con_original else "0"
                guardar_conf(conf)
            elif que == "idioma":
                # al español → sin traducir → (si es español lo que suena) al inglés
                orden = ["es", "no", "en"]
                actual = self._traducir_a if self._traducir_a in orden else "es"
                self._traducir_a = orden[(orden.index(actual) + 1) % len(orden)]
                conf["TRADUCIR_A"] = self._traducir_a
                guardar_conf(conf)
                self._avisar_isla()
            elif que == "todo":
                self.ver_todo()
            self.cambio.emit()

        def ver_todo(self):
            if not self.historial:
                enviar_isla({"tipo": "aviso", "titulo": "Subtítulos", "texto": "Todavía no se ha dicho nada"})
                return
            if self.archivo is None:
                fd, ruta = tempfile.mkstemp(prefix="Subtítulos-", suffix=".txt", dir=str(RUN))
                os.close(fd)
                self.archivo = Path(ruta)
            lineas = []
            for o, t in self.historial:
                lineas.append(t if t else o)
                if t and self._con_original:
                    lineas.append(f"   ({o})")
            self.archivo.write_text("Todo lo dicho (se borra al quitar los subtítulos)\n\n" + "\n".join(lineas) + "\n")
            subprocess.Popen(["xdg-open", str(self.archivo)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             env=limpio)

    sub = Subtitulos()

    # ---------------------------------------------------------- audio → texto (hilo aparte)
    buffer = {"audio": np.zeros(0, dtype=np.float32), "cerrojo": threading.Lock()}
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    prueba = bool(os.environ.get("AURORA_SUBTITULOS_AUDIO"))

    def leer_audio():
        while not fin.is_set():
            trozo = proc.stdout.read(TASA // 5 * 2)          # 0,2 s
            if not trozo:
                break
            a = np.frombuffer(trozo, dtype=np.int16).astype(np.float32) / 32768.0
            with buffer["cerrojo"]:
                buffer["audio"] = np.concatenate([buffer["audio"], a])
            if prueba:
                time.sleep(0.2)                               # archivo de prueba: a tiempo real

    traducidas = {}

    def traducir(texto, idioma):
        d = sub.destino()
        if not d or not texto:
            return ""
        if texto in traducidas:
            return traducidas[texto]
        try:
            t, _, _, _ = motor.traducir(texto, idioma, d, usar_ia=False)
        except Exception:
            t = ""
        if len(traducidas) > 400:
            traducidas.clear()
        traducidas[texto] = t
        return t

    def escuchar():
        if not oido.listo.wait(900) or oido.modelo is None:
            sub.poner_estado("error", oido.error or "No hay reconocimiento de voz")
            return
        sub.poner_estado("escuchando")
        idioma = conf.get("IDIOMA") or None
        confirmado = []          # lo ya dado por bueno de la frase actual
        while not fin.is_set():
            time.sleep(0.6)
            with buffer["cerrojo"]:
                audio = buffer["audio"]
            seg = len(audio) / TASA
            if seg < 1.0:
                continue
            # en silencio no se gasta nada (la gráfica descansa)
            if float(np.sqrt(np.mean(audio[-TASA:] ** 2))) < SILENCIO_RMS:
                if seg > 1.5:
                    if confirmado:
                        confirmado.clear()
                    with buffer["cerrojo"]:
                        buffer["audio"] = buffer["audio"][-TASA // 2:]
                continue
            try:
                trozos, lang, prob = oido.escuchar(audio, idioma)
            except Exception as e:
                print("subtítulos:", e, file=sys.stderr)
                time.sleep(1)
                continue
            if not idioma and lang and prob >= 0.75:
                idioma = lang       # el idioma se fija en cuanto está claro
            if not trozos:
                if seg > VENTANA_MAX:
                    with buffer["cerrojo"]:
                        buffer["audio"] = buffer["audio"][int(-2 * TASA):]
                continue
            # lo que ya no va a cambiar: todo salvo el último trozo cuando hay bastante audio
            cortar = None
            if seg >= CONFIRMAR and len(trozos) >= 2:
                cortar = trozos[-2][1]
                hechos = trozos[:-1]
            elif seg >= VENTANA_MAX:
                cortar = trozos[-1][1]
                hechos = trozos
            else:
                hechos = []
            for _, _, t in hechos:
                confirmado.append(t)
                sub.historial.append((t, traducir(t, idioma or lang)))
            if cortar is not None:
                with buffer["cerrojo"]:
                    buffer["audio"] = buffer["audio"][int(cortar * TASA):]
                pendiente = [t for _, _, t in trozos[len(hechos):]]
            else:
                pendiente = [t for _, _, t in trozos]
            # en pantalla: lo último confirmado + lo que se está diciendo (como mucho ~2 líneas)
            visto = " ".join((confirmado[-1:] if confirmado else []) + pendiente).strip()
            if len(visto) > 170:
                visto = "…" + visto[-170:].split(" ", 1)[-1]
            sub.nuevo.emit(visto, traducir(visto, idioma or lang), idioma or lang or "")
            if len(confirmado) > 50:
                del confirmado[:-5]

    threading.Thread(target=leer_audio, daemon=True).start()
    threading.Thread(target=escuchar, daemon=True).start()

    motor_qml = QQmlApplicationEngine()
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):
        if (comun / "Aurora" / "qmldir").is_file():
            motor_qml.addImportPath(str(comun))
    motor_qml.rootContext().setContextProperty("subs", sub)
    motor_qml.load(QUrl.fromLocalFile(str(DIR / ("SubtitulosWayland.qml" if wayland else "SubtitulosX11.qml"))))
    if not motor_qml.rootObjects():
        return 1
    sub.ventana = motor_qml.rootObjects()[0]
    if not wayland:
        pant = QGuiApplication.primaryScreen().geometry()
        alto = int(pant.height() * 0.7)
        sub.ventana.setGeometry(QRect(pant.x(), pant.y() + pant.height() - alto, pant.width(), alto))
    enviar_isla({"tipo": "subtitulos", "estado": "marcha", "texto": sub.idiomas})

    def al_salir():
        fin.set()
        try:
            proc.terminate()
        except Exception:
            pass
        enviar_isla({"tipo": "subtitulos", "estado": "fin"})
        if sub.archivo:
            sub.archivo.unlink(missing_ok=True)
        PID.unlink(missing_ok=True)
    app.aboutToQuit.connect(al_salir)
    if os.environ.get("AURORA_CAPTURA"):       # solo para pruebas: foto de la ventana y salir
        from PyQt6.QtCore import QTimer as _T
        from PyQt6 import sip
        from PyQt6.QtQuick import QQuickWindow
        _cast = lambda v: sip.cast(v, QQuickWindow)
        _T.singleShot(int(os.environ.get("AURORA_CAPTURA_MS", "2500")),
                      lambda: (_cast(sub.ventana).grabWindow().save(os.environ["AURORA_CAPTURA"]), app.quit()))
    r = app.exec()
    os._exit(r)     # sin esperar a los hilos: la gráfica queda libre al momento


if __name__ == "__main__":
    sys.exit(main())
