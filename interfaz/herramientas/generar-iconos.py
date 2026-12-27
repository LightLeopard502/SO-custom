#!/usr/bin/env python3
"""Iconos de Aurora en VECTORIAL (SVG): nítidos a cualquier tamaño, también en 2K/4K y con
el dock o el lanzador ampliados.

Genera dos temas de iconos:
  iconos/Aurora/scalable/apps/        -> modo claro (placas claras)
  iconos/AuroraOscuro/scalable/apps/  -> modo oscuro (placas oscuras, como los iconos
                                         «oscuros» del Mac); hereda todo lo demás de Aurora
y la mariposa de Auraxia (auraxia/mariposa.svg e isla/mariposa.svg).

Tipos de icono:
  - Propios (Archivos, Auraxia, Claude, Chrome, terminal...): dibujados aquí, a mano.
  - «Con placa»: el dibujo de la app (de Papirus, también vectorial) sobre la placa
    redondeada de Aurora, para que todo el sistema se vea igual (lista: iconos-placa.txt).

Solo se usan cosas de SVG que Qt dibuja igual en todas las versiones (caminos, degradados,
transparencias). Nada de filtros, máscaras ni imágenes dentro: la sombra y el brillo están
hechos con capas y degradados.

Uso:  python3 generar-iconos.py [carpeta de Papirus]   (por defecto /usr/share/icons/Papirus)
"""
import math
import re
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

AQUI = Path(__file__).resolve().parent
INTERFAZ = AQUI.parent
PAPIRUS = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("/usr/share/icons/Papirus")
CLARO = INTERFAZ / "iconos/Aurora"
OSCURO = INTERFAZ / "iconos/AuroraOscuro"

CIAN, VIOLETA, MAGENTA = "#3FE0FF", "#8B5CFF", "#E040FB"


# --------------------------------------------------------------------------- forma base
def squircle(x, y, w, h, r, suave=0.6):
    """Cuadrado de esquinas «continuas» (como los iconos de Apple): la curva empieza antes y
    se cierra poco a poco, sin el «escalón» de una esquina redonda normal.
    suave: 0 = esquina redonda normal, 1 = muy suave. (Fórmula de «corner smoothing».)"""
    r = min(r, w / 2, h / 2)
    p = min((1 + suave) * r, w / 2, h / 2)
    arco = 90 * (1 - suave)
    L = math.sin(math.radians(arco / 2)) * r * math.sqrt(2)
    alfa = (90 - arco) / 2
    p34 = r * math.tan(math.radians(alfa / 2))
    beta = 45 * suave
    c = p34 * math.cos(math.radians(beta))
    d = c * math.tan(math.radians(beta))
    b = (p - L - c - d) / 3
    a = 2 * b
    f = lambda v: f"{v:.3f}".rstrip("0").rstrip(".")  # noqa: E731

    def esquina(sx, sy, e1, e2):
        P = lambda u, v: (sx + u * e1[0] + v * e2[0], sy + u * e1[1] + v * e2[1])  # noqa: E731
        c1, c2, p3 = P(a, 0), P(a + b, 0), P(a + b + c, d)
        p4 = P(a + b + c + L, d + L)
        q1, q2, q3 = P(a + b + c + L + d, d + L + c), P(a + b + c + L + d, d + L + b + c), P(p, p)
        return (f"L{f(sx)} {f(sy)}C{f(c1[0])} {f(c1[1])} {f(c2[0])} {f(c2[1])} {f(p3[0])} {f(p3[1])}"
                f"A{f(r)} {f(r)} 0 0 1 {f(p4[0])} {f(p4[1])}"
                f"C{f(q1[0])} {f(q1[1])} {f(q2[0])} {f(q2[1])} {f(q3[0])} {f(q3[1])}")
    x2, y2 = x + w, y + h
    return (f"M{f(x + p)} {f(y)}"
            + esquina(x2 - p, y, (1, 0), (0, 1))
            + esquina(x2, y2 - p, (0, 1), (-1, 0))
            + esquina(x + p, y2, (-1, 0), (0, -1))
            + esquina(x, y + p, (0, -1), (1, 0)) + "Z")


PLACA = squircle(7, 7, 86, 86, 19.5)       # la placa de todos los iconos (con hueco para la sombra)
PLACA_SOMBRA1 = squircle(7, 8.6, 86, 86, 19.5)
PLACA_SOMBRA2 = squircle(6.2, 9.6, 87.6, 87.6, 20.5)


def grad(ident, paradas, x1=0, y1=0, x2=0, y2=1, espacio="objectBoundingBox"):
    st = "".join(f'<stop offset="{o}" stop-color="{c}"' + (f' stop-opacity="{a}"' if a is not None else "") + "/>"
                 for o, c, a in [(p + (None,))[:3] for p in paradas])
    return (f'<linearGradient id="{ident}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}"'
            f'{" gradientUnits=\"userSpaceOnUse\"" if espacio == "user" else ""}>{st}</linearGradient>')


def radial(ident, paradas, cx=.5, cy=.5, r=.5, espacio="objectBoundingBox"):
    st = "".join(f'<stop offset="{o}" stop-color="{c}"' + (f' stop-opacity="{a}"' if a is not None else "") + "/>"
                 for o, c, a in [(p + (None,))[:3] for p in paradas])
    return (f'<radialGradient id="{ident}" cx="{cx}" cy="{cy}" r="{r}"'
            f'{" gradientUnits=\"userSpaceOnUse\"" if espacio == "user" else ""}>{st}</radialGradient>')


def icono(fondo, dibujo, defs="", oscuro=False, placa=True):
    """Monta un icono: sombra + placa (fondo = [(pos, color), ...]) + dibujo + brillo de cristal."""
    d = [grad("pf", fondo, 0, 0, 0, 1)]
    d.append(grad("pb", [(0, "#FFFFFF", .30 if not oscuro else .16), (.42, "#FFFFFF", 0)], 0, 0, 0, 1))
    d.append(grad("pr", [(0, "#FFFFFF", .75 if not oscuro else .30), (.5, "#FFFFFF", .10 if not oscuro else .06),
                         (1, "#FFFFFF", .30 if not oscuro else .10)], 0, 0, 0, 1))
    capas = []
    if placa:
        capas += [f'<path d="{PLACA_SOMBRA2}" fill="#000" fill-opacity="{.10 if not oscuro else .22}"/>',
                  f'<path d="{PLACA_SOMBRA1}" fill="#000" fill-opacity="{.14 if not oscuro else .30}"/>',
                  f'<path d="{PLACA}" fill="url(#pf)"/>']
    capas.append(dibujo)
    if placa:
        capas += [f'<path d="{PLACA}" fill="url(#pb)"/>',
                  f'<path d="{PLACA}" fill="none" stroke="url(#pr)" stroke-width="0.9"/>',
                  f'<path d="{PLACA}" fill="none" stroke="#000" stroke-opacity="{.10 if not oscuro else .45}" stroke-width="0.5"/>']
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 100 100">'
            f'<defs>{"".join(d)}{defs}</defs>{"".join(capas)}</svg>\n')


PLACA_CLARA = [(0, "#FFFFFF"), (1, "#E7EAF2")]
PLACA_OSCURA = [(0, "#3A3C4C"), (1, "#1C1D27")]
NOCHE = [(0, "#2C2F4A"), (1, "#0E1020")]


# --------------------------------------------------------------------------- mariposa


FACETAS_MARIPOSA = {'abajo': [[792, 505], [640, 540], [575, 570], [498, 676], [447, 942], [655, 772], [790, 514]],
 'arriba': [[214, 79], [540, 229], [745, 400], [791, 497], [560, 502], [430, 455], [325, 275]],
 'fac': {'i1': {'a': [740.3, 500.9],
                'b': [531.7, 664.3],
                'paradas': [[0.071, '#C401EE'], [0.214, '#9900E6'], [0.357, '#7301D6'], [0.5, '#4F09C9'],
                            [0.643, '#3A18DB'], [0.786, '#2C3EF2'], [0.929, '#188EFE']],
                'poly': [[792, 505], [640, 540], [575, 570], [498, 676], [662, 612]]},
         'i2': {'a': [656.6, 674.4],
                'b': [414.4, 808.3],
                'paradas': [[0.071, '#0E0F67'], [0.214, '#0A186F'], [0.357, '#0D309D'], [0.5, '#0F5BD6'],
                            [0.643, '#1496FD'], [0.786, '#14CEFF'], [0.929, '#0DE4FF']],
                'poly': [[498, 676], [447, 942], [662, 612]]},
         'i3': {'a': [739.3, 528.0],
                'b': [525.2, 915.2],
                'paradas': [[0.071, '#D001FA'], [0.214, '#8601EA'], [0.357, '#4F14DF'], [0.5, '#294AEA'],
                            [0.643, '#0A54D3'], [0.786, '#0C93FD'], [0.929, '#08DDFF']],
                'poly': [[662, 612], [447, 942], [655, 772], [790, 514], [792, 505]]},
         's1': {'a': [447.9, 121.7],
                'b': [437.0, 337.2],
                'paradas': [[0.071, '#10EEFF'], [0.214, '#14C9FF'], [0.357, '#0A82F8'], [0.5, '#074DC0'],
                            [0.643, '#072C92'], [0.786, '#092282'], [0.929, '#0F1D7E']],
                'poly': [[214, 79], [540, 229], [570, 298], [600, 350], [470, 345]]},
         's2': {'a': [673.8, 301.6],
                'b': [595.2, 339.0],
                'paradas': [[0.071, '#E21FFF'], [0.214, '#C009FC'], [0.357, '#9509F8'], [0.5, '#780BF4'],
                            [0.643, '#6410ED'], [0.786, '#5212E6'], [0.929, '#4818E2']],
                'poly': [[540, 229], [745, 400], [600, 350], [570, 298]]},
         's3': {'a': [763.2, 408.6],
                'b': [643.7, 427.2],
                'paradas': [[0.071, '#FF66FF'], [0.214, '#FD5CFE'], [0.357, '#EF39FE'], [0.5, '#DA17F8'],
                            [0.643, '#BE03EF'], [0.786, '#A900EC'], [0.929, '#9801EB']],
                'poly': [[745, 400], [791, 497], [600, 350]]},
         's4': {'a': [615.2, 363.6],
                'b': [596.5, 437.7],
                'paradas': [[0.071, '#221282'], [0.214, '#23128C'], [0.357, '#300E9F'], [0.5, '#4810BF'],
                            [0.643, '#6813E4'], [0.786, '#9310F6'], [0.929, '#C406FB']],
                'poly': [[470, 345], [600, 350], [791, 497], [520, 407]]},
         's5': {'a': [422.0, 223.6],
                'b': [264.1, 246.4],
                'paradas': [[0.071, '#0B3EBF'], [0.214, '#0845BE'], [0.357, '#0457CB'], [0.5, '#0973E7'],
                            [0.643, '#0B9AFC'], [0.786, '#0BC7FF'], [0.929, '#0CE8FF']],
                'poly': [[214, 79], [470, 345], [325, 275]]},
         's6': {'a': [443.8, 323.1],
                'b': [411.3, 433.1],
                'paradas': [[0.071, '#011E6B'], [0.214, '#052885'], [0.357, '#0C38A8'], [0.5, '#0F47C8'],
                            [0.643, '#0F65E2'], [0.786, '#1386FA'], [0.929, '#16B0FF']],
                'poly': [[325, 275], [470, 345], [520, 407], [430, 455]]},
         's7': {'a': [584.1, 421.2],
                'b': [580.7, 495.8],
                'paradas': [[0.071, '#221DB1'], [0.214, '#261EB6'], [0.357, '#2B1DC2'], [0.5, '#341BD9'],
                            [0.643, '#4D14E4'], [0.786, '#7F0AEA'], [0.929, '#7F03EC']],
                'poly': [[430, 455], [520, 407], [791, 497], [560, 502]]}}}
def mariposa(con_brillo=True, prefijo="m"):
    """La mariposa de cristal de Auraxia, CALCADA de la imagen de Jose Miguel (3-dic-2026).

    Las facetas y sus colores salen de esa imagen (FACETAS_MARIPOSA: cada faceta con su degradado,
    medido sobre la foto). Se dibuja en coordenadas de la imagen (lienzo de 1300 que empieza en
    178,-140) y se encoge a 0..100. Devuelve (defs, dibujo)."""
    D = FACETAS_MARIPOSA
    C = 828
    pre = prefijo
    brillo = con_brillo

    def esp(p):
        return [2 * C - p[0], p[1]]

    def P(q):
        return " ".join(f"{x:g},{y:g}" for x, y in q)
    defs=[];d=[]
    def lg(i,a,b,st):
        defs.append(f'<linearGradient id="{pre}{i}" gradientUnits="userSpaceOnUse" x1="{a[0]:g}" y1="{a[1]:g}" x2="{b[0]:g}" y2="{b[1]:g}">'+"".join(f'<stop offset="{o}" stop-color="{c}"/>' for o,c in st)+'</linearGradient>')
    ALA=[(0,"#10EEFF"),(.3,"#0F8CFF"),(.55,"#2A2FD8"),(.8,"#8A0CF0"),(1,"#F040FF")]
    A=D['arriba'];B=D['abajo']
    lg("gs",A[0],[791,497],ALA);lg("gsd",esp(A[0]),[2*C-791,497],ALA)
    lg("gi",B[4],[792,505],ALA);lg("gid",esp(B[4]),[2*C-792,505],ALA)
    defs.append(f'<radialGradient id="{pre}gl" gradientUnits="userSpaceOnUse" cx="828" cy="500" r="520"><stop offset="0" stop-color="#E030FF" stop-opacity=".35"/><stop offset=".3" stop-color="#7020FF" stop-opacity=".12"/><stop offset="1" stop-color="#2040FF" stop-opacity="0"/></radialGradient>')
    alas=[(A,"gs",False),(A,"gsd",True),(B,"gi",False),(B,"gid",True)]
    if brillo:
        d.append(f'<ellipse cx="828" cy="520" rx="600" ry="470" fill="url(#{pre}gl)"/>')
        for w,op in ((70,.05),(46,.07),(28,.1),(14,.12)):
            for q,g,e in alas:
                qq=[esp(p) for p in q] if e else q
                d.append(f'<polygon points="{P(qq)}" fill="none" stroke="url(#{pre}{g})" stroke-width="{w}" stroke-opacity="{op}" stroke-linejoin="round"/>')
    for e in (False,True):
        for nom,f in D['fac'].items():
            q=[esp(p) for p in f['poly']] if e else f['poly']
            a,b=(esp(f['a']),esp(f['b'])) if e else (f['a'],f['b'])
            gid=nom+("d" if e else "")
            if not e or True:
                lg(gid,a,b,f['paradas'])
            d.append(f'<polygon points="{P(q)}" fill="url(#{pre}{gid})" stroke="url(#{pre}{gid})" stroke-width="1.2" stroke-linejoin="round"/>')
        # aristas brillantes
        def L(p0,p1,col,op,w):
            if e: p0,p1=esp(p0),esp(p1)
            d.append(f'<path d="M{p0[0]} {p0[1]}L{p1[0]} {p1[1]}" stroke="{col}" stroke-opacity="{op}" stroke-width="{w}" stroke-linecap="round"/>')
        L([520,407],[788,497],"#FFD8FF",.5,3)
        L([600,350],[788,495],"#FF9BFF",.35,2.5)
        L([662,612],[790,505],"#FF9BFF",.45,2.5)
        L([214,79],[540,229],"#9FF6FF",.5,2.5)
        L([447,942],[498,676],"#9FF6FF",.5,2.5)
        L([447,942],[655,772],"#9FF6FF",.4,2.5)
    # antenas (afiladas) + punta blanca
    defs.append(f'<linearGradient id="{pre}an" gradientUnits="userSpaceOnUse" x1="815" y1="380" x2="700" y2="175"><stop offset="0" stop-color="#F030FF"/><stop offset=".85" stop-color="#E84BFF"/><stop offset="1" stop-color="#FFFFFF"/></linearGradient>')
    defs.append(f'<linearGradient id="{pre}and" gradientUnits="userSpaceOnUse" x1="841" y1="380" x2="956" y2="175"><stop offset="0" stop-color="#F030FF"/><stop offset=".85" stop-color="#E84BFF"/><stop offset="1" stop-color="#FFFFFF"/></linearGradient>')
    defs.append(f'<radialGradient id="{pre}pt" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#FFFFFF" stop-opacity=".9"/><stop offset=".4" stop-color="#B8F4FF" stop-opacity=".45"/><stop offset="1" stop-color="#3FA0FF" stop-opacity="0"/></radialGradient>')
    for e,g in ((False,"an"),(True,"and")):
        base=[(812,382),(822,380),(704,178),(698,172)]
        q=[esp(p) for p in base] if e else base
        d.append(f'<path d="M{q[0][0]} {q[0][1]} Q{(2*C-752) if e else 752} {270} {q[3][0]} {q[3][1]} Q{(2*C-700) if e else 700} {170} {q[2][0]} {q[2][1]} Q{(2*C-764) if e else 764} {272} {q[1][0]} {q[1][1]}Z" fill="url(#{pre}{g})"/>')
        cx=2*C-701 if e else 701
        if brillo: d.append(f'<circle cx="{cx}" cy="178" r="20" fill="url(#{pre}pt)"/>')
        d.append(f'<ellipse cx="{cx}" cy="180" rx="5" ry="10" transform="rotate({30 if e else -30} {cx} 180)" fill="#FFFFFF"/>')
    # cuerpo
    CU=[(812,376),(844,376),(866,405),(869,480),(864,630),(828,826),(792,630),(787,480),(790,405)]
    defs.append(f'<linearGradient id="{pre}cu" gradientUnits="userSpaceOnUse" x1="0" y1="376" x2="0" y2="826"><stop offset="0" stop-color="#F59BFF"/><stop offset=".12" stop-color="#EE40FD"/><stop offset=".5" stop-color="#E412FB"/><stop offset="1" stop-color="#F020FF"/></linearGradient>')
    d.append(f'<polygon points="{P(CU)}" fill="url(#{pre}cu)"/>')
    d.append('<polygon points="812,376 844,376 866,405 828,450 790,405" fill="#FFFFFF" fill-opacity=".28"/>')
    d.append('<polygon points="828,450 866,405 869,480 864,630 828,826" fill="#7000A0" fill-opacity=".12"/>')
    d.append('<path d="M828 452L828 800" stroke="#FFD0FF" stroke-opacity=".6" stroke-width="3"/>')
    d.append(f'<polygon points="{P(CU)}" fill="none" stroke="#FFC8FF" stroke-opacity=".5" stroke-width="2.5" stroke-linejoin="round"/>')
    return "".join(defs), f'<g transform="scale({1/13:.6f}) translate(-178 140)">{"".join(d)}</g>'


def mariposa_silueta(color="#000"):
    """La misma mariposa en un solo color (iconos simbólicos y de los Ajustes), en 0..100."""
    C = 828
    D = FACETAS_MARIPOSA
    ps = [D["arriba"], D["abajo"],
          [(812, 376), (844, 376), (866, 405), (869, 480), (864, 630), (828, 826), (792, 630), (787, 480), (790, 405)]]
    ps += [[(2 * C - x, y) for x, y in q] for q in ps[:2]]
    P = lambda q: " ".join(f"{x:g},{y:g}" for x, y in q)  # noqa: E731
    return (f'<g transform="scale({1/13:.6f}) translate(-178 140)" fill="{color}">'
            + "".join(f'<polygon points="{P(q)}"/>' for q in ps)
            + f'<path d="M817 381 Q758 271 699 174 M839 381 Q898 271 957 174" stroke="{color}" stroke-width="18" '
              'stroke-linecap="round" fill="none"/></g>')


def svg_suelto(defs, dibujo, vb="0 0 100 100", tam=128):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{tam}" height="{tam}" viewBox="{vb}">'
            f'<defs>{defs}</defs>{dibujo}</svg>\n')


# --------------------------------------------------------------------------- iconos propios
def engranaje(cx, cy, r_ext, r_int, dientes, ancho=.42):
    pts = []
    for i in range(dientes):
        a0 = 2 * math.pi * i / dientes
        paso = 2 * math.pi / dientes
        for t, r in ((-ancho * .5, r_int), (-ancho * .32, r_ext), (ancho * .32, r_ext), (ancho * .5, r_int),
                     (.5, r_int * .995)):
            a = a0 + t * paso
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + "Z"


def propios(oscuro):
    """Devuelve {nombre: svg} con los iconos dibujados para Aurora."""
    claro = not oscuro
    placa_neutra = PLACA_CLARA if claro else PLACA_OSCURA
    I = lambda fondo, dib, defs="", **k: icono(fondo, dib, defs, oscuro=oscuro, **k)  # noqa: E731
    r = {}

    # Archivos: carpeta azul
    r["files"] = I(placa_neutra,
        '<path d="M19 33a5 5 0 0 1 5-5h15.5l5 5H76a5 5 0 0 1 5 5v1H19z" fill="url(#ft)"/>'
        '<path d="M19 38a5 5 0 0 1 5-5h52a5 5 0 0 1 5 5v31a6 6 0 0 1-6 6H25a6 6 0 0 1-6-6z" fill="url(#fc)"/>'
        '<path d="M19.6 39.5a5 5 0 0 1 5-4.6h50.8a5 5 0 0 1 5 4.6" fill="none" stroke="#FFFFFF" stroke-opacity=".55" stroke-width="1"/>'
        '<rect x="40" y="54" width="20" height="3.6" rx="1.8" fill="#FFFFFF" fill-opacity=".85"/>',
        grad("ft", [(0, "#3D9BFF"), (1, "#1F6FE0")]) + grad("fc", [(0, "#79D2FF"), (1, "#3A8DFF")]))

    # Aplicaciones (lanzador): 9 cuadritos de colores de Aurora
    cols = [CIAN, "#5BB4FF", VIOLETA, "#6E7BFF", "#A86BFF", "#C85CFF", VIOLETA, "#D84CF5", MAGENTA]
    celdas = "".join(f'<rect x="{25.5 + (i % 3) * 17.5:.1f}" y="{25.5 + (i // 3) * 17.5:.1f}" width="14" height="14" '
                     f'rx="4.2" fill="{c}"/>' for i, c in enumerate(cols))
    r["apps"] = I(NOCHE if oscuro else [(0, "#FFFFFF"), (1, "#E9EBF4")], celdas)

    # Auraxia: la mariposa sobre noche profunda
    dm, mm = mariposa(True, "x")
    r["auraxia"] = I([(0, "#21184A"), (1, "#07061A")],
                     f'<g transform="translate(9 9) scale(.82)">{mm}</g>', dm)

    # Calendario: hoja con anillas y cuadrícula (sin fecha fija, que se quedaría vieja)
    puntos = ""
    for f in range(3):
        for c in range(5):
            x, y = 28 + c * 11, 52 + f * 9.5
            if (f, c) == (1, 2):
                puntos += f'<circle cx="{x}" cy="{y}" r="4.6" fill="url(#ca)"/>'
            else:
                puntos += f'<circle cx="{x}" cy="{y}" r="2.1" fill="{"#5A5E70" if claro else "#C7CAD8"}" fill-opacity=".55"/>'
    r["cal"] = I(placa_neutra,
        '<path d="M20 30a6 6 0 0 1 6-6h48a6 6 0 0 1 6 6v8H20z" fill="url(#ca)"/>'
        f'<path d="M20 38h60v34a6 6 0 0 1-6 6H26a6 6 0 0 1-6-6z" fill="{"#FFFFFF" if claro else "#2A2C3A"}"/>'
        '<rect x="33" y="18" width="5" height="12" rx="2.5" fill="#6B6F80"/><rect x="62" y="18" width="5" height="12" rx="2.5" fill="#6B6F80"/>'
        + puntos, grad("ca", [(0, "#A06BFF"), (1, "#E040FB")], 0, 0, 1, 1))

    # Claude: el destello sobre naranja arcilla
    rayos = []
    for i in range(12):
        a = math.radians(i * 30 + 15)
        largo = 23 if i % 2 == 0 else 19
        x1, y1 = 50 + 6 * math.cos(a), 50 + 6 * math.sin(a)
        x2, y2 = 50 + largo * math.cos(a), 50 + largo * math.sin(a)
        rayos.append(f"M{x1:.2f} {y1:.2f}L{x2:.2f} {y2:.2f}")
    r["claude"] = I([(0, "#E0896A"), (1, "#C4603E")],
                    f'<path d="{"".join(rayos)}" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round" fill="none"/>'
                    '<circle cx="50" cy="50" r="6.5" fill="#FFFFFF"/>')

    # Código (VS Code): </> en degradado de Aurora
    r["code"] = I([(0, "#24284A"), (1, "#0D0F22")],
        '<path d="M38 33 L22 50 L38 67 M62 33 L78 50 L62 67" stroke="url(#cg)" stroke-width="7" stroke-linecap="round" '
        'stroke-linejoin="round" fill="none"/>'
        '<path d="M55.5 27 L44.5 73" stroke="#FFFFFF" stroke-width="5.5" stroke-linecap="round"/>',
        grad("cg", [(0, CIAN), (.5, VIOLETA), (1, MAGENTA)], 0, 0, 1, 0))

    # Docker: contenedores sobre una ola
    cajas = ""
    for (x, y) in [(28, 50), (39, 50), (50, 50), (61, 50), (39, 39), (50, 39), (50, 28)]:
        cajas += f'<rect x="{x}" y="{y}" width="9.5" height="9" rx="1.6" fill="#FFFFFF"/>'
    r["docker"] = I([(0, "#5CC2FF"), (1, "#1D63ED")],
        cajas + '<path d="M18 62 C26 59 30 66 38 63 C46 60 50 67 58 64 C66 61 70 68 82 62" stroke="#FFFFFF" '
        'stroke-width="4.2" stroke-linecap="round" fill="none"/>'
        '<path d="M22 71 C30 68 36 74 46 71 C56 68 62 74 78 70" stroke="#FFFFFF" stroke-opacity=".6" stroke-width="3" '
        'stroke-linecap="round" fill="none"/>')

    # Descargas: flecha dentro de un círculo de cristal
    r["down"] = I([(0, "#72C8FF"), (1, "#2F74F5")],
        '<circle cx="50" cy="50" r="25" fill="#FFFFFF" fill-opacity=".22"/>'
        '<circle cx="50" cy="50" r="25" fill="none" stroke="#FFFFFF" stroke-opacity=".5" stroke-width="1"/>'
        '<path d="M50 36 V61 M39.5 51 L50 61.5 L60.5 51" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round" '
        'stroke-linejoin="round" fill="none"/>')

    # Dropbox: la caja azul
    def rombo(cx, cy):
        return f'<path d="M{cx} {cy - 8.5} L{cx + 13} {cy} L{cx} {cy + 8.5} L{cx - 13} {cy} Z" fill="#0061FE"/>'
    r["dropbox"] = I(placa_neutra, rombo(37, 36) + rombo(63, 36) + rombo(37, 53) + rombo(63, 53)
                     + '<path d="M50 63 L62.5 71 L50 79 L37.5 71 Z" fill="#0061FE"/>')

    # Juegos (Steam): mando
    r["game"] = I([(0, "#8E6BFF"), (1, "#4B2BC2")],
        '<path d="M31 37 H69 C78 37 84 44 85.5 54 L87 64 C88 71 81 75 76 70 L69 62 H31 L24 70 C19 75 12 71 13 64 '
        'L14.5 54 C16 44 22 37 31 37 Z" fill="#FFFFFF"/>'
        '<path d="M31 44 V56 M25 50 H37" stroke="#4B2BC2" stroke-width="4.2" stroke-linecap="round"/>'
        f'<circle cx="64" cy="47" r="3.6" fill="{CIAN}"/><circle cx="71.5" cy="53" r="3.6" fill="{MAGENTA}"/>'
        '<circle cx="64" cy="58" r="3.6" fill="#FFB020"/><circle cx="56.5" cy="53" r="3.6" fill="#34D399"/>')

    # Correo: sobre con aviso
    r["mail"] = I([(0, "#6EC3FF"), (1, "#2C6FF0")],
        '<rect x="20" y="31" width="60" height="40" rx="7" fill="#FFFFFF"/>'
        '<path d="M22.5 35 L50 54 L77.5 35" stroke="#2C6FF0" stroke-opacity=".55" stroke-width="3.2" '
        'stroke-linecap="round" stroke-linejoin="round" fill="none"/>'
        f'<circle cx="77" cy="30" r="8.5" fill="{MAGENTA}" stroke="#FFFFFF" stroke-width="2.4"/>')

    # Mi móvil: teléfono con apps
    apps_m = "".join(f'<rect x="{39.5 + (i % 3) * 7.5:.1f}" y="{33 + (i // 3) * 7.5:.1f}" width="5.6" height="5.6" rx="1.6" '
                     f'fill="#FFFFFF" fill-opacity=".9"/>' for i in range(9))
    r["movil"] = I(NOCHE,
        '<rect x="33" y="20" width="34" height="60" rx="8.5" fill="#E9ECF5"/>'
        '<rect x="35.5" y="22.5" width="29" height="55" rx="6.3" fill="url(#mv)"/>'
        '<rect x="45" y="25" width="10" height="2.6" rx="1.3" fill="#0B0C16"/>'
        + apps_m + '<rect x="43.5" y="71" width="13" height="2" rx="1" fill="#FFFFFF" fill-opacity=".85"/>',
        grad("mv", [(0, "#46D7FF"), (.5, VIOLETA), (1, MAGENTA)], 0, 0, 1, 1))

    # Música: disco de vinilo
    r["music"] = I([(0, "#FF6FB5"), (.55, "#C04CF5"), (1, "#7A3BFF")],
        '<circle cx="50" cy="50" r="27" fill="#111216"/>'
        '<circle cx="50" cy="50" r="22" fill="none" stroke="#FFFFFF" stroke-opacity=".10" stroke-width="1"/>'
        '<circle cx="50" cy="50" r="17" fill="none" stroke="#FFFFFF" stroke-opacity=".10" stroke-width="1"/>'
        '<path d="M31 37 A23 23 0 0 1 50 27" stroke="#FFFFFF" stroke-opacity=".30" stroke-width="2" fill="none" stroke-linecap="round"/>'
        '<circle cx="50" cy="50" r="9" fill="url(#vg)"/><circle cx="50" cy="50" r="2.4" fill="#111216"/>',
        grad("vg", [(0, CIAN), (1, VIOLETA)], 0, 0, 1, 1))

    # Ofimática: documento con gráfica
    r["office"] = I([(0, "#FFB35C"), (1, "#F26B1D")],
        '<path d="M29 20 H57 L72 35 V76 A4 4 0 0 1 68 80 H29 A4 4 0 0 1 25 76 V24 A4 4 0 0 1 29 20 Z" fill="#FFFFFF"/>'
        '<path d="M57 20 V31 A4 4 0 0 0 61 35 H72 Z" fill="#FFD9B8"/>'
        '<rect x="32" y="30" width="18" height="3" rx="1.5" fill="#C9CCD6"/><rect x="32" y="37" width="25" height="3" rx="1.5" fill="#C9CCD6"/>'
        '<rect x="33" y="58" width="7" height="14" rx="1.6" fill="#22C55E"/><rect x="43.5" y="49" width="7" height="23" rx="1.6" fill="#3B82F6"/>'
        '<rect x="54" y="54" width="7" height="18" rx="1.6" fill="#EF4444"/>')

    # Ajustes: engranaje de metal
    r["settings"] = I([(0, "#C9CDD8"), (1, "#8E94A3")] if claro else [(0, "#5A5F6E"), (1, "#2A2D38")],
        f'<path d="{engranaje(50, 50, 30, 24.5, 12)}" fill="url(#eg)"/>'
        '<circle cx="50" cy="50" r="17" fill="none" stroke="#FFFFFF" stroke-opacity=".25" stroke-width="1"/>'
        '<circle cx="50" cy="50" r="10" fill="url(#ei)"/>'
        '<circle cx="50" cy="50" r="10" fill="none" stroke="#000" stroke-opacity=".35" stroke-width="1.2"/>',
        (grad("eg", [(0, "#5B6070"), (1, "#2D3140")]) if claro else grad("eg", [(0, "#D5D9E3"), (1, "#8D94A6")]))
        + grad("ei", [(0, "#EEF0F5"), (1, "#A8AEBD")]) if claro else
        grad("eg", [(0, "#D5D9E3"), (1, "#8D94A6")]) + grad("ei", [(0, "#4A4F5E"), (1, "#23262F")]))

    # Terminal
    r["term"] = I([(0, "#2B2E3B"), (1, "#0A0B10")],
        '<circle cx="23" cy="23" r="2.6" fill="#FF5F57"/><circle cx="31" cy="23" r="2.6" fill="#FEBC2E"/>'
        '<circle cx="39" cy="23" r="2.6" fill="#28C840"/>'
        f'<path d="M26 41 L38 50 L26 59" stroke="{CIAN}" stroke-width="5.5" stroke-linecap="round" '
        'stroke-linejoin="round" fill="none"/>'
        '<rect x="44" y="57" width="26" height="5.5" rx="2.75" fill="#FFFFFF"/>')

    # Papelera: cubo de cristal (vacía y llena), sin placa, como en el Mac
    def papelera(llena):
        papeles = ""
        if llena:
            papeles = ('<path d="M32 30 L45 23 L52 34 L38 38 Z" fill="#FFFFFF" stroke="#C8CDD9" stroke-width=".8"/>'
                       '<path d="M48 28 L66 24 L68 36 L50 37 Z" fill="#F4F6FA" stroke="#C8CDD9" stroke-width=".8"/>'
                       '<path d="M40 31 Q52 22 62 31 L60 37 L42 37 Z" fill="#E8EBF2" stroke="#C8CDD9" stroke-width=".8"/>')
        costillas = "".join(f'<path d="M{x} 41 L{x + (x - 50) * .08:.2f} 84" stroke="#FFFFFF" stroke-opacity=".55" '
                            f'stroke-width="1.6" stroke-linecap="round"/>' for x in (36, 43, 50, 57, 64))
        return icono([(0, "#000"), (1, "#000")],
            '<ellipse cx="50" cy="90" rx="21" ry="3.2" fill="#000" fill-opacity=".18"/>'
            + papeles +
            '<path d="M27 37 H73 L68.5 84 A5 5 0 0 1 63.5 88.5 H36.5 A5 5 0 0 1 31.5 84 Z" fill="url(#tb)"/>'
            '<path d="M27 37 H73 L68.5 84 A5 5 0 0 1 63.5 88.5 H36.5 A5 5 0 0 1 31.5 84 Z" fill="none" '
            'stroke="#7D8597" stroke-opacity=".55" stroke-width="1"/>'
            + costillas +
            '<rect x="24" y="31" width="52" height="7.5" rx="3.75" fill="url(#tt)"/>'
            '<rect x="24" y="31" width="52" height="7.5" rx="3.75" fill="none" stroke="#7D8597" stroke-opacity=".6" stroke-width=".8"/>',
            grad("tb", [(0, "#E9EDF5", .92), (.5, "#C6CDDC", .85), (1, "#9EA7BA", .9)], 0, 0, 1, 0)
            + grad("tt", [(0, "#FBFCFE"), (1, "#C2C9D7")]), oscuro=oscuro, placa=False)
    r["trash"] = papelera(False)
    r["trash-full"] = papelera(True)

    # Navegador: planeta con anillo
    estrellas = "".join(f'<circle cx="{x}" cy="{y}" r="{s}" fill="#FFFFFF" fill-opacity="{o}"/>'
                        for x, y, s, o in [(24, 26, 1.1, .9), (74, 22, .9, .8), (80, 66, 1.1, .7), (22, 72, .8, .6),
                                           (64, 79, .7, .6), (35, 19, .6, .7)])
    r["web"] = I([(0, "#283A7A"), (1, "#0B1030")],
        estrellas +
        # anillo: la mitad de atrás va antes del planeta y la de delante, después
        '<g transform="rotate(-24 50 50)"><path d="M18 50 A32 9.5 0 0 1 82 50" stroke="#F6C766" stroke-opacity=".75" '
        'stroke-width="3.4" fill="none"/></g>'
        '<circle cx="50" cy="50" r="19" fill="url(#pl)"/>'
        '<path d="M33.5 42 C40 38 47 41 52 37 C57 33 63 35 67.5 40" stroke="#FFFFFF" stroke-opacity=".35" stroke-width="2.4" fill="none" stroke-linecap="round"/>'
        '<path d="M32 55 C42 52 52 58 68 52" stroke="#1B2A6B" stroke-opacity=".25" stroke-width="2.4" fill="none" stroke-linecap="round"/>'
        '<g transform="rotate(-24 50 50)"><path d="M18 50 A32 9.5 0 0 0 82 50" stroke="#F6C766" stroke-width="3.6" '
        'fill="none" stroke-linecap="round"/></g>',
        grad("pl", [(0, "#7FE3FF"), (.5, "#5B8CFF"), (1, "#8B5CFF")], 0, 0, 1, 1))

    # WhatsApp: bocadillo verde con teléfono
    r["whatsapp"] = I(placa_neutra,
        '<path d="M50 22 A27 27 0 0 0 26.5 62.5 L23 76.5 L37.5 73 A27 27 0 1 0 50 22 Z" fill="url(#wg)"/>'
        '<path d="M50 26.5 A22.5 22.5 0 0 0 30.6 60.4 L28.4 69.6 L38 67.3 A22.5 22.5 0 1 0 50 26.5 Z" fill="#FFFFFF"/>'
        '<path d="M50 29.5 A19.5 19.5 0 0 0 33.4 59.3 L31.9 65.7 L38.5 64.1 A19.5 19.5 0 1 0 50 29.5 Z" fill="url(#wg)"/>'
        '<path d="M41.3 38.5 C40.1 38.5 38.6 39.9 38.6 42.1 C38.6 49 48.4 59.7 56.9 59.7 C59 59.7 60.6 58.4 60.6 57.1 '
        'L60.3 55.3 L55.8 53.1 L53.6 55.4 C50.2 54 46.9 50.7 45.6 47.4 L47.8 45.2 L45.6 40.7 Z" fill="#FFFFFF"/>',
        grad("wg", [(0, "#5FFC7B"), (1, "#22B54C")]))

    # Dictado: micrófono blanco sobre el degradado de Aurora, con ondas de voz
    r["dictado"] = I([(0, "#3FE0FF"), (.55, "#8B5CFF"), (1, "#E040FB")],
        '<rect x="41" y="22" width="18" height="34" rx="9" fill="#FFFFFF"/>'
        '<path d="M32 47 a18 18 0 0 0 36 0 M50 65 v10 M41 76 h18" stroke="#FFFFFF" stroke-width="4.4" '
        'stroke-linecap="round" fill="none"/>'
        '<path d="M22 42 v10 M78 42 v10 M15 45 v4 M85 45 v4" stroke="#FFFFFF" stroke-opacity=".7" '
        'stroke-width="3.6" stroke-linecap="round"/>')

    # Captura inteligente: esquinas de selección + chispa de IA
    r["captura"] = I(NOCHE if oscuro else [(0, "#FFFFFF"), (1, "#E9EBF4")],
        '<path d="M24 38 V28 a4 4 0 0 1 4-4 H38 M62 24 H72 a4 4 0 0 1 4 4 V38 M76 62 V72 a4 4 0 0 1-4 4 H62 '
        'M38 76 H28 a4 4 0 0 1-4-4 V62" stroke="url(#cg)" stroke-width="5.5" stroke-linecap="round" fill="none"/>'
        '<path d="M50 34 C51.5 44 56 48.5 66 50 C56 51.5 51.5 56 50 66 C48.5 56 44 51.5 34 50 C44 48.5 48.5 44 50 34 Z" '
        'fill="url(#cg)"/>',
        grad("cg", [(0, CIAN), (.55, VIOLETA), (1, MAGENTA)]))

    # Imágenes: un cuadro con montañas y la chispa de la IA (el marco se abre para dejarle sitio)
    r["imagenes"] = I(NOCHE if oscuro else [(0, "#FFFFFF"), (1, "#E9EBF4")],
        '<path d="M52 31 H28 a9 9 0 0 0 -9 9 V67 a9 9 0 0 0 9 9 H60 a9 9 0 0 0 9 -9 V50" '
        'stroke="url(#cg)" stroke-width="5.5" stroke-linecap="round" fill="none"/>'
        '<path d="M24.5 70 L37 54.5 Q39.5 52 42 54.5 L49 62.5 L53.5 58 Q56 55.5 58.5 58 L64 64" '
        'stroke="url(#cg)" stroke-width="5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>'
        '<path d="M71 15 C72.6 24.4 75.6 27.4 85 29 C75.6 30.6 72.6 33.6 71 43 C69.4 33.6 66.4 30.6 57 29 C66.4 27.4 69.4 24.4 71 15 Z" '
        'fill="url(#cg)"/>'
        '<path d="M82 45 C82.7 48.8 84 50.2 87.5 51 C84 51.8 82.7 53.2 82 57 C81.3 53.2 80 51.8 76.5 51 C80 50.2 81.3 48.8 82 45 Z" '
        'fill="url(#cg)"/>',
        '<linearGradient id="cg" gradientUnits="userSpaceOnUse" x1="50" y1="15" x2="50" y2="79">'
        f'<stop offset="0" stop-color="{CIAN}"/><stop offset=".55" stop-color="{VIOLETA}"/><stop offset="1" stop-color="{MAGENTA}"/></linearGradient>')

    # Automatizaciones: una cosa lleva a la otra (dos pasos unidos por un hilo)
    r["automatizaciones"] = I(NOCHE if oscuro else [(0, "#FFFFFF"), (1, "#E9EBF4")],
        '<path d="M41 32 H60 a10.5 10.5 0 0 1 0 21 H40 a10.5 10.5 0 0 0 0 21 H59" '
        'stroke="url(#cg)" stroke-width="5.5" stroke-linecap="round" fill="none"/>'
        '<circle cx="31" cy="32" r="8" stroke="url(#cg)" stroke-width="5.5" fill="none"/>'
        '<circle cx="69" cy="74" r="10.5" fill="url(#cg)"/>',
        '<linearGradient id="cg" gradientUnits="userSpaceOnUse" x1="50" y1="22" x2="50" y2="84">'
        f'<stop offset="0" stop-color="{CIAN}"/><stop offset=".55" stop-color="{VIOLETA}"/><stop offset="1" stop-color="{MAGENTA}"/></linearGradient>')

    # Spotify
    r["spotify"] = I(placa_neutra,
        '<circle cx="50" cy="50" r="28" fill="#1ED760"/>'
        '<path d="M34 41 C45 37 58 38 68 43 M36 50.5 C45 47.5 56 48.5 64 52.5 M38 59 C45.5 57 53.5 57.6 60 60.5" '
        'stroke="#121212" stroke-width="4.6" stroke-linecap="round" fill="none"/>')
    return r


# Qué nombres de icono usa cada app (los busca Plasma por cualquiera de estos nombres)
ALIAS = {
    "files": ["aurora-files"],
    "apps": ["aurora-apps"],
    "auraxia": ["aurora-auraxia", "auraxia"],
    "cal": ["aurora-cal"],
    "claude": ["aurora-claude"],
    "code": ["aurora-code"],
    "docker": ["aurora-docker"],
    "down": ["aurora-down"],
    "dropbox": ["aurora-dropbox"],
    "game": ["aurora-game"],
    "mail": ["aurora-mail"],
    "movil": ["aurora-movil"],
    "dictado": ["aurora-dictado"],
    "captura": ["aurora-captura"],
    "imagenes": ["aurora-imagenes"],
    "automatizaciones": ["aurora-automatizaciones"],
    "music": ["aurora-music"],
    "office": ["aurora-office"],
    "settings": ["aurora-settings"],
    "term": ["aurora-term"],
    "trash": ["aurora-trash"],
    "trash-full": ["aurora-trash-full"],
    "web": ["aurora-web"],
    "whatsapp": ["aurora-whatsapp"],
    "spotify": ["com.spotify.Client", "spotify", "spotify-client"],
}


def leer_alias_txt():
    """iconos-alias.txt: «clave nombre1 nombre2...» (los nombres que usan las apps de verdad)."""
    for linea in (AQUI / "iconos-alias.txt").read_text().splitlines():
        partes = linea.split("#")[0].split()
        if len(partes) > 1:
            ALIAS.setdefault(partes[0], [f"aurora-{partes[0]}"])
            for n in partes[1:]:
                if n not in ALIAS[partes[0]]:
                    ALIAS[partes[0]].append(n)
    # la papelera llena usa su propio dibujo
    for n in ("user-trash-full",):
        if n in ALIAS["trash"]:
            ALIAS["trash"].remove(n)
        ALIAS["trash-full"].append(n)


# --------------------------------------------------------------------------- iconos con placa
def svg_de_papirus(nombre, pref):
    """Lee el SVG de Papirus y lo devuelve como grupo (ids renombrados para que no choquen)."""
    f = PAPIRUS / "64x64/apps" / f"{nombre}.svg"
    if not f.exists():
        return None
    texto = f.resolve().read_text()
    # ids únicos: id="x" -> id="pref-x" y url(#x)/href="#x" igual
    ids = set(re.findall(r'id="([^"]+)"', texto))
    for i in sorted(ids, key=len, reverse=True):
        texto = re.sub(rf'id="{re.escape(i)}"', f'id="{pref}{i}"', texto)
        texto = re.sub(rf'url\(#{re.escape(i)}\)', f'url(#{pref}{i})', texto)
        texto = re.sub(rf'href="#{re.escape(i)}"', f'href="#{pref}{i}"', texto)
    raiz = ET.fromstring(texto)
    ancho = float(re.sub(r"[^\d.]", "", raiz.get("width", "64")) or 64)
    vb = raiz.get("viewBox")
    if vb:
        x0, y0, w, h = (float(v) for v in vb.replace(",", " ").split())
    else:
        x0, y0, w, h = 0, 0, ancho, ancho
    ns = "{http://www.w3.org/2000/svg}"
    hijos = []
    for h_ in list(raiz):
        if h_.tag.replace(ns, "") in ("metadata", "title", "desc"):
            continue
        hijos.append(ET.tostring(h_, encoding="unicode").replace("ns0:", "").replace(":ns0", "")
                     .replace(' xmlns="http://www.w3.org/2000/svg"', ""))
    return (x0, y0, w, h), "".join(hijos)


def con_placa(nombre_papirus, oscuro, pref):
    leido = svg_de_papirus(nombre_papirus, pref)
    if not leido:
        return None
    (x0, y0, w, h), cuerpo = leido
    lado = 62.0                            # el dibujo ocupa el 62 % (deja aire dentro de la placa)
    esc = lado / max(w, h)
    tx, ty = 50 - (x0 + w / 2) * esc, 50 - (y0 + h / 2) * esc
    dib = f'<g transform="translate({tx:.3f} {ty:.3f}) scale({esc:.4f})">{cuerpo}</g>'
    return icono(PLACA_CLARA if not oscuro else PLACA_OSCURA, dib, oscuro=oscuro)


# --------------------------------------------------------------------------- todo
INDEX_CLARO = """[Icon Theme]
Name=Aurora
Comment=Iconos de Aurora (vectoriales) sobre Papirus
Inherits=Papirus,breeze,hicolor
# los iconos finos de la barra (de Brisa) se pintan del color del texto: oscuros en claro, claros en oscuro
FollowsColorScheme=true
Example=aurora-files
Directories=scalable/apps

[scalable/apps]
Size=64
MinSize=8
MaxSize=1024
Context=Applications
Type=Scalable
"""

INDEX_OSCURO = """[Icon Theme]
Name=Aurora oscuro
Comment=Iconos de Aurora para el modo oscuro (placas oscuras); el resto, como Aurora
Inherits=Aurora,Papirus-Dark,breeze-dark,hicolor
FollowsColorScheme=true
Example=aurora-files
Directories=scalable/apps

[scalable/apps]
Size=64
MinSize=8
MaxSize=1024
Context=Applications
Type=Scalable
"""


def main():
    leer_alias_txt()
    lista_placa = [l.split("#")[0].strip() for l in (AQUI / "iconos-placa.txt").read_text().splitlines()]
    lista_placa = [l for l in lista_placa if l]
    # se conservan los SVG que no genera este programa (logo, símbolos de la barra...)
    conservar = {}
    for f in (CLARO / "scalable/apps").glob("*.svg"):
        if f.name in ("aurora-logo.svg", "aurora-auraxia-symbolic.svg"):
            conservar[f.name] = f.read_text()
    for tema, oscuro, index in ((CLARO, False, INDEX_CLARO), (OSCURO, True, INDEX_OSCURO)):
        if tema.exists():
            shutil.rmtree(tema)
        dst = tema / "scalable/apps"
        dst.mkdir(parents=True)
        (tema / "index.theme").write_text(index)
        # el logo y los símbolos van en los dos temas: si faltan en el oscuro, Plasma coge el icono
        # de color «aurora-auraxia» (quita el «-symbolic») y lo pinta entero de blanco (un cuadrado)
        for n, t in conservar.items():
            (dst / n).write_text(t)
        hechos = 0
        for clave, svg in propios(oscuro).items():
            for n in ALIAS.get(clave, [f"aurora-{clave}"]):
                (dst / f"{n}.svg").write_text(svg)
                hechos += 1
        faltan = []
        for linea in lista_placa:
            app, dibujo = linea.split("=") if "=" in linea else (linea, linea)
            if (dst / f"{app}.svg").exists():
                continue
            svg = con_placa(dibujo, oscuro, "p-")
            if svg is None:
                faltan.append(app)
                continue
            (dst / f"{app}.svg").write_text(svg)
            hechos += 1
        print(f"{tema.name}: {hechos} iconos" + (f" (no están en Papirus: {', '.join(faltan)})" if faltan else ""))

    # la mariposa de Auraxia (para la ventana de Auraxia y la isla)
    dm, mm = mariposa(True, "m")
    m = svg_suelto(dm, mm, "0 0 100 100", 256)
    for d in (INTERFAZ / "auraxia", INTERFAZ / "isla", INTERFAZ / "captura"):
        (d / "mariposa.svg").write_text(m)
    # en un solo color: icono simbólico (barra de arriba) y el de los Ajustes (se pinta de blanco)
    for tema in ("Aurora", "AuroraOscuro"):
        (INTERFAZ / "iconos" / tema / "scalable" / "apps" / "aurora-auraxia-symbolic.svg").write_text(
            svg_suelto("", mariposa_silueta("#000"), "0 0 100 100", 24))
    (INTERFAZ / "ajustes" / "iconos" / "auraxia.svg").write_text(
        svg_suelto("", mariposa_silueta("#FFFFFF"), "0 0 100 100", 24))
    print("mariposa.svg lista")


if __name__ == "__main__":
    main()
