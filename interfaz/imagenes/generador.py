#!/usr/bin/env python3
"""Motor de imágenes y vídeos de Aurora: los crea en tu PC con ComfyUI (Z-Image Turbo y Wan 2.2).

Lo usan la app «Imágenes», Auraxia (herramienta crear_imagen) y la orden aurora-imagen:

  aurora-imagen crear "una cafetería en Valencia al atardecer" [--formato cuadrada|horizontal|vertical|fondo]
                [--estilo libre|foto|ilustracion|3d|anime|logo|acuarela] [--n 1-4] [--isla] [--json]
  aurora-imagen video "el agua se mueve" [--desde IMAGEN] [--segundos 3|5] [--calidad rapida|alta] [--isla] [--json]
  aurora-imagen mejorar "texto"     Auraxia detalla tu descripción para que salga mejor
  aurora-imagen estado              ¿está instalado?, ¿encendido?, ¿dónde se guardan?
  aurora-imagen liberar             suelta la memoria de la gráfica (para jugar o para Auraxia)
  aurora-imagen cancelar            para la imagen que se está creando
  aurora-imagen apagar              apaga el generador
  aurora-imagen reposo              (lo usa un temporizador) lo apaga tras 10 min sin usarlo

Cómo cuida la gráfica (8 GB): antes de crear, saca de la gráfica el modelo de Auraxia (Ollama) y al
terminar, si se lo pide Auraxia, suelta la del generador. El generador (ComfyUI) solo se enciende
cuando hace falta: no gasta RAM ni gráfica mientras juegas.
"""
import base64
import json
import os
import random
import re
import select
import socket
import struct
import subprocess
import sys
import threading
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import filtro  # noqa: E402

COMFY_HOST, COMFY_PUERTO = "127.0.0.1", 8188
COMFY = f"http://{COMFY_HOST}:{COMFY_PUERTO}"
DIR_COMFY = Path(os.environ.get("AURORA_COMFYUI", Path.home() / "ia" / "comfyui"))
SERVICIO = "aurora-comfyui.service"
OLLAMA = os.environ.get("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
if not OLLAMA.startswith("http"):
    OLLAMA = "http://" + OLLAMA
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "aurora"
USO = CACHE / "imagenes-uso"            # su fecha = última vez que se usó (para apagarlo en reposo)
PARAR = CACHE / "imagenes-parar"        # su fecha = última vez que se pidió cancelar
SALIDA_COMFY = CACHE / "comfyui-salida"
REPOSO_MIN = 10

MODELO = "z_image_turbo_int8_convrot.safetensors"
CODIFICADOR = "qwen_3_4b_fp8_mixed.safetensors"
VAE = "ae.safetensors"
# vídeos: Wan 2.2 de 5B (licencia Apache 2.0, también vale para trabajos de la empresa). Hay versiones
# «turbo» mucho más rápidas, pero su licencia prohíbe el uso comercial
MODELO_VIDEO = "Wan2_2-TI2V-5B_fp8_e4m3fn_scaled_KJ.safetensors"
CODIFICADOR_VIDEO = "umt5_xxl_fp8_e4m3fn_scaled.safetensors"
VAE_VIDEO = "wan2.2_vae.safetensors"

FORMATOS = {
    "cuadrada": (1024, 1024),
    "horizontal": (1344, 768),
    "vertical": (768, 1344),
    "fondo": None,                    # a la medida de tu monitor: ver medidas()
}
# lo que se añade a tu descripción según el estilo (en inglés, que el modelo lo entiende mejor)
ESTILOS = {
    "libre": "",
    "foto": ("photorealistic photograph, real life, natural lighting, realistic skin and textures, sharp focus, "
             "high detail, shot on a full-frame DSLR camera, 35mm lens"),
    "ilustracion": "digital illustration, clean shapes, rich colors, detailed artwork",
    "3d": "3D render, soft studio lighting, octane render, smooth materials, high detail",
    "anime": "anime style illustration, clean line art, vibrant cel shading",
    "logo": "minimal flat vector logo design, centered, simple shapes, plain background, professional branding",
    "acuarela": "watercolor painting, soft washes, paper texture, delicate brush strokes",
}
NOMBRES_ESTILO = {"ilustración": "ilustracion", "dibujo": "ilustracion", "realista": "foto", "fotografia": "foto",
                  "fotografía": "foto", "acuarela": "acuarela", "3D": "3d"}
# medidas de vídeo por calidad (múltiplos de 32, como pide el modelo)
MEDIDAS_VIDEO = {
    "rapida": {"cuadrada": (704, 704), "horizontal": (960, 544), "vertical": (544, 960)},
    "alta": {"cuadrada": (960, 960), "horizontal": (1280, 704), "vertical": (704, 1280)},
}
FPS = 24
PASOS_VIDEO = 20
# lo que NO debe salir en el vídeo (la lista de la plantilla oficial, en inglés)
NEGATIVO_VIDEO = ("static, still picture, overexposed, blurred details, subtitles, text, watermark, worst quality, low quality, "
                  "jpeg artifacts, ugly, deformed, disfigured, extra fingers, poorly drawn hands, poorly drawn face, "
                  "malformed limbs, fused fingers, messy background, three legs, walking backwards")
PASOS = 8
NODO_MUESTREO = "8"       # el KSampler de flujo() y flujo_video(): el que cuenta los pasos
NODO_DECODIFICAR = "9"    # lo que va después de los pasos (en vídeo tarda un rato)


# ---------------------------------------------------------------- utilidades
def _carpeta(xdg, nombre, dentro):
    try:
        base = subprocess.run(["xdg-user-dir", xdg], capture_output=True, text=True, timeout=3).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        base = ""
    # sin configurar, xdg-user-dir contesta la carpeta personal a secas
    if not base or Path(base) == Path.home():
        base = Path.home() / nombre
    d = Path(base) / dentro
    d.mkdir(parents=True, exist_ok=True)
    return d


def carpeta_salida():
    return _carpeta("PICTURES", "Imágenes", "Creadas")


def carpeta_videos():
    return _carpeta("VIDEOS", "Vídeos", "Creados")


def es_video(ruta):
    return str(ruta).lower().endswith(".mp4")


def miniatura(ruta):
    """La imagen que representa a un archivo: ella misma o, si es un vídeo, su primer fotograma."""
    if not es_video(ruta):
        return str(ruta)
    ruta = Path(ruta)
    mini = ruta.parent / ".miniaturas" / (ruta.stem + ".png")
    return str(mini) if mini.exists() else ""


def _estan(difusion, codificador, vae):
    m = DIR_COMFY / "models"
    archivos = (m / "diffusion_models" / difusion, m / "text_encoders" / codificador, m / "vae" / vae)
    # «.parcial» = la descarga se cortó a medias (la termina el instalador)
    return (DIR_COMFY / "main.py").exists() and all(a.exists() and not Path(f"{a}.parcial").exists() for a in archivos)


def instalado():
    return _estan(MODELO, CODIFICADOR, VAE)


def instalado_video():
    return _estan(MODELO_VIDEO, CODIFICADOR_VIDEO, VAE_VIDEO)


def tiempo_corto(seg):
    seg = round(seg)
    return f"{seg} s" if seg < 60 else f"{seg // 60} min {seg % 60} s" if seg < 600 else f"{round(seg / 60)} min"


def pantalla():
    """Resolución del monitor principal (para los fondos de pantalla)."""
    try:
        d = json.loads(subprocess.run(["kscreen-doctor", "-j"], capture_output=True, text=True, timeout=4).stdout)
        salidas = sorted((o for o in d["outputs"] if o.get("enabled")), key=lambda o: o.get("priority", 99))
        modo = next(m for m in salidas[0]["modes"] if m["id"] == salidas[0]["currentModeId"])
        return modo["size"]["width"], modo["size"]["height"]
    except Exception:
        return 1920, 1080


def medidas(formato):
    if FORMATOS.get(formato):
        return FORMATOS[formato]
    ancho, alto = pantalla()
    escala = min(1.0, (1920 * 1088 / (ancho * alto)) ** 0.5)     # más grande no cabe en 8 GB a buena velocidad
    return tuple(max(256, -(-int(x * escala) // 16) * 16) for x in (ancho, alto))


def isla(mensaje):
    """Cuenta a la isla cómo va (conexión directa: sin abrir un programa por cada paso)."""
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(0.3)
            s.connect(os.path.join(os.environ.get("TMPDIR") or "/tmp", f"aurora-isla-{os.getuid()}"))
            s.sendall((json.dumps(mensaje, ensure_ascii=False) + "\n").encode())
        return True
    except OSError:
        return False


def contar_en_isla(pedido, formato="cuadrada", grande=False, que="imagen"):
    """Devuelve la función «avisar» que enseña en la isla el progreso con su vista previa."""
    e = {"tipo": "imagen", "estado": "marcha", "frase": " ".join(pedido.split())[:120], "formato": formato,
         "grande": grande, "porcentaje": 0, "texto": f"Creando {que}", "detalle": "", "vista": "", "que": que}
    marca = {"t": 0.0, "paso": 0}

    def avisar(ev):
        if ev["tipo"] == "estado":
            e["detalle"] = ev["texto"]
        elif ev["tipo"] == "progreso":
            e["texto"] = f"Creando {que}" if ev["de"] == 1 else f"Creando imagen {ev['imagen']} de {ev['de']}"
            e["porcentaje"] = ev["porcentaje"]
            hechos = (ev["imagen"] - 1) * ev["pasos"] + ev["paso"]
            e["detalle"] = f"Paso {ev['paso']} de {ev['pasos']}" if ev["paso"] else "Preparando…"
            if ev["paso"] == 0:
                e["vista"] = ""
            if marca["t"] and hechos > marca["paso"] and ev["paso"] > 1:
                por_paso = (time.time() - marca["t"]) / (hechos - marca["paso"])
                quedan = round(por_paso * (ev["de"] * ev["pasos"] - hechos))
                e["detalle"] += f" · quedan {tiempo_corto(quedan)}" if quedan > 0 else ""
            marca["t"], marca["paso"] = time.time(), hechos
        elif ev["tipo"] == "vista":
            e["vista"] = "data:image/jpeg;base64," + base64.b64encode(ev["jpeg"]).decode()
        else:
            return
        isla(e)
    return avisar


def isla_lista(rutas, segundos):
    isla({"tipo": "imagen", "estado": "lista", "rutas": rutas, "segundos": segundos, "miniatura": miniatura(rutas[-1]),
          "que": "vídeo" if es_video(rutas[-1]) else "imagen"} if rutas
         else {"tipo": "imagen", "estado": "fin"})


def cancelar():
    CACHE.mkdir(parents=True, exist_ok=True)
    PARAR.touch()


def _http(metodo, url, datos=None, timeout=10):
    cuerpo = json.dumps(datos).encode() if datos is not None else None
    req = urllib.request.Request(url, data=cuerpo, method=metodo, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        txt = r.read()
    try:
        return json.loads(txt or b"null")
    except ValueError:
        return None


def encendido():
    try:
        _http("GET", COMFY + "/system_stats", timeout=2)
        return True
    except (OSError, urllib.error.URLError):
        return False


def marcar_uso():
    CACHE.mkdir(parents=True, exist_ok=True)
    USO.touch()


def _systemctl(*args):
    return subprocess.run(["systemctl", "--user", *args], capture_output=True, text=True, timeout=30)


def encender(avisar=None, espera=180):
    """Enciende ComfyUI si está apagado y espera a que conteste."""
    marcar_uso()
    if encendido():
        return True
    if not instalado():
        raise RuntimeError("El generador de imágenes no está instalado. Instálalo con:\n"
                           "cd ~/SO-custom && ./instalar.sh --solo ia")
    if avisar:
        avisar({"tipo": "estado", "texto": "Encendiendo el generador…"})
    _systemctl("start", SERVICIO)
    fin = time.time() + espera
    while time.time() < fin:
        if encendido():
            return True
        if _systemctl("is-failed", SERVICIO).stdout.strip() == "failed":
            break
        time.sleep(1)
    raise RuntimeError("El generador no ha arrancado. Mira qué pasa con: journalctl --user -u aurora-comfyui -n 40")


def soltar_ollama():
    """Saca de la gráfica los modelos de Ollama (Auraxia) para dejar sitio. Vuelven solos al usarlos."""
    try:
        ps = _http("GET", OLLAMA + "/api/ps", timeout=3) or {}
        for m in ps.get("models", []):
            _http("POST", OLLAMA + "/api/generate", {"model": m.get("name") or m.get("model"), "keep_alive": 0}, timeout=20)
    except (OSError, urllib.error.URLError, ValueError):
        pass


def liberar():
    """Suelta la memoria de la gráfica que usa el generador (sigue encendido, pero ligero)."""
    if not encendido():
        return False
    try:
        _http("POST", COMFY + "/free", {"unload_models": True, "free_memory": True}, timeout=10)
        return True
    except (OSError, urllib.error.URLError):
        return False


def apagar():
    _systemctl("stop", SERVICIO)


def reposo():
    """Lo llama un temporizador: apaga el generador si lleva 10 min sin usarse."""
    if not encendido():
        return "apagado"
    try:
        cola = _http("GET", COMFY + "/queue", timeout=3) or {}
        if cola.get("queue_running") or cola.get("queue_pending"):
            marcar_uso()
            return "trabajando"
    except (OSError, urllib.error.URLError):
        pass
    try:
        quieto = time.time() - USO.stat().st_mtime
    except OSError:
        quieto = REPOSO_MIN * 60 + 1
    if quieto > REPOSO_MIN * 60:
        apagar()
        return "apagado por reposo"
    return f"encendido ({int(quieto // 60)} min sin usar)"


# ---------------------------------------------------------------- IA local (mejorar y revisar)
def _ollama_modelo():
    try:
        conf = json.loads((Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "auraxia" / "config.json").read_text())
        return conf.get("modelo_local") or "qwen3.5:9b"
    except (OSError, ValueError):
        return "qwen3.5:9b"


def preguntar_ia(texto, tokens=200, timeout=120):
    cuerpo = {"model": _ollama_modelo(), "prompt": texto, "stream": False, "think": False, "keep_alive": "5m",
              "options": {"temperature": 0.2, "num_predict": tokens}}
    r = _http("POST", OLLAMA + "/api/generate", cuerpo, timeout=timeout)
    return re.sub(r"<think>.*?</think>", "", (r or {}).get("response", ""), flags=re.S).strip()


def _ingles_video(texto):
    """La descripción de lo que se mueve, en inglés (el modelo la entiende mejor). Si no se puede, tal cual."""
    try:
        r = preguntar_ia("Translate this video description to English. Keep every detail, add nothing. Answer only with "
                         f"the translation.\n\n{texto}", tokens=200)
        return r.split("\n")[0].strip() or texto
    except (OSError, urllib.error.URLError, ValueError):
        return texto


def mejorar_video(texto, escena=""):
    """Detalla el movimiento de un vídeo. Devuelve (español, inglés), como mejorar()."""
    return _dos_idiomas(
        "Improve this request for a short video clip of a few seconds: describe one simple, natural motion of the subject, "
        "what moves in the background and one slow camera movement (max 50 words). Keep every detail the user gave. Do not "
        "add people who were not requested.\n" + (f"The first frame shows: {escena}\n" if escena else ""), texto)


def _dos_idiomas(orden, texto):
    r = preguntar_ia(orden + "Answer with exactly two lines and nothing else:\nES: <the description in Spanish>\n"
                     f"EN: <the same description in English>\nRequest: {texto}", tokens=320)
    es, en = re.search(r"ES:\s*(.+)", r), re.search(r"EN:\s*(.+)", r)
    if not es or not en:
        raise RuntimeError("Auraxia no ha podido mejorar la descripción. Prueba otra vez.")
    return es.group(1).strip(), en.group(1).strip()


def mejorar(texto, estilo="libre"):
    """«un logo para mi panadería» → (descripción detallada en español, la misma en inglés).
    La española es la que ves; la inglesa, la que mejor entiende el generador."""
    pista = ESTILOS.get(estilo, "")
    return _dos_idiomas(
        "Improve this image request with concrete visual detail: subject, setting, composition, lighting, colors "
        "and mood (max 60 words). Keep every detail the user gave and any text that must appear in the image "
        "exactly as written, in quotes. Do not add people who were not requested.\n"
        + (f"Style: {pista}\n" if pista else ""), texto)


# ---------------------------------------------------------------- flujo de ComfyUI
def flujo(descripcion, ancho, alto, semilla, prefijo="aurora"):
    """El mismo flujo que la plantilla oficial «Z-Image-Turbo Int8: Text to Image» de ComfyUI."""
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": MODELO, "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": CODIFICADOR, "type": "lumina2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": VAE}},
        "4": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": 3}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": descripcion}},
        "6": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["5", 0]}},
        "7": {"class_type": "EmptySD3LatentImage", "inputs": {"width": ancho, "height": alto, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {
            "model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["7", 0],
            "seed": semilla, "steps": PASOS, "cfg": 1.0, "sampler_name": "res_multistep",
            "scheduler": "simple", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefijo}},
    }


def flujo_video(descripcion, imagen, ancho, alto, cuadros, semilla):
    """El mismo flujo que la plantilla oficial «Wan 2.2 5B» de ComfyUI, partiendo de una imagen.
    imagen: nombre del archivo dentro de la carpeta input de ComfyUI."""
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": MODELO_VIDEO, "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": CODIFICADOR_VIDEO, "type": "wan", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": VAE_VIDEO}},
        "4": {"class_type": "ModelSamplingSD3", "inputs": {"model": ["1", 0], "shift": 8.0}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": descripcion}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": NEGATIVO_VIDEO}},
        "11": {"class_type": "LoadImage", "inputs": {"image": imagen}},
        "7": {"class_type": "Wan22ImageToVideoLatent", "inputs": {
            "vae": ["3", 0], "width": ancho, "height": alto, "length": cuadros, "batch_size": 1, "start_image": ["11", 0]}},
        "8": {"class_type": "KSampler", "inputs": {
            "model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["7", 0],
            "seed": semilla, "steps": PASOS_VIDEO, "cfg": 5.0, "sampler_name": "uni_pc",
            "scheduler": "simple", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "CreateVideo", "inputs": {"images": ["9", 0], "fps": float(FPS)}},
        "12": {"class_type": "SaveVideo", "inputs": {"video": ["10", 0], "filename_prefix": "aurora-video",
                                                     "format": "auto", "codec": "auto"}},
        # el primer fotograma, para la miniatura
        "13": {"class_type": "ImageFromBatch", "inputs": {"image": ["9", 0], "batch_index": 0, "length": 1}},
        "14": {"class_type": "SaveImage", "inputs": {"images": ["13", 0], "filename_prefix": "aurora-mini"}},
    }


class _WS:
    """Cliente WebSocket mínimo (solo lo que necesita ComfyUI para contar el progreso)."""

    def __init__(self, host, puerto, ruta, timeout=600):
        self.s = socket.create_connection((host, puerto), timeout=timeout)
        clave = base64.b64encode(os.urandom(16)).decode()
        self.s.sendall((f"GET {ruta} HTTP/1.1\r\nHost: {host}:{puerto}\r\nUpgrade: websocket\r\n"
                        f"Connection: Upgrade\r\nSec-WebSocket-Key: {clave}\r\nSec-WebSocket-Version: 13\r\n\r\n").encode())
        cab = b""
        while b"\r\n\r\n" not in cab:
            trozo = self.s.recv(1024)
            if not trozo:
                raise ConnectionError("ComfyUI cerró la conexión")
            cab += trozo
        if b" 101 " not in cab.split(b"\r\n", 1)[0]:
            raise ConnectionError("ComfyUI no acepta el WebSocket")
        self.resto = cab.split(b"\r\n\r\n", 1)[1]

    def hay_datos(self, espera):
        return bool(self.resto) or bool(select.select([self.s], [], [], espera)[0])

    def _leer(self, n):
        while len(self.resto) < n:
            trozo = self.s.recv(65536)
            if not trozo:
                raise ConnectionError("ComfyUI cerró la conexión")
            self.resto += trozo
        d, self.resto = self.resto[:n], self.resto[n:]
        return d

    def recibir(self):
        """→ (opcode, datos). 1 = texto, 2 = binario (vistas previas)."""
        datos, op = b"", None
        while True:
            b1, b2 = self._leer(2)
            fin, opcode = b1 & 0x80, b1 & 0x0F
            n = b2 & 0x7F
            if n == 126:
                n = struct.unpack(">H", self._leer(2))[0]
            elif n == 127:
                n = struct.unpack(">Q", self._leer(8))[0]
            mascara = self._leer(4) if b2 & 0x80 else None
            carga = self._leer(n)
            if mascara:
                carga = bytes(c ^ mascara[i % 4] for i, c in enumerate(carga))
            if opcode == 9:                              # ping → pong
                self._enviar(10, carga)
                continue
            if opcode == 8:
                raise ConnectionError("ComfyUI cerró la conexión")
            if opcode:
                op = opcode
            datos += carga
            if fin:
                return op, datos

    def _enviar(self, opcode, carga):
        m = os.urandom(4)
        n = len(carga)
        cab = bytes([0x80 | opcode]) + (bytes([0x80 | n]) if n < 126 else bytes([0x80 | 126]) + struct.pack(">H", n))
        self.s.sendall(cab + m + bytes(c ^ m[i % 4] for i, c in enumerate(carga)))

    def cerrar(self):
        try:
            self.s.close()
        except OSError:
            pass


def _nombre(descripcion, i, extension="png"):
    limpio = unicodedata.normalize("NFKD", descripcion.lower())
    limpio = "".join(c for c in limpio if not unicodedata.combining(c))
    trozo = re.sub(r"[^a-z0-9]+", "-", limpio)[:40].strip("-") or "imagen"
    return f"{time.strftime('%Y%m%d-%H%M%S')}-{trozo}{'-' + str(i + 1) if i else ''}.{extension}"


def _recortar_fondo(ruta):
    """El generador trabaja en múltiplos de 16; el fondo se deja con la proporción exacta del monitor."""
    try:
        from PIL import Image
        an, al = pantalla()
        with Image.open(ruta) as im:
            w, h = im.size
            nw, nh = min(w, round(h * an / al)), min(h, round(w * al / an))
            if (nw, nh) != (w, h):
                x, y = (w - nw) // 2, (h - nh) // 2
                im.crop((x, y, x + nw, y + nh)).save(ruta)
    except Exception:
        pass


class Cancelada(Exception):
    pass


def crear(texto, formato="cuadrada", estilo="foto", n=1, avisar=None, ingles="", parecida_a="",
          soltar_al_acabar=False, parar=None):
    """Crea n imágenes (de una en una). avisar(evento) recibe:
         {"tipo": "estado", "texto"}                              encendiendo...
         {"tipo": "progreso", "imagen", "de", "paso", "pasos", "porcentaje"}
         {"tipo": "vista", "jpeg": bytes}                          vista previa mientras se crea
         {"tipo": "lista", "ruta", "imagen", "de"}                una imagen terminada
       ingles: la misma descripción en inglés (de mejorar()), que es la que se le da al generador.
       parecida_a: ruta de una imagen ya creada; se parte de su misma «semilla» para que se parezca.
       Devuelve {"rutas": [...], "descripcion": ..., "segundos": ...}. Lanza ValueError si está bloqueada.
       Si se cancela, devuelve las que ya estuvieran hechas.
    """
    avisar = avisar or (lambda e: None)
    estilo = NOMBRES_ESTILO.get(estilo, estilo)
    estilo = estilo if estilo in ESTILOS else "foto"
    formato = formato if formato in FORMATOS else "cuadrada"
    n = max(1, min(4, int(n or 1)))
    texto = (texto or "").strip()
    if not texto:
        raise ValueError("Escribe primero qué quieres ver en la imagen.")
    descripcion = (ingles or texto).strip()
    motivo = filtro.comprobar(f"{texto}\n{ingles}" if ingles else texto,
                              ia=lambda t: preguntar_ia(t, tokens=6, timeout=120))
    if motivo:
        raise ValueError(motivo)
    extra = ", ".join(x for x in (ESTILOS[estilo], filtro.refuerzo(descripcion)) if x)
    final = f"{descripcion.rstrip('.')}. {extra}" if extra else descripcion
    ancho, alto = medidas(formato)
    semilla_base = ficha(parecida_a).get("semilla") if parecida_a else None
    parado = _parado(parar)
    encender(avisar)
    _cambiar_a("imagen")
    soltar_ollama()
    cliente = uuid.uuid4().hex
    ws = _WS(COMFY_HOST, COMFY_PUERTO, f"/ws?clientId={cliente}")
    rutas, t0 = [], time.time()
    salida = carpeta_salida()
    try:
        for i in range(n):
            if parado():
                break
            semilla = semilla_base if semilla_base is not None and i == 0 else random.randrange(2 ** 48)
            avisar({"tipo": "progreso", "imagen": i + 1, "de": n, "paso": 0, "pasos": PASOS,
                    "porcentaje": round(100 * i / n)})
            t_img = time.time()
            try:
                pid = _encolar(flujo(final, ancho, alto, semilla), cliente)
                _esperar(ws, pid, i, n, avisar, parado)
            except Cancelada:
                break
            for im in _resultado(pid):
                ruta = salida / _nombre(texto, len(rutas))
                # se escribe aparte y se cambia de golpe: la app vigila la carpeta y no debe leerla a medias
                a_medias = ruta.with_name("." + ruta.name)
                a_medias.write_bytes(im)
                if formato == "fondo":
                    _recortar_fondo(a_medias)
                a_medias.replace(ruta)
                _guardar_ficha(ruta, texto, final, formato, estilo, semilla, round(time.time() - t_img, 1), ingles)
                rutas.append(str(ruta))
                avisar({"tipo": "lista", "ruta": str(ruta), "imagen": len(rutas), "de": n})
    finally:
        ws.cerrar()
        marcar_uso()
        if soltar_al_acabar:
            liberar()
    return {"rutas": rutas, "descripcion": final, "segundos": round(time.time() - t0, 1)}


def _parado(parar):
    """Función que dice si se ha pedido cancelar (con «parar» o con aurora-imagen cancelar) desde ahora."""
    empezado = time.time()

    def parado():
        try:
            return (parar is not None and parar.is_set()) or PARAR.stat().st_mtime > empezado
        except OSError:
            return False
    return parado


def _cambiar_a(que):
    """Los modelos de imagen y de vídeo no caben juntos en 16 GB de RAM: al cambiar, se suelta el otro."""
    marca = CACHE / "imagenes-modelo"
    try:
        antes = marca.read_text().strip()
    except OSError:
        antes = ""
    if antes not in ("", que) and liberar():
        time.sleep(1.5)            # lo hace en segundo plano: que le dé tiempo antes del siguiente trabajo
    CACHE.mkdir(parents=True, exist_ok=True)
    marca.write_text(que)


def formato_de(ruta):
    from PIL import Image, ImageOps
    with Image.open(ruta) as im:
        w, h = ImageOps.exif_transpose(im).size
    return "horizontal" if w / h > 1.2 else "vertical" if w / h < 0.84 else "cuadrada"


def crear_video(texto, desde="", segundos=3, calidad="rapida", formato="horizontal", avisar=None, ingles="",
                soltar_al_acabar=False, parar=None):
    """Crea un vídeo corto (sin sonido) que empieza en la imagen «desde». Sin ella, primero crea la imagen.
       avisar(evento) recibe lo mismo que en crear(). Devuelve {"rutas": [mp4], "desde", "segundos"}."""
    avisar = avisar or (lambda e: None)
    calidad = calidad if calidad in MEDIDAS_VIDEO else "rapida"
    try:
        segundos = 5 if float(segundos) > 4 else 3
    except (TypeError, ValueError):
        segundos = 3
    texto = (texto or "").strip()
    if not texto:
        raise ValueError("Escribe primero qué pasa en el vídeo.")
    if desde and (es_video(desde) or not Path(desde).is_file()):
        raise RuntimeError("No encuentro la imagen de la que parte el vídeo.")
    if not instalado_video():
        raise RuntimeError("Falta instalar los vídeos. En una terminal:\ncd ~/SO-custom && ./instalar.sh --solo ia")
    # se revisa lo que se pide junto con lo que ya se ve en la imagen de partida
    f = ficha(desde) if desde else {}
    escena = f.get("ingles") or f.get("pedido") or ""
    motivo = filtro.comprobar_video("\n".join(x for x in (texto, ingles, f.get("pedido"), f.get("ingles")) if x),
                                    imagen_ajena=bool(desde) and not f,
                                    ia=lambda t: preguntar_ia(t, tokens=6, timeout=120))
    if motivo:
        raise ValueError(motivo)
    parado = _parado(parar)
    t0 = time.time()
    ingles = ingles or _ingles_video(texto)
    if not desde:
        avisar({"tipo": "estado", "texto": "Creando la primera imagen…"})
        vista = lambda e: avisar(e) if e["tipo"] in ("vista", "estado") else None      # noqa: E731
        r = crear(texto, formato if formato in ("cuadrada", "horizontal", "vertical") else "horizontal", "foto", 1,
                  vista, ingles, parar=parar)
        if not r["rutas"] or parado():
            return {"rutas": [], "desde": "", "segundos": round(time.time() - t0, 1)}
        desde = r["rutas"][0]
        escena = ingles
    formato = formato_de(desde)
    ancho, alto = MEDIDAS_VIDEO[calidad][formato]
    descripcion = ". ".join(x.rstrip(". ") for x in (ingles, escena if escena != ingles else "", filtro.refuerzo(f"{texto} {escena}")) if x)
    semilla = random.randrange(2 ** 48)

    encender(avisar)
    _cambiar_a("video")
    soltar_ollama()
    entrada = DIR_COMFY / "input" / f"aurora-{uuid.uuid4().hex}.png"
    entrada.parent.mkdir(parents=True, exist_ok=True)
    cliente = uuid.uuid4().hex
    rutas, ws = [], None
    salida = carpeta_videos()
    try:
        _copiar_como_png(desde, entrada)
        ws = _WS(COMFY_HOST, COMFY_PUERTO, f"/ws?clientId={cliente}")
        avisar({"tipo": "progreso", "imagen": 1, "de": 1, "paso": 0, "pasos": PASOS_VIDEO, "porcentaje": 0})
        try:
            pid = _encolar(flujo_video(descripcion, entrada.name, ancho, alto, segundos * FPS + 1, semilla), cliente)
            _esperar(ws, pid, 0, 1, avisar, parado, "Montando el vídeo…")
        except Cancelada:
            return {"rutas": [], "desde": desde, "segundos": round(time.time() - t0, 1)}
        partes = {ext: datos for ext, datos in _resultado(pid, con_extension=True)}
        if "mp4" not in partes:
            raise RuntimeError("El generador ha terminado, pero no ha guardado el vídeo.")
        ruta = salida / _nombre(texto, 0, "mp4")
        if "png" in partes:                 # antes que el vídeo: la app lo enseña en cuanto aparece
            mini = salida / ".miniaturas" / (ruta.stem + ".png")
            mini.parent.mkdir(exist_ok=True)
            mini.write_bytes(partes["png"])
        a_medias = ruta.with_name("." + ruta.name)
        a_medias.write_bytes(partes["mp4"])
        tardo = round(time.time() - t0, 1)
        _guardar_ficha(ruta, texto, descripcion, formato, "foto", semilla, tardo, ingles,
                       desde=str(desde), duracion=segundos, calidad=calidad, medidas=f"{ancho} × {alto}")
        a_medias.replace(ruta)
        rutas.append(str(ruta))
        avisar({"tipo": "lista", "ruta": str(ruta), "imagen": 1, "de": 1})
    finally:
        if ws:
            ws.cerrar()
        entrada.unlink(missing_ok=True)
        marcar_uso()
        if soltar_al_acabar:
            liberar()
    return {"rutas": rutas, "desde": desde, "segundos": round(time.time() - t0, 1)}


def _copiar_como_png(origen, destino):
    """La imagen de partida, derecha (las fotos del móvil llevan el giro aparte) y sin datos como el lugar."""
    from PIL import Image, ImageOps
    with Image.open(origen) as im:
        ImageOps.exif_transpose(im).convert("RGB").save(destino)


def _encolar(trabajo, cliente):
    try:
        r = _http("POST", COMFY + "/prompt", {"prompt": trabajo, "client_id": cliente}, timeout=60) or {}
    except urllib.error.HTTPError as e:
        raise RuntimeError("El generador no ha aceptado el trabajo: " + e.read().decode(errors="ignore")[:300]) from e
    if not r.get("prompt_id"):
        raise RuntimeError(f"El generador no ha aceptado el trabajo: {r.get('error') or r}")
    return r["prompt_id"]


def _esperar(ws, pid, i, n, avisar, parado, al_final=""):
    """Sigue un trabajo hasta que acaba, contando el progreso."""
    while True:
        if parado():
            # quitarlo de la cola por si aún no había empezado, y pararlo si ya estaba en marcha
            _http("POST", COMFY + "/queue", {"delete": [pid]}, timeout=5)
            _http("POST", COMFY + "/interrupt", {"prompt_id": pid}, timeout=5)
            raise Cancelada
        if not ws.hay_datos(0.3):
            continue
        op, datos = ws.recibir()
        if op == 2:
            # vista previa: 4 bytes de tipo (1) + 4 de formato + la imagen
            if len(datos) > 8 and struct.unpack(">I", datos[:4])[0] == 1:
                avisar({"tipo": "vista", "jpeg": datos[8:]})
            continue
        try:
            m = json.loads(datos)
        except ValueError:
            continue
        t, d = m.get("type"), m.get("data") or {}
        if d.get("prompt_id") not in (None, pid):
            continue
        if t == "progress" and str(d.get("node") or NODO_MUESTREO) == NODO_MUESTREO:
            paso, pasos = d.get("value", 0), d.get("max", PASOS) or PASOS
            avisar({"tipo": "progreso", "imagen": i + 1, "de": n, "paso": paso, "pasos": pasos,
                    "porcentaje": round(100 * (i + paso / pasos) / n)})
            marcar_uso()
        elif t == "execution_error":
            raise RuntimeError(_error_claro(str(d.get("exception_message", "")), video=bool(al_final)))
        elif t == "execution_interrupted":
            raise Cancelada
        elif t == "executing" and al_final and str(d.get("node")) == NODO_DECODIFICAR:
            avisar({"tipo": "estado", "texto": al_final})
        elif t == "executing" and d.get("node") is None and d.get("prompt_id") == pid:
            return          # llega cuando el resultado ya está guardado en el historial


def _error_claro(texto, video=False):
    if "out of memory" in texto.lower() or "allocat" in texto.lower():
        return ("La gráfica se ha quedado sin memoria. Cierra juegos o programas que la usen, "
                + ("o prueba con 3 segundos y calidad rápida." if video else "o prueba con el formato «Cuadrada»."))
    return "El generador ha fallado: " + texto[:200]


def _resultado(pid, con_extension=False):
    hist = (_http("GET", COMFY + f"/history/{pid}", timeout=10) or {}).get(pid, {})
    for nodo in hist.get("outputs", {}).values():
        for im in nodo.get("images", []):
            q = urllib.parse.urlencode({"filename": im["filename"], "subfolder": im.get("subfolder", ""),
                                        "type": im.get("type", "output")})
            with urllib.request.urlopen(COMFY + "/view?" + q, timeout=60) as resp:
                datos = resp.read()
            yield (Path(im["filename"]).suffix.lstrip(".").lower(), datos) if con_extension else datos
            (SALIDA_COMFY / im.get("subfolder", "") / im["filename"]).unlink(missing_ok=True)   # ya está en Creadas


_CERROJO = threading.Lock()


def _guardar_ficha(ruta, pedido, descripcion, formato, estilo, semilla, segundos, ingles="", **mas):
    """Junto a cada imagen, lo que se pidió (para «otra versión» y para la app)."""
    fichas = ruta.parent / ".fichas.json"
    with _CERROJO:
        try:
            datos = json.loads(fichas.read_text())
        except (OSError, ValueError):
            datos = {}
        datos = {k: v for k, v in datos.items() if (ruta.parent / k).exists()}      # las borradas se olvidan
        datos[ruta.name] = {"pedido": pedido, "ingles": ingles, "descripcion": descripcion, "formato": formato,
                            "estilo": estilo, "semilla": semilla, "segundos": segundos,
                            "fecha": time.strftime("%Y-%m-%d %H:%M"), **mas}
        try:
            provisional = fichas.with_suffix(".tmp")
            provisional.write_text(json.dumps(datos, ensure_ascii=False, indent=1))
            provisional.replace(fichas)
        except OSError:
            pass


def ficha(ruta):
    ruta = Path(ruta)
    try:
        return json.loads((ruta.parent / ".fichas.json").read_text()).get(ruta.name, {})
    except (OSError, ValueError):
        return {}


def recientes(maximo=30, videos=False):
    todas = list(carpeta_salida().glob("*.png")) + (list(carpeta_videos().glob("*.mp4")) if videos else [])
    con_fecha = []
    for p in todas:
        try:
            if not p.name.startswith("."):
                con_fecha.append((p.stat().st_mtime, str(p)))
        except OSError:                      # se ha borrado justo ahora
            pass
    return [p for _, p in sorted(con_fecha, reverse=True)[:maximo]]


# ---------------------------------------------------------------- orden aurora-imagen
def principal(argv):
    import argparse
    p = argparse.ArgumentParser(prog="aurora-imagen", description="Crea imágenes en tu PC (sin internet).")
    sub = p.add_subparsers(dest="orden")
    c = sub.add_parser("crear", help="crea imágenes a partir de una descripción")
    c.add_argument("texto")
    c.add_argument("--formato", default="cuadrada", choices=list(FORMATOS))
    c.add_argument("--estilo", default="foto", choices=list(ESTILOS))
    c.add_argument("--n", type=int, default=1)
    c.add_argument("--mejorar", action="store_true", help="Auraxia detalla la descripción antes")
    c.add_argument("--isla", action="store_true", help="enseña el progreso en la isla")
    c.add_argument("--soltar", action="store_true", help="suelta la gráfica al acabar")
    c.add_argument("--json", action="store_true")
    vi = sub.add_parser("video", help="crea un vídeo corto a partir de una imagen o de una idea")
    vi.add_argument("texto")
    vi.add_argument("--desde", default="", help="imagen en la que empieza (si no, la crea)")
    vi.add_argument("--segundos", type=int, default=3, choices=[3, 5])
    vi.add_argument("--calidad", default="rapida", choices=list(MEDIDAS_VIDEO))
    vi.add_argument("--formato", default="horizontal", choices=["cuadrada", "horizontal", "vertical"])
    for o in ("--isla", "--soltar", "--json"):
        vi.add_argument(o, action="store_true")
    m = sub.add_parser("mejorar")
    m.add_argument("texto")
    m.add_argument("--estilo", default="foto", choices=list(ESTILOS))
    for o in ("estado", "liberar", "cancelar", "apagar", "reposo", "encender", "recientes"):
        sub.add_parser(o)
    a = p.parse_args(argv)

    if a.orden in ("crear", "video"):
        video = a.orden == "video"
        en_isla = (contar_en_isla(a.texto, a.formato, grande=True, que="vídeo" if video else "imagen") if a.isla
                   else (lambda e: None))

        def avisar(e):
            en_isla(e)
            if a.json:
                return
            if e["tipo"] == "progreso":
                print(f"\r  {e['porcentaje']:3d} %", end="", flush=True)
            elif e["tipo"] == "estado":
                print(e["texto"])
        rutas, seg, codigo = [], 0, 0
        try:
            if video:
                r = crear_video(a.texto, a.desde, a.segundos, a.calidad, a.formato, avisar, soltar_al_acabar=a.soltar)
            else:
                texto, ingles = mejorar(a.texto, a.estilo) if a.mejorar else (a.texto, "")
                r = crear(texto, a.formato, a.estilo, a.n, avisar, ingles, soltar_al_acabar=a.soltar)
            rutas, seg = r["rutas"], r["segundos"]
        except Exception as e:
            bloqueada = isinstance(e, ValueError)
            r, codigo = {"error": str(e), "bloqueado": bloqueada}, 3 if bloqueada else 1
        if a.isla:
            isla_lista(rutas, seg)
        if a.json:
            print(json.dumps(r, ensure_ascii=False))
        elif codigo:
            print("\n" + r["error"])
        elif rutas:
            print(f"\r  Hecho en {tiempo_corto(seg)}:")
            print("\n".join("  " + x for x in rutas))
        else:
            print("\nCancelada")
        return codigo
    if a.orden == "mejorar":
        print(mejorar(a.texto, a.estilo)[0])
    elif a.orden == "estado":
        print(f"Instalado: {'sí' if instalado() else 'no'} ({DIR_COMFY})")
        print(f"Vídeos: {'sí' if instalado_video() else 'no'}")
        print(f"Encendido: {'sí' if encendido() else 'no'}")
        print(f"Se guardan en: {carpeta_salida()} y {carpeta_videos()}")
    elif a.orden == "liberar":
        print("Gráfica liberada" if liberar() else "El generador está apagado")
    elif a.orden == "cancelar":
        cancelar()
    elif a.orden == "apagar":
        apagar()
        print("Generador apagado")
    elif a.orden == "encender":
        encender()
        print("Generador encendido")
    elif a.orden == "reposo":
        print(reposo())
    elif a.orden == "recientes":
        print("\n".join(recientes()))
    else:
        p.print_help()
    return 0


if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
