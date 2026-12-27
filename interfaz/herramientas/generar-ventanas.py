#!/usr/bin/env python3
"""Genera los bordes de ventana estilo Mac (Aurorae) de Aurora: claro y oscuro.
Uso: python3 generar-ventanas.py <carpeta-destino>
Crea <destino>/AuroraClaro y <destino>/AuroraOscuro."""
import json, math, sys
from pathlib import Path

P = 56      # margen para la sombra
R = 11      # radio de las esquinas de arriba
S = P + R   # tamaño de las esquinas
E = 10      # tamaño de los trozos que se estiran

TEMAS = {
    "AuroraOscuro": dict(nombre="Aurora oscuro", act="#1b1a31", inact="#16152a", txt="#efeffb", txtin="#8a8aa8",
                         linea="rgba", la="#ffffff", lo=0.09, sombra=0.62, gris="#45445e"),
    "AuroraClaro": dict(nombre="Aurora claro", act="#ecebf6", inact="#f4f3fa", txt="#16152b", txtin="#8f8fa8",
                        linea="rgba", la="#1e145a", lo=0.13, sombra=0.44, gris="#cfcfda"),
}


# Hasta dónde llega la sombra por arriba, por los lados y por abajo (la luz viene de arriba).
# La ventana en uso queda levantada; las demás, casi apoyadas en el fondo.
ACTIVA, INACTIVA = (28, 42, 56), (11, 17, 25)


def luz(u):
    """Caída suave de la sombra: 1 en el centro, 0 en el borde (campana, sin corte)."""
    return max(0.0, (math.exp(-(u / 0.5) ** 2) - math.exp(-4)) / (1 - math.exp(-4)))


def paradas(alfa, desde=0.0, al_reves=False, n=12):
    out = []
    for i in range(n + 1):
        t = i / n
        a = alfa * luz(desde + (1 - desde) * (1 - t if al_reves else t))
        out.append(f'<stop offset="{t:.3f}" stop-color="#050616" stop-opacity="{a:.4f}"/>')
    return "".join(out)


def decoracion(c):
    partes = []
    def g(pref, color, alfa, lo, alcance):
        arriba, lado, abajo = alcance
        # esquina: la misma caída, estirada para casar con los dos lados que une
        def esquina(id_, cx, cy, ry):
            return (f'<radialGradient id="{id_}" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="1" '
                    f'gradientTransform="translate({cx} {cy}) scale({lado + R} {ry + R})">{paradas(alfa)}</radialGradient>')
        def recta(id_, x1, y1, x2, y2, largo, al_reves):
            return (f'<linearGradient id="{id_}" gradientUnits="userSpaceOnUse" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'
                    f'{paradas(alfa, R / (largo + R), al_reves)}</linearGradient>')
        out = []
        def tile(nombre, w, h, cuerpo, defs=""):
            out.append(f'<g id="{pref}{nombre}"><defs>{defs}</defs>'
                       f'<rect x="0" y="0" width="{w}" height="{h}" fill="#000" fill-opacity="0"/>{cuerpo}</g>')
        lin = f'fill="{c["la"]}" fill-opacity="{lo}"'
        k = pref.replace("-", "")
        # esquinas de arriba (redondeadas)
        tile("topleft", S, S,
             f'<rect width="{S}" height="{S}" fill="url(#{k}tl)"/>'
             f'<path d="M{P} {S} A{R} {R} 0 0 1 {S} {P} L{S} {S} Z" fill="{color}"/>'
             f'<path d="M{P} {S} A{R} {R} 0 0 1 {S} {P} L{S} {P+1} A{R-1} {R-1} 0 0 0 {P+1} {S} Z" {lin}/>',
             esquina(f"{k}tl", S, S, arriba))
        tile("topright", S, S,
             f'<rect width="{S}" height="{S}" fill="url(#{k}tr)"/>'
             f'<path d="M{R} {S} A{R} {R} 0 0 0 0 {P} L0 {S} Z" fill="{color}"/>'
             f'<path d="M{R} {S} A{R} {R} 0 0 0 0 {P} L0 {P+1} A{R-1} {R-1} 0 0 1 {R-1} {S} Z" {lin}/>',
             esquina(f"{k}tr", 0, S, arriba))
        tile("top", E, S,
             f'<rect width="{E}" height="{P}" fill="url(#{k}t)"/><rect y="{P}" width="{E}" height="{R}" fill="{color}"/>'
             f'<rect y="{P}" width="{E}" height="1" {lin}/>',
             recta(f"{k}t", 0, P - arriba, 0, P, arriba, True))
        tile("left", S, E,
             f'<rect width="{P}" height="{E}" fill="url(#{k}l)"/><rect x="{P}" width="{R}" height="{E}" fill="{color}"/>'
             f'<rect x="{P}" width="1" height="{E}" {lin}/>',
             recta(f"{k}l", P - lado, 0, P, 0, lado, True))
        tile("right", S, E,
             f'<rect x="{R}" width="{P}" height="{E}" fill="url(#{k}r)"/><rect width="{R}" height="{E}" fill="{color}"/>'
             f'<rect x="{R-1}" width="1" height="{E}" {lin}/>',
             recta(f"{k}r", R, 0, R + lado, 0, lado, False))
        tile("center", E, E, f'<rect width="{E}" height="{E}" fill="{color}"/>')
        # abajo (esquinas rectas, la sombra más marcada, como en Mac)
        tile("bottom", E, S,
             f'<rect y="{R}" width="{E}" height="{P}" fill="url(#{k}b)"/><rect width="{E}" height="{R}" fill="{color}"/>'
             f'<rect y="{R-1}" width="{E}" height="1" {lin}/>',
             recta(f"{k}b", 0, R, 0, R + abajo, abajo, False))
        tile("bottomleft", S, S,
             f'<rect width="{S}" height="{S}" fill="url(#{k}bl)"/><rect x="{P}" width="{R}" height="{R}" fill="{color}"/>'
             f'<rect x="{P}" width="1" height="{R}" {lin}/><rect x="{P}" y="{R-1}" width="{R}" height="1" {lin}/>',
             esquina(f"{k}bl", S, 0, abajo))
        tile("bottomright", S, S,
             f'<rect width="{S}" height="{S}" fill="url(#{k}br)"/><rect width="{R}" height="{R}" fill="{color}"/>'
             f'<rect x="{R-1}" width="1" height="{R}" {lin}/><rect y="{R-1}" width="{R}" height="1" {lin}/>',
             esquina(f"{k}br", 0, 0, abajo))
        return out
    partes += g("decoration-", c["act"], c["sombra"], c["lo"], ACTIVA)
    partes += g("decoration-inactive-", c["inact"], c["sombra"] * 0.6, c["lo"] * 0.8, INACTIVA)
    # Cada trozo se dibuja por su id, así que pueden compartir el mismo sitio del lienzo
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">'
            + "".join(partes) + "</svg>")


BOTONES = {"close": ("#ff5f57", "#e0443e", '<path d="M-2.6 -2.6L2.6 2.6M2.6 -2.6L-2.6 2.6"/>'),
           "minimize": ("#febc2e", "#dea123", '<path d="M-3.2 0H3.2"/>'),
           "maximize": ("#28c840", "#1aab29", '<path d="M-2.2 -2.2h3.6v3.6M2.2 2.2h-3.6v-3.6" />'),
           "restore": ("#28c840", "#1aab29", '<path d="M-3 0H3M0 -3V3"/>')}


def boton(nombre, c):
    color, borde, glifo = BOTONES[nombre]
    W = 20
    estados = []
    def circulo(st, fill, ring, mostrar_glifo, oscurecer=False):
        gl = (f'<g transform="translate(10 10)" fill="none" stroke="#4d0000" stroke-opacity=".6" stroke-width="1.3" '
              f'stroke-linecap="round">{glifo}</g>') if mostrar_glifo else ""
        sombra = '<circle cx="10" cy="10" r="6.5" fill="#000" fill-opacity=".18"/>' if oscurecer else ""
        return (f'<g id="{st}-center"><rect width="{W}" height="{W}" fill="#000" fill-opacity="0"/>'
                f'<circle cx="10" cy="10" r="6.5" fill="{fill}" stroke="{ring}" stroke-width=".6"/>{sombra}{gl}</g>')
    estados.append(circulo("active", color, borde, False))
    estados.append(circulo("hover", color, borde, True))
    estados.append(circulo("pressed", color, borde, True, True))
    estados.append(circulo("inactive", c["gris"], c["gris"], False))
    estados.append(circulo("hover-inactive", color, borde, True))
    estados.append(circulo("pressed-inactive", color, borde, True, True))
    estados.append(circulo("deactivated", c["gris"], c["gris"], False))
    estados.append(circulo("deactivated-inactive", c["gris"], c["gris"], False))
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{W}">{"".join(estados)}</svg>'


def rc(c):
    return f"""[General]
ActiveTextColor={c['txt']}
InactiveTextColor={c['txtin']}
TitleAlignment=Center
TitleVerticalAlignment=Center
Animation=120
Shadow=false
DecorationPosition=0

[Layout]
BorderLeft=1
BorderRight=1
BorderBottom=1
TitleEdgeTop=4
TitleEdgeBottom=4
TitleEdgeLeft=10
TitleEdgeRight=10
TitleEdgeTopMaximized=2
TitleEdgeBottomMaximized=2
TitleEdgeLeftMaximized=8
TitleEdgeRightMaximized=8
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight=22
ButtonWidth=20
ButtonHeight=20
ButtonSpacing=1
ButtonMarginTop=1
ExplicitButtonSpacer=8
PaddingTop={P}
PaddingBottom={P}
PaddingLeft={P}
PaddingRight={P}
"""


def main(dest):
    for nombre, c in TEMAS.items():
        d = Path(dest) / nombre
        d.mkdir(parents=True, exist_ok=True)
        (d / "decoration.svg").write_text(decoracion(c))
        for b in BOTONES:
            (d / f"{b}.svg").write_text(boton(b, c))
        (d / f"{nombre}rc").write_text(rc(c))
        (d / "metadata.desktop").write_text(f"""[Desktop Entry]
Name={c['nombre']}
Comment=Ventanas estilo Mac para Aurora
X-KDE-PluginInfo-Author=Aurora
X-KDE-PluginInfo-Name={nombre}
X-KDE-PluginInfo-Version=1.0
X-KDE-PluginInfo-License=GPL
X-KDE-PluginInfo-Category=
X-Plasma-API=javascript
X-Plasma-MainScript=decoration.svg
""")
        (d / "metadata.json").write_text(json.dumps({"KPlugin": {"Id": nombre, "Name": c["nombre"],
            "Description": "Ventanas estilo Mac para Aurora", "License": "GPL", "Version": "1.0"}}, indent=1, ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv[1])
