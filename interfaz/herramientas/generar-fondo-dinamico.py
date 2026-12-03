#!/usr/bin/env python3
"""Genera el fondo dinámico de Aurora: un paisaje propio (montañas y lago) en 8 momentos del día.

    python3 generar-fondo-dinamico.py [carpeta_salida] [ancho] [alto]

Por defecto escribe interfaz/fondos/dinamico/<momento>.jpg a 3840x2160.
Todo es procedural (numpy + Pillow), sin fotos de nadie: siempre sale el mismo paisaje (semilla fija).
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SEMILLA = 2026

# hora de referencia -> (cielo arriba, medio, horizonte, color del sol, sol x, sol y (0=horizonte, 1=arriba),
#                         luz (0..1), estrellas (0..1), aurora (0..1), nubes (color, opacidad))
MOMENTOS = {
    "1-madrugada": dict(arriba="#04071a", medio="#0b1433", horizonte="#1f2c55", sol="#9fb4ff", sx=0.18, sy=-0.4,
                        luz=0.10, estrellas=0.85, aurora=0.55, nube="#2a3566", nube_a=0.25),
    "2-amanecer":  dict(arriba="#24346b", medio="#b97294", horizonte="#ffbf86", sol="#ffd6a0", sx=0.24, sy=0.02,
                        luz=0.55, estrellas=0.08, aurora=0.0, nube="#ffb2a0", nube_a=0.55),
    "3-manana":    dict(arriba="#3b7ad6", medio="#86b9ef", horizonte="#d9ecfb", sol="#fff6e0", sx=0.30, sy=0.42,
                        luz=0.92, estrellas=0.0, aurora=0.0, nube="#ffffff", nube_a=0.55),
    "4-mediodia":  dict(arriba="#2a6fd6", medio="#69a9f2", horizonte="#c4e3ff", sol="#ffffff", sx=0.54, sy=0.82,
                        luz=1.0, estrellas=0.0, aurora=0.0, nube="#ffffff", nube_a=0.6),
    "5-tarde":     dict(arriba="#3a6cc4", medio="#93b4e3", horizonte="#f5dcb4", sol="#fff0cc", sx=0.70, sy=0.36,
                        luz=0.85, estrellas=0.0, aurora=0.0, nube="#fff3e0", nube_a=0.5),
    "6-atardecer": dict(arriba="#2a2c6c", medio="#c4567d", horizonte="#ffa35a", sol="#ffcf7a", sx=0.77, sy=0.03,
                        luz=0.5, estrellas=0.05, aurora=0.0, nube="#ff8a7a", nube_a=0.6),
    "7-anochecer": dict(arriba="#0a0f36", medio="#382c6c", horizonte="#86508c", sol="#d08aff", sx=0.86, sy=-0.15,
                        luz=0.22, estrellas=0.45, aurora=0.35, nube="#4a3a7a", nube_a=0.35),
    "8-noche":     dict(arriba="#02040e", medio="#071029", horizonte="#13224d", sol="#a0b8ff", sx=0.5, sy=-0.8,
                        luz=0.06, estrellas=1.0, aurora=1.0, nube="#1a2550", nube_a=0.2),
}


def hexa(c):
    c = c.lstrip("#")
    return np.array([int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)], dtype=np.float32)


def mezcla(a, b, t):
    t = np.clip(t, 0, 1)
    return a * (1 - t) + b * t


def ruido2d(rng, ancho, alto, escalas=(4, 8, 16, 32, 64), pesos=None, estirar=1.0):
    """Ruido fractal suave (cuadrículas aleatorias ampliadas y sumadas). Devuelve 0..1."""
    pesos = pesos or [1 / (i + 1) ** 1.1 for i in range(len(escalas))]
    total = np.zeros((alto, ancho), np.float32)
    for e, p in zip(escalas, pesos):
        gx = max(2, int(e * estirar)); gy = max(2, int(e * alto / ancho))
        g = (rng.random((gy, gx)) * 255).astype(np.uint8)
        total += np.asarray(Image.fromarray(g).resize((ancho, alto), Image.BICUBIC), np.float32) / 255 * p
    total -= total.min(); total /= max(total.max(), 1e-6)
    return total


def cresta(rng, ancho, octavas=7, rugosidad=0.55):
    """Perfil de montaña 1D (0..1), fractal."""
    y = np.zeros(ancho, np.float32)
    amp = 1.0
    for o in range(octavas):
        n = 2 + 2 ** (o + 1)
        puntos = rng.random(n + 1).astype(np.float32)
        x = np.linspace(0, n, ancho, endpoint=False)
        i = x.astype(int); f = x - i
        f = (1 - np.cos(f * math.pi)) / 2
        y += (puntos[i] * (1 - f) + puntos[i + 1] * f) * amp
        amp *= rugosidad
    y -= y.min(); y /= y.max()
    return y


def picos(rng, ancho, octavas=8, rugosidad=0.5):
    """Perfil de cordillera con picos marcados (ruido «ridged»), 0..1."""
    y = np.zeros(ancho, np.float32)
    amp = 1.0
    for o in range(octavas):
        n = 3 + 2 ** (o + 1)
        puntos = rng.random(n + 1).astype(np.float32)
        x = np.linspace(0, n, ancho, endpoint=False)
        i = x.astype(int); f = x - i
        f = f * f * (3 - 2 * f)
        v = puntos[i] * (1 - f) + puntos[i + 1] * f
        v = (1 - np.abs(v * 2 - 1)) ** 2
        y += v * amp
        amp *= rugosidad
    y -= y.min(); y /= y.max()
    return y


def generar(momento, p, W, H):
    rng = np.random.default_rng(SEMILLA)          # el paisaje es el mismo en todos los momentos
    rng_cielo = np.random.default_rng(SEMILLA + 7)
    yy = np.linspace(0, 1, H, dtype=np.float32)[:, None]
    xx = np.linspace(0, 1, W, dtype=np.float32)[None, :]
    hz = 0.64                                       # línea del horizonte (agua)

    arriba, medio, horiz, sol = hexa(p["arriba"]), hexa(p["medio"]), hexa(p["horizonte"]), hexa(p["sol"])
    luz = p["luz"]

    # ---------------- cielo
    t = np.clip(yy / hz, 0, 1)
    cielo = np.where(t[..., None] < 0.55,
                     mezcla(arriba, medio, (t / 0.55)[..., None] ** 1.2),
                     mezcla(medio, horiz, np.clip((t - 0.55) / 0.45, 0, 1)[..., None] ** 0.9))
    cielo = np.broadcast_to(cielo, (H, W, 3)).copy()
    # resplandor del sol
    sx, sy = p["sx"], hz - p["sy"] * hz * 0.9
    d = np.sqrt(((xx - sx) * W / H) ** 2 + (yy - sy) ** 2)
    halo = np.exp(-d * 3.2) * (0.55 if p["sy"] > -0.3 else 0.12) + np.exp(-d * 14) * 0.5
    halo_h = np.exp(-np.abs(yy - hz) * 9) * np.exp(-np.abs(xx - sx) * 2.2) * (0.5 if 0.0 <= p["sy"] < 0.15 else 0.12)
    cielo += (halo + halo_h)[..., None] * sol * (0.9 if p["sy"] > -0.3 else 0.35)
    if p["sy"] > -0.05:                             # disco del sol
        disco = np.clip(1 - (d - 0.018) / 0.004, 0, 1)
        cielo = mezcla(cielo, np.minimum(sol * 1.15, 1), disco[..., None])

    # estrellas
    if p["estrellas"] > 0:
        n = int(W * H / 2600)
        ex = rng_cielo.integers(0, W, n); ey = rng_cielo.integers(0, int(H * hz), n)
        br = rng_cielo.random(n) ** 3
        capa = np.zeros((H, W), np.float32)
        capa[ey, ex] = br
        grandes = br > 0.6
        for dx, dy in ((1, 0), (0, 1), (-1, 0), (0, -1)):
            capa[np.clip(ey[grandes] + dy, 0, H - 1), np.clip(ex[grandes] + dx, 0, W - 1)] += br[grandes] * 0.35
        capa = np.asarray(Image.fromarray((np.clip(capa, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6)), np.float32) / 255 * 1.8
        capa *= np.clip(1 - yy / hz, 0, 1) ** 0.5 * p["estrellas"]
        cielo += capa[..., None] * np.array([0.92, 0.95, 1.0], np.float32)

    # aurora boreal (cortinas cian -> violeta -> magenta)
    if p["aurora"] > 0:
        ra = np.random.default_rng(SEMILLA + 3)
        aur = np.zeros((H, W, 3), np.float32)
        rayos = ruido2d(ra, W, 4, escalas=(40, 90, 200, 420), estirar=1.0)[1:2, :]  # textura de rayos vertical
        for k, (base, amp, ancho_c, col_b, col_a, fuerza) in enumerate([
                (0.36, 0.07, 0.20, "#3fe0ff", "#8b5cff", 1.0),
                (0.26, 0.05, 0.16, "#5cffc8", "#3fb8ff", 0.65),
                (0.44, 0.04, 0.14, "#7f6bff", "#e040fb", 0.55)]):
            fase = ra.random() * 6.28
            curva = (base + amp * np.sin(xx * 5.1 + fase) + amp * 0.6 * np.sin(xx * 11.3 + fase * 2)
                     + amp * 0.3 * np.sin(xx * 23.0 + fase * 3)) * hz
            dist = (curva - yy) / (ancho_c * hz)     # >0 por encima del borde de abajo
            perfil = np.where(dist > 0, np.exp(-np.maximum(dist, 0) * 2.6), np.exp(np.minimum(dist, 0) * 26))
            perfil *= (0.55 + 0.45 * rayos) * (0.6 + 0.4 * np.sin(xx * 3.0 + fase) ** 2)
            color = mezcla(hexa(col_b), hexa(col_a), np.clip(dist, 0, 1)[..., None] ** 0.8)
            aur += perfil[..., None] * color * fuerza
        cielo += aur * 0.85 * p["aurora"]

    # nubes finas
    nubes = ruido2d(rng_cielo, W, H, escalas=(3, 6, 12, 24, 48, 96), estirar=1.0)
    nubes = np.clip((nubes - 0.55) * 3.2, 0, 1) * np.clip(1 - np.abs(yy - hz * 0.5) / (hz * 0.42), 0, 1) ** 1.5
    cielo = mezcla(cielo, hexa(p["nube"]) * (0.75 + 0.25 * luz) + halo[..., None] * sol * 0.3, (nubes * p["nube_a"])[..., None])

    img = cielo
    # ---------------- montañas (de lejos a cerca)
    capas = [
        dict(base=0.53, alto=0.17, rug=0.5, oct=9, color="#5a6ca4", bruma=0.42),
        dict(base=0.575, alto=0.12, rug=0.52, oct=8, color="#34447a", bruma=0.26),
        dict(base=0.615, alto=0.06, rug=0.5, oct=7, color="#1c2650", bruma=0.12),
    ]
    xs = np.linspace(0, 1, W, dtype=np.float32)
    textura = ruido2d(np.random.default_rng(SEMILLA + 21), W, H, escalas=(8, 24, 64, 160, 400), estirar=1.0)
    # canales verticales (barrancos por donde baja la nieve)
    # salen en abanico desde la cumbre principal, siguiendo la caída de la montaña
    rc = np.random.default_rng(SEMILLA + 22)
    angulo = np.arctan2((xx - 0.36) * W / H, np.maximum(yy - 0.20, 0.02))
    canales = np.zeros((H, W), np.float32)
    for k, peso in ((40, 0.6), (95, 0.3), (210, 0.15)):
        tabla = rc.random(k + 2).astype(np.float32)
        a = (angulo / np.pi + 0.5) * k
        i = np.clip(a.astype(int), 0, k); f = a - i; f = f * f * (3 - 2 * f)
        canales += (tabla[i] * (1 - f) + tabla[i + 1] * f) * peso
    canales = canales / 1.05 * (0.75 + 0.25 * textura) + 0.12 * textura
    for i, c in enumerate(capas):
        perfil = c["base"] - picos(rng, W, c["oct"], c["rug"]) * c["alto"]
        if i == 0:   # dos cumbres principales: la grande a la izquierda del centro y otra a la derecha
            perfil -= 0.13 * np.exp(-((xs - 0.36) / 0.085) ** 2) + 0.07 * np.exp(-((xs - 0.79) / 0.06) ** 2)
        mascara = np.clip((yy - perfil[None, :]) * H + 0.5, 0, 1)
        base = hexa(c["color"]) * (0.22 + 0.78 * luz)
        # caras al sol más claras, caras a la sombra más oscuras (según la pendiente y la textura)
        ventana = max(9, W // 60)
        pend = np.gradient(np.convolve(perfil, np.ones(ventana) / ventana, mode="same")) * W
        hacia_sol = np.clip(-pend * np.sign(sx - xs) * 0.5, -1, 1)
        prof = np.clip((yy - perfil[None, :]) / 0.10, 0, 1)
        cerca_cresta = np.exp(-(yy - perfil[None, :]) / 0.035)
        sombreado = 1 + (hacia_sol[None, :] * 0.22 * cerca_cresta + (textura - 0.5) * 0.26 + (canales - 0.5) * 0.10 * cerca_cresta) * (0.3 + 0.7 * luz)
        col = base * sombreado[..., None]
        # bruma: lo lejano y lo bajo se funde con el horizonte
        col = mezcla(col, horiz * (0.35 + 0.65 * luz), (c["bruma"] * (0.55 + 0.45 * prof))[..., None])
        if i == 0:   # nieve en lo alto, con borde irregular
            linea = 0.40 + (textura - 0.5) * 0.04 + (canales - 0.5) * 0.06
            nieve = np.clip((linea - yy) / 0.01, 0, 1) * np.clip(0.75 + hacia_sol[None, :] * 0.35 * cerca_cresta, 0.45, 1)
            nieve *= np.clip(0.55 + (canales - 0.35) * 1.4, 0, 1)
            blanco = np.array([0.95, 0.96, 1.0], np.float32) * (0.25 + 0.75 * luz) + sol * 0.10 * luz
            if -0.2 < p["sy"] < 0.15:   # arrebol: la nieve se tiñe con el sol bajo
                blanco = mezcla(blanco, sol * 0.95, 0.35)
            col = mezcla(col, blanco, (nieve * 0.9)[..., None])
        img = mezcla(img, col, mascara[..., None])

    # orilla cercana con bosque (siluetas de pinos)
    orilla = 0.635 - cresta(rng, W, 6, 0.5) * 0.018
    lienzo = Image.new("L", (W, H), 0)
    dib = ImageDraw.Draw(lienzo)
    pts = [(x, int(orilla[x] * H)) for x in range(0, W, 4)] + [(W, int(hz * H) + 2), (0, int(hz * H) + 2)]
    dib.polygon(pts, fill=255)
    rp = np.random.default_rng(SEMILLA + 11)
    x = 0
    while x < W:
        # más bosque a los lados que en el centro (se ve el lago y la cumbre)
        centro = abs(x / W - 0.45)
        densidad = 0.25 + 1.6 * centro
        h = H * (0.012 + 0.05 * rp.random() ** 2) * (0.5 + centro * 1.4)
        w = h * (0.32 + 0.1 * rp.random())
        yb = orilla[min(int(x), W - 1)] * H
        for k in range(4):              # pino de 4 pisos
            ya = yb - h * (k / 4) - h * 0.12
            wa = w * (1 - k / 4.6)
            dib.polygon([(x - wa / 2, ya), (x + wa / 2, ya), (x, ya - h * 0.42)], fill=255)
        dib.rectangle([x - w * 0.05, yb - h * 0.15, x + w * 0.05, yb + 2], fill=255)
        x += w * (0.55 + rp.random() * 1.5) / densidad
    bosque = np.asarray(lienzo.filter(ImageFilter.GaussianBlur(0.7)), np.float32)[..., None] / 255
    col_bosque = hexa("#0d1530") * (0.35 + 0.65 * luz) + horiz * 0.05
    img = mezcla(img, col_bosque, bosque)

    # ---------------- lago (reflejo)
    yh = int(hz * H)
    alto_lago = H - yh
    reflejo = img[max(0, yh - alto_lago):yh][::-1].copy()
    if reflejo.shape[0] < alto_lago:
        reflejo = np.concatenate([reflejo, np.repeat(reflejo[-1:], alto_lago - reflejo.shape[0], 0)], 0)
    # ondas: cada fila se desplaza un poco a los lados, más cerca = más
    rr = np.random.default_rng(SEMILLA + 5)
    filas = np.arange(alto_lago)
    desp = (np.sin(filas * 0.9 + rr.random() * 6) * 3 + np.sin(filas * 0.23) * 5) * (filas / alto_lago + 0.15) * (W / 3840)
    for f in range(alto_lago):
        reflejo[f] = np.roll(reflejo[f], int(desp[f]), axis=0)
    ref_img = Image.fromarray((np.clip(reflejo, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.2 * W / 3840))
    reflejo = np.asarray(ref_img, np.float32) / 255
    agua = hexa("#0a1638") * (0.4 + 0.6 * luz) + horiz * 0.12
    prof = (filas / alto_lago)[:, None, None]
    lago = mezcla(reflejo * 0.82, agua, 0.25 + prof * 0.55)
    # estela de luz del sol / la aurora sobre el agua
    if p["sy"] > -0.3 or p["aurora"] > 0:
        # destellos en líneas horizontales finas (olas pequeñas)
        g = (rr.random((alto_lago // 2, 36)) * 255).astype(np.uint8)
        ondas = np.asarray(Image.fromarray(g).resize((W, alto_lago), Image.BICUBIC), np.float32) / 255
        lineas = np.clip((ondas - 0.68) * 4, 0, 1)
        if p["sy"] > -0.3:
            camino = np.exp(-np.abs(np.linspace(0, 1, W)[None, :] - sx) * (9 + prof[..., 0] * 4))
            lago += (lineas * camino)[..., None] * sol * 0.45 * (1 - prof * 0.4)
        if p["aurora"] > 0:
            lago += (lineas * 0.10 * p["aurora"])[..., None] * hexa("#3fe0ff") * (1 - prof)
    # línea brillante de la orilla
    img[yh:] = lago
    img[yh - 1:yh + 1] = mezcla(img[yh - 1:yh + 1], horiz, 0.25)

    # viñeta muy suave y grano fino (evita bandas en los degradados)
    vin = 1 - 0.18 * (((xx - 0.5) * 1.2) ** 2 + ((yy - 0.45) * 1.1) ** 2)
    img *= vin[..., None]
    img += (np.random.default_rng(1).random((H, W, 1)).astype(np.float32) - 0.5) / 255 * 1.5
    return Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))


def main():
    raiz = Path(__file__).resolve().parent.parent
    salida = Path(sys.argv[1]) if len(sys.argv) > 1 else raiz / "fondos/dinamico"
    W = int(sys.argv[2]) if len(sys.argv) > 2 else 3840
    H = int(sys.argv[3]) if len(sys.argv) > 3 else 2160
    solo = sys.argv[4:] or list(MOMENTOS)
    salida.mkdir(parents=True, exist_ok=True)
    for m in solo:
        im = generar(m, MOMENTOS[m], W, H)
        im.save(salida / f"{m}.jpg", quality=92, optimize=True, progressive=True)
        print("hecho", m)


if __name__ == "__main__":
    main()
