#!/usr/bin/env python3
"""Genera el tema de Aurora para el menú de arranque (GRUB) a la resolución exacta de tu pantalla.

GRUB no sabe dibujar vectores: solo pinta imágenes PNG y letras ya preparadas. Por eso aquí
se dibuja TODO en vectorial con Qt (logo, letras, tarjeta de cristal, iconos) y se guarda
a la resolución nativa del monitor: así se ve nítido, sin ampliar ni encoger nada.

    tema-grub.py --ancho 2560 --alto 1440 --destino /boot/grub/themes/aurora \
                 --texto Inter-Regular.pf2 --negrita Inter-SemiBold.pf2 --pie Inter-Regular-16.pf2

Las letras del menú (.pf2) las crea antes aurora-grub con grub-mkfont; aquí solo se lee su nombre.
"""
import argparse
import os
import struct
import sys
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
AQUI = Path(__file__).resolve().parent

from PyQt6.QtCore import QByteArray, QPointF, QRectF, Qt  # noqa: E402
from PyQt6.QtGui import (QBrush, QColor, QFont, QFontDatabase, QGuiApplication, QImage,  # noqa: E402
                         QLinearGradient, QPainter, QPainterPath, QPen)
from PyQt6.QtSvg import QSvgRenderer  # noqa: E402

LOGO = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><defs><linearGradient id="g" x1="0" y1="0" '
        'x2="1" y2="1"><stop offset="0" stop-color="#3fe0ff"/><stop offset=".5" stop-color="#8b5cff"/>'
        '<stop offset="1" stop-color="#e040fb"/></linearGradient></defs><path fill="url(#g)" '
        'd="M3 20c2.5-7 5.5-14 9-16 3.5 2 6.5 9 9 16-3-3-6-4.5-9-4.5S6 17 3 20z"/></svg>')
TRAZO = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="2" '
         'stroke-linecap="round" stroke-linejoin="round" opacity="{op}">{d}</svg>')
ICONOS = {
    # clase del menú -> dibujo
    "aurora": LOGO,
    "windows": ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="#FFFFFF" opacity=".85">'
                '<path d="M3 5.5l7.5-1v7H3zM11.5 4.4L21 3v8.5h-9.5zM3 12.5h7.5v7L3 18.5zM11.5 12.5H21V21l-9.5-1.4z"/></svg>'),
    "avanzadas": TRAZO.format(op=".8", d='<path d="M14.7 6.3a4 4 0 0 0-5.4 5.4L4 17l3 3 5.3-5.3a4 4 0 0 0 5.4-5.4'
                                         'l-2.5 2.5-2.5-.5-.5-2.5z"/>'),
    "bios": TRAZO.format(op=".8", d='<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9 '
                                    '7 7M17 17l2.1 2.1M4.9 19.1 7 17M17 7l2.1-2.1"/>'),
    "memtest": TRAZO.format(op=".8", d='<rect x="6" y="6" width="12" height="12" rx="2"/><path d="M9 2v4M15 2v4M9 18v4'
                                       'M15 18v4M2 9h4M2 15h4M18 9h4M18 15h4"/>'),
    "recuperacion": TRAZO.format(op=".8", d='<path d="M12 3l8 3v6c0 4.5-3.5 8-8 9-4.5-1-8-4.5-8-9V6z"/>'
                                            '<path d="M9 12l2 2 4-4"/>'),
}
# otras clases que pone GRUB por su cuenta y su icono
ALIAS = {"gnu-linux": "aurora", "ubuntu": "aurora", "kubuntu": "aurora", "os": "aurora"}


def nombre_pf2(ruta):
    """El nombre interno de una letra .pf2 (el que hay que poner en theme.txt)."""
    datos = Path(ruta).read_bytes()
    i = 12 if datos[:4] == b"FILE" else 0
    while i + 8 <= len(datos):
        etiqueta, largo = datos[i:i + 4], struct.unpack(">I", datos[i + 4:i + 8])[0]
        if etiqueta == b"NAME":
            return datos[i + 8:i + 8 + largo].rstrip(b"\0").decode()
        if etiqueta == b"DATA":
            break
        i += 8 + largo
    sys.exit(f"No encuentro el nombre de la letra {ruta}")


def svg_a_imagen(svg, ancho, alto=None):
    alto = alto or ancho
    img = QImage(ancho, alto, QImage.Format.Format_ARGB32_Premultiplied)
    img.fill(Qt.GlobalColor.transparent)
    p = QPainter(img)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    QSvgRenderer(QByteArray(svg.encode())).render(p, QRectF(0, 0, ancho, alto))
    p.end()
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ancho", type=int, required=True)
    ap.add_argument("--alto", type=int, required=True)
    ap.add_argument("--destino", required=True)
    ap.add_argument("--texto", required=True)
    ap.add_argument("--negrita", required=True)
    ap.add_argument("--pie", required=True)
    ap.add_argument("--fondo", default=str(AQUI / "fondo-base.jpg"))
    ap.add_argument("--sora", default="")
    ap.add_argument("--entradas", type=int, default=4)   # opciones del menú (la tarjeta mide justo eso)
    a = ap.parse_args()

    app = QGuiApplication(["tema-grub", "-platform", "offscreen"])  # noqa: F841 (tiene que seguir viva)
    W, H = a.ancho, a.alto
    s = H / 1080.0                    # todo está medido sobre una pantalla de 1080 de alto
    cx = W / 2.0
    dst = Path(a.destino)
    (dst / "icons").mkdir(parents=True, exist_ok=True)

    familia_sora = "Sora"
    for f in (a.sora, "/usr/local/share/fonts/aurora/Sora-Variable.ttf", str(AQUI.parent.parent / "fuentes/Sora-Variable.ttf")):
        if f and Path(f).is_file():
            i = QFontDatabase.addApplicationFont(f)
            if i >= 0:
                familia_sora = QFontDatabase.applicationFontFamilies(i)[0]
                break

    # medidas (las de la maqueta aprobada, en una pantalla de 1080)
    marca_alto, hueco, item, relleno = 77, 56, 60, 12
    n_items = max(2, min(6, a.entradas))
    lista_alto = relleno * 2 + item * n_items
    arriba = 540 - (marca_alto + hueco + lista_alto) / 2
    marca_y = arriba + marca_alto / 2
    tarjeta = QRectF(cx - 360 * s, (arriba + marca_alto + hueco) * s, 720 * s, lista_alto * s)

    # --- fondo: la aurora desenfocada + logo + tarjeta de cristal + ayuda de teclas -----------
    fondo = QImage(W, H, QImage.Format.Format_RGB32)
    p = QPainter(fondo)
    p.setRenderHints(QPainter.RenderHint.Antialiasing | QPainter.RenderHint.SmoothPixmapTransform
                     | QPainter.RenderHint.TextAntialiasing)
    base = QImage(a.fondo)
    # que cubra toda la pantalla sin deformarse
    esc = max(W / base.width(), H / base.height())
    bw, bh = base.width() * esc, base.height() * esc
    p.drawImage(QRectF((W - bw) / 2, (H - bh) / 2, bw, bh), base)

    # logo + «Aurora»
    f = QFont(familia_sora)
    f.setPixelSize(round(64 * s))
    f.setWeight(QFont.Weight.DemiBold)
    f.setLetterSpacing(QFont.SpacingType.AbsoluteSpacing, -1 * s)
    p.setFont(f)
    ancho_txt = p.fontMetrics().horizontalAdvance("Aurora")
    logo = 64 * s
    total = logo + 18 * s + ancho_txt
    x0 = cx - total / 2
    QSvgRenderer(QByteArray(LOGO.encode())).render(p, QRectF(x0, marca_y * s - logo / 2, logo, logo))
    p.setPen(QColor("#F2F2FA"))
    p.drawText(QRectF(x0 + logo + 18 * s, marca_y * s - 50 * s, ancho_txt + 4 * s, 100 * s),
               Qt.AlignmentFlag.AlignLeft | Qt.AlignmentFlag.AlignVCenter, "Aurora")

    # tarjeta de cristal (sombra suave + cristal + borde fino)
    r = 22 * s
    for k in range(14, 0, -1):
        sombra = QPainterPath()
        sombra.addRoundedRect(tarjeta.adjusted(-k * 2 * s, -k * 2 * s + 12 * s, k * 2 * s, k * 2 * s + 12 * s),
                              r + k * 2 * s, r + k * 2 * s)
        p.fillPath(sombra, QColor(0, 0, 0, 7))
    cam = QPainterPath()
    cam.addRoundedRect(tarjeta, r, r)
    p.fillPath(cam, QColor(37, 36, 63, 158))
    p.setPen(QPen(QColor(255, 255, 255, 31), max(1.0, 1 * s)))
    p.drawPath(cam)

    # ayuda de teclas (fija) debajo de la cuenta atrás
    fi = QFont("Inter")
    fi.setPixelSize(round(16 * s))
    p.setFont(fi)
    fm = p.fontMetrics()
    trozos = [("tecla", "↑"), ("tecla", "↓"), ("txt", " elegir   ·   "), ("tecla", "Intro"), ("txt", " arrancar")]
    fk = QFont("Inter")
    fk.setPixelSize(round(14 * s))

    def ancho_trozo(t, v):
        if t == "txt":
            return fm.horizontalAdvance(v)
        from PyQt6.QtGui import QFontMetricsF
        return max(28 * s, QFontMetricsF(fk).horizontalAdvance(v) + 16 * s) + 6 * s

    total = sum(ancho_trozo(t, v) for t, v in trozos)
    x = cx - total / 2
    y = 1022 * s
    for t, v in trozos:
        w = ancho_trozo(t, v)
        if t == "txt":
            p.setFont(fi)
            p.setPen(QColor(242, 242, 250, 153))
            p.drawText(QRectF(x, y - 14 * s, w, 28 * s), Qt.AlignmentFlag.AlignVCenter | Qt.AlignmentFlag.AlignLeft, v)
        else:
            caja = QRectF(x + 3 * s, y - 12 * s, w - 6 * s, 24 * s)
            pc = QPainterPath()
            pc.addRoundedRect(caja, 7 * s, 7 * s)
            p.fillPath(pc, QColor(255, 255, 255, 31))
            p.setPen(QPen(QColor(255, 255, 255, 46), max(1.0, s)))
            p.drawPath(pc)
            p.setFont(fk)
            p.setPen(QColor("#F2F2FA"))
            p.drawText(caja, Qt.AlignmentFlag.AlignCenter, v)
        x += w
    p.end()
    fondo.save(str(dst / "fondo.png"))

    # --- elemento elegido: pastilla con el degradado de Aurora, en 9 trozos (como pide GRUB) ----
    # GRUB pone los trozos de los lados POR FUERA del texto: los de izquierda/derecha (bw) hacen de
    # margen del icono y los de arriba/abajo (bh) se restan del alto. Medido para que la pastilla
    # mida justo 60 de alto y el centro no se estire nada.
    bw, bh = round(22 * s), round(14 * s)
    item_w = round(tarjeta.width() - 2 * relleno * s)
    paso = round(item * s)
    item_h = paso                              # alto total de la pastilla
    sel = QImage(item_w, item_h, QImage.Format.Format_ARGB32_Premultiplied)
    sel.fill(Qt.GlobalColor.transparent)
    p = QPainter(sel)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    rr = QRectF(0.5, 0.5, item_w - 1, item_h - 1)
    camino = QPainterPath()
    camino.addRoundedRect(rr, 14 * s, 14 * s)
    g = QLinearGradient(0, 0, item_w, 0)
    g.setColorAt(0, QColor(63, 224, 255, 71))
    g.setColorAt(.55, QColor(139, 92, 255, 82))
    g.setColorAt(1, QColor(224, 64, 251, 71))
    p.fillPath(camino, QBrush(g))
    p.setPen(QPen(QColor(255, 255, 255, 56), max(1.0, s)))
    p.drawPath(camino)
    p.end()
    vacio = QImage(item_w, item_h, QImage.Format.Format_ARGB32_Premultiplied)
    vacio.fill(Qt.GlobalColor.transparent)
    cortes = {"nw": (0, 0, bw, bh), "n": (bw, 0, item_w - 2 * bw, bh), "ne": (item_w - bw, 0, bw, bh),
              "w": (0, bh, bw, item_h - 2 * bh), "c": (bw, bh, item_w - 2 * bw, item_h - 2 * bh),
              "e": (item_w - bw, bh, bw, item_h - 2 * bh), "sw": (0, item_h - bh, bw, bh),
              "s": (bw, item_h - bh, item_w - 2 * bw, bh), "se": (item_w - bw, item_h - bh, bw, bh)}
    for nombre, (x, y, w, h) in cortes.items():
        sel.copy(x, y, w, h).save(str(dst / f"elegido_{nombre}.png"))
        vacio.copy(x, y, w, h).save(str(dst / f"normal_{nombre}.png"))   # mismos márgenes, sin dibujo

    # --- iconos ---------------------------------------------------------------------------------
    lado = round(22 * s)
    for nombre, svg in ICONOS.items():
        svg_a_imagen(svg, lado).save(str(dst / "icons" / f"{nombre}.png"))
    for alias, de in ALIAS.items():
        svg_a_imagen(ICONOS[de], lado).save(str(dst / "icons" / f"{alias}.png"))

    # --- theme.txt ------------------------------------------------------------------------------
    t, n, pie = nombre_pf2(a.texto), nombre_pf2(a.negrita), nombre_pf2(a.pie)
    menu_x = round(tarjeta.left() + relleno * s)
    menu_y = round(tarjeta.top() + relleno * s)
    # Posición relativa al centro de la pantalla («50%-N»): si GRUB no puede usar la resolución de
    # la pantalla (pasa con monitores panorámicos) y arranca con otra, el fondo se estira y la lista
    # se quedaba en una esquina. Así siempre queda centrada encima de la tarjeta.
    def centro(pos, mitad):
        d = round(pos - mitad)
        return f"50%{'+' if d >= 0 else '-'}{abs(d)}"
    menu_izq, menu_arriba = centro(menu_x, W / 2), centro(menu_y, H / 2)
    tema = f"""# Tema de Aurora para el menú de arranque ({W}x{H}). Lo genera aurora-grub: no lo edites a mano.
title-text: ""
desktop-image: "fondo.png"
desktop-color: "#0B0A1A"
terminal-font: "{t}"
terminal-left: "0"
terminal-top: "0"
terminal-width: "100%"
terminal-height: "100%"
terminal-border: "0"

+ boot_menu {{
    left = {menu_izq}
    top = {menu_arriba}
    width = {item_w}
    height = {paso * n_items + 2}
    item_font = "{t}"
    selected_item_font = "{n}"
    item_color = "#E6E6F0"
    selected_item_color = "#FFFFFF"
    item_height = {paso - 2 * bh}
    item_padding = 0
    item_spacing = {2 * bh}
    icon_width = {lado}
    icon_height = {lado}
    item_icon_space = {round(16 * s)}
    selected_item_pixmap_style = "elegido_*.png"
    item_pixmap_style = "normal_*.png"
    scrollbar = false
}}

+ label {{
    id = "__timeout__"
    left = 0
    top = {centro(982 * s, H / 2)}
    width = 100%
    height = {round(24 * s)}
    align = "center"
    font = "{pie}"
    color = "#A9A9BB"
    text = "Arranca solo en %d s"
}}
"""
    (dst / "theme.txt").write_text(tema)
    print(f"Tema listo en {dst} ({W}x{H})")


if __name__ == "__main__":
    main()
