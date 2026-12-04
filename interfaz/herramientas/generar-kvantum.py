#!/usr/bin/env python3
"""
generar-kvantum.py — crea el estilo de ventanas «Aurora» (menús, botones, casillas, pestañas...)
para el motor Kvantum, en claro (Aurora) y oscuro (AuroraDark).

Todo se dibuja en SVG (vectorial): con la pantalla a 2x o a cualquier escala sale nítido.
Kvantum corta cada pieza en 9 trozos (4 esquinas, 4 lados y el centro) y los estira; aquí cada
trozo se genera por separado con su forma exacta, sin recortes, para que el borde salga suave.

Uso:  python3 generar-kvantum.py   (escribe en interfaz/kvantum/Aurora y interfaz/kvantum/AuroraDark)
"""
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent / "kvantum"
ACENTO = "#7b4dff"
# Esquinas del clic derecho (menús) y de la opción marcada dentro
RADIO_MENU = 14
RADIO_OPCION = 7

TEMAS = {
    "Aurora": dict(
        oscuro=False,
        texto="#16152b", texto2="#6b6a80", texto3="#a9a8b8", desact="#16152b59",
        ventana="#f4f3fa", base="#ffffff", alterno="#f7f6fc",
        boton="#ffffff", boton_h="#fbfaff", boton_p="#ebeaf4", borde="#16152b", borde_a=0.16,
        menu="#f9f8fe", menu_a=0.80, menu_borde_a=0.12, menu_cristal=0.76,
        hover="#16152b", hover_a=0.06, sep_a=0.10,
        pista="#16152b", pista_a=0.10, barra="#16152b", barra_a=(0.28, 0.42, 0.55),
        tip="#fbfaff", tip_texto="#16152b",
        tab_on="#ffffff", sombra_a=0.20,
    ),
    "AuroraDark": dict(
        oscuro=True,
        texto="#efeffb", texto2="#a3a2bb", texto3="#5f5e78", desact="#efeffb59",
        ventana="#16152a", base="#121124", alterno="#18172d",
        boton="#2b2a46", boton_h="#33324f", boton_p="#3b3a5a", borde="#ffffff", borde_a=0.12,
        menu="#22213a", menu_a=0.78, menu_borde_a=0.14, menu_cristal=0.78,
        hover="#ffffff", hover_a=0.07, sep_a=0.10,
        pista="#ffffff", pista_a=0.12, barra="#ffffff", barra_a=(0.30, 0.45, 0.58),
        tip="#2a2945", tip_texto="#efeffb",
        tab_on="#3a3958", sombra_a=0.50,
    ),
}

# Variantes para el escritorio (plasmashell): mismas piezas, menús sin transparencia ni sombra
TEMAS["AuroraEscritorio"] = dict(TEMAS["Aurora"], escritorio=True)
TEMAS["AuroraEscritorioDark"] = dict(TEMAS["AuroraDark"], escritorio=True)
# Todos los menús van macizos y sin la sombra de Kvantum: con sombra, Kvantum no dibuja el marco
# redondeado y salía un recuadro oscuro alrededor (probado en KWin 6.6 Wayland, 4-dic).
for _t in ("Aurora", "AuroraDark"):
    TEMAS[_t]["escritorio"] = True
# Variantes para Archivos (Dolphin), como su maqueta: barra lateral y barra de arriba un tono más
# claras que la zona de archivos, y la selección suave (violeta clarito) en vez de violeta macizo.
TEMAS["AuroraArchivos"] = dict(TEMAS["Aurora"], ventana="#eeedf7", base="#ffffff", alterno="#f7f6fc",
                               seleccion=0.16, sel_texto="#16152b")
TEMAS["AuroraArchivosDark"] = dict(TEMAS["AuroraDark"], ventana="#25243d", base="#1b1a31", alterno="#201f37",
                                   seleccion=0.30, sel_texto="#ffffff")


def f(x):
    return ("%.3f" % x).rstrip("0").rstrip(".")


class Lienzo:
    """Va colocando cada pieza en su sitio del SVG (en filas, sin que se solapen)."""

    def __init__(self):
        self.partes = []
        self.defs = []
        self.x = 0
        self.y = 0
        self.fila = 0
        self.n = 0

    def sitio(self, w, h):
        if self.x + w > 1600:
            self.x, self.y, self.fila = 0, self.y + self.fila + 10, 0
        x, y = self.x, self.y
        self.x += w + 10
        self.fila = max(self.fila, h)
        return x, y

    def grupo(self, ident, x, y, w, h, contenido):
        # el rectángulo invisible fija la caja exacta de la pieza (Kvantum la usa para escalar)
        self.partes.append(
            f'<g id="{ident}"><rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" fill="none"/>{contenido}</g>'
        )

    def grad(self, contenido):
        self.n += 1
        gid = f"g{self.n}"
        self.defs.append(contenido.replace("ID", gid))
        return gid

    def svg(self):
        alto = self.y + self.fila + 10
        return (
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            f'<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="{alto}" viewBox="0 0 1600 {alto}">\n'
            "<!-- Estilo Aurora para Kvantum. Generado por interfaz/herramientas/generar-kvantum.py: no editar a mano -->\n"
            f"<defs>{''.join(self.defs)}</defs>\n" + "\n".join(self.partes) + "\n</svg>\n"
        )


def pintura(color, alfa=1.0):
    return f'fill="{color}"' + (f' fill-opacity="{f(alfa)}"' if alfa < 1 else "")


def trazo(color, alfa, ancho):
    return f'fill="none" stroke="{color}" stroke-opacity="{f(alfa)}" stroke-width="{f(ancho)}"'


def caja(L, nombre, P, relleno=None, borde=None, ancho=1.0, centro=20, lados=None):
    """Rectángulo redondeado de 9 trozos. P = tamaño de esquina (= radio).
    relleno = (color, alfa) ; borde = (color, alfa). lados = qué bordes se dibujan (por defecto todos)."""
    lados = lados or "tblr"
    I = centro
    ox, oy = L.sitio(2 * P + I, 2 * P + I)
    rf = pintura(*relleno) if relleno else 'fill="none"'

    def esquina(ident, cx, cy, sx, sy, usa_borde):
        # esquina local (arriba-izquierda) y luego se refleja con sx/sy.
        # El borde va como anillo relleno (no como trazo) para que la pieza mida exactamente P.
        tr = f'transform="translate({f(cx)},{f(cy)}) scale({sx},{sy})"'
        cont = ""
        if relleno:
            cont += f'<path {tr} {rf} d="M0,{f(P)} A{f(P)},{f(P)} 0 0 1 {f(P)},0 L{f(P)},{f(P)} Z"/>'
        if borde and usa_borde:
            r = P - ancho
            cont += (f'<path {tr} {pintura(*borde)} d="M0,{f(P)} A{f(P)},{f(P)} 0 0 1 {f(P)},0 '
                     f'L{f(P)},{f(ancho)} A{f(r)},{f(r)} 0 0 0 {f(ancho)},{f(P)} Z"/>')
        L.grupo(ident, ox if sx > 0 else ox + P + I, oy if sy > 0 else oy + P + I, P, P, cont)

    esquina(f"{nombre}-topleft", ox, oy, 1, 1, "t" in lados and "l" in lados)
    esquina(f"{nombre}-topright", ox + 2 * P + I, oy, -1, 1, "t" in lados and "r" in lados)
    esquina(f"{nombre}-bottomleft", ox, oy + 2 * P + I, 1, -1, "b" in lados and "l" in lados)
    esquina(f"{nombre}-bottomright", ox + 2 * P + I, oy + 2 * P + I, -1, -1, "b" in lados and "r" in lados)

    def lado(ident, x, y, w, hh, linea):
        cont = f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(hh)}" {rf}/>' if relleno else ""
        if borde and linea:
            lx, ly, lw, lh = linea
            cont += f'<rect x="{f(lx)}" y="{f(ly)}" width="{f(lw)}" height="{f(lh)}" {pintura(*borde)}/>'
        L.grupo(ident, x, y, w, hh, cont)

    a = ancho
    lado(f"{nombre}-top", ox + P, oy, I, P, "t" in lados and (ox + P, oy, I, a))
    lado(f"{nombre}-bottom", ox + P, oy + P + I, I, P, "b" in lados and (ox + P, oy + 2 * P + I - a, I, a))
    lado(f"{nombre}-left", ox, oy + P, P, I, "l" in lados and (ox, oy + P, a, I))
    lado(f"{nombre}-right", ox + P + I, oy + P, P, I, "r" in lados and (ox + 2 * P + I - a, oy + P, a, I))
    cont = f'<rect x="{f(ox+P)}" y="{f(oy+P)}" width="{I}" height="{I}" {rf}/>' if relleno else ""
    L.grupo(nombre, ox + P, oy + P, I, I, cont)


def sombra(L, nombre, D, alfa, radio):
    """Sombra suave alrededor de menús y avisos (D = grosor de la sombra)."""
    ox, oy = L.sitio(2 * D + 20, 2 * D + 20)
    I = 20
    stops = (f'<stop offset="0" stop-color="#000" stop-opacity="{f(alfa)}"/>'
             f'<stop offset="0.45" stop-color="#000" stop-opacity="{f(alfa*0.35)}"/>'
             f'<stop offset="1" stop-color="#000" stop-opacity="0"/>')
    # la sombra empieza bajo la esquina redondeada del menú (radio) para que no quede un hueco
    ini = max(0.0, min(0.9, (radio * 0.35) / (D + radio * 0.35)))
    stops_c = (f'<stop offset="0" stop-color="#000" stop-opacity="{f(alfa)}"/>'
               f'<stop offset="{f(ini)}" stop-color="#000" stop-opacity="{f(alfa)}"/>'
               f'<stop offset="{f(ini+(1-ini)*0.45)}" stop-color="#000" stop-opacity="{f(alfa*0.35)}"/>'
               f'<stop offset="1" stop-color="#000" stop-opacity="0"/>')
    for ident, x, y, cx, cy in (("topleft", ox, oy, 1, 1), ("topright", ox + D + I, oy, 0, 1),
                                ("bottomleft", ox, oy + D + I, 1, 0), ("bottomright", ox + D + I, oy + D + I, 0, 0)):
        g = L.grad(f'<radialGradient id="ID" gradientUnits="userSpaceOnUse" cx="{f(x+cx*D)}" cy="{f(y+cy*D)}" r="{f(D)}">{stops_c}</radialGradient>')
        L.grupo(f"{nombre}-{ident}", x, y, D, D, f'<rect x="{f(x)}" y="{f(y)}" width="{f(D)}" height="{f(D)}" fill="url(#{g})"/>')
    for ident, x, y, w, h, x1, y1, x2, y2 in (
            ("top", ox + D, oy, I, D, 0, 1, 0, 0), ("bottom", ox + D, oy + D + I, I, D, 0, 0, 0, 1),
            ("left", ox, oy + D, D, I, 1, 0, 0, 0), ("right", ox + D + I, oy + D, D, I, 0, 0, 1, 0)):
        g = L.grad(f'<linearGradient id="ID" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{stops}</linearGradient>')
        L.grupo(f"{nombre}-{ident}", x, y, w, h, f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" fill="url(#{g})"/>')
    L.grupo(nombre, ox + D, oy + D, I, I, f'<rect x="{f(ox+D)}" y="{f(oy+D)}" width="{I}" height="{I}" fill="none"/>')


def vacio(L, nombre, w=8, h=8):
    """Pieza transparente (con sus 9 trozos, para que Kvantum no ponga nada en su lugar)."""
    x, y = L.sitio(w, h)
    L.grupo(nombre, x, y, w, h, "")
    for lado in ("top", "bottom", "left", "right", "topleft", "topright", "bottomleft", "bottomright"):
        x, y = L.sitio(4, 4)
        L.grupo(f"{nombre}-{lado}", x, y, 4, 4, "")


def icono(L, nombre, w, h, contenido_local):
    """Pieza suelta (no se estira): flechas, casillas, círculos. contenido en coordenadas locales 0..w."""
    x, y = L.sitio(w, h)
    L.grupo(nombre, x, y, w, h, f'<g transform="translate({f(x)},{f(y)})">{contenido_local}</g>')


CHEVRON = {
    "down": "M4.5,7 L9,11.5 L13.5,7", "up": "M4.5,11 L9,6.5 L13.5,11",
    "right": "M7,4.5 L11.5,9 L7,13.5", "left": "M11,4.5 L6.5,9 L11,13.5",
}


def flecha(L, nombre, direccion, color, alfa=1.0, grosor=1.7):
    icono(L, nombre, 18, 18,
          f'<path d="{CHEVRON[direccion]}" fill="none" stroke="{color}" stroke-opacity="{f(alfa)}" '
          f'stroke-width="{grosor}" stroke-linecap="round" stroke-linejoin="round"/>')


def generar(nombre, c):
    L = Lienzo()
    oscuro = c["oscuro"]
    T, T2, T3, B = c["texto"], c["texto2"], c["texto3"], c["borde"]

    # ventanas y marcos generales
    caja(L, "window-normal", 2, (c["ventana"], 1))
    caja(L, "common-normal", 4, None, (B, c["borde_a"] * 0.8), 1)
    caja(L, "common-focused", 4, None, (B, c["borde_a"] * 0.8), 1)
    caja(L, "group-normal", 8, (B, 0.035 if not oscuro else 0.04), (B, c["borde_a"] * 0.6), 1)
    caja(L, "tabframe-normal", 8, (B, 0.025 if not oscuro else 0.035), (B, c["borde_a"] * 0.7), 1)
    vacio(L, "focus")

    # botones (también desplegables): redondeados, blancos y con borde finito
    # botones en pastilla (como los avisos de cristal de las maquetas): las esquinas se dibujan
    # grandes (16) y Kvantum las ajusta al alto del botón con frame.expansion
    caja(L, "button-normal", 16, (c["boton"], 1), (B, c["borde_a"]), 1.2)
    caja(L, "button-focused", 16, (c["boton_h"], 1), (B, c["borde_a"] * 1.35), 1.2)
    caja(L, "button-pressed", 16, (c["boton_p"], 1), (B, c["borde_a"] * 1.35), 1.2)
    caja(L, "button-toggled", 16, (ACENTO, 0.18 if not oscuro else 0.32), (ACENTO, 0.45), 1.2)
    caja(L, "button-disabled", 16, (c["boton"], 0.5), (B, c["borde_a"] * 0.5), 1.2)
    # botones de barra de herramientas: sin recuadro hasta pasar el ratón
    caja(L, "tbutton-focused", 6, (c["hover"], c["hover_a"]))
    caja(L, "tbutton-pressed", 6, (c["hover"], c["hover_a"] * 1.8))
    caja(L, "tbutton-toggled", 6, (c["hover"], c["hover_a"] * 1.6))
    vacio(L, "button-default-indicator")
    vacio(L, "tbutton-normal")
    vacio(L, "tbutton-disabled")

    # campos de texto
    caja(L, "lineedit-normal", 7, (c["base"] if not oscuro else "#ffffff", 1 if not oscuro else 0.06), (B, c["borde_a"]), 1)
    caja(L, "lineedit-focused", 7, (c["base"] if not oscuro else "#ffffff", 1 if not oscuro else 0.08), (ACENTO, 0.95), 1.6)
    caja(L, "lineedit-disabled", 7, (c["base"], 0.5), (B, c["borde_a"] * 0.5), 1)

    # menús de cristal: esquinas de 12, borde finito y sombra suave
    if c.get("escritorio"):
        # Menú macizo SIN sombra de Kvantum: con sombra, Kvantum no dibuja el marco redondeado
        # del menú (solo la sombra y el relleno cuadrado), y eso era el «recuadro oscuro».
        # Sin sombra, el marco se dibuja y fuera de la curva queda transparente.
        # 4-dic: él pidió esquinas de 14 px (antes 4).
        # 4-dic (tarde): menú de CRISTAL de verdad: relleno translúcido y KWin desenfoca lo de
        # detrás (popup_blurring). Sigue sin sombra de Kvantum (eso era lo del recuadro).
        caja(L, "menu-normal", RADIO_MENU, (c["menu"], c["menu_cristal"]), (B if not oscuro else "#ffffff", 0.10 if not oscuro else 0.16), 1)
        vacio(L, "menu-shadow")
    else:
        caja(L, "menu-normal", 9, (c["menu"], c["menu_a"]), (B, c["menu_borde_a"]), 1)
        sombra(L, "menu-shadow", 16, c["sombra_a"] * 0.9, 9)
    # la opción marcada: pastilla gris suave (como en las maquetas), no violeta macizo
    caja(L, "menuitem-focused", RADIO_OPCION, (B, 0.09 if not oscuro else 0.13))
    caja(L, "menuitem-pressed", RADIO_OPCION, (B, 0.14 if not oscuro else 0.18))
    caja(L, "menuitem-toggled", RADIO_OPCION, (B, 0.09 if not oscuro else 0.13))
    vacio(L, "menuitem-normal")
    # separador de los menús: una línea finita con margen
    icono(L, "menuitem-separator", 40, 9, f'<rect x="0" y="4" width="40" height="1" fill="{B}" fill-opacity="{f(c["sep_a"])}"/>')
    icono(L, "separator", 40, 9, f'<rect x="0" y="4" width="40" height="1" fill="{B}" fill-opacity="{f(c["sep_a"])}"/>')
    for d in ("right", "left"):
        flecha(L, f"menuitem-{d}-normal", d, T2)
        flecha(L, f"menuitem-{d}-focused", d, T)
        flecha(L, f"menuitem-{d}-pressed", d, T)
        flecha(L, f"menuitem-{d}-toggled", d, T)
        flecha(L, f"menuitem-{d}-disabled", d, T3)
    # barra de menús dentro de las apps
    vacio(L, "menubar-normal")
    caja(L, "menubaritem-focused", 5, (c["hover"], c["hover_a"] * 1.4))
    caja(L, "menubaritem-pressed", 5, (c["hover"], c["hover_a"] * 1.9))
    caja(L, "menubaritem-toggled", 5, (c["hover"], c["hover_a"] * 1.9))
    vacio(L, "menubaritem-normal")
    # marcas de los menús: solo la palomita (sin cuadradito), como en los menús de Aurora
    check = 'M4.5,9.3 L7.6,12.3 L13.5,5.8'
    for estado, col in (("normal", ACENTO), ("focused", "#ffffff"), ("pressed", "#ffffff"), ("disabled", T3)):
        vacio(L, f"menu-checkbox-{estado}", 18, 18)
        vacio(L, f"menu-radio-{estado}", 18, 18)
        icono(L, f"menu-checkbox-checked-{estado}", 18, 18,
              f'<path d="{check}" fill="none" stroke="{col}" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>')
        icono(L, f"menu-checkbox-tristate-{estado}", 18, 18,
              f'<path d="M5,9 H13" stroke="{col}" stroke-width="1.9" stroke-linecap="round"/>')
        icono(L, f"menu-radio-checked-{estado}", 18, 18, f'<circle cx="9" cy="9" r="3.2" fill="{col}"/>')

    # listas y vistas de archivos: resaltado redondeado
    caja(L, "itemview-focused", 4, (c["hover"], c["hover_a"]))
    if c.get("seleccion"):
        # selección suave y más redonda (Archivos): violeta clarito con un borde finito
        sa = c["seleccion"]
        caja(L, "itemview-pressed", 7, (ACENTO, sa * 1.25), (ACENTO, 0.35), 1)
        caja(L, "itemview-toggled", 7, (ACENTO, sa), (ACENTO, 0.28), 1)
        caja(L, "itemview-toggled-inactive", 7, (ACENTO, sa * 0.7), (ACENTO, 0.18), 1)
        caja(L, "itemview-pressed-inactive", 7, (ACENTO, sa * 0.7), (ACENTO, 0.18), 1)
    else:
        caja(L, "itemview-pressed", 4, (ACENTO, 1))
        caja(L, "itemview-toggled", 4, (ACENTO, 1))
        caja(L, "itemview-toggled-inactive", 4, (ACENTO, 0.62))
        caja(L, "itemview-pressed-inactive", 4, (ACENTO, 0.62))
    vacio(L, "itemview-normal")
    # cabeceras de columnas (vista de lista)
    caja(L, "header-normal", 1, (c["base"], 1), (B, c["sep_a"]), 1, lados="b")
    caja(L, "header-focused", 1, (c["hover"], c["hover_a"]), (B, c["sep_a"]), 1, lados="b")
    caja(L, "header-pressed", 1, (c["hover"], c["hover_a"] * 1.6), (B, c["sep_a"]), 1, lados="b")
    caja(L, "header-toggled", 1, (c["base"], 1), (B, c["sep_a"]), 1, lados="b")
    icono(L, "header-separator", 2, 20, f'<rect x="0.5" y="4" width="1" height="12" fill="{B}" fill-opacity="{f(c["sep_a"])}"/>')

    # barras de desplazamiento finas (aparecen al pasar el ratón)
    for estado, a in zip(("normal", "focused", "pressed"), c["barra_a"]):
        caja(L, f"scrollbarslider-{estado}", 5, (c["barra"], a), centro=10)
    vacio(L, "scrollbargroove-normal")

    # deslizadores
    caja(L, "slider-normal", 3, (c["pista"], c["pista_a"]), centro=6)
    caja(L, "slider-toggled", 3, (ACENTO, 1), centro=6)
    caja(L, "slider-disabled", 3, (c["pista"], c["pista_a"] * 0.6), centro=6)
    icono(L, "slider-tick-normal", 2, 6, f'<rect width="1" height="6" fill="{B}" fill-opacity="0.25"/>')
    g = L.grad('<linearGradient id="ID" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#000" stop-opacity="0.22"/><stop offset="1" stop-color="#000" stop-opacity="0"/></linearGradient>')
    for estado, rel in (("normal", "#ffffff"), ("focused", "#ffffff"), ("pressed", "#f1f0f7"), ("disabled", "#e6e5ee")):
        icono(L, f"slidercursor-{estado}", 20, 20,
              f'<circle cx="10" cy="10.8" r="9.2" fill="url(#{g})"/>'
              f'<circle cx="10" cy="10" r="8.6" fill="{rel}" stroke="#000" stroke-opacity="{0.18 if estado != "focused" else 0.28}" stroke-width="0.8"/>')

    # barras de progreso
    caja(L, "progress-normal", 3, (c["pista"], c["pista_a"]), centro=6)
    caja(L, "progress-pattern-normal", 3, (ACENTO, 1), centro=6)
    caja(L, "progress-pattern-disabled", 3, (c["pista"], c["pista_a"] * 1.5), centro=6)

    # casillas y opciones redondas
    fondo_c = c["base"] if not oscuro else "#ffffff"
    fondo_a = 1 if not oscuro else 0.08
    for estado, ab in (("normal", 0.26), ("focused", 0.40), ("pressed", 0.40), ("disabled", 0.12)):
        op = 0.45 if estado == "disabled" else 1
        icono(L, f"checkbox-{estado}", 16, 16,
              f'<rect x="0.5" y="0.5" width="15" height="15" rx="4.5" fill="{fondo_c}" fill-opacity="{f(fondo_a*op)}" stroke="{B}" stroke-opacity="{f(ab)}"/>')
        icono(L, f"radio-{estado}", 16, 16,
              f'<circle cx="8" cy="8" r="7.5" fill="{fondo_c}" fill-opacity="{f(fondo_a*op)}" stroke="{B}" stroke-opacity="{f(ab)}"/>')
        acento = ACENTO if estado != "pressed" else "#6a3cf0"
        icono(L, f"checkbox-checked-{estado}", 16, 16,
              f'<g opacity="{op}"><rect width="16" height="16" rx="4.5" fill="{acento}"/>'
              '<path d="M4.2,8.3 L6.9,11 L11.9,5.4" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></g>')
        icono(L, f"checkbox-tristate-{estado}", 16, 16,
              f'<g opacity="{op}"><rect width="16" height="16" rx="4.5" fill="{acento}"/>'
              '<path d="M4.5,8 H11.5" stroke="#fff" stroke-width="2" stroke-linecap="round"/></g>')
        icono(L, f"radio-checked-{estado}", 16, 16,
              f'<g opacity="{op}"><circle cx="8" cy="8" r="8" fill="{acento}"/><circle cx="8" cy="8" r="3" fill="#fff"/></g>')
    # casillas dentro de listas seleccionadas (sobre el violeta)
    for estado in ("focused", "normal"):
        icono(L, f"item-checkbox-checked-{estado}", 16, 16,
              '<rect x="0.5" y="0.5" width="15" height="15" rx="4.5" fill="#fff"/>'
              f'<path d="M4.2,8.3 L6.9,11 L11.9,5.4" fill="none" stroke="{ACENTO}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>')

    # pestañas: control segmentado (pista gris y la pestaña elegida como una pastilla)
    caja(L, "tabBarFrame-normal", 6, (c["hover"], c["hover_a"] * 1.1))
    vacio(L, "tab-normal")
    caja(L, "tab-focused", 5, (c["hover"], c["hover_a"] * 0.9))
    caja(L, "tab-toggled", 5, (c["tab_on"], 1), (B, c["borde_a"] * 0.6), 0.8)
    caja(L, "tab-pressed", 5, (c["hover"], c["hover_a"] * 1.6))
    for estado, col, fondo in (("normal", T2, None), ("focused", T, (c["hover"], c["hover_a"] * 1.8)),
                               ("pressed", T, (c["hover"], c["hover_a"] * 2.6)), ("disabled", T3, None),
                               ("toggled", T2, None), ("toggledFocused", T, (c["hover"], c["hover_a"] * 1.8)),
                               ("toggledPressed", T, (c["hover"], c["hover_a"] * 2.6))):
        circ = f'<circle cx="8" cy="8" r="8" {pintura(*fondo)}/>' if fondo else ""
        icono(L, f"tab-close-{estado}", 16, 16,
              circ + f'<path d="M5.4,5.4 L10.6,10.6 M10.6,5.4 L5.4,10.6" stroke="{col}" stroke-width="1.5" stroke-linecap="round"/>')

    # avisos (tooltips)
    # sin sombra de Kvantum: con sombra salía un recuadro oscuro (igual que en los menús)
    caja(L, "tooltip-normal", 6, (c["tip"], 1), (B, c["menu_borde_a"]), 1)
    sombra(L, "tooltip-shadow", 10, c["sombra_a"] * 0.7, 6)

    # flechas de línea (desplegables, árboles, botones con menú)
    for d in ("down", "up", "left", "right"):
        flecha(L, f"arrow-{d}-normal", d, T2)
        flecha(L, f"arrow-{d}-focused", d, T)
        flecha(L, f"arrow-{d}-pressed", d, T)
        flecha(L, f"arrow-{d}-toggled", d, T)
        flecha(L, f"arrow-{d}-disabled", d, T3)
    for estado, col in (("normal", T2), ("focused", T), ("pressed", T), ("disabled", T3)):
        flecha(L, f"tree-plus-{estado}", "right", col, grosor=1.6)
        flecha(L, f"tree-minus-{estado}", "down", col, grosor=1.6)
        icono(L, f"arrow-plus-{estado}", 18, 18, f'<path d="M9,4.5 V13.5 M4.5,9 H13.5" stroke="{col}" stroke-width="1.6" stroke-linecap="round"/>')
        icono(L, f"arrow-minus-{estado}", 18, 18, f'<path d="M4.5,9 H13.5" stroke="{col}" stroke-width="1.6" stroke-linecap="round"/>')

    # cosas que no se dibujan (asas, rejillas): así no aparecen los adornos de KDE
    for n in ("toolbar-handle", "splitter-grip-normal", "splitter-grip-focused", "splitter-grip-pressed",
              "resize-grip-normal", "resize-grip-focused", "grip-normal", "grip-focused", "grip-pressed",
              "dock-normal", "dock-focused", "tab-tear", "toolbar-normal", "statusbar-normal"):
        vacio(L, n)
    return L.svg()


KVCONFIG = """[%General]
author=Aurora
comment=Estilo de ventanas de Aurora: cristal, esquinas redondeadas y menús compactos
x11drag=menubar_and_primary_toolbar
alt_mnemonic=true
left_tabs=false
center_doc_tabs=true
center_normal_tabs=true
attach_active_tab=false
embedded_tabs=false
mirror_doc_tabs=false
group_toolbar_buttons=false
toolbar_item_spacing=2
toolbar_interior_spacing=4
toolbar_separator_thickness=0
spread_progressbar=true
composite=true
menu_shadow_depth={menu_sombra}
menu_separator_height=11
tooltip_shadow_depth=0
splitter_width=1
scroll_width=10
scroll_arrows=false
scroll_min_extent=40
transient_scrollbar=true
transient_groove=true
scrollbar_in_view=true
slider_width=6
slider_handle_width=20
slider_handle_length=20
check_size=16
textless_progressbar=false
progressbar_thickness=6
menubar_mouse_tracking=true
toolbutton_style=1
click_behavior=0
translucent_windows=false
blurring=false
popup_blurring=false
vertical_spin_indicators=false
spin_button_width=24
fill_rubberband=false
merge_menubar_with_toolbar=true
small_icon_size=16
large_icon_size=32
button_icon_size=16
toolbar_icon_size=16
combo_as_lineedit=true
animate_states=true
combo_menu=true
hide_combo_checkboxes=true
combo_focus_rect=false
groupbox_top_label=true
inline_spin_indicators=true
inline_spin_separator=false
joined_inactive_tabs=false
layout_spacing=6
layout_margin=12
submenu_overlap=0
submenu_delay=150
tooltip_delay=-1
tree_branch_line=false
no_window_pattern=true
dialog_button_layout=1
respect_DE=true
scroll_arrows=false
popup_shadows=true
shadowless_popup=false
menu_blur_radius={menu_marco}
tooltip_blur_radius=6
contrast=1.00
intensity=1.00
saturation=1.00
reduce_window_opacity=0
reduce_menu_opacity=0

[GeneralColors]
window.color={ventana}
base.color={base}
alt.base.color={alterno}
button.color={boton}
light.color={claro}
mid.light.color={medioclaro}
dark.color={oscuro}
mid.color={medio}
highlight.color={acento}
inactive.highlight.color={acento_inact}
text.color={texto}
window.text.color={texto}
button.text.color={texto}
disabled.text.color={desact}
tooltip.base.color={tip}
tooltip.text.color={tip_texto}
highlight.text.color={sel_texto}
link.color={acento}
link.visited.color=#9b59d0
progress.indicator.text.color={texto}

[Hacks]
transparent_ktitle_label=true
transparent_dolphin_view=false
transparent_pcmanfm_sidepane=true
transparent_pcmanfm_view=false
blur_translucent=true
transparent_menutitle=true
respect_darkness=true
force_size_grip=false
iconless_pushbutton=true
iconless_menu=false
transparent_arrow_button=true
tint_on_mouseover=0
no_selection_tint=true
disabled_icon_opacity=45
lxqtmainmenu_iconsize=16
normal_default_pushbutton=true
single_top_toolbar=true
middle_click_scroll=false
centered_forms=false
kinetic_scrolling=false
noninteger_translucency=false
blur_only_active_window=false

[PanelButtonCommand]
frame=true
frame.element=button
frame.top=7
frame.bottom=7
frame.left=7
frame.right=7
interior=true
interior.element=button
indicator.size=14
indicator.element=arrow
text.normal.color={texto}
text.focus.color={texto}
text.press.color={texto}
text.toggle.color={texto}
text.disabled.color={desact}
text.shadow=0
text.margin=1
text.iconspacing=6
text.margin.top=0
text.margin.bottom=0
text.margin.left=6
text.margin.right=6
min_width=+2font
min_height=+0.2font
frame.expansion=40

[PanelButtonTool]
inherits=PanelButtonCommand
frame.element=tbutton
interior.element=tbutton
text.margin.left=1
text.margin.right=1
text.margin.top=0
text.margin.bottom=0
min_width=+0.3font
min_height=+0.3font
frame.expansion=0

frame.top=6
frame.bottom=6
frame.left=6
frame.right=6
[ToolbarButton]
inherits=PanelButtonTool
text.normal.color={texto2}
text.focus.color={texto}
text.press.color={texto}
text.toggle.color={texto}

[Dock]
inherits=PanelButtonCommand
interior=false
frame=false

[DockTitle]
inherits=PanelButtonCommand
frame=false
interior=false
text.normal.color={texto3}
text.focus.color={texto3}
text.bold=true

[IndicatorSpinBox]
inherits=PanelButtonCommand
frame=false
interior=false
indicator.element=arrow
indicator.size=14

[RadioButton]
inherits=PanelButtonCommand
frame=false
interior.element=radio
text.margin.left=6
text.margin.right=0

[CheckBox]
inherits=PanelButtonCommand
frame=false
interior.element=checkbox
text.margin.left=6
text.margin.right=0

[Focus]
inherits=PanelButtonCommand
frame=true
frame.element=focus
interior=false
frame.top=3
frame.bottom=3
frame.left=3
frame.right=3
frame.patternsize=0
frame.expansion=0

[GenericFrame]
inherits=PanelButtonCommand
frame=true
interior=false
frame.element=common
interior.element=common
frame.top=4
frame.bottom=4
frame.left=4
frame.right=4
frame.expansion=0

[LineEdit]
inherits=PanelButtonCommand
frame.element=lineedit
interior.element=lineedit
frame.top=7
frame.bottom=7
frame.left=7
frame.right=7
text.margin.left=1
text.margin.right=1
frame.expansion=0

[DropDownButton]
inherits=PanelButtonCommand
indicator.element=arrow-down
indicator.size=14

[IndicatorArrow]
indicator.element=arrow
indicator.size=14

[ToolboxTab]
inherits=PanelButtonCommand
interior.element=tab
frame.element=tab
frame.expansion=0

[Tab]
inherits=PanelButtonCommand
interior.element=tab
frame.element=tab
frame.top=5
frame.bottom=5
frame.left=5
frame.right=5
text.margin.left=9
text.margin.right=9
text.margin.top=0
text.margin.bottom=0
indicator.element=tab
indicator.size=16
text.normal.color={texto2}
text.focus.color={texto}
text.press.color={texto}
text.toggle.color={texto}
text.toggle.bold=false
focusFrame=false
min_width=+1font
min_height=+0.5font
frame.expansion=0

[TabFrame]
inherits=PanelButtonCommand
frame.element=tabframe
interior.element=tabframe
interior=true
frame.top=8
frame.bottom=8
frame.left=8
frame.right=8
frame.expansion=0

[TabBarFrame]
inherits=GenericFrame
frame=true
interior=true
frame.element=tabBarFrame
interior.element=tabBarFrame
frame.top=6
frame.bottom=6
frame.left=6
frame.right=6
frame.expansion=0

[TreeExpander]
inherits=PanelButtonCommand
frame=false
interior=false
indicator.size=14
indicator.element=tree

[HeaderSection]
inherits=PanelButtonCommand
interior.element=header
frame.element=header
frame.top=1
frame.bottom=1
frame.left=1
frame.right=1
text.margin.top=3
text.margin.bottom=3
text.margin.left=8
text.margin.right=8
text.normal.color={texto2}
text.focus.color={texto}
text.press.color={texto}
text.toggle.color={texto2}
indicator.element=arrow
indicator.size=12
frame.expansion=0

[SizeGrip]
indicator.element=resize-grip

[Toolbar]
inherits=PanelButtonCommand
indicator.element=toolbar
indicator.size=0
text.margin=0
frame=false
interior=false
frame.element=toolbar
interior.element=toolbar
text.normal.color={texto}
text.focus.color={texto}
frame.top=0
frame.bottom=0
frame.left=0
frame.right=0
frame.expansion=0

[Slider]
inherits=PanelButtonCommand
frame.element=slider
interior.element=slider
frame.top=3
frame.bottom=3
frame.left=3
frame.right=3
frame.expansion=6

[SliderCursor]
inherits=PanelButtonCommand
frame=false
interior.element=slidercursor

[Progressbar]
inherits=PanelButtonCommand
frame.element=progress
interior.element=progress
frame.top=3
frame.bottom=3
frame.left=3
frame.right=3
text.margin=0
text.normal.color={texto2}
text.focus.color={texto2}
text.press.color={texto2}
text.toggle.color={texto2}
text.bold=false
frame.expansion=6

[ProgressbarContents]
inherits=PanelButtonCommand
frame=true
frame.element=progress-pattern
interior.element=progress-pattern
frame.top=3
frame.bottom=3
frame.left=3
frame.right=3
frame.expansion=6

[ItemView]
inherits=PanelButtonCommand
text.margin=true
frame.element=itemview
interior.element=itemview
frame.top=4
frame.bottom=4
frame.left=4
frame.right=4
text.margin.top=0
text.margin.bottom=0
text.margin.left=2
text.margin.right=2
text.normal.color={texto}
text.focus.color={texto}
text.press.color={sel_texto}
text.toggle.color={sel_texto}
min_height=+0.6font
frame.expansion=0

[Splitter]
indicator.size=0
interior=false
frame=false

[Scrollbar]
inherits=PanelButtonCommand
indicator.element=arrow
indicator.size=0
interior=false
frame=false

[ScrollbarSlider]
inherits=PanelButtonCommand
frame.element=scrollbarslider
interior.element=scrollbarslider
interior=true
frame.left=5
frame.right=5
frame.top=5
frame.bottom=5
indicator.element=grip
indicator.size=0
frame.expansion=10

[ScrollbarGroove]
inherits=PanelButtonCommand
interior=false
frame=false

[MenuItem]
inherits=PanelButtonCommand
frame=true
frame.element=menuitem
interior.element=menuitem
indicator.element=menuitem
indicator.size=14
text.normal.color={texto}
text.focus.color={texto}
text.press.color={texto}
text.toggle.color={texto}
text.disabled.color={texto3}
text.margin.top=0
text.margin.bottom=0
text.margin.left=1
text.margin.right=2
text.iconspacing=9
frame.top={radio_opcion}
frame.bottom={radio_opcion}
frame.left={radio_opcion}
frame.right={radio_opcion}
min_height=+0.4font
frame.expansion=0

[MenuBar]
inherits=PanelButtonCommand
frame=false
interior=false
frame.element=menubar
interior.element=menubar
frame.expansion=0

[MenuBarItem]
inherits=PanelButtonCommand
interior=true
interior.element=menubaritem
frame.element=menubaritem
frame.top=5
frame.bottom=5
frame.left=5
frame.right=5
text.margin.left=3
text.margin.right=3
text.margin.top=0
text.margin.bottom=0
text.normal.color={texto}
text.focus.color={texto}
text.press.color={texto}
text.toggle.color={texto}
frame.expansion=0

[TitleBar]
inherits=PanelButtonCommand
frame=false
interior=false
indicator.size=12
indicator.element=mdi
text.normal.color={texto2}
text.focus.color={texto}
text.bold=true
frame.expansion=0

[ComboBox]
inherits=PanelButtonCommand
indicator.element=arrow
indicator.size=14
text.margin.left=10
text.margin.right=4

[Menu]
inherits=PanelButtonCommand
frame.top={menu_marco}
frame.bottom={menu_marco}
frame.left={menu_marco}
frame.right={menu_marco}
frame.element=menu
interior.element=menu
text.normal.color={texto}
text.shadow=false
frame.expansion=0

[GroupBox]
inherits=GenericFrame
frame=true
interior=true
frame.element=group
interior.element=group
text.shadow=0
text.margin=0
frame.top=8
frame.bottom=8
frame.left=8
frame.right=8
text.normal.color={texto2}
text.press.color={texto2}
text.focus.color={texto2}
text.bold=true
frame.expansion=0

[ToolTip]
inherits=GenericFrame
frame.top=6
frame.bottom=6
frame.left=6
frame.right=6
interior=true
text.shadow=0
text.margin=0
interior.element=tooltip
frame.element=tooltip
text.normal.color={tip_texto}
frame.expansion=0

[StatusBar]
inherits=GenericFrame
frame=false
interior=false

[Window]
interior=true
interior.element=window
frame=false
frame.element=window
"""


def mezcla(a, b, t):
    a = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    b = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join("%02x" % round(x + (y - x) * t) for x, y in zip(a, b))


def main():
    for nombre, c in TEMAS.items():
        d = RAIZ / nombre
        d.mkdir(parents=True, exist_ok=True)
        (d / f"{nombre}.svg").write_text(generar(nombre, c), encoding="utf-8")
        v = dict(c)
        v.update(
            menu_sombra=0 if c.get("escritorio") else 16,
            radio_opcion=RADIO_OPCION,
            menu_marco=RADIO_MENU if c.get("escritorio") else 9,
            acento=ACENTO,
            sel_texto=c.get("sel_texto", "#ffffff"),
            acento_inact="#9d80ff" if not c["oscuro"] else "#5b45a8",
            claro="#ffffff" if not c["oscuro"] else "#3a3958",
            medioclaro=mezcla(c["ventana"], "#ffffff" if not c["oscuro"] else "#5a5980", 0.4),
            medio=mezcla(c["ventana"], "#000000" if not c["oscuro"] else "#ffffff", 0.14),
            oscuro=mezcla(c["ventana"], "#000000" if not c["oscuro"] else "#ffffff", 0.30),
        )
        (d / f"{nombre}.kvconfig").write_text(KVCONFIG.format(**v), encoding="utf-8")
        print("escrito", d)


if __name__ == "__main__":
    main()
