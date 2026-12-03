#!/usr/bin/env python3
"""Cursor del ratón de Aurora, inspirado en el del Mac (no es una copia):
flecha negra con borde blanco y sombra suave, mano blanca, cursor de texto fino y una
rueda de espera con los colores de la aurora (cian → violeta → magenta) que gira.

Se dibuja en SVG y se convierte a Xcursor en varios tamaños (nítido en pantallas 2K y 4K).
Necesita rsvg-convert y xcursorgen.  Uso: generar-cursores.py <carpeta de salida AuroraCursor>
"""
import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

OUT = Path(sys.argv[1])
TAMANOS = [24, 32, 36, 48, 64, 72, 96]
TMP = Path(tempfile.mkdtemp(prefix="cursores-"))

SOMBRA = ('<defs><filter id="s" x="-30%" y="-30%" width="160%" height="160%">'
          '<feDropShadow dx="0" dy="0.6" stdDeviation="0.7" flood-color="#000" flood-opacity="0.38"/>'
          '</filter></defs>')
NEGRO = 'fill="#111114" stroke="#fff" stroke-width="1.35" stroke-linejoin="round" paint-order="stroke"'
BLANCO = 'fill="#fff" stroke="#111114" stroke-width="1.05" stroke-linejoin="round"'


def svg(cuerpo):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">{SOMBRA}'
            f'<g filter="url(#s)">{cuerpo}</g></svg>')


FLECHA = f'<path {NEGRO} d="M5 2.6 V19.2 L9 15.6 L11.6 21.4 L14.3 20.2 L11.8 14.6 H17.1 Z"/>'


def flecha_con(insignia):
    return svg(FLECHA + insignia)


def rueda(cx, cy, r, grosor, giro, borde=True):
    """Anillo de la aurora (cian → violeta → magenta) con un hueco, girado «giro» grados."""
    colores = [(63, 224, 255), (139, 92, 255), (224, 64, 251)]
    n = 18
    partes = []
    if borde:
        partes.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#fff" stroke-width="{grosor + 1.6}"/>')
        partes.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#1b1b24" stroke-width="{grosor}"/>')
    for i in range(n):
        t = i / (n - 1)
        if t < 0.5:
            a, b, k = colores[0], colores[1], t * 2
        else:
            a, b, k = colores[1], colores[2], (t - 0.5) * 2
        c = tuple(round(a[j] + (b[j] - a[j]) * k) for j in range(3))
        a0 = math.radians(giro + i * 300 / n)
        a1 = math.radians(giro + (i + 1) * 300 / n + 1)
        x0, y0 = cx + r * math.cos(a0), cy + r * math.sin(a0)
        x1, y1 = cx + r * math.cos(a1), cy + r * math.sin(a1)
        op = 0.35 + 0.65 * t
        partes.append(f'<path d="M{x0:.3f} {y0:.3f} A{r} {r} 0 0 1 {x1:.3f} {y1:.3f}" fill="none" '
                      f'stroke="rgb{c}" stroke-opacity="{op:.2f}" stroke-width="{grosor}" stroke-linecap="round"/>')
    return "".join(partes)


def doble_flecha(angulo):
    d = ("M3.2 12 L7.6 7.6 V10.4 H16.4 V7.6 L20.8 12 L16.4 16.4 V13.6 H7.6 V16.4 Z")
    return svg(f'<path {NEGRO} transform="rotate({angulo} 12 12)" d="{d}"/>')


def insignia(cx, cy, contenido, fondo="#111114"):
    return (f'<circle cx="{cx}" cy="{cy}" r="4.6" fill="{fondo}" stroke="#fff" stroke-width="1.1"/>' + contenido)


DIBUJOS = {
    # nombre: (svg, punto activo x, y en unidades de 24)
    "default": (svg(FLECHA), 5, 2.6),
    "pointer": (svg(
        f'<path {BLANCO} d="M9.2 3.9 a1.45 1.45 0 0 1 2.9 0 V10.6 a1.4 1.4 0 0 1 2.8 0 V11.3 a1.4 1.4 0 0 1 2.8 0 '
        f'V12 a1.3 1.3 0 0 1 2.6 0 V16.2 c0 3 -2.2 5.3 -5.2 5.3 H12.9 c-1.9 0 -3.1 -0.8 -4.2 -2.3 L4.9 14.3 '
        f'a1.4 1.4 0 0 1 2.2 -1.7 L9.2 15.1 Z"/>'
        '<path d="M12.1 11.6 V14.6 M14.9 12 V14.6 M17.7 12.6 V14.6" stroke="#111114" stroke-width="0.8" '
        'stroke-linecap="round" fill="none"/>'), 10.6, 2.6),
    "text": (svg(f'<path {NEGRO} d="M8.6 3.2 H11 C11.4 3.2 11.8 3.4 12 3.7 C12.2 3.4 12.6 3.2 13 3.2 H15.4 V4.8 H13.2 '
                 f'C12.9 4.8 12.8 5 12.8 5.2 V18.8 C12.8 19 12.9 19.2 13.2 19.2 H15.4 V20.8 H13 C12.6 20.8 12.2 20.6 12 '
                 f'20.3 C11.8 20.6 11.4 20.8 11 20.8 H8.6 V19.2 H10.8 C11.1 19.2 11.2 19 11.2 18.8 V5.2 C11.2 5 11.1 4.8 '
                 f'10.8 4.8 H8.6 Z"/>'), 12, 12),
    "crosshair": (svg('<path d="M12 3.5 V20.5 M3.5 12 H20.5" stroke="#fff" stroke-width="3.2" stroke-linecap="round"/>'
                      '<path d="M12 3.5 V20.5 M3.5 12 H20.5" stroke="#111114" stroke-width="1.3" stroke-linecap="round"/>'),
                  12, 12),
    "move": (svg(f'<path {NEGRO} d="M12 2.6 L15.4 6 H13.1 V10.9 H18 V8.6 L21.4 12 L18 15.4 V13.1 H13.1 V18 H15.4 L12 21.4 '
                 f'L8.6 18 H10.9 V13.1 H6 V15.4 L2.6 12 L6 8.6 V10.9 H10.9 V6 H8.6 Z"/>'), 12, 12),
    "not-allowed": (svg('<circle cx="12" cy="12" r="7.4" fill="none" stroke="#fff" stroke-width="4.4"/>'
                        '<circle cx="12" cy="12" r="7.4" fill="none" stroke="#e5484d" stroke-width="2.4"/>'
                        '<path d="M6.9 6.9 L17.1 17.1" stroke="#fff" stroke-width="4.4" stroke-linecap="round"/>'
                        '<path d="M6.9 6.9 L17.1 17.1" stroke="#e5484d" stroke-width="2.4" stroke-linecap="round"/>'),
                    12, 12),
    "ew-resize": (doble_flecha(0), 12, 12),
    "ns-resize": (doble_flecha(90), 12, 12),
    "nwse-resize": (doble_flecha(45), 12, 12),
    "nesw-resize": (doble_flecha(-45), 12, 12),
    "help": (flecha_con(insignia(17.6, 17.6, '<text x="17.6" y="19.7" font-family="Inter, sans-serif" font-weight="700" '
                                  'font-size="6.2" fill="#fff" text-anchor="middle">?</text>', "#8b5cff")), 5, 2.6),
    "copy": (flecha_con(insignia(17.6, 17.6, '<path d="M17.6 15.3 V19.9 M15.3 17.6 H19.9" stroke="#fff" stroke-width="1.5" '
                                  'stroke-linecap="round"/>', "#2fb36d")), 5, 2.6),
    "alias": (flecha_con(insignia(17.6, 17.6, '<path d="M15.6 19.4 C15.6 17.2 16.9 16.2 19 16.2 M17.8 14.9 L19.3 16.2 '
                                   'L17.8 17.5" stroke="#fff" stroke-width="1.2" fill="none" stroke-linecap="round" '
                                   'stroke-linejoin="round"/>')), 5, 2.6),
}

# Animados: la rueda de espera y la flecha con la rueda pequeña
FOTOGRAMAS = 18
ANIMADOS = {
    "wait": (lambda g: svg(rueda(12, 12, 6.6, 3.1, g)), 12, 12),
    "progress": (lambda g: svg(FLECHA + rueda(17.4, 17.6, 3.5, 2.1, g)), 5, 2.6),
}

NOMBRES = {
    "default": "left_ptr arrow top_left_arrow left_arrow right_ptr",
    "pointer": "hand1 hand2 pointing_hand hand e29285e634086352946a0e7090d73106 9d800788f1b08800ae810202380a0822",
    "text": "xterm ibeam",
    "crosshair": "cross tcross cross_reverse diamond_cross cell plus",
    "move": "fleur all-scroll size_all grabbing 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f",
    "not-allowed": "forbidden circle crossed_circle no-drop dnd-no-drop X_cursor pirate 03b6e0fcb3499374a867c041f52298f0",
    "ew-resize": ("h_double_arrow sb_h_double_arrow size_hor e-resize w-resize right_side left_side col-resize "
                  "split_h 028006030e0e7ebffc7f7070c0600140 14fef782d02440884392942c11205230 "
                  "043a9f68147c53184671403ffa811cc5"),
    "ns-resize": ("v_double_arrow sb_v_double_arrow size_ver n-resize s-resize top_side bottom_side row-resize "
                  "split_v 00008160000006810000408080010102 2870a09082c103050810ffdffffe0204 "
                  "c07385c7190e701020ff7ffffd08103c"),
    "nwse-resize": "size_fdiag bd_double_arrow nw-resize se-resize top_left_corner bottom_right_corner "
                   "c7088f0f3e6c8088236ef8e1e3e70000",
    "nesw-resize": "size_bdiag fd_double_arrow ne-resize sw-resize top_right_corner bottom_left_corner "
                   "fcf1c3c7cd4491d801f1e1c78f100000",
    "help": "question_arrow whats_this left_ptr_help d9ce0ab605698f320427677b458ad60b 5c6cd98b3f3ebcb1f9c7f1c204630408",
    "copy": "dnd-copy 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8",
    "alias": "link dnd-link 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f "
             "a2a266d0498c3104214a47bd64ab0fc8",
    "wait": "watch",
    "progress": "left_ptr_watch half-busy 3ecb610c1bf2410f44200f48c40d3599 00000000000000020006000e7e9ffc3f "
                "08e8e1c95fe2fc01f976f1e063a24ccd",
}


def png(texto_svg, destino, lado):
    f = TMP / "t.svg"
    f.write_text(texto_svg)
    subprocess.run(["rsvg-convert", "-w", str(lado), "-h", str(lado), str(f), "-o", str(destino)], check=True)


def construir(nombre, lineas):
    conf = TMP / f"{nombre}.conf"
    conf.write_text("\n".join(lineas) + "\n")
    subprocess.run(["xcursorgen", str(conf), str(OUT / "cursors" / nombre)], check=True, cwd=TMP)


(OUT / "cursors").mkdir(parents=True, exist_ok=True)
for nombre, (dibujo, hx, hy) in DIBUJOS.items():
    lineas = []
    for t in TAMANOS:
        p = TMP / f"{nombre}-{t}.png"
        png(dibujo, p, t)
        lineas.append(f"{t} {round(hx * t / 24)} {round(hy * t / 24)} {p.name}")
    construir(nombre, lineas)
for nombre, (fn, hx, hy) in ANIMADOS.items():
    lineas = []
    for t in TAMANOS:
        for k in range(FOTOGRAMAS):
            p = TMP / f"{nombre}-{t}-{k:02d}.png"
            png(fn(k * 360 / FOTOGRAMAS), p, t)
            lineas.append(f"{t} {round(hx * t / 24)} {round(hy * t / 24)} {p.name} 45")
    construir(nombre, lineas)
# Muestras para la vista previa
for nombre in list(DIBUJOS) + list(ANIMADOS):
    pass
for nombre, otros in NOMBRES.items():
    for o in otros.split():
        enlace = OUT / "cursors" / o
        if enlace.is_symlink() or enlace.exists():
            enlace.unlink()
        enlace.symlink_to(nombre)
(OUT / "index.theme").write_text("[Icon Theme]\nName=Aurora\nComment=Cursor de Aurora, inspirado en el del Mac\n"
                                 "Inherits=breeze_cursors\n")
(OUT / "cursor.theme").write_text("[Icon Theme]\nInherits=AuroraCursor\n")
# vista previa (una fila con todos, a 48 px)
filas = list(DIBUJOS.items())
vista = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="96" viewBox="0 0 %d 48">' % (len(filas) * 120 + 240, len(filas) * 60 + 120),
         '<rect width="100%" height="100%" fill="#eef0f6"/>']
for i, (nombre, (dibujo, _, _)) in enumerate(filas):
    vista.append(f'<g transform="translate({i * 60 + 6},6) scale(1.5)">{dibujo[dibujo.index(">") + 1:-6]}</g>')
vista.append(f'<g transform="translate({len(filas) * 60 + 6},6) scale(1.5)">{ANIMADOS["wait"][0](30)[ANIMADOS["wait"][0](30).index(">") + 1:-6]}</g>')
vista.append(f'<g transform="translate({len(filas) * 60 + 66},6) scale(1.5)">{ANIMADOS["progress"][0](30)[ANIMADOS["progress"][0](30).index(">") + 1:-6]}</g>')
vista.append("</svg>")
(OUT / "vista-previa.svg").write_text("".join(vista))
shutil.rmtree(TMP)
print("Cursor escrito en", OUT)
