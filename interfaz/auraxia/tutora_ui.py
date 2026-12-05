"""Partes de la ventana de Auraxia para el modo «Tutora» (ver tutora.py).

  PanelApuntes   la columna de la izquierda: tus asignaturas, «Añadir carpeta…» y lo leído
  Tutora         la lógica del modo: preguntar con tus apuntes, test, tarjetas, resumen y
                 «más fácil»; pinta la conversación con las fuentes (archivo y página)
"""
import html
import re
import subprocess
import threading
from pathlib import Path

from PyQt6.QtCore import QObject, QRectF, Qt, pyqtSignal
from PyQt6.QtGui import QColor, QFont, QPainter, QPainterPath, QPen
from PyQt6.QtWidgets import (QFileDialog, QInputDialog, QLabel, QMenu, QPushButton, QVBoxLayout,
                             QWidget)

import tutora

ANCHO_PANEL = 240
# auraxia.py pone aquí sus funciones (para no importarla otra vez)
md_a_html = None
avisar_isla = None


def _esc(t):
    return html.escape(t or "", quote=False)


class FilaAsignatura(QPushButton):
    """Una asignatura: cuadradito de color, nombre y cuántos archivos tiene leídos."""

    def __init__(self, ident, nombre, color, cuenta, panel):
        super().__init__(panel)
        self.ident, self.nombre, self.color, self.cuenta = ident, nombre, color, cuenta
        self.panel = panel
        self.setCursor(Qt.CursorShape.PointingHandCursor)
        self.setFixedHeight(36)
        self.setCheckable(True)
        self.setToolTip(nombre)
        self.setContextMenuPolicy(Qt.ContextMenuPolicy.CustomContextMenu)
        self.customContextMenuRequested.connect(lambda p: panel.menu_asignatura(self, self.mapToGlobal(p)))

    def paintEvent(self, _):
        o = self.panel.oscuro
        p = QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        r = QRectF(self.rect()).adjusted(0.5, 0.5, -0.5, -0.5)
        if self.isChecked():
            p.setBrush(QColor(139, 92, 255, 52 if o else 40))
            p.setPen(Qt.PenStyle.NoPen)
            p.drawRoundedRect(r, 9, 9)
        elif self.underMouse():
            p.setBrush(QColor(255, 255, 255, 14) if o else QColor(0, 0, 0, 10))
            p.setPen(Qt.PenStyle.NoPen)
            p.drawRoundedRect(r, 9, 9)
        texto = QColor("#F2F2FA") if o else QColor("#1D1D2B")
        suave = QColor("#9a9ac0") if o else QColor("#6f6f8e")
        x = 10
        if self.color:
            p.setBrush(QColor(self.color))
            p.setPen(Qt.PenStyle.NoPen)
            p.drawRoundedRect(QRectF(x, self.height() / 2 - 5, 10, 10), 3, 3)
            x += 20
        else:
            p.setPen(QPen(suave, 1.7, cap=Qt.PenCapStyle.RoundCap))
            c = self.height() / 2
            p.drawLine(int(x + 1), int(c), int(x + 11), int(c))
            p.drawLine(int(x + 6), int(c - 5), int(x + 6), int(c + 5))
            x += 22
        f = QFont("Inter")
        f.setPixelSize(13)
        f.setWeight(QFont.Weight.Medium)
        p.setFont(f)
        p.setPen(texto if self.color else suave)
        ancho_cuenta = 0
        if self.cuenta is not None:
            fc = QFont("Inter")
            fc.setPixelSize(12)
            p.save()
            p.setFont(fc)
            p.setPen(suave)
            ct = str(self.cuenta)
            ancho_cuenta = p.fontMetrics().horizontalAdvance(ct) + 10
            p.drawText(QRectF(0, 0, self.width() - 10, self.height()), Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter, ct)
            p.restore()
        nombre = p.fontMetrics().elidedText(self.nombre, Qt.TextElideMode.ElideRight, int(self.width() - x - ancho_cuenta - 6))
        p.drawText(QRectF(x, 0, self.width() - x, self.height()), Qt.AlignmentFlag.AlignVCenter, nombre)


class PanelApuntes(QWidget):
    elegida = pyqtSignal(str)
    cambio_lista = pyqtSignal()
    progreso = pyqtSignal(int, int, str)      # desde el hilo que lee los apuntes

    def __init__(self, ventana):
        super().__init__(ventana)
        self.ventana = ventana
        self.oscuro = ventana.oscuro
        self.setFixedWidth(ANCHO_PANEL)
        self.v = QVBoxLayout(self)
        self.v.setContentsMargins(12, 10, 12, 14)
        self.v.setSpacing(2)
        self.filas = []
        self.leyendo = False
        self.progreso.connect(self._progreso)
        self.estado = QLabel(self)
        self.estado.setWordWrap(True)
        self.estado.setObjectName("estadoApuntes")
        self.construir()

    def paintEvent(self, _):
        p = QPainter(self)
        p.fillRect(self.rect(), QColor(255, 255, 255, 8) if self.oscuro else QColor(120, 120, 170, 14))
        p.setPen(QColor(255, 255, 255, 22) if self.oscuro else QColor(0, 0, 0, 16))
        p.drawLine(self.width() - 1, 0, self.width() - 1, self.height())

    def titulo(self, texto):
        l = QLabel(texto.upper(), self)
        l.setObjectName("tituloApuntes")
        l.setContentsMargins(8, 14, 0, 6)
        return l

    def construir(self):
        while self.v.count():
            it = self.v.takeAt(0)
            if it.widget() and it.widget() is not self.estado:
                it.widget().deleteLater()
        self.filas = []
        c = tutora.leer()
        por, total = tutora.resumen_indice()
        self.v.addWidget(self.titulo("Mis apuntes"))
        todas = FilaAsignatura("todas", "Todas las asignaturas", "", None, self)
        todas.color = "#8a8aa8"
        filas = [todas] + [FilaAsignatura(a["id"], a["nombre"], a["color"], por.get(a["id"], 0), self)
                           for a in c["asignaturas"]]
        for f in filas:
            f.setChecked(f.ident == c["actual"])
            f.clicked.connect(lambda _=False, f=f: self.elegir(f.ident))
            self.v.addWidget(f)
            self.filas.append(f)
        nueva = FilaAsignatura("", "Añadir carpeta…", "", None, self)
        nueva.setCheckable(False)
        nueva.clicked.connect(self.anadir)
        self.v.addWidget(nueva)
        self.v.addWidget(self.titulo("Qué entiende"))
        ayuda = QLabel("PDF, Word y PowerPoint\nFotos de la pizarra o del cuaderno\nTus notas (.txt y Markdown)", self)
        ayuda.setObjectName("ayudaApuntes")
        ayuda.setContentsMargins(8, 0, 0, 0)
        self.v.addWidget(ayuda)
        self.v.addStretch(1)
        self.v.addWidget(self.estado)
        if not self.leyendo:
            self._poner_estado(total)

    def _poner_estado(self, total):
        if not tutora.leer()["asignaturas"]:
            self.estado.setText("<b>Empieza aquí</b><br>Pulsa «Añadir carpeta…» y elige la carpeta de una asignatura.")
        else:
            self.estado.setText(f"<span style='color:#34C759'>●</span> <b>{total} archivos leídos</b><br>"
                                "Si añades apuntes nuevos a la carpeta, los lee sola.")

    def elegir(self, ident):
        c = tutora.leer()
        c["actual"] = ident
        tutora.guardar(c)
        for f in self.filas:
            f.setChecked(f.ident == ident)
        self.elegida.emit(ident)

    def nombre_actual(self):
        c = tutora.leer()
        for a in c["asignaturas"]:
            if a["id"] == c["actual"]:
                return a["nombre"], a["color"]
        return "todas tus asignaturas", "#8a8aa8"

    def anadir(self):
        carpeta = QFileDialog.getExistingDirectory(self.ventana, "Elige la carpeta de los apuntes de una asignatura",
                                                   str(Path.home()))
        if not carpeta:
            return
        nombre, ok = QInputDialog.getText(self.ventana, "Asignatura", "¿Cómo se llama la asignatura?",
                                          text=Path(carpeta).name)
        if not ok:
            return
        tutora.anadir_asignatura(nombre, carpeta)
        self.construir()
        self.elegida.emit(tutora.leer()["actual"])
        self.leer_todo()

    def menu_asignatura(self, fila, punto):
        if fila.ident in ("todas", ""):
            return
        m = QMenu(self)
        a_abrir = m.addAction("Abrir la carpeta")
        a_leer = m.addAction("Volver a leer los apuntes")
        m.addSeparator()
        a_quitar = m.addAction("Quitar de la tutora (no borra tus archivos)")
        r = m.exec(punto)
        asig = next((a for a in tutora.leer()["asignaturas"] if a["id"] == fila.ident), None)
        if not asig:
            return
        if r == a_abrir:
            subprocess.Popen(["xdg-open", asig["carpeta"]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        elif r == a_leer:
            with tutora._bd() as bd:
                bd.execute("DELETE FROM trozos WHERE asignatura=?", (asig["id"],))
                bd.execute("DELETE FROM archivos WHERE asignatura=?", (asig["id"],))
            self.leer_todo()
        elif r == a_quitar:
            tutora.quitar_asignatura(asig["id"])
            self.construir()
            self.elegida.emit(tutora.leer()["actual"])

    # --- leer los apuntes en segundo plano (solo lo nuevo o cambiado)
    def leer_todo(self):
        if self.leyendo:
            return
        self.leyendo = True

        def trabajo():
            for a in tutora.leer()["asignaturas"]:
                try:
                    tutora.leer_asignatura(a, lambda i, n, f, a=a: self.progreso.emit(i, n, f"{a['nombre']} · {f}" if f else ""))
                except Exception as e:
                    print("Tutora:", e)
            self.progreso.emit(-1, -1, "")
        threading.Thread(target=trabajo, daemon=True).start()

    def _progreso(self, i, n, archivo):
        if i < 0:
            self.leyendo = False
            self.construir()
            return
        if n and archivo:
            self.estado.setText(f"<span style='color:#a58bff'>◌</span> <b>Leyendo apuntes… {i + 1}/{n}</b><br>{_esc(archivo)}")

    def estilo(self, oscuro):
        self.oscuro = oscuro
        suave = "#9a9ac0" if oscuro else "#6f6f8e"
        caja = "rgba(255,255,255,0.06)" if oscuro else "rgba(255,255,255,0.8)"
        borde = "rgba(255,255,255,0.10)" if oscuro else "rgba(0,0,0,0.07)"
        self.setStyleSheet(f"""
            QLabel#tituloApuntes {{ color:{suave}; font-size:11.5px; font-weight:600; letter-spacing:0.4px; }}
            QLabel#ayudaApuntes {{ color:{suave}; font-size:12px; line-height:150%; }}
            QLabel#estadoApuntes {{ color:{suave}; font-size:12px; background:{caja}; border:1px solid {borde};
                                    border-radius:12px; padding:10px 12px; }}
        """)
        self.update()


class Tutora(QObject):
    """La lógica del modo tutora dentro de la ventana de Auraxia (w)."""
    listos = pyqtSignal(object, str)    # (trozos, para qué) cuando la búsqueda en segundo plano acaba

    def __init__(self, w):
        super().__init__(w)
        self.w = w
        self.bloques = []           # yo / resp / test / aviso
        self.historial = []         # lo que se manda a la IA (corto)
        self.ultimos = []           # trozos usados en la última respuesta (para test, tarjetas...)
        self.modo = ""              # pregunta / test / tarjetas / resumen / facil
        self.trozos_actuales = []
        self.listos.connect(self._buscado)

    def asignatura(self):
        return tutora.leer().get("actual") or "todas"

    # --- preguntar
    def preguntar(self, texto, modo="pregunta"):
        w = self.w
        if w.ocupado:
            return
        self.bloques.append({"tipo": "yo", "texto": texto})
        self.modo = modo
        w.respuesta = ""
        w._ultimo_isla = 0.0
        w.ocupado = True
        w.b_enviar.setEnabled(False)
        self.pintar()
        asig = self.asignatura()
        previos = self.ultimos

        def buscar():
            try:
                if modo == "facil":
                    trozos = previos
                elif modo in ("test", "tarjetas"):
                    # «Hazme un test de las VLAN»: de ese tema; si no, de lo último que preguntaste
                    tema = re.sub(r"(?i)^(hazme un test|tarjetas de repaso)( de \d+ preguntas)?( para repasar)?[:\s]*(de|sobre)?", "", texto).strip()
                    trozos = (tutora.buscar(tema, asig, 8) if len(tema) > 3 else []) or previos or tutora.trozos_al_azar(asig, 8)
                elif modo == "resumen":
                    archivo = previos[0]["ruta"] if previos else None
                    if not archivo:
                        al_azar = tutora.trozos_al_azar(asig, 1)
                        archivo = al_azar[0]["ruta"] if al_azar else None
                    trozos = tutora.trozos_de_archivo(archivo) if archivo else []
                else:
                    trozos = tutora.buscar(texto, asig)
            except Exception as e:
                print("Tutora (buscar):", e)
                trozos = []
            self.listos.emit(trozos, texto)
        threading.Thread(target=buscar, daemon=True).start()

    def _buscado(self, trozos, texto):
        w = self.w
        self.trozos_actuales = trozos
        if self.modo in ("test", "tarjetas", "resumen") and not trozos:
            w.ocupado = False
            w.b_enviar.setEnabled(True)
            self.bloques.append({"tipo": "aviso", "texto": "Todavía no tengo apuntes de esta asignatura. "
                                 "Pulsa «Añadir carpeta…» a la izquierda."})
            self.pintar()
            return
        if self.modo == "test":
            contenido = tutora.pedido_test(trozos)
        elif self.modo == "tarjetas":
            contenido = tutora.pedido_tarjetas(trozos)
        elif self.modo == "resumen":
            contenido = tutora.pedido_resumen(trozos, trozos[0]["archivo"])
        elif self.modo == "facil":
            contenido = ("Explícame lo último otra vez, mucho más fácil, como a alguien que empieza, con un ejemplo "
                         "de la vida real. Usa los mismos apuntes:\n\n" + tutora.contexto(trozos))
        else:
            contenido = tutora.mensaje_pregunta(texto, trozos)
        self.historial.append({"role": "user", "content": contenido})
        avisar_isla("pensando")
        w.motor.preguntar(dict(w.conf), self.historial[-6:], sistema=tutora.SISTEMA_TUTORA)

    def fin(self, respuesta):
        self.historial.append({"role": "assistant", "content": respuesta})
        if self.modo == "test":
            preguntas = tutora.leer_test(respuesta)
            if preguntas:
                self.bloques.append({"tipo": "test", "preguntas": preguntas, "trozos": self.trozos_actuales})
            else:
                self.bloques.append({"tipo": "aviso", "texto": "No me ha salido bien el test. Pulsa «Hazme un test» otra vez."})
            return
        fuentes = tutora.citadas(respuesta, self.trozos_actuales) if self.trozos_actuales else []
        self.bloques.append({"tipo": "resp", "texto": respuesta, "fuentes": fuentes, "trozos": self.trozos_actuales})
        if self.modo in ("pregunta", "resumen") and self.trozos_actuales:
            self.ultimos = self.trozos_actuales

    def fallo(self, msg):
        if self.historial and self.historial[-1]["role"] == "user":
            self.historial.pop()
        self.bloques.append({"tipo": "aviso", "texto": msg})

    def nueva(self):
        self.bloques, self.historial, self.ultimos = [], [], []

    # --- enlaces del chat (fuentes y respuestas del test)
    def enlace(self, u):
        if u.startswith("auraxia:fuente:"):
            _, _, b, i = u.split(":")
            try:
                t = self.bloques[int(b)]["fuentes"][int(i)]
            except (ValueError, IndexError, KeyError):
                return True
            abrir_fuente(t)
            return True
        if u.startswith("auraxia:test:"):
            _, _, b, q, o = u.split(":")
            try:
                p = self.bloques[int(b)]["preguntas"][int(q)]
                if p["elegida"] is None:
                    p["elegida"] = int(o)
            except (ValueError, IndexError, KeyError):
                pass
            self.pintar()
            return True
        return False

    # --- pintar la conversación
    def pintar(self):
        w = self.w
        o = w.oscuro
        acento = "#a58bff" if o else "#7b4dff"
        suave = "#9a9ac0" if o else "#6a6a88"
        texto_c = "#F2F2FA" if o else "#1D1D2B"
        burbuja = "#3a3360" if o else "#e9e3ff"
        caja = "#2a2840" if o else "#ffffff"
        bordeC = "#3a3856" if o else "#e3e1ee"
        h = [f"<div style='color:{texto_c}'>"]
        if not self.bloques:
            nombre, _ = w.panel.nombre_actual()
            h.append(md_a_html(
                f"### Tutora 📚\n\nPregúntame lo que quieras de **{nombre}** y te contesto con **tus apuntes**, "
                "diciéndote de qué archivo y página lo saco.\n\n"
                "- *¿Qué diferencia hay entre un switch y un router?*\n"
                "- *Explícame las VLAN como si fuera la primera vez*\n"
                "- *¿Cuántos equipos caben en una subred /26?*\n\n"
                "Abajo tienes botones para que te haga un **test**, **tarjetas de repaso** o un **resumen del tema**."))
        for bi, b in enumerate(self.bloques):
            if b["tipo"] == "yo":
                h.append(f"<table width='100%' cellspacing='0' cellpadding='0' style='margin-top:6px; margin-bottom:10px'>"
                         f"<tr><td width='22%'></td><td bgcolor='{burbuja}' style='padding:10px 14px'>{_esc(b['texto'])}</td></tr></table>")
            elif b["tipo"] == "resp":
                h.append(f"<p style='color:{suave}; font-size:12px; margin-bottom:2px'>Auraxia · de tus apuntes</p>")
                cuerpo = re.sub(r"\[(\d{1,2})\]", lambda m: f"<sup>[{m.group(1)}]</sup>", md_a_html(b["texto"]))
                cuerpo = tablas_suaves(cuerpo, bordeC)
                h.append(cuerpo)
                if b.get("fuentes"):
                    filas = []
                    for i, t in enumerate(b["fuentes"]):
                        donde = t["archivo"] + (f" · {t['pagina']}" if t["pagina"] else "")
                        filas.append(f"<tr><td style='padding:5px 10px'><a href='auraxia:fuente:{bi}:{i}' "
                                     f"style='text-decoration:none; color:{texto_c}'>📄&nbsp; {_esc(donde)}</a></td></tr>")
                    h.append(f"<p style='color:{suave}; font-size:12px; margin-top:10px; margin-bottom:4px'>De dónde lo saco (pulsa para abrirlo)</p>"
                             f"<table cellspacing='4' cellpadding='0' style='font-size:12.5px'>"
                             + "".join(f.replace("<td ", f"<td bgcolor='{caja}' ") for f in filas) + "</table>")
            elif b["tipo"] == "test":
                ps = b["preguntas"]
                hechas = [p for p in ps if p["elegida"] is not None]
                bien = sum(1 for p in hechas if p["elegida"] == p["correcta"])
                h.append(f"<p style='color:{suave}; font-size:12px; margin-bottom:4px'>Auraxia · test de tus apuntes</p>")
                for qi, p in enumerate(ps):
                    h.append(f"<p style='margin-top:12px; margin-bottom:4px'><b>{qi + 1}. {_esc(p['pregunta'])}</b></p>")
                    h.append("<table cellspacing='0' cellpadding='4'>")
                    for oi, op in enumerate(p["opciones"]):
                        letra = "abcd"[oi]
                        if p["elegida"] is None:
                            celda = (f"<a href='auraxia:test:{bi}:{qi}:{oi}' style='text-decoration:none; color:{texto_c}'>"
                                     f"<span style='background-color:{caja}; border:1px solid {bordeC}'>&nbsp;{letra}&nbsp;</span>"
                                     f"&nbsp;&nbsp;{_esc(op)}</a>")
                        else:
                            if oi == p["correcta"]:
                                marca, color = "✓", "#34C759"
                            elif oi == p["elegida"]:
                                marca, color = "✕", "#FF453A"
                            else:
                                marca, color = letra, suave
                            celda = f"<span style='color:{color}; font-weight:700'>&nbsp;{marca}&nbsp;</span>&nbsp;&nbsp;<span style='color:{color if oi in (p['correcta'], p['elegida']) else suave}'>{_esc(op)}</span>"
                        h.append(f"<tr><td>{celda}</td></tr>")
                    h.append("</table>")
                    if p["elegida"] is not None and p.get("explicacion"):
                        h.append(f"<p style='color:{suave}; font-size:12.5px; margin-top:2px'>{_esc(p['explicacion'])}</p>")
                if len(hechas) == len(ps):
                    nota = round(10 * bien / max(1, len(ps)), 1)
                    nota_t = str(int(nota)) if nota == int(nota) else str(nota).replace(".", ",")
                    color = "#34C759" if nota >= 5 else "#FF9F0A"
                    h.append(f"<p style='margin-top:14px; font-size:16px'><b style='color:{color}'>Nota: {nota_t}</b>"
                             f" &nbsp;<span style='color:{suave}'>({bien} de {len(ps)} bien)</span></p>")
                else:
                    h.append(f"<p style='color:{suave}; font-size:12px; margin-top:10px'>Pulsa la letra de la respuesta. "
                             f"Llevas {len(hechas)} de {len(ps)}.</p>")
            elif b["tipo"] == "aviso":
                h.append(f"<p>⚠️ {md_a_html(b['texto'])}</p>")
        if w.ocupado:
            if self.modo == "test":
                h.append(f"<p style='color:{suave}'><i>Preparando tu test con tus apuntes…</i></p>")
            elif w.respuesta:
                h.append(f"<p style='color:{suave}; font-size:12px; margin-bottom:2px'>Auraxia · de tus apuntes</p>")
                h.append(md_a_html(w.respuesta))
            else:
                h.append(f"<p style='color:{suave}'><i>Buscando en tus apuntes…</i></p>")
        h.append("</div>")
        w.chat.setHtml("".join(h))
        w.chat.verticalScrollBar().setValue(w.chat.verticalScrollBar().maximum())


def tablas_suaves(h, color):
    """Las tablas del Markdown con borde fino del color de Aurora (no negro)."""
    return re.sub(r"<table[^>]*>", f"<table border='1' cellspacing='0' cellpadding='7' width='100%' "
                  f"style='border-color:{color}; border-style:solid; border-collapse:collapse; margin-top:8px; margin-bottom:8px'>", h)


def abrir_fuente(t):
    """Abre el archivo de la fuente; los PDF, en su página (Okular)."""
    ruta = t["ruta"]
    m = re.match(r"pág\. (\d+)", t.get("pagina") or "")
    import shutil
    if m and ruta.lower().endswith(".pdf") and shutil.which("okular"):
        subprocess.Popen(["okular", "-p", m.group(1), ruta], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        subprocess.Popen(["xdg-open", ruta], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
