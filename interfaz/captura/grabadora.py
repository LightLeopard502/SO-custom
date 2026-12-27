"""Graba una zona de la pantalla, con el sonido del PC y el micro si se quiere.

La imagen la da KWin por PipeWire (aurora-emisor) y GStreamer la junta con el sonido en un MP4 que se
abre en cualquier sitio (H.264 y AAC). Con una gráfica NVIDIA, AMD o Intel la comprime la propia gráfica,
a 60 imágenes por segundo; sin ella, el procesador, a 30.
"""
import json
import os
import shutil
import signal
import socket
import subprocess
import tempfile
import time
from pathlib import Path

CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "aurora" / "captura.json"
CORRER = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
PID = CORRER / "aurora-grabando.pid"
NADA = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}


def sonido_elegido():
    d = {"pc": True, "micro": False}
    try:
        g = json.loads(CONF.read_text(encoding="utf-8"))
        d.update({c: bool(g[c]) for c in d if c in g})
    except (OSError, ValueError):
        pass
    return d


def guardar_sonido(d):
    try:
        CONF.parent.mkdir(parents=True, exist_ok=True)
        CONF.write_text(json.dumps(d), encoding="utf-8")
    except OSError:
        pass


def parar():
    """Termina la grabación en marcha. False si no había ninguna."""
    try:
        pid = int(PID.read_text())
        if b"captura.py" not in Path(f"/proc/{pid}/cmdline").read_bytes():
            raise ValueError
        os.kill(pid, signal.SIGINT)
        return True
    except (OSError, ValueError):
        PID.unlink(missing_ok=True)
        return False


def isla(**m):
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(1)
        s.connect(str(Path(tempfile.gettempdir()) / f"aurora-isla-{os.getuid()}"))
        s.sendall((json.dumps(dict(m, tipo="grabacion")) + "\n").encode())
        s.close()
    except OSError:
        pass


def hay(pieza):
    return subprocess.run(["gst-inspect-1.0", "--exists", pieza], **NADA).returncode == 0


def carpeta():
    try:
        base = subprocess.run(["xdg-user-dir", "VIDEOS"], capture_output=True, text=True).stdout.strip()
    except OSError:
        base = ""
    if not base or Path(base) == Path.home():
        base = Path.home() / "Vídeos"
    d = Path(base) / "Grabaciones"
    d.mkdir(parents=True, exist_ok=True)
    return d


class Grabacion:
    def __init__(self, x, y, w, h, escala, sonido, wayland):
        self.zona = (x, y, max(16, w), max(16, h))
        self.escala, self.sonido, self.wayland = escala, sonido, wayland
        self.emisor = self.gst = None
        self.desde = self.hasta = 0

    def empezar(self):
        """Pone a grabar. Devuelve "" o, si no se puede, por qué."""
        if not shutil.which("gst-launch-1.0"):
            return "Falta GStreamer: vuelve a instalar la interfaz"
        x, y, w, h = self.zona
        if self.wayland:
            try:
                self.emisor = subprocess.Popen(["aurora-emisor", *map(str, self.zona)], stdin=subprocess.PIPE,
                                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            except OSError:
                return "Falta aurora-emisor: vuelve a instalar la interfaz"
            nodo = self.emisor.stdout.readline().strip()
            if not nodo:
                return self.emisor.stderr.read().strip()[:80] or "KWin no deja ver la pantalla"
            fuente = ["pipewiresrc", f"path={nodo}", "do-timestamp=true", "keepalive-time=100"]
        else:
            e = self.escala
            fuente = ["ximagesrc", "use-damage=false", f"startx={int(x * e)}", f"starty={int(y * e)}",
                      f"endx={int((x + w) * e) - 1}", f"endy={int((y + h) * e) - 1}"]
        # el tamaño, par (H.264 no admite impares)
        ancho, alto = (max(16, round(v * self.escala)) // 2 * 2 for v in (w, h))
        compresor, ips = self._compresor(ancho, alto)
        self.archivo = carpeta() / time.strftime("Grabación %Y-%m-%d %H.%M.%S.mp4")
        orden = ["gst-launch-1.0", "-e", *fuente, "!", "queue", "!", "videorate", "skip-to-first=true", "!",
                 "videoconvert", "!", "videoscale", "add-borders=false", "!",
                 f"video/x-raw,format=NV12,width={ancho},height={alto},framerate={ips}/1", "!", *compresor, "!", "h264parse", "!",
                 "queue", "!", "mp4mux", "faststart=true", "name=caja", "!", "filesink", f"location={self.archivo}"]
        voces = [d for d, si in (("@DEFAULT_MONITOR@", self.sonido["pc"]), ("@DEFAULT_SOURCE@", self.sonido["micro"])) if si]
        if voces:
            aac = ["fdkaacenc", "bitrate=192000"] if hay("fdkaacenc") else ["avenc_aac", "bitrate=192000"]
            final = ["audioconvert", "!", "audioresample", "!", "audio/x-raw,rate=48000,channels=2", "!"]
            for n, d in enumerate(voces):
                orden += ["pulsesrc", f"device={d}", "client-name=Grabar la pantalla", "!", "queue", "max-size-time=3000000000", "!"] + final
                orden += ["mezcla."] if len(voces) > 1 else [*aac, "!", "queue", "!", "caja."]
            if len(voces) > 1:
                orden += ["audiomixer", "name=mezcla", "!", *final, *aac, "!", "queue", "!", "caja."]
        self.registro = open(CORRER / "aurora-grabando.log", "w+")
        self.gst = subprocess.Popen(orden, stdout=self.registro, stderr=subprocess.STDOUT)
        self.desde = time.time()
        PID.write_text(str(os.getpid()))
        isla(estado="marcha", desde=self.desde)
        return ""

    def _compresor(self, ancho, alto):
        # las gráficas piden un mínimo de tamaño; una zona muy pequeña la hace el procesador
        if ancho >= 160 and alto >= 128 and max(ancho, alto) <= 4096:
            if hay("nvh264enc"):
                return ["nvh264enc", "rc-mode=constqp", "qp-const=23", "gop-size=120"], 60
            if hay("vah264enc"):
                return ["vah264enc", "rate-control=cqp", "qpi=23", "qpp=25"], 60
        return ["x264enc", "speed-preset=superfast", "pass=quant", "quantizer=21", "key-int-max=120"], 30

    def se_ha_parado(self):
        return self.gst.poll() is not None

    def terminar(self, tmp):
        """Cierra el vídeo. Devuelve (ruta, "") o ("", por qué)."""
        self.hasta = time.time()
        PID.unlink(missing_ok=True)
        isla(estado="fin")
        if self.gst.poll() is None:
            self.gst.send_signal(signal.SIGINT)          # con «-e» cierra bien el archivo
        try:
            self.gst.wait(timeout=60)
        except subprocess.TimeoutExpired:
            self.gst.kill()
        if self.emisor:
            self.emisor.stdin.close()
        if not self.archivo.exists() or self.archivo.stat().st_size < 2000:
            self.archivo.unlink(missing_ok=True)
            self.registro.seek(0)
            fallos = [l for l in self.registro.read().splitlines() if "ERROR" in l]
            return "", (fallos[0].rpartition(": ")[2] if fallos else "No llegó ninguna imagen")[:90]
        # la portada: el primer segundo (o el principio, si es muy corto)
        for momento in ("1", "0"):
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", momento, "-i", str(self.archivo), "-frames:v", "1",
                            "-vf", "scale='min(1120,iw)':-2", str(tmp / "miniatura.png")], **NADA)
            if (tmp / "miniatura.png").exists():
                break
        return str(self.archivo), ""

    def duracion(self):
        s = max(1, round(self.hasta - self.desde))
        return f"{s // 3600}:{s // 60 % 60:02d}:{s % 60:02d}" if s >= 3600 else f"{s // 60}:{s % 60:02d}"
