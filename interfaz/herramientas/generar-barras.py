#!/usr/bin/env python3
"""Fondo de las barras de Aurora (widgets/panel-background del tema de Plasma), como en el Mac:

- Barra de arriba (prefijo north-): una franja fina esmerilada, sin bordes ni esquinas,
  por la que se ve el fondo de pantalla (como la barra de menús de macOS).
- Dock (prefijo south-): cristal muy redondeado con un borde finísimo (como el Dock).
- Barras laterales (sin prefijo): lo mismo que el dock.

Plasma busca primero «north-»/«south-» según dónde esté la barra y, si no, el nombre sin prefijo.
Los colores salen del esquema claro/oscuro activo. Uso: generar-barras.py <salida plasma-tema/Aurora>
"""
import importlib.util
import sys
from pathlib import Path

aqui = Path(__file__).parent
spec = importlib.util.spec_from_file_location("cristal", aqui / "generar-cristal.py")
cristal = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cristal)

OUT = Path(sys.argv[1])
R_DOCK, M_DOCK = 18, 5                      # radio y margen interior del dock
# opacidad del fondo: con desenfoque / sin desenfoque. Plasma usa la versión «opaque» cuando no
# detecta efectos (pasa en Wayland anidado y en algunas máquinas virtuales), así que también es
# translúcida: las barras siempre dejan ver el fondo de pantalla, como en el Mac.
OP_BARRA = (0.12, 0.40)          # «más cristal» (4-dic): antes 0,30 / 0,55
OP_DOCK = (0.30, 0.42)


def hints(prefijo, x, y, arriba, abajo, izq, der):
    p = []
    for lado, v, dx in (("top", arriba, 0), ("bottom", abajo, 2), ("left", izq, 4), ("right", der, 6)):
        if lado in ("top", "bottom"):
            p.append(f'<rect id="{prefijo}hint-{lado}-margin" x="{x + dx}" y="{y}" width="1" height="{v}" fill="none"/>')
        else:
            p.append(f'<rect id="{prefijo}hint-{lado}-margin" x="{x + dx}" y="{y}" width="{v}" height="1" fill="none"/>')
    return "\n".join(p)


def franja(prefijo, oy, opacidad, relleno=True):
    """Barra de arriba: 9 trozos rectos. Solo el centro tiene color; bordes de 1 px invisibles."""
    f = (f'class="ColorScheme-Background" fill="currentColor" fill-opacity="{opacidad}"' if relleno else 'fill="#000"')
    n = 'fill="#000" fill-opacity="0"' if relleno else 'fill="#000"'
    t = []
    piezas = {"topleft": (0, 0, 1, 1), "top": (1, 0, 4, 1), "topright": (5, 0, 1, 1),
              "left": (0, 1, 1, 4), "right": (5, 1, 1, 4),
              "bottomleft": (0, 5, 1, 1), "bottom": (1, 5, 4, 1), "bottomright": (5, 5, 1, 1)}
    for nombre, (x, y, w, h) in piezas.items():
        # los bordes llevan el mismo relleno que el centro para que no haya ni una raya
        t.append(f'<rect id="{prefijo}{nombre}" x="{x}" y="{oy + y}" width="{w}" height="{h}" {f}/>')
    t.append(f'<rect id="{prefijo}center" x="1" y="{oy + 1}" width="4" height="4" {f}/>')
    if relleno:
        t.append(f'<rect id="{prefijo}hint-stretch-borders" x="8" y="{oy}" width="1" height="1" fill="none"/>')
    return "\n".join(t)


ESTILO = cristal.ESTILO
for variante, i in (("translucent", 0), ("", 1), ("opaque", 1)):
    partes = []
    # barra de arriba
    partes.append(franja("north-", 0, OP_BARRA[i]))
    partes.append(hints("north-", 20, 0, 1, 1, 8, 8))
    # dock y barras laterales: cristal redondeado
    for pre, oy in (("south-", 20), ("", 80), ("west-", 140), ("east-", 200)):
        partes.append(cristal.marco(R_DOCK, OP_DOCK[i], M_DOCK, ox=0, oy=oy, prefijo=pre or "x-")
                      .replace('id="x-', 'id="'))
        partes.append(f'<rect id="{pre}hint-stretch-borders" x="{2 * R_DOCK + 30}" y="{oy}" width="1" height="1" fill="none"/>')
        partes.append(hints(pre, 2 * R_DOCK + 34, oy, M_DOCK, M_DOCK, M_DOCK + 2, M_DOCK + 2))
    # márgenes de las barras gruesas (el dock): pequeños, para que los iconos se vean grandes
    partes.append('<rect id="thick-center" x="300" y="0" width="4" height="4" fill="none"/>')
    partes.append(hints("thick-", 310, 0, M_DOCK, M_DOCK, M_DOCK, M_DOCK))
    if variante == "translucent":
        # máscaras para el desenfoque (misma forma)
        partes.append(franja("mask-north-", 300, 1, relleno=False))
        for pre, oy in (("south-", 320), ("", 380), ("west-", 440), ("east-", 500)):
            partes.append(cristal.marco(R_DOCK, 1, M_DOCK, ox=0, oy=oy, prefijo="mask-" + pre, relleno=False))
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" version="1.1" width="400" height="600">\n{ESTILO}\n'
           + "\n".join(partes) + "\n</svg>\n")
    destino = (OUT / variante if variante else OUT) / "widgets" / "panel-background.svg"
    destino.parent.mkdir(parents=True, exist_ok=True)
    destino.write_text(svg)
print("Barras escritas en", OUT)
