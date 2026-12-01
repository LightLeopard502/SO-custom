#!/usr/bin/env python3
"""Genera el tema de Plasma «Aurora» (solo cambia el dock; el resto usa el de serie).

Dock estilo Mac: sin recuadros. Las apps abiertas llevan un puntito debajo
(más visible en la app activa) y al pasar el ratón sale un fondo suave y redondeado.

Uso: python3 interfaz/herramientas/generar-dock.py  (escribe interfaz/plasma-tema/Aurora)
"""
import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent / "plasma-tema" / "Aurora"

L = 3       # laterales (transparentes, finos)
T = 3       # parte de arriba
B = 7       # parte de abajo: aquí va el punto
ANCHO_B = 54   # el trozo de abajo se estira al ancho del icono; el punto ocupa su centro
PUNTO = 7      # ancho del punto dentro de esos 54 (se escala igual)
M = 40      # tamaño del centro

# estado -> (opacidad del punto, color)
ESTADOS = {
    "normal":    (0.45, "ColorScheme-Text"),
    "minimized": (0.30, "ColorScheme-Text"),
    "focus":     (0.95, "ColorScheme-Text"),
    "attention": (1.0,  "ColorScheme-NeutralText"),
    "progress":  (0.0,  "ColorScheme-PositiveText"),
}
R_HOVER = 10   # radio del fondo redondeado al pasar el ratón (sobre un centro de 40)


def rect(id_, x, y, w, h, extra=""):
    return f'<rect id="{id_}" x="{x}" y="{y}" width="{w}" height="{h}" fill="#000" fill-opacity="0" {extra}/>'


def marco(pref, ox, oy, punto=None, hover=False):
    """Marco de 9 trozos casi todo transparente.
    punto=(opacidad, clase): píldora corta centrada en el trozo de abajo.
    hover: el centro es un cuadrado redondeado suave (se estira al tamaño del icono)."""
    out = []
    xs = [ox, ox + L, ox + L + M]
    ws = [L, M, L]
    ys = [oy, oy + T, oy + T + M]
    hs = [T, M, B]
    nombres = [["topleft", "top", "topright"], ["left", "center", "right"],
               ["bottomleft", "bottom", "bottomright"]]
    for fila in range(3):
        for col in range(3):
            n = nombres[fila][col]
            x, y, w, h = xs[col], ys[fila], ws[col], hs[fila]
            if n == "bottom":
                # el trozo de abajo va aparte, más ancho, para que el punto quede proporcionado
                continue
            if n == "center" and hover:
                out.append(f'<g id="{pref}-center">'
                           f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#000" fill-opacity="0"/>'
                           f'<rect class="ColorScheme-Text" x="{x}" y="{y}" width="{w}" height="{h}" '
                           f'rx="{R_HOVER}" fill="currentColor" fill-opacity="0.13"/></g>')
            else:
                out.append(rect(f"{pref}-{n}", x, y, w, h))
    bx, by = ox + 2 * L + M + 8, oy + T + M
    if punto and punto[0] > 0:
        op, clase = punto
        px = bx + (ANCHO_B - PUNTO) / 2
        out.append(f'<g id="{pref}-bottom">'
                   f'<rect x="{bx}" y="{by}" width="{ANCHO_B}" height="{B}" fill="#000" fill-opacity="0"/>'
                   f'<rect class="{clase}" x="{px}" y="{by + 2}" width="{PUNTO}" height="3.2" rx="1.6" '
                   f'fill="currentColor" fill-opacity="{op}"/></g>')
    else:
        out.append(rect(f"{pref}-bottom", bx, by, ANCHO_B, B))
    out.append(rect(f"{pref}-hint-stretch-borders", ox + 2 * L + M + 8 + ANCHO_B + 4, oy, 1, 1))
    return out


def tasks_svg():
    partes = []
    oy = 0
    for estado, punto in ESTADOS.items():
        partes += marco(estado, 0, oy, punto=punto)
        oy += 60
    partes += marco("hover", 0, oy, hover=True)
    oy += 60
    partes.append(rect("hint-stretch-borders", 0, oy, 1, 1))
    oy += 4
    alto = oy
    estilo = ('<style id="current-color-scheme" type="text/css">'
              '.ColorScheme-Text { color:#232629; } '
              '.ColorScheme-NeutralText { color:#f67400; } '
              '.ColorScheme-PositiveText { color:#27ae60; }</style>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" version="1.1" width="130" height="{alto}" '
            f'viewBox="0 0 130 {alto}">\n{estilo}\n' + "\n".join(partes) + "\n</svg>\n")


def main():
    (RAIZ / "widgets").mkdir(parents=True, exist_ok=True)
    (RAIZ / "widgets" / "tasks.svg").write_text(tasks_svg())
    meta = {
        "KPlugin": {
            "Authors": [{"Name": "SO-custom"}],
            "Description": "Aurora: dock estilo Mac (punto bajo las apps abiertas). Lo demás, como Brisa.",
            "Id": "Aurora",
            "License": "LGPL",
            "Name": "Aurora",
            "Version": "1.0",
        },
        "X-Plasma-API": "5.0",
    }
    (RAIZ / "metadata.json").write_text(json.dumps(meta, indent=4, ensure_ascii=False) + "\n")
    (RAIZ / "plasmarc").write_text(
        "[ContrastEffect]\nenabled=true\ncontrast=1.0\nsaturation=1.5\n\n"
        "[AdaptiveTransparency]\nenabled=true\n")
    print("Tema escrito en", RAIZ)


if __name__ == "__main__":
    main()
