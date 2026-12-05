#!/usr/bin/env python3
"""Entrena el detector de «Auraxia» (se ejecuta en GitHub Actions: .github/workflows/entrenar-oyente.yml).

Nadie ha grabado miles de veces «Auraxia», así que se fabrica la voz:
  1. Voces sintéticas en español (Piper: España, México, Argentina; varias personas, velocidades y tonos)
     dicen «Auraxia», «Oye Auraxia», «Auraxia, ...». Dos voces se guardan aparte para el examen final.
  2. Se «ensucian» como en una habitación real: eco de habitaciones reales, ruido, música, otra gente
     hablando, micro malo, volumen alto y bajo.
  3. Ejemplos de lo que NO es «Auraxia»: miles de frases en español, palabras parecidas (aurora, Asia,
     galaxia, ataraxia, Alexa...), «Aura» cortado a medias, gente real hablando (FLEURS) y ~2000 horas
     de audio variado ya convertido en huellas (openWakeWord, ACAV100M).
  4. Se entrena una red muy pequeña (≈ 200 000 números) que mira 1,28 s de huellas y se exporta a ONNX.
  5. Examen: cuántas veces la oye con voces que no ha visto nunca (con y sin ruido) y cuántas veces
     salta sin querer por hora de audio; y si Whisper confirma bien la palabra.
Resultado: modelos/auraxia.onnx + modelos/auraxia.json (umbrales Baja/Normal/Alta y notas del examen).

  python3 entrenar.py --trabajo /mnt/oyente --salida ../modelos [--rapido]
"""
import argparse
import io
import json
import math
import os
import random
import re
import sys
import tarfile
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy import signal

DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(DIR.parent))
import rasgos  # noqa: E402

TASA = 16000
LARGO = 32000           # 2 s por ejemplo: las 16 huellas que mira el modelo + contexto
SEMILLA = 1234

# ----------------------------------------------------------------------------- voces (Piper)
VOCES_ES = [
    "es/es_ES/davefx/medium/es_ES-davefx-medium",
    "es/es_ES/sharvard/medium/es_ES-sharvard-medium",
    "es/es_ES/carlfm/x_low/es_ES-carlfm-x_low",
    "es/es_ES/mls_10246/low/es_ES-mls_10246-low",
    "es/es_ES/mls_9972/low/es_ES-mls_9972-low",
    "es/es_MX/ald/medium/es_MX-ald-medium",
]
VOCES_EXAMEN = [            # nunca se usan para entrenar: sirven para ver cómo va con voces nuevas
    "es/es_AR/daniela/high/es_AR-daniela-high",
    "es/es_MX/claude/high/es_MX-claude-high",
]
VOCES_OTRAS = [             # más timbres distintos (leen una escritura que suena igual)
    ("it/it_IT/paola/medium/it_IT-paola-medium", "Auracsia"),
    ("it/it_IT/riccardo/x_low/it_IT-riccardo-x_low", "Auracsia"),
    ("pt/pt_BR/faber/medium/pt_BR-faber-medium", "Auracsia"),
    ("ca/ca_ES/upc_ona/medium/ca_ES-upc_ona-medium", "Auracsia"),
    ("en/en_US/libritts_r/medium/en_US-libritts_r-medium", "Ow-RAHK-sya"),
]

POSITIVOS = ["Auraxia", "Auraxia.", "¡Auraxia!", "Auraxia,", "Auraxia?", "Oye Auraxia", "Oye, Auraxia.",
             "Eh, Auraxia", "Hey Auraxia", "Venga, Auraxia", "Hola Auraxia", "Auraxia...", "Auraxia, porfa",
             "Oye Auraxia,", "A ver, Auraxia."]
PARECIDAS = ["aurora", "Aurora", "Asia", "audacia", "autopsia", "Aurelia", "eutanasia", "anorexia", "ataraxia",
             "galaxia", "taxi", "praxis", "Alexa", "auxilio", "ahora sí", "aura", "la aura", "amnesia", "asfixia",
             "dislexia", "ortodoxia", "paradoja", "Raquel", "Arancha", "auricular", "aurícula", "Laura", "Laura sí",
             "Maura", "aura mía", "Taxi ya", "Ana", "Alicia", "Leticia", "Patricia", "Galicia", "caricia",
             "justicia", "noticia", "avaricia", "malicia", "Mauricio", "Asturias", "Austria", "Australia",
             "aurífera", "ahora ya", "a la caja", "auxiliar", "Aurelio", "Oye Alexa", "Oye Siri", "Ok Google",
             "Oye Laura", "Oye Aurora", "Hey Siri", "Ey, Raquel", "oye, a ver", "galaxias", "Axia", "Rasia",
             "Aurax", "aguas", "ahí va", "araña", "anémonas", "ahorra", "ahorrar", "agrandar", "alarma"]
CORTADAS = ["Aura", "Aurac", "Aurax", "Au", "Aura-", "Oye Aura"]

FRASES = """Abre Spotify y pon algo de música tranquila.
Mañana tengo examen de redes a primera hora.
¿Has visto dónde dejé las llaves del coche?
Voy a preparar la cena, ¿te apetece pasta?
El servidor se ha caído otra vez esta mañana.
Sube el volumen, que no se oye nada.
Hoy hace muchísimo calor en Madrid.
¿Me pasas el enlace de la reunión?
Necesito instalar Docker en el portátil nuevo.
Esta canción me encanta, ponla otra vez.
Tengo que llamar al cliente antes de las cinco.
La página web carga muy lento desde el móvil.
Vamos a comprar pan y leche al supermercado.
¿Qué tal te fue el partido del domingo?
He terminado el proyecto, ahora solo falta revisarlo.
Apaga la luz del salón cuando salgas.
El jueves hay clase de sistemas operativos.
Me he comprado unos auriculares nuevos.
Pon el temporizador a diez minutos.
No encuentro el archivo que me mandaste ayer.
La automatización funciona perfectamente con el nuevo flujo.
Escribe un correo a recursos humanos.
Quiero aprender a programar en Python este verano.
El tráfico en la autovía está fatal hoy.
¿Cuánto cuesta el dominio para la web del restaurante?
Mi madre me ha llamado tres veces.
Esta tarde juego con los amigos online.
Hay que actualizar el sistema antes de reiniciar.
El perro está ladrando a los vecinos.
Cierra la ventana, que entra frío.
¿Quedamos a las ocho en la plaza?
La reunión se ha movido al viernes por la tarde.
Me duele un poco la cabeza.
Guarda el documento antes de cerrar.
El vídeo de YouTube tiene muy buena calidad.
Estoy viendo una serie nueva en Netflix.
Hoy cenamos pizza con los primos.
La factura de la luz ha subido mucho.
Necesito un cable más largo para el monitor.
El ordenador va más rápido con la memoria nueva.
Ahora no puedo hablar, te llamo luego.
Ayer llovió toda la noche.
El concierto empieza a las nueve y media.
¿Puedes repetir lo último que has dicho?
La aurora boreal se ve desde Noruega.
Asia es el continente más grande del mundo.
La galaxia de Andrómeda está muy lejos.
Hay que tener audacia para emprender.
Laura y Raquel vienen a cenar el sábado.
Mauricio trabaja en una empresa de Austria.
Dame un segundo que miro el calendario.
Venga, vamos, que llegamos tarde.
Oye, ¿tú sabes cómo se configura el router?
Bueno, pues nada, ya hablamos mañana.
Vale, perfecto, muchas gracias por todo.
Pues la verdad es que no lo sé.
A ver, déjame pensar un momento.
Siguiente canción, por favor.
Baja el brillo de la pantalla.
Abre el explorador de archivos.
¿Qué hora es en Nueva York?
El partido de fútbol empieza ya.
Me apetece un café con leche.
La clase de inglés ha sido muy aburrida.
Hay que hacer copia de seguridad de la base de datos.
El cliente quiere una web con tienda online.
Me han aprobado el presupuesto del proyecto.
Pásame la sal, por favor.
Qué bien huele esa tortilla de patatas.
Este fin de semana vamos a la playa.
El gato se ha subido al armario otra vez.
Estoy cansadísimo, me voy a dormir.
Mañana madrugo para ir al gimnasio.
La impresora no tiene tinta.
Hay que renovar el certificado del servidor.
El portátil se calienta demasiado.
¿Dónde has comprado esa camiseta?
Me encanta el olor de la lluvia.
La nueva versión de la aplicación tiene errores.
""".strip().splitlines()
PALABRAS = ("casa perro coche ordenador música ventana mesa silla trabajo clase examen servidor web cliente "
            "proyecto empresa correo teléfono móvil pantalla teclado ratón carpeta archivo canción película serie "
            "calle ciudad pueblo amigo familia madre padre hermano comida cena desayuno café agua leche pan tarde "
            "noche mañana lunes martes viernes sábado domingo verano invierno lluvia sol frío calor rápido lento "
            "grande pequeño bonito feo nuevo viejo abrir cerrar subir bajar poner quitar buscar mirar escuchar "
            "hablar escribir leer jugar dormir comer beber andar correr llamar enviar guardar borrar instalar "
            "actualizar reiniciar apagar encender volumen brillo red wifi bluetooth auriculares altavoz batería "
            "aurora asia ahora aura laura raquel taxi galaxia praxis alexa").split()


def frases_negativas(n, rng):
    salida = list(FRASES) + PARECIDAS
    while len(salida) < n:
        k = rng.integers(2, 9)
        salida.append(" ".join(rng.choice(PALABRAS, k)).capitalize() + rng.choice([".", "?", "!", ",", ""]))
    return salida[:n]


# ----------------------------------------------------------------------------- utilidades de audio
def a16k(x, sr):
    if sr == TASA:
        return x.astype(np.float32)
    g = math.gcd(int(sr), TASA)
    return signal.resample_poly(x.astype(np.float32), TASA // g, int(sr) // g).astype(np.float32)


def recortar(x, umbral=0.02):
    """quita el silencio de los bordes (deja 30 ms)"""
    if len(x) == 0:
        return x
    env = np.abs(x) / (np.abs(x).max() + 1e-9)
    idx = np.where(env > umbral)[0]
    if len(idx) == 0:
        return x[:0]
    a, b = max(0, idx[0] - 480), min(len(x), idx[-1] + 480)
    return x[a:b]


def ruido_color(n, rng):
    alfa = rng.choice([0.0, 1.0, 2.0, 0.5])
    f = np.fft.rfftfreq(n)
    f[0] = f[1] if len(f) > 1 else 1
    esp = (rng.standard_normal(len(f)) + 1j * rng.standard_normal(len(f))) / (f ** (alfa / 2))
    r = np.fft.irfft(esp, n)
    return (r / (np.abs(r).max() + 1e-9)).astype(np.float32)


def musica(n, rng):
    t = np.arange(n) / TASA
    x = np.zeros(n, np.float32)
    tempo = rng.uniform(0.25, 0.6)
    for _ in range(rng.integers(2, 5)):
        f0 = 110 * 2 ** (rng.integers(0, 24) / 12)
        tono = sum(np.sin(2 * np.pi * f0 * h * t) / h for h in range(1, 5))
        env = (np.sin(2 * np.pi * t / tempo + rng.uniform(0, 6)) > 0).astype(np.float32)
        env = signal.lfilter([1], [1, -0.995], env) * 0.005
        x += (tono * env).astype(np.float32)
    golpes = np.zeros(n, np.float32)
    golpes[(np.arange(0, n, int(tempo * TASA))).astype(int)] = 1
    x += signal.lfilter([1], [1, -0.97], golpes) * rng.standard_normal(n).astype(np.float32) * 0.3
    return x / (np.abs(x).max() + 1e-9)


def rir_sintetica(rng):
    t60 = rng.uniform(0.15, 0.8)
    n = int(t60 * TASA)
    t = np.arange(n) / TASA
    h = rng.standard_normal(n) * np.exp(-6.9 * t / t60)
    h[0] = 1.0
    return (h / np.abs(h).max()).astype(np.float32)


class Ensuciar:
    def __init__(self, rirs, fondos, rng):
        self.rirs, self.fondos, self.rng = rirs, fondos, rng

    def fondo(self, n):
        rng = self.rng
        p = rng.random()
        if p < 0.35 and self.fondos:
            partes = []
            for _ in range(rng.integers(1, 4)):
                f = self.fondos[rng.integers(len(self.fondos))]
                if len(f) < n:
                    f = np.tile(f, n // max(1, len(f)) + 1)
                i = rng.integers(0, len(f) - n + 1)
                partes.append(f[i:i + n])
            x = np.sum(partes, axis=0)
        elif p < 0.55:
            x = musica(n, rng)
        else:
            x = ruido_color(n, rng)
        return (x / (np.std(x) + 1e-9)).astype(np.float32)

    def __call__(self, x, sucio=0.85):
        rng = self.rng
        x = x.astype(np.float32)
        if rng.random() < 0.5:
            h = self.rirs[rng.integers(len(self.rirs))] if (self.rirs and rng.random() < 0.7) else rir_sintetica(rng)
            y = signal.fftconvolve(x, h)[:len(x)]
            x = (y / (np.abs(y).max() + 1e-9) * (np.abs(x).max() + 1e-9)).astype(np.float32)
        if rng.random() < 0.35:
            lo, hi = rng.uniform(80, 400), rng.uniform(3200, 7600)
            b, a = signal.butter(2, [lo / 8000, hi / 8000], "band")
            x = signal.lfilter(b, a, x).astype(np.float32)
        voz = np.std(x) + 1e-9
        if rng.random() < sucio:
            snr = rng.uniform(0, 30)
            x = x + self.fondo(len(x)) * voz / (10 ** (snr / 20))
        else:
            x = x + ruido_color(len(x), rng) * voz * 10 ** (-rng.uniform(40, 60) / 20)
        nivel = 10 ** (rng.uniform(-32, -4) / 20) * 32767      # pico entre muy bajo y casi saturado
        x = x / (np.abs(x).max() + 1e-9) * nivel
        if rng.random() < 0.05:
            x = np.clip(x * rng.uniform(1.5, 4), -32767, 32767)
        return np.clip(x, -32767, 32767).astype(np.float32)


def variar(x, rng):
    """otra persona: velocidad y tono (remuestreo) ± y pequeño estiramiento"""
    f = rng.uniform(0.86, 1.16)
    up = 100
    down = int(round(100 * f))
    return signal.resample_poly(x, up, down).astype(np.float32)


# ----------------------------------------------------------------------------- Piper
def descargar(repo, nombre, destino, tipo="model"):
    from huggingface_hub import hf_hub_download
    return Path(hf_hub_download(repo_id=repo, filename=nombre, repo_type=tipo, local_dir=str(destino)))


def cargar_voz(ruta_base, trabajo):
    from piper import PiperVoice
    local = trabajo / "voces" / (ruta_base + ".onnx")
    if local.exists():
        return PiperVoice.load(str(local))
    onnx = descargar("rhasspy/piper-voices", ruta_base + ".onnx", trabajo / "voces")
    descargar("rhasspy/piper-voices", ruta_base + ".onnx.json", trabajo / "voces")
    return PiperVoice.load(str(onnx))


def sintetizar(voz, texto, rng, hablante=None):
    from piper import SynthesisConfig
    cfg = SynthesisConfig(speaker_id=hablante, length_scale=float(rng.uniform(0.78, 1.35)),
                          noise_scale=float(rng.uniform(0.35, 1.0)), noise_w_scale=float(rng.uniform(0.4, 1.2)))
    trozos = list(voz.synthesize(texto, syn_config=cfg))
    if not trozos:
        return np.zeros(0, np.float32)
    x = np.concatenate([t.audio_int16_array for t in trozos]).astype(np.float32)
    return a16k(x, voz.config.sample_rate)


def generar(voces, textos, por_hablante, rng, max_hablantes=None, trabajo=None, nombre=""):
    """[(audio 16 kHz float, texto, voz)]"""
    salida = []
    for base, sustituto in voces:
        try:
            voz = cargar_voz(base, trabajo)
        except Exception as e:
            print(f"  (sin voz {base}: {e})", flush=True)
            continue
        n_h = max(1, voz.config.num_speakers)
        hablantes = list(range(n_h)) if n_h > 1 else [None]
        if max_hablantes and len(hablantes) > max_hablantes:
            hablantes = list(rng.choice(hablantes, max_hablantes, replace=False))
        t0 = time.time()
        cuantos = 0
        for h in hablantes:
            n = max(2, por_hablante // len(hablantes)) if n_h > 1 and max_hablantes else por_hablante
            for _ in range(n):
                t = textos[rng.integers(len(textos))]
                if sustituto:
                    t = t.replace("Auraxia", sustituto)
                x = recortar(sintetizar(voz, t, rng, None if h is None else int(h)))
                if len(x) > 1600:
                    salida.append((x, t, base))
                    cuantos += 1
        print(f"  {nombre} {base.split('/')[-1]}: {cuantos} clips en {time.time() - t0:.0f} s", flush=True)
    return salida


def espeak(textos, n, rng, sustituto=None):
    """voces de espeak-ng (muy distintas a Piper): para que «voz rara» no sea pista de nada"""
    import shutil
    import subprocess
    import soundfile as sf
    if not shutil.which("espeak-ng"):
        print("  (sin espeak-ng)", flush=True)
        return []
    voces = ["es", "es-419"]
    variantes = ["", "+m1", "+m2", "+m3", "+m4", "+m5", "+m6", "+m7", "+f1", "+f2", "+f3", "+f4", "+f5",
                 "+klatt", "+klatt2", "+croak", "+whisper", "+Andy", "+Annie", "+Denis", "+Gene", "+Jacky",
                 "+Lee", "+Mario", "+Michael", "+Mr serious", "+Storm", "+Tweaky", "+Diogo", "+Henrique"]
    salida = []
    for _ in range(n):
        t = textos[rng.integers(len(textos))]
        if sustituto:
            t = t.replace("Auraxia", sustituto)
        v = rng.choice(voces) + rng.choice(variantes)
        r = subprocess.run(["espeak-ng", "-v", v, "-s", str(int(rng.uniform(120, 200))), "-p", str(int(rng.uniform(20, 80))),
                            "--stdout", t], capture_output=True)
        if r.returncode or not r.stdout:
            continue
        x, sr = sf.read(io.BytesIO(r.stdout), dtype="float32")
        x = recortar(a16k(x * 20000, sr))
        if len(x) > 1600:
            salida.append((x, t, "espeak-" + v))
    print(f"  espeak {'sí' if sustituto is not None else 'no'}: {len(salida)} clips", flush=True)
    return salida


# ----------------------------------------------------------------------------- datos reales
def fleurs(trabajo, idioma, partes, maximo):
    """gente real leyendo frases (Google FLEURS, CC-BY)"""
    import soundfile as sf
    clips = []
    for parte in partes:
        try:
            tar = descargar("google/fleurs", f"data/{idioma}/audio/{parte}.tar.gz", trabajo / "fleurs", "dataset")
        except Exception as e:
            print(f"  (sin FLEURS {idioma}/{parte}: {e})", flush=True)
            continue
        with tarfile.open(tar) as t:
            for m in t:
                if not m.name.endswith(".wav"):
                    continue
                x, sr = sf.read(io.BytesIO(t.extractfile(m).read()), dtype="float32")
                if x.ndim > 1:
                    x = x.mean(1)
                clips.append(a16k(x * 32767, sr))
                if len(clips) >= maximo:
                    break
        print(f"  FLEURS {idioma}/{parte}: {len(clips)} clips", flush=True)
    return clips


def rirs_reales(trabajo):
    import soundfile as sf
    from huggingface_hub import snapshot_download
    try:
        d = Path(snapshot_download("davidscripka/MIT_environmental_impulse_responses", repo_type="dataset",
                                   local_dir=str(trabajo / "rir")))
    except Exception as e:
        print(f"  (sin ecos reales: {e})", flush=True)
        return []
    salida = []
    for f in sorted(d.rglob("*.wav")):
        x, sr = sf.read(str(f), dtype="float32")
        if x.ndim > 1:
            x = x[:, 0]
        salida.append(a16k(x, sr)[:TASA])
    print(f"  ecos de habitaciones reales: {len(salida)}", flush=True)
    return salida


def acav(trabajo, n_entreno, rng):
    """huellas ya calculadas de ~2000 h de audio variado (openWakeWord, para negativos)"""
    from huggingface_hub import HfApi
    repo = "davidscripka/openwakeword_features"
    try:
        nombres = HfApi().list_repo_files(repo, repo_type="dataset")
    except Exception as e:
        print(f"  (sin huellas ACAV: {e})", flush=True)
        return None, None
    print("  archivos:", nombres, flush=True)
    entreno = next((n for n in nombres if "ACAV100M" in n and n.endswith(".npy")), None)
    valid = next((n for n in nombres if "validation" in n.lower() and n.endswith(".npy")), None)
    X = V = None
    if entreno and n_entreno:
        ruta = descargar(repo, entreno, trabajo / "acav", "dataset")
        # las 2000 h enteras (17 GB) se leen del disco a trozos: muchísimos más «no» distintos que una muestra
        X = np.load(ruta, mmap_mode="r")
        print(f"  ACAV: {X.shape} {X.dtype}", flush=True)
    if valid:
        V = np.load(descargar(repo, valid, trabajo / "acav", "dataset")).astype(np.float32)
        print(f"  ACAV validación: {V.shape}", flush=True)
    return X, V


# ----------------------------------------------------------------------------- ejemplos → huellas
_R = None


def _rasgos():
    global _R
    if _R is None:
        _R = rasgos.Rasgos(hilos=1)
    return _R


def _colocar(args):
    """palabra que TERMINA justo antes del final de 2 s (con lo que se dijera antes) → 16 huellas"""
    x, antes, fondo_len, semilla, sucio = args
    rirs, fondos = ENTORNO
    rng = np.random.default_rng(semilla)
    sucia = Ensuciar(rirs, fondos, rng)
    clip = np.zeros(LARGO, np.float32)
    fin = LARGO - int(rng.uniform(0.04, 0.30) * TASA)
    x = x[-fin:]
    clip[fin - len(x):fin] = x
    hasta = fin - len(x) - int(rng.uniform(0.05, 0.4) * TASA)
    if antes is not None and hasta > 1600:
        a = antes[-hasta:] * (np.std(x) / (np.std(antes) + 1e-9)) * rng.uniform(0.5, 1.2)
        clip[hasta - len(a):hasta] += a
    clip = sucia(clip, sucio)
    return _rasgos().huellas(clip.astype(np.int16))[-rasgos.VENTANA:].astype(np.float16)


def _todas(args):
    """audio largo → todas sus ventanas de 16 huellas (cada `paso` × 80 ms)"""
    x, semilla, paso, sucio = args
    rirs, fondos = ENTORNO
    rng = np.random.default_rng(semilla)
    # igual que a los positivos: otra persona (tono y velocidad). Si solo se hiciera a «Auraxia»,
    # el modelo aprendería «voz con el tono cambiado = Auraxia» (pasó en el 1.er entrenamiento)
    if sucio is not None and rng.random() < 0.7:
        x = variar(x, rng)
    if len(x) < LARGO:
        x = np.concatenate([np.zeros(LARGO - len(x), np.float32), x])
    x = Ensuciar(rirs, fondos, rng)(x, sucio) if sucio is not None else x
    h = _rasgos().huellas(x.astype(np.int16))
    v = [h[i:i + rasgos.VENTANA] for i in range(0, len(h) - rasgos.VENTANA + 1, paso)]
    return np.stack(v).astype(np.float16) if v else np.zeros((0, rasgos.VENTANA, 96), np.float16)


ENTORNO = ([], [])       # ecos y fondos: los procesos hijos los heredan (fork), no viajan en cada tarea


def juntar(partes):
    partes = [p for p in partes if len(p)]
    return np.concatenate(partes) if partes else np.zeros((0, rasgos.VENTANA, 96), np.float16)


def apilar(lista):
    return np.stack(lista) if lista else np.zeros((0, rasgos.VENTANA, 96), np.float16)


def en_paralelo(fn, tareas, hilos):
    import multiprocessing as mp
    with ProcessPoolExecutor(hilos, mp_context=mp.get_context("fork")) as p:
        return list(p.map(fn, tareas, chunksize=16))


# ----------------------------------------------------------------------------- modelo
def red():
    import torch.nn as nn
    return nn.Sequential(nn.Flatten(), nn.Dropout(0.1), nn.Linear(rasgos.VENTANA * 96, 128), nn.LayerNorm(128), nn.ReLU(),
                         nn.Dropout(0.3), nn.Linear(128, 128), nn.LayerNorm(128), nn.ReLU(), nn.Dropout(0.3), nn.Linear(128, 1))


def entrenar_red(P, grupos, pasos, rng, log, validar=None):
    """P: positivos (n,16,96). grupos: {nombre: (array, peso_en_el_lote)}"""
    import torch
    torch.manual_seed(SEMILLA)
    m = red()
    opt = torch.optim.AdamW(m.parameters(), lr=1e-3, weight_decay=1e-2)
    sched = torch.optim.lr_scheduler.OneCycleLR(opt, max_lr=2e-3, total_steps=pasos)
    lote_p, lote_n = 192, 832
    nombres = list(grupos)
    pesos = np.array([grupos[k][1] for k in nombres], float)
    pesos /= pesos.sum()
    duros = {k: None for k in nombres}
    mejor = None           # índices que más se equivocan (se repasan más)
    bce = torch.nn.BCEWithLogitsLoss(reduction="none")
    for paso in range(pasos):
        ip = rng.integers(0, len(P), lote_p)
        xs, ys, ws = [P[ip]], [np.ones(lote_p)], [np.ones(lote_p)]
        cuantos = rng.multinomial(lote_n, pesos)
        for k, c in zip(nombres, cuantos):
            if c == 0:
                continue
            A = grupos[k][0]
            if duros[k] is not None and len(duros[k]) and paso > pasos * 0.4:
                mitad = c // 2
                idx = np.concatenate([rng.choice(duros[k], mitad), rng.integers(0, len(A), c - mitad)])
            else:
                idx = rng.integers(0, len(A), c)
            xs.append(np.asarray(A[np.sort(idx)], np.float16))
            ys.append(np.zeros(c))
            # saltar sin querer molesta más que no oírla una vez: los negativos pesan más al final
            ws.append(np.full(c, 1.0 + 99.0 * min(1.0, paso / (pasos * 0.7)) ** 2))
        x = torch.from_numpy(np.concatenate(xs).astype(np.float32))
        y = torch.from_numpy(np.concatenate(ys).astype(np.float32))
        w = torch.from_numpy(np.concatenate(ws).astype(np.float32))
        perdida = (bce(m(x).squeeze(1), y) * w).mean()
        opt.zero_grad()
        perdida.backward()
        opt.step()
        sched.step()
        if paso % 500 == 0 or paso == pasos - 1:
            log(f"  paso {paso}/{pasos} pérdida {perdida.item():.4f}")
        if paso and paso % 2000 == 0:
            m.eval()
            for k in nombres:
                A = grupos[k][0]
                sub = np.sort(rng.choice(len(A), 300_000, replace=False)) if len(A) > 600_000 else np.arange(len(A))
                s = notas(m, A[sub] if len(sub) < len(A) else A)
                duros[k] = sub[np.argsort(-s)[:max(200, len(sub) // 50)]]
            # se guarda la mejor versión: la que menos salta con audio que no ha visto (validación)
            if validar is not None and paso >= pasos * 0.4:
                fp, oye = validar(m)
                log(f"    validación: {fp:.1f} saltos/h, oye {oye:.1%}")
                if oye >= 0.85 and (mejor is None or fp < mejor[0]):
                    mejor = (fp, {n: t.detach().clone() for n, t in m.state_dict().items()})
            m.train()
    if mejor is not None:
        log(f"  mejor versión: {mejor[0]:.1f} saltos/h en validación")
        m.load_state_dict(mejor[1])
    m.eval()
    return m


def notas(m, X, lote=8192):
    import torch
    salida = []
    with torch.no_grad():
        for i in range(0, len(X), lote):
            salida.append(torch.sigmoid(m(torch.from_numpy(np.asarray(X[i:i + lote], np.float32)))).squeeze(1).numpy())
    return np.concatenate(salida) if salida else np.zeros(0)


def saltos_por_hora(s, umbral, horas, espera=20):
    """veces que saltaría (no cuenta otra vez hasta 1,6 s después)"""
    n, ultimo = 0, -10 ** 9
    for i in np.where(s >= umbral)[0]:
        if i - ultimo > espera:
            n += 1
            ultimo = i
    return n / max(horas, 1e-6)


# ----------------------------------------------------------------------------- examen con Whisper
def examen_whisper(clips_si, clips_no, log):
    try:
        from faster_whisper import WhisperModel
    except Exception as e:
        log(f"  (sin faster-whisper: {e})")
        return {}
    pista = "Auraxia, abre Spotify. Oye Auraxia. Auraxia, sube el volumen."
    res = {}
    for nombre in ("base", "small"):
        try:
            w = WhisperModel(nombre, device="cpu", compute_type="int8", cpu_threads=4)
        except Exception as e:
            log(f"  (sin Whisper {nombre}: {e})")
            continue

        def oye(c):
            t0 = time.time()
            trozos, _ = w.transcribe(c / 32768.0, language="es", beam_size=1, initial_prompt=pista,
                                     condition_on_previous_text=False, without_timestamps=True)
            texto = " ".join(t.text for t in trozos)
            return bool(rasgos.CLAVE.search(texto)), time.time() - t0, texto
        si = [oye(c) for c in clips_si]
        no = [oye(c) for c in clips_no]
        res[nombre] = {"confirma_positivos": float(np.mean([a for a, _, _ in si])) if si else None,
                       "rechaza_falsos": float(1 - np.mean([a for a, _, _ in no])) if no else None,
                       "segundos_por_clip": float(np.mean([t for _, t, _ in si + no])) if si or no else None,
                       "ejemplos_positivos": [t for _, _, t in si[:12]], "ejemplos_falsos": [t for _, _, t in no[:12]]}
        log(f"  Whisper {nombre}: {json.dumps({k: v for k, v in res[nombre].items() if not k.startswith('ejemplos')})}")
    return res


# ----------------------------------------------------------------------------- principal
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--trabajo", default="/tmp/oyente")
    ap.add_argument("--salida", default=str(DIR.parent / "modelos"))
    ap.add_argument("--rapido", action="store_true", help="prueba corta (pocos datos)")
    ap.add_argument("--hilos", type=int, default=os.cpu_count() or 2)
    a = ap.parse_args()
    trabajo, salida = Path(a.trabajo), Path(a.salida)
    trabajo.mkdir(parents=True, exist_ok=True)
    salida.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(SEMILLA)
    random.seed(SEMILLA)
    k = 0.08 if a.rapido else 1.0
    registro = []

    def log(t):
        print(t, flush=True)
        registro.append(t)

    t_ini = time.time()
    log("1/6 Voces sintéticas…")
    pos = generar([(v, None) for v in VOCES_ES], POSITIVOS, int(900 * k), rng, trabajo=trabajo, nombre="sí")
    pos += generar(VOCES_OTRAS, POSITIVOS, int(250 * k), rng, max_hablantes=None if a.rapido else 120,
                   trabajo=trabajo, nombre="sí")
    examen_pos = generar([(v, None) for v in VOCES_EXAMEN], POSITIVOS, int(250 * k), rng, trabajo=trabajo, nombre="examen")
    textos_no = frases_negativas(int(2500 * k) + 200, rng)
    neg = generar([(v, None) for v in VOCES_ES], textos_no, int(700 * k), rng, trabajo=trabajo, nombre="no")
    neg += generar(VOCES_OTRAS[-1:], textos_no[:300] + ["Hello, how are you today?", "Turn the music up please.",
                                                       "What time is it?", "Hey, can you hear me?"],
                   int(400 * k), rng, max_hablantes=None if a.rapido else 200, trabajo=trabajo, nombre="no-en")
    parec = generar([(v, None) for v in VOCES_ES], PARECIDAS, int(450 * k), rng, trabajo=trabajo, nombre="parecidas")
    cortas = generar([(v, None) for v in VOCES_ES], CORTADAS, int(150 * k), rng, trabajo=trabajo, nombre="cortadas")
    pos += espeak(POSITIVOS, int(1500 * k), rng, sustituto="Auraxia")
    neg += espeak(textos_no, int(3000 * k), rng)
    parec += espeak(PARECIDAS, int(1200 * k), rng)
    examen_espeak = espeak(FRASES, int(300 * k) + 20, np.random.default_rng(99))
    examen_parec = generar([(v, None) for v in VOCES_EXAMEN], PARECIDAS, int(120 * k), rng, trabajo=trabajo, nombre="examen-parecidas")

    log("2/6 Audio real (eco de habitaciones y gente hablando)…")
    rirs = rirs_reales(trabajo)
    habla = fleurs(trabajo, "es_419", ["train"], int(2500 * k) + 50)
    habla_examen = fleurs(trabajo, "es_419", ["test"], int(900 * k) + 20)
    fondos = [h for h in habla[: len(habla) // 3]] + [x for x, _, _ in neg[:200]]
    X_acav, V_acav = acav(trabajo, int(600_000 * k), rng) if not a.rapido else (None, None)

    log("3/6 Huellas de los ejemplos…")
    global ENTORNO
    ENTORNO = (rirs, fondos)
    semilla = iter(range(10 ** 6, 10 ** 7))
    antes_pool = [x for x, _, _ in neg] + habla[:500]

    def tareas_colocar(clips, veces, sucio=0.85):
        t = []
        for _ in range(veces):
            for x, _, _ in clips:
                antes = antes_pool[rng.integers(len(antes_pool))] if rng.random() < 0.4 else None
                t.append((variar(x, rng) if rng.random() < 0.8 else x, antes, 0, next(semilla), sucio))
        return t

    P = apilar(en_paralelo(_colocar, tareas_colocar(pos, 4), a.hilos))
    log(f"  positivos: {len(P)}")
    N_parec = apilar(en_paralelo(_colocar, tareas_colocar(parec, 3), a.hilos))
    N_cort = apilar(en_paralelo(_colocar, tareas_colocar(cortas, 3), a.hilos))
    N_tts = juntar(en_paralelo(_todas, [(x, next(semilla), 2, 0.7) for x, _, _ in neg], a.hilos))
    N_real = juntar(en_paralelo(_todas, [(x, next(semilla), 3, 0.5) for x in habla], a.hilos))
    N_ruido = juntar(en_paralelo(_todas, [(Ensuciar(rirs, fondos, rng).fondo(LARGO * 3) * 3000, next(semilla), 4, None) for _ in range(int(1500 * k) + 20)], a.hilos))
    grupos = {"parecidas": (N_parec, 0.17), "cortadas": (N_cort, 0.05), "frases": (N_tts, 0.22),
              "gente real": (N_real, 0.2), "ruido y música": (N_ruido, 0.08)}
    if X_acav is not None:
        grupos["2000 h de audio"] = (X_acav, 0.4)
    grupos = {g: v for g, v in grupos.items() if len(v[0])}
    for g, (A, _) in grupos.items():
        log(f"  negativos «{g}»: {len(A)}")

    # el audio en bruto ya no hace falta: se libera antes de entrenar (menos memoria)
    import gc
    antes_pool = [antes_pool[i] for i in rng.choice(len(antes_pool), min(3000, len(antes_pool)), replace=False)]
    del pos, neg, parec, cortas, habla
    gc.collect()

    validar = None
    if V_acav is not None:
        Vv = V_acav if V_acav.ndim == 3 else np.lib.stride_tricks.sliding_window_view(V_acav, (rasgos.VENTANA, 96))[:, 0]
        horas_v = len(Vv) * 0.08 / 3600
        P_val = P[rng.choice(len(P), min(4000, len(P)), replace=False)]

        def validar(mod):
            return saltos_por_hora(notas(mod, Vv), 0.5, horas_v), float((notas(mod, P_val) >= 0.5).mean())

    log("4/6 Entrenando…")
    m = entrenar_red(P, grupos, int(50000 * (0.05 if a.rapido else 1)), rng, log, validar)

    log("5/6 Examen…")
    E_lim = np.stack(en_paralelo(_colocar, [(x, None, 0, next(semilla), 0.0) for x, _, _ in examen_pos], a.hilos))
    E_ruido = np.stack(en_paralelo(_colocar, [(x, antes_pool[rng.integers(len(antes_pool))], 0, next(semilla), 0.9)
                                              for x, _, _ in examen_pos for _ in range(2)], a.hilos))
    E_parec = np.stack(en_paralelo(_colocar, [(x, None, 0, next(semilla), 0.3) for x, _, _ in examen_parec], a.hilos))
    # horas de audio que no ha visto: gente real (en directo, ventana a ventana) + validación de openWakeWord
    corrido = [en_paralelo(_todas, [(x, next(semilla), 1, 0.3) for x in habla_examen], a.hilos)]
    s_real = np.concatenate([notas(m, v) for v in corrido[0]]) if habla_examen else np.zeros(0)
    horas_real = len(s_real) * 0.08 / 3600
    s_val, horas_val = np.zeros(0), 0.0
    if V_acav is not None:
        Vv = V_acav if V_acav.ndim == 3 else np.lib.stride_tricks.sliding_window_view(V_acav, (rasgos.VENTANA, 96))[:, 0]
        s_val = notas(m, Vv)
        horas_val = len(s_val) * 0.08 / 3600
    s_esp = np.concatenate([notas(m, v) for v in en_paralelo(_todas, [(x, next(semilla), 1, 0.3) for x, _, _ in examen_espeak], a.hilos)]) if examen_espeak else np.zeros(0)
    horas_esp = len(s_esp) * 0.08 / 3600
    pl, pr, pp = notas(m, E_lim), notas(m, E_ruido), notas(m, E_parec)
    tabla = []
    for u in [0.3, 0.5, 0.7, 0.8, 0.9, 0.95, 0.98, 0.99, 0.995]:
        tabla.append({"umbral": u, "oye_limpio": float((pl >= u).mean()), "oye_con_ruido": float((pr >= u).mean()),
                      "salta_con_parecidas": float((pp >= u).mean()),
                      "saltos_hora_gente": saltos_por_hora(s_real, u, horas_real) if horas_real else None,
                      "saltos_hora_audio_variado": saltos_por_hora(s_val, u, horas_val) if horas_val else None,
                      "saltos_hora_voz_robotica": saltos_por_hora(s_esp, u, horas_esp) if horas_esp else None})
        log("  " + json.dumps(tabla[-1]))

    def fp(u):
        vals = [saltos_por_hora(s, u, h) for s, h in ((s_real, horas_real), (s_val, horas_val), (s_esp, horas_esp)) if h]
        return max(vals) if vals else 0.0

    def mejor(limite):
        candidatos = [u for u in list(np.arange(0.2, 0.99, 0.01)) + [0.99, 0.993, 0.996, 0.998] if fp(u) <= limite]
        return float(min(candidatos)) if candidatos else 0.998
    # Normal: como mucho ~1 salto cada 2 h de charla (Whisper descarta luego casi todos)
    umbrales = {"baja": mejor(0.1), "normal": mejor(0.5), "alta": mejor(2.0)}
    if not (horas_real or horas_val):
        umbrales = {"baja": 0.8, "normal": 0.6, "alta": 0.4}
    log(f"  umbrales: {umbrales}")

    # Whisper: ¿confirma la palabra en los positivos y descarta los saltos falsos?
    clips_si, clips_no = [], []
    for x, _, _ in examen_pos[:: max(1, len(examen_pos) // 60)]:
        c = np.zeros(LARGO, np.float32)
        x = x[-(LARGO - 1600):]
        c[-len(x) - 1600:-1600] = x
        clips_si.append(Ensuciar(rirs, fondos, rng)(c, 0.6))
    for x, _, _ in examen_parec[:: max(1, len(examen_parec) // 40)]:
        c = np.zeros(LARGO, np.float32)
        x = x[-(LARGO - 1600):]
        c[-len(x) - 1600:-1600] = x
        clips_no.append(Ensuciar(rirs, fondos, rng)(c, 0.6))
    whisper = examen_whisper(clips_si, clips_no, log)

    log("6/6 Guardando…")
    import torch
    ruta = salida / "auraxia.onnx"
    torch.onnx.export(m, torch.zeros(1, rasgos.VENTANA, 96), str(ruta), input_names=["huellas"],
                      output_names=["logit"], opset_version=13, dynamic_axes={"huellas": {0: "n"}, "logit": {0: "n"}},
                      dynamo=False)
    # la red da «logit»: se le añade la sigmoide dentro del ONNX para que dé 0-1
    import onnx
    from onnx import helper
    g = onnx.load(str(ruta))
    g.graph.node.append(helper.make_node("Sigmoid", ["logit"], ["nota"]))
    g.graph.output.pop()
    g.graph.output.append(helper.make_tensor_value_info("nota", onnx.TensorProto.FLOAT, ["n", 1]))
    onnx.checker.check_model(g)
    onnx.save(g, str(ruta))
    info = {"palabra": "Auraxia", "umbrales": umbrales, "tabla": tabla, "whisper": whisper,
            "datos": {"positivos": int(len(P)), **{k: int(len(v[0])) for k, v in grupos.items()},
                      "horas_examen_gente": horas_real, "horas_examen_audio_variado": horas_val,
                      "voces_examen": VOCES_EXAMEN},
            "minutos": round((time.time() - t_ini) / 60, 1), "rapido": a.rapido,
            "creado": time.strftime("%Y-%m-%d %H:%M")}
    (salida / "auraxia.json").write_text(json.dumps(info, indent=1, ensure_ascii=False))
    (salida / "auraxia-registro.txt").write_text("\n".join(registro))
    log(f"Listo en {info['minutos']} min → {ruta}")


if __name__ == "__main__":
    main()
