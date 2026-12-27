#!/usr/bin/env python3
"""Motor de imágenes de Aurora: crea imágenes en tu PC con ComfyUI y el modelo Z-Image Turbo.

Lo usan la app «Imágenes», Auraxia (herramienta crear_imagen) y la orden aurora-imagen:

  aurora-imagen crear "una cafetería en Valencia al atardecer" [--formato cuadrada|horizontal|vertical|fondo]
                [--estilo libre|foto|ilustracion|3d|anime|logo|acuarela] [--n 1-4] [--isla] [--json]
  aurora-imagen mejorar "texto"     Auraxia detalla tu descripción para que salga mejor
  aurora-imagen estado              ¿está instalado?, ¿encendido?, ¿dónde se guardan?
  aurora-imagen liberar             suelta la memoria de la gráfica (para jugar o para Auraxia)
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
import socket
import struct
import subprocess
import sys
import time
import urllib.error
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
REPOSO_MIN = 10

MODELO = "z_image_turbo_int8_convrot.safetensors"
CODIFICADOR = "qwen_3_4b_fp8_mixed.safetensors"
VAE = "ae.safetensors"

FORMATOS = {
    "cuadrada": (1024, 1024),
    "horizontal": (1344, 768),
    "vertical": (768, 1344),
    "fondo": (1920, 1088),            # a la medida de un monitor 16:9 (se recorta a 1080)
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
PASOS = 8


# ---------------------------------------------------------------- utilidades
def carpeta_salida():
    try:
        base = subprocess.run(["xdg-user-dir", "PICTURES"], capture_output=True, text=True, timeout=3).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        base = ""
    d = Path(base or Path.home() / "Imágenes") / "Creadas"
    d.mkdir(parents=True, exist_ok=True)
    return d


def instalado():
    return (DIR_COMFY / "main.py").exists() and (DIR_COMFY / "models" / "diffusion_models" / MODELO).exists()


def _http(metodo, url, datos=None, timeout=10):
    cuerpo = json.dumps(datos).encode() if datos is not None else None
    req = urllib.request.Request(url, data=cuerpo, method=metodo, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        txt = r.read()
    try:
        return json.loads(txt or b"null")
    except ValueError:
        return txt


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


def mejorar(texto, estilo="libre"):
    """Convierte «un logo para mi panadería» en una descripción detallada en inglés para el modelo."""
    pista = ESTILOS.get(estilo, "")
    orden = ("Rewrite this image request as ONE detailed English prompt for an image generator (max 70 words): "
             "subject, setting, composition, lighting, colors and mood. Keep every detail the user gave, keep any "
             "text that must appear in the image exactly as written and in quotes. Do not add people who are not "
             "requested. Answer with the prompt only.\n"
             + (f"Style: {pista}\n" if pista else "") + f"Request: {texto}")
    r = preguntar_ia(orden, tokens=160)
    r = r.strip().strip('"').strip()
    return r or texto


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


def _nombre(descripcion, i, ext="png"):
    trozo = re.sub(r"[^a-z0-9]+", "-", filtro._normal(descripcion).strip())[:40].strip("-") or "imagen"
    return f"{time.strftime('%Y%m%d-%H%M%S')}-{trozo}{'-' + str(i + 1) if i else ''}.{ext}"


def _recortar_fondo(ruta):
    """El formato «fondo» se crea a 1920×1088 (múltiplo de 16) y se deja en 1920×1080."""
    try:
        from PIL import Image
        with Image.open(ruta) as im:
            if im.size == (1920, 1088):
                im.crop((0, 4, 1920, 1084)).save(ruta)
    except Exception:
        pass


def crear(texto, formato="cuadrada", estilo="foto", n=1, mejorar_texto=False, avisar=None,
          soltar_al_acabar=False, parar=None, revisar_con_ia=True):
    """Crea n imágenes. avisar(evento) recibe:
         {"tipo": "estado", "texto"}                              encendiendo, mejorando...
         {"tipo": "progreso", "imagen", "de", "paso", "pasos", "porcentaje"}
         {"tipo": "vista", "jpeg": bytes}                          vista previa mientras se crea
         {"tipo": "lista", "ruta", "imagen", "de"}                una imagen terminada
       Devuelve {"rutas": [...], "descripcion": ..., "segundos": ...}. Lanza ValueError si está bloqueada.
    """
    avisar = avisar or (lambda e: None)
    estilo = NOMBRES_ESTILO.get(estilo, estilo)
    estilo = estilo if estilo in ESTILOS else "foto"
    formato = formato if formato in FORMATOS else "cuadrada"
    n = max(1, min(4, int(n or 1)))
    motivo = filtro.comprobar(texto, ia=(lambda t: preguntar_ia(t, tokens=4, timeout=60)) if revisar_con_ia else None)
    if motivo:
        raise ValueError(motivo)
    descripcion = texto.strip()
    if mejorar_texto:
        avisar({"tipo": "estado", "texto": "Auraxia está mejorando tu descripción…"})
        try:
            descripcion = mejorar(texto, estilo)
        except Exception:
            descripcion = texto.strip()
        motivo = filtro.comprobar(descripcion)
        if motivo:
            raise ValueError(motivo)
    extra = ", ".join(x for x in (ESTILOS[estilo], filtro.refuerzo(descripcion)) if x)
    final = f"{descripcion}. {extra}" if extra else descripcion

    soltar_ollama()
    encender(avisar)
    ancho, alto = FORMATOS[formato]
    cliente = uuid.uuid4().hex
    ws = _WS(COMFY_HOST, COMFY_PUERTO, f"/ws?clientId={cliente}")
    rutas, t0 = [], time.time()
    salida = carpeta_salida()
    try:
        for i in range(n):
            if parar is not None and parar.is_set():
                break
            r = _http("POST", COMFY + "/prompt", {"prompt": flujo(final, ancho, alto, random.randrange(2 ** 48)),
                                                   "client_id": cliente}, timeout=30)
            pid = r.get("prompt_id")
            if not pid:
                raise RuntimeError(f"ComfyUI no ha aceptado el trabajo: {r.get('error') or r}")
            avisar({"tipo": "progreso", "imagen": i + 1, "de": n, "paso": 0, "pasos": PASOS,
                    "porcentaje": round(100 * i / n)})
            while True:
                if parar is not None and parar.is_set():
                    _http("POST", COMFY + "/interrupt", {}, timeout=5)
                    break
                op, datos = ws.recibir()
                if op == 2:
                    # vista previa. Tipo 1: 4 bytes tipo + 4 bytes formato + imagen.
                    # Tipo 4 (versiones nuevas): 4 bytes tipo + 4 bytes largo + JSON + imagen
                    if len(datos) > 8:
                        tipo = struct.unpack(">I", datos[:4])[0]
                        if tipo == 1:
                            avisar({"tipo": "vista", "jpeg": datos[8:]})
                        elif tipo == 4:
                            largo = struct.unpack(">I", datos[4:8])[0]
                            avisar({"tipo": "vista", "jpeg": datos[8 + largo:]})
                    continue
                try:
                    m = json.loads(datos)
                except ValueError:
                    continue
                t, d = m.get("type"), m.get("data", {})
                if d.get("prompt_id") not in (None, pid):
                    continue
                if t == "progress":
                    paso, pasos = d.get("value", 0), d.get("max", PASOS) or PASOS
                    avisar({"tipo": "progreso", "imagen": i + 1, "de": n, "paso": paso, "pasos": pasos,
                            "porcentaje": round(100 * (i + paso / pasos) / n)})
                    marcar_uso()
                elif t == "execution_error":
                    raise RuntimeError("Error en el generador: " + str(d.get("exception_message", ""))[:200])
                elif t == "executing" and d.get("node") is None:
                    break
                elif t == "execution_success":
                    break
            if parar is not None and parar.is_set():
                break
            hist = _http("GET", COMFY + f"/history/{pid}", timeout=10).get(pid, {})
            for nodo in hist.get("outputs", {}).values():
                for im in nodo.get("images", []):
                    q = urllib.parse.urlencode({"filename": im["filename"], "subfolder": im.get("subfolder", ""),
                                                "type": im.get("type", "output")})
                    with urllib.request.urlopen(COMFY + "/view?" + q, timeout=30) as resp:
                        datos_img = resp.read()
                    ruta = salida / _nombre(descripcion, len(rutas))
                    ruta.write_bytes(datos_img)
                    if formato == "fondo":
                        _recortar_fondo(ruta)
                    _guardar_ficha(ruta, texto, final, formato, estilo)
                    rutas.append(str(ruta))
                    avisar({"tipo": "lista", "ruta": str(ruta), "imagen": len(rutas), "de": n})
    finally:
        ws.cerrar()
        marcar_uso()
        if soltar_al_acabar:
            liberar()
    return {"rutas": rutas, "descripcion": final, "segundos": round(time.time() - t0, 1)}


def _guardar_ficha(ruta, pedido, descripcion, formato, estilo):
    """Junto a cada imagen, lo que se pidió (para «otra versión» y para la app)."""
    fichas = ruta.parent / ".fichas.json"
    try:
        datos = json.loads(fichas.read_text())
    except (OSError, ValueError):
        datos = {}
    datos[ruta.name] = {"pedido": pedido, "descripcion": descripcion, "formato": formato, "estilo": estilo,
                        "fecha": time.strftime("%Y-%m-%d %H:%M")}
    try:
        fichas.write_text(json.dumps(datos, ensure_ascii=False, indent=1))
    except OSError:
        pass


def ficha(ruta):
    ruta = Path(ruta)
    try:
        return json.loads((ruta.parent / ".fichas.json").read_text()).get(ruta.name, {})
    except (OSError, ValueError):
        return {}


def recientes(maximo=30):
    d = carpeta_salida()
    fotos = sorted((p for p in d.glob("*.png")), key=lambda p: p.stat().st_mtime, reverse=True)
    return [str(p) for p in fotos[:maximo]]


# ---------------------------------------------------------------- orden aurora-imagen
def _isla(*args):
    try:
        subprocess.Popen(["aurora-isla", *args], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass


def principal(argv):
    import argparse
    p = argparse.ArgumentParser(prog="aurora-imagen", description="Crea imágenes en tu PC (sin internet).")
    sub = p.add_subparsers(dest="orden")
    c = sub.add_parser("crear", help="crea imágenes a partir de una descripción")
    c.add_argument("texto")
    c.add_argument("--formato", default="cuadrada", choices=list(FORMATOS))
    c.add_argument("--estilo", default="foto")
    c.add_argument("--n", type=int, default=1)
    c.add_argument("--mejorar", action="store_true", help="Auraxia detalla la descripción antes")
    c.add_argument("--isla", action="store_true", help="enseña el progreso en la isla")
    c.add_argument("--soltar", action="store_true", help="suelta la gráfica al acabar")
    c.add_argument("--json", action="store_true")
    m = sub.add_parser("mejorar")
    m.add_argument("texto")
    m.add_argument("--estilo", default="libre")
    for o in ("estado", "liberar", "apagar", "reposo", "encender", "recientes"):
        sub.add_parser(o)
    a = p.parse_args(argv)

    if a.orden == "crear":
        def avisar(e):
            if e["tipo"] == "progreso":
                if a.isla:
                    _isla("progreso", f"Creando imagen {e['imagen']} de {e['de']}" if e["de"] > 1 else "Creando imagen",
                          str(e["porcentaje"]))
                if not a.json:
                    print(f"\r  {e['porcentaje']:3d} %", end="", flush=True)
            elif e["tipo"] == "estado" and not a.json:
                print(e["texto"])
        try:
            r = crear(a.texto, a.formato, a.estilo, a.n, a.mejorar, avisar, soltar_al_acabar=a.soltar)
        except ValueError as e:
            print(json.dumps({"error": str(e), "bloqueado": True}, ensure_ascii=False) if a.json else str(e))
            return 3
        except Exception as e:
            if a.isla:
                _isla("progreso", "fin")
            print(json.dumps({"error": str(e)}, ensure_ascii=False) if a.json else f"\n{e}")
            return 1
        if a.isla:
            _isla("progreso", "fin", "Imagen lista" if len(r["rutas"]) == 1 else f"{len(r['rutas'])} imágenes listas")
        if a.json:
            print(json.dumps(r, ensure_ascii=False))
        else:
            print(f"\r  Lista en {r['segundos']} s:")
            for x in r["rutas"]:
                print("  " + x)
        return 0
    if a.orden == "mejorar":
        print(mejorar(a.texto, a.estilo))
        return 0
    if a.orden == "estado":
        print(f"Instalado: {'sí' if instalado() else 'no'} ({DIR_COMFY})")
        print(f"Encendido: {'sí' if encendido() else 'no'}")
        print(f"Se guardan en: {carpeta_salida()}")
        return 0
    if a.orden == "liberar":
        print("Gráfica liberada" if liberar() else "El generador está apagado")
        return 0
    if a.orden == "apagar":
        apagar()
        print("Generador apagado")
        return 0
    if a.orden == "encender":
        encender()
        print("Generador encendido")
        return 0
    if a.orden == "reposo":
        print(reposo())
        return 0
    if a.orden == "recientes":
        print("\n".join(recientes()))
        return 0
    p.print_help()
    return 0


import urllib.parse  # noqa: E402  (urlencode en crear)

if __name__ == "__main__":
    sys.exit(principal(sys.argv[1:]))
