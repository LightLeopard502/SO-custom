#!/usr/bin/env python3
"""Tarjetas de cristal de Aurora para el tema de Plasma: ventanas emergentes de la barra
(calendario, sonido, red...), widgets del escritorio y bocadillos de ayuda.

Esquinas muy redondeadas, borde fino y fondo translúcido con desenfoque (si el PC puede)
o sólido (si no). Los colores salen del esquema claro/oscuro activo, así que cambian solos.
Sin sombras: el borde fino ya separa la tarjeta del fondo y es más ligero.

Uso: generar-cristal.py <carpeta del tema Brisa (default)> <salida plasma-tema/Aurora>
"""
import gzip
import re
import sys
from pathlib import Path


# archivo -> (radio, opacidad translúcida, opacidad sólida, margen interior, opacidad translúcida en el canto)
# En los paneles y bocadillos el velo se aclara hacia el canto: ahí es donde el efecto «Vidrio de Aurora»
# de KWin dobla lo que hay detrás, como el borde de una lente.
PIEZAS = {
    "dialogs/background": (18, 0.64, 1.0, 12, 0.30),
    "widgets/background": (22, 0.62, 0.97, 14, None),
    "widgets/tooltip": (10, 0.82, 1.0, 7, 0.52),
}
NOMBRES = ["topleft", "top", "topright", "left", "center", "right", "bottomleft", "bottom", "bottomright"]


def leer(ruta):
    for r in (ruta.with_suffix(".svgz"), ruta.with_suffix(".svg")):
        if r.exists():
            datos = r.read_bytes()
            return gzip.decompress(datos).decode() if datos[:2] == b"\x1f\x8b" else datos.decode()
    return None


def sombras_de(svg):
    """Saca de un SVG de Brisa las sombras (y sus degradados) para reutilizarlas."""
    if not svg:
        return "", ""
    import xml.etree.ElementTree as ET
    SVGNS = "http://www.w3.org/2000/svg"
    ET.register_namespace("", SVGNS)
    ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")
    raiz = ET.fromstring(svg)

    def limpiar(e):
        for k in list(e.attrib):
            if "inkscape" in k or "sodipodi" in k:
                del e.attrib[k]
        for h in list(e):
            if not isinstance(h.tag, str) or "inkscape" in h.tag or "sodipodi" in h.tag:
                e.remove(h)
            else:
                limpiar(h)
        return e

    def texto(e):
        t = ET.tostring(limpiar(e), encoding="unicode")
        return t.replace(f' xmlns="{SVGNS}"', "").replace(f"ns0:", "")

    for d in raiz.iter(f"{{{SVGNS}}}defs"):
        for st in list(d.findall(f"{{{SVGNS}}}style")):
            d.remove(st)          # el estilo de colores lo pone Aurora (uno solo)
    defs = "".join(texto(d) for d in raiz.iter(f"{{{SVGNS}}}defs"))
    trozos, vistos = [], set()

    def buscar(e, transform_padre=""):
        for h in list(e):
            ident = h.get("id", "")
            if ident.startswith("shadow-") and ident not in vistos:
                vistos.add(ident)
                trozos.append(texto(h))
            else:
                buscar(h)
    buscar(raiz)
    return defs, "\n".join(trozos)


def marco(r, opacidad, margen, ox=0, oy=0, prefijo="", relleno=True, canto=None):
    """Marco de 9 trozos de un rectángulo redondeado de radio r (centro de 4x4).
    Todo son rellenos (sin trazos), para que cada trozo mida exactamente lo que debe
    y no se cuelen rayas ni cuadros al estirarlos."""
    c = 4
    x0, x1, x2 = ox, ox + r, ox + r + c
    y0, y1, y2 = oy, oy + r, oy + r + c
    fondo = (f'class="ColorScheme-Background" fill="currentColor" fill-opacity="{opacidad}"'
             if relleno else 'fill="#000"')
    # con canto de vidrio la línea de luz la pone el efecto de KWin: la del tema solo la insinúa
    borde = f'class="ColorScheme-Text" fill="currentColor" fill-opacity="{0.14 if canto is None else 0.05}"'
    p = []
    grad = ""
    if canto is not None and relleno:
        # del canto (0) al interior (1) en r píxeles, con entrada y salida suaves
        def paradas(alreves):
            q = []
            for i in range(9):
                u = i / 8
                o = canto + (opacidad - canto) * u * u * (3 - 2 * u)
                q.append((1 - u if alreves else u, o))
            return "".join(f'<stop class="ColorScheme-Background" offset="{a:.3f}" stop-color="currentColor" '
                           f'stop-opacity="{o:.3f}"/>' for a, o in sorted(q))
        us = 'gradientUnits="userSpaceOnUse"'
        for n, (a, b, cc, d) in {"top": (0, y0, 0, y1), "bottom": (0, y2 + r, 0, y2),
                                 "left": (x0, 0, x1, 0), "right": (x2 + r, 0, x2, 0)}.items():
            grad += f'<linearGradient id="v-{n}" {us} x1="{a}" y1="{b}" x2="{cc}" y2="{d}">{paradas(False)}</linearGradient>'
        for n, (cx, cy) in {"topleft": (x1, y1), "topright": (x2, y1), "bottomleft": (x1, y2), "bottomright": (x2, y2)}.items():
            grad += f'<radialGradient id="v-{n}" {us} cx="{cx}" cy="{cy}" r="{r}">{paradas(True)}</radialGradient>'
        p.append(f"<defs>{grad}</defs>")

    def tinta(nombre):
        return f'fill="url(#v-{nombre})"' if grad else fondo

    def cuarto(cx, cy, rad, sx, sy):
        """Cuarto de círculo con centro (cx,cy), hacia la esquina (sx,sy = ±1)."""
        k = 0.5523 * rad
        return (f"M{cx},{cy} L{cx + sx * rad},{cy} "
                f"C{cx + sx * rad},{cy + sy * k} {cx + sx * k},{cy + sy * rad} {cx},{cy + sy * rad} Z")

    def anillo(cx, cy, sx, sy):
        k1, k2 = 0.5523 * r, 0.5523 * (r - 1)
        ext = f"M{cx + sx * r},{cy} C{cx + sx * r},{cy + sy * k1} {cx + sx * k1},{cy + sy * r} {cx},{cy + sy * r}"
        inn = (f"L{cx},{cy + sy * (r - 1)} C{cx + sx * k2},{cy + sy * (r - 1)} "
               f"{cx + sx * (r - 1)},{cy + sy * k2} {cx + sx * (r - 1)},{cy} Z")
        return ext + " " + inn

    def g(nombre, contenido):
        p.append(f'<g id="{prefijo}{nombre}">{contenido}</g>')

    esquinas = {"topleft": (x1, y1, -1, -1), "topright": (x2, y1, 1, -1),
                "bottomleft": (x1, y2, -1, 1), "bottomright": (x2, y2, 1, 1)}
    for nombre, (cx, cy, sx, sy) in esquinas.items():
        g(nombre, f'<path {tinta(nombre)} d="{cuarto(cx, cy, r, sx, sy)}"/>'
          + (f'<path {borde} d="{anillo(cx, cy, sx, sy)}"/>' if relleno else ""))
    lados = {"top": (x1, y0, c, r, (x1, y0, c, 1)), "bottom": (x1, y2, c, r, (x1, y2 + r - 1, c, 1)),
             "left": (x0, y1, r, c, (x0, y1, 1, c)), "right": (x2, y1, r, c, (x2 + r - 1, y1, 1, c))}
    for nombre, (x, y, w, h, (bx, by, bw, bh)) in lados.items():
        g(nombre, f'<rect {tinta(nombre)} x="{x}" y="{y}" width="{w}" height="{h}"/>'
          + (f'<rect {borde} x="{bx}" y="{by}" width="{bw}" height="{bh}"/>' if relleno else ""))
    g("center", f'<rect {fondo} x="{x1}" y="{y1}" width="{c}" height="{c}"/>')
    # los lados se estiran (no se repiten en mosaico): así el borde queda limpio
    if not prefijo:
        p.append(f'<rect id="hint-stretch-borders" x="{x2 + r + 4}" y="{y0}" width="1" height="1" fill="none"/>')
        for lado, (x, y, w, h) in {"top": (x2 + r + 8, y0, 1, margen), "bottom": (x2 + r + 10, y0, 1, margen),
                                   "left": (x2 + r + 12, y0, margen, 1), "right": (x2 + r + 12, y0 + 4, margen, 1)}.items():
            p.append(f'<rect id="hint-{lado}-margin" x="{x}" y="{y}" width="{w}" height="{h}" fill="none"/>')
    return "\n".join(p)


ESTILO = ('<style id="current-color-scheme" type="text/css">'
          '.ColorScheme-Background { color:#eff0f1; } .ColorScheme-Text { color:#232629; }</style>')

def main():
  BRISA, OUT = Path(sys.argv[1]), Path(sys.argv[2])
  for archivo, (r, op_trans, op_solido, margen, canto) in PIEZAS.items():
      # Sin sombras prestadas: las de Brisa están hechas para esquinas pequeñas y aquí se notaban
      defs, sombras = "", ""
      for variante, op in (("translucent", op_trans), ("", op_solido), ("opaque", op_solido)):
          cuerpo = marco(r, op, margen, canto=canto if variante == "translucent" else None)
          if variante == "translucent":
              # máscara para el desenfoque (misma forma, sin borde)
              cuerpo += "\n" + marco(r, 1, margen, ox=0, oy=2 * r + 10, prefijo="mask-", relleno=False)
          ancho = max(2 * r + 4, 200)
          svg = (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" version="1.1" '
                 f'width="{ancho + 200}" height="{4 * r + 200}">\n{ESTILO}\n{defs}\n'
                 f'<g transform="translate(0,0)">{cuerpo}</g>\n'
                 # las sombras de Brisa están en sus propias coordenadas: se colocan a la derecha
                 f'<g transform="translate({ancho},0)">{sombras}</g>\n</svg>\n')
          destino = OUT / variante / f"{archivo}.svg" if variante else OUT / f"{archivo}.svg"
          destino.parent.mkdir(parents=True, exist_ok=True)
          destino.write_text(svg)
  print("Cristal escrito en", OUT)


if __name__ == "__main__":
    main()
