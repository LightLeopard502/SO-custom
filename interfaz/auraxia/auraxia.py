#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Auraxia: el asistente de IA del sistema.

- Modo LOCAL: usa Ollama en tu PC (gratis, privado, sin internet).
- Modo NUBE: usa Claude a través de la API de Anthropic (necesita clave).

Control del PC: con el interruptor «Control del PC» Auraxia hace lo que le pides en el ordenador
(abrir apps, cambiar ajustes, buscar archivos...). Lo que borra, instala o usa la contraseña
siempre te lo pregunta antes. Ver control.py.

Atajo: Super + A (o desde el Buscador, Super + Espacio). Es una ventana normal: se mueve, cambia de tamaño, se minimiza,
se maximiza y se coloca a media pantalla como cualquier otra. Esc o el botón rojo la
esconden (sigue preparada para abrirse al momento). Solo hay una ventana a la vez.
Sigue al modo claro/oscuro en directo y recuerda su tamaño y su sitio.
"""
import json
import re
import os
import subprocess
import sys
import threading
import time
import urllib.request
from pathlib import Path

from PyQt6.QtCore import QUrl, Qt, QPointF, QRectF, QObject, QEvent, QSettings, pyqtSignal, QPoint, QPropertyAnimation, QEasingCurve, QTimer
from PyQt6.QtGui import QTextDocument, QFont, QFontMetricsF, QDesktopServices, QColor, QPainter, QPainterPath, QLinearGradient, QPixmap, QIcon, QGuiApplication, QPen, QBrush
from PyQt6.QtNetwork import QLocalServer, QLocalSocket
from PyQt6.QtWidgets import (
    QApplication, QWidget, QVBoxLayout, QHBoxLayout, QLabel, QLineEdit, QPushButton,
    QTextBrowser, QDialog, QFormLayout, QComboBox, QDialogButtonBox, QGraphicsOpacityEffect,
    QSizePolicy,
)

NOMBRE_SOCKET = "auraxia-" + str(os.getuid())
DIR_APP = Path(__file__).resolve().parent
DIR_CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "auraxia"
FICH_CONF = DIR_CONF / "config.json"
FICH_CLAVE = DIR_CONF / "clave-anthropic"
OLLAMA = os.environ.get("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
if not OLLAMA.startswith("http"):
    OLLAMA = "http://" + OLLAMA

CONF_DEFECTO = {
    "modo": "local",
    "modelo_local": "qwen3.5:9b",
    "control": False,
    "tutora": False,
    "modelo_nube": "claude-opus-5-5",
}

SISTEMA = (
    "Eres Auraxia, el asistente integrado en el sistema operativo del usuario. "
    "Responde siempre en español de España, claro y breve, con pasos numerados cuando expliques algo. "
    "El usuario está aprendiendo informática (SMR/ASIR) y monta automatizaciones con IA y webs para empresas. "
    "Si das comandos de terminal, ponlos en bloques de código y explica qué hacen antes."
)


# ---------------------------------------------------------------- configuración
def leer_conf():
    c = dict(CONF_DEFECTO)
    try:
        c.update(json.loads(FICH_CONF.read_text()))
    except Exception:
        pass
    # Si el modelo elegido no está descargado, se usa el mejor que haya (primero Qwen 3.5)
    hay = modelos_ollama()
    if hay and c["modelo_local"] not in hay and c["modelo_local"] + ":latest" not in hay:
        c["modelo_local"] = mejor_modelo(hay)
    return c


def mejor_modelo(hay):
    for prefijo in ("qwen3.5:9b", "qwen3.5", "qwen3:8b", "qwen3", "gemma4", "llama3.1"):
        for m in hay:
            if m.startswith(prefijo):
                return m
    return hay[0]


def guardar_conf(c):
    DIR_CONF.mkdir(parents=True, exist_ok=True)
    FICH_CONF.write_text(json.dumps(c, indent=2, ensure_ascii=False))


def leer_clave():
    if os.environ.get("ANTHROPIC_API_KEY"):
        return os.environ["ANTHROPIC_API_KEY"]
    try:
        return FICH_CLAVE.read_text().strip()
    except Exception:
        return ""


def guardar_clave(clave):
    DIR_CONF.mkdir(parents=True, exist_ok=True)
    FICH_CLAVE.write_text(clave.strip() + "\n")
    os.chmod(FICH_CLAVE, 0o600)


def logo_auraxia():
    """La mariposa en vectorial (nítida a cualquier tamaño); si no está, la de siempre."""
    svg = DIR_APP / "mariposa.svg"
    return QIcon(str(svg)) if svg.exists() else QIcon(str(DIR_APP / "mariposa.png"))


def tema_oscuro():
    """Mira el esquema de color de KDE para saber si estamos en modo oscuro."""
    try:
        txt = (Path.home() / ".config/kdeglobals").read_text(errors="ignore")
        for linea in txt.splitlines():
            if linea.startswith("ColorScheme="):
                return "oscuro" in linea.lower() or "dark" in linea.lower()
    except Exception:
        pass
    return QGuiApplication.styleHints().colorScheme() == Qt.ColorScheme.Dark


def modelos_ollama():
    try:
        with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=2) as r:
            return [m["name"] for m in json.load(r).get("models", [])]
    except Exception:
        return []


# ---------------------------------------------------------------- motores de IA
def avisar_isla(estado, texto="", completa=None):
    """Cuenta a la isla dinámica qué hace Auraxia (si la isla no está, no pasa nada)."""
    try:
        s = QLocalSocket()
        s.connectToServer(f"aurora-isla-{os.getuid()}")
        if s.waitForConnected(150):
            m = {"tipo": "ia", "estado": estado, "texto": texto}
            if completa is not None:
                m["completa"] = completa  # para el botón «Copiar» de la isla
            s.write((json.dumps(m, ensure_ascii=False) + "\n").encode())
            s.flush()
            s.waitForBytesWritten(150)
            s.disconnectFromServer()
    except Exception:
        pass


class PuenteControl(QObject):
    """Lleva los avisos del agente (que trabaja en otro hilo) a la ventana."""
    evento = pyqtSignal(dict)


def avisar_isla_control(estado, texto=""):
    try:
        s = QLocalSocket()
        s.connectToServer(f"aurora-isla-{os.getuid()}")
        if s.waitForConnected(150):
            s.write((json.dumps({"tipo": "control", "estado": estado, "texto": texto}, ensure_ascii=False) + "\n").encode())
            s.flush()
            s.waitForBytesWritten(150)
            s.disconnectFromServer()
    except Exception:
        pass


def md_a_html(texto):
    """Markdown → HTML para mezclarlo con los pasos y las tarjetas del control del PC."""
    d = QTextDocument()
    d.setMarkdown(texto)
    h = d.toHtml()
    m = re.search(r"<body[^>]*>(.*)</body>", h, re.S)
    return m.group(1) if m else h


def esc(t):
    return (t or "").replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


class Motor(QObject):
    trozo = pyqtSignal(str)
    fin = pyqtSignal()
    fallo = pyqtSignal(str)

    def __init__(self):
        super().__init__()
        self.cancelado = False

    def preguntar(self, conf, historial, sistema=None):
        self.cancelado = False
        self.sistema = sistema or SISTEMA       # la tutora usa el suyo (tutora.SISTEMA_TUTORA)
        destino = self._nube if conf["modo"] == "nube" else self._local
        threading.Thread(target=destino, args=(conf, historial), daemon=True).start()

    def _local(self, conf, historial):
        cuerpo = {
            "model": conf["modelo_local"],
            "messages": [{"role": "system", "content": getattr(self, "sistema", SISTEMA)}] + historial,
            "stream": True,
            "think": False,
        }
        req = urllib.request.Request(OLLAMA + "/api/chat", data=json.dumps(cuerpo).encode(),
                                     headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                for linea in r:
                    if self.cancelado:
                        break
                    if not linea.strip():
                        continue
                    d = json.loads(linea)
                    if d.get("error"):
                        raise RuntimeError(d["error"])
                    t = d.get("message", {}).get("content", "")
                    if t:
                        self.trozo.emit(t)
                    if d.get("done"):
                        break
            self.fin.emit()
        except urllib.error.HTTPError as e:
            if e.code == 404:
                self.fallo.emit(f"No tienes descargado el modelo **{conf['modelo_local']}**.\n\n"
                                f"Abre una terminal y escribe:\n\n```\nollama pull {conf['modelo_local']}\n```")
            else:
                self.fallo.emit(f"Ollama ha respondido con un error ({e.code}).")
        except (urllib.error.URLError, ConnectionError):
            self.fallo.emit("No encuentro **Ollama** (la IA local). Ábrelo con:\n\n```\nsudo systemctl start ollama\n```\n\n"
                            "O cambia a modo **Nube** arriba.")
        except Exception as e:
            self.fallo.emit(f"Algo ha fallado con la IA local: {e}")

    def _nube(self, conf, historial):
        clave = leer_clave()
        if not clave:
            self.fallo.emit("Para el modo **Nube** necesito tu clave de la API de Anthropic.\n\n"
                            "Pulsa el botón **⚙** de arriba y pégala. Se guarda solo en tu PC.")
            return
        try:
            import anthropic
        except ImportError:
            self.fallo.emit("Falta la librería de Claude. En una terminal:\n\n```\n"
                            "sudo /usr/local/share/aurora/venv/bin/pip install anthropic\n```")
            return
        try:
            cliente = anthropic.Anthropic(api_key=clave)
            with cliente.beta.messages.stream(
                model=conf["modelo_nube"],
                max_tokens=16000,
                system=getattr(self, "sistema", SISTEMA),
                messages=historial,
                output_config={"effort": "low"},
                betas=["server-side-fallback-2026-07-01"],
                fallbacks="default",
            ) as stream:
                for t in stream.text_stream:
                    if self.cancelado:
                        break
                    self.trozo.emit(t)
                final = stream.get_final_message() if not self.cancelado else None
            if final is not None and final.stop_reason == "refusal":
                self.trozo.emit("\n\n_(Claude no ha podido responder a esto.)_")
            self.fin.emit()
        except anthropic.AuthenticationError:
            self.fallo.emit("La clave de Anthropic no es válida. Cámbiala con el botón **⚙**.")
        except anthropic.RateLimitError:
            self.fallo.emit("Has llegado al límite de uso de la nube por ahora. Prueba en un rato o usa el modo **Local**.")
        except anthropic.APIConnectionError:
            self.fallo.emit("No hay conexión a internet. Usa el modo **Local**.")
        except anthropic.APIStatusError as e:
            self.fallo.emit(f"La nube ha devuelto un error ({e.status_code}).")
        except Exception as e:
            self.fallo.emit(f"Algo ha fallado con la nube: {e}")


# ---------------------------------------------------------------- ventana de ajustes
class Ajustes(QDialog):
    def __init__(self, padre, conf):
        super().__init__(padre)
        self.setWindowTitle("Ajustes de Auraxia")
        self.conf = conf
        f = QFormLayout(self)
        self.local = QComboBox()
        self.local.setEditable(True)
        modelos = modelos_ollama() or [conf["modelo_local"]]
        self.local.addItems(modelos)
        self.local.setCurrentText(conf["modelo_local"])
        self.nube = QComboBox()
        self.nube.setEditable(True)
        self.nube.addItems(["claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"])
        self.nube.setCurrentText(conf["modelo_nube"])
        self.clave = QLineEdit()
        self.clave.setEchoMode(QLineEdit.EchoMode.Password)
        self.clave.setPlaceholderText("sk-ant-... (se guarda solo en este PC)")
        if leer_clave():
            self.clave.setPlaceholderText("Ya hay una clave guardada. Escribe otra para cambiarla.")
        f.addRow("Modelo local (Ollama):", self.local)
        f.addRow("Modelo en la nube (Claude):", self.nube)
        f.addRow("Clave de Anthropic:", self.clave)
        bb = QDialogButtonBox(QDialogButtonBox.StandardButton.Save | QDialogButtonBox.StandardButton.Cancel)
        bb.button(QDialogButtonBox.StandardButton.Save).setText("Guardar")
        bb.button(QDialogButtonBox.StandardButton.Cancel).setText("Cancelar")
        bb.accepted.connect(self.accept)
        bb.rejected.connect(self.reject)
        f.addRow(bb)

    def aplicar(self):
        self.conf["modelo_local"] = self.local.currentText().strip() or CONF_DEFECTO["modelo_local"]
        self.conf["modelo_nube"] = self.nube.currentText().strip() or CONF_DEFECTO["modelo_nube"]
        if self.clave.text().strip():
            guardar_clave(self.clave.text())
        guardar_conf(self.conf)


# ---------------------------------------------------------------- imágenes dentro del chat
class Chat(QTextBrowser):
    """El chat. Además de texto enseña las miniaturas y los botones de las imágenes creadas, dibujados
    a la resolución real de la pantalla (nítidos también en 2K/4K)."""
    LADO = 178

    def __init__(self):
        super().__init__()
        self.oscuro = False
        self.vistas = {}            # «clave» → bytes de la vista previa mientras se crea
        self._hechas = {}

    def loadResource(self, tipo, url):
        u = url.toString()
        if not u.startswith("aurora-img:"):
            return super().loadResource(tipo, url)
        clave = (u, self.oscuro, self.devicePixelRatioF())
        if clave not in self._hechas:
            _, que, resto = u.split(":", 2)
            pm = self._boton(QUrl.fromPercentEncoding(resto.encode())) if que == "boton" else self._mini(que, resto)
            if que == "vista":
                return pm           # cambia a cada paso: no se guarda
            self._hechas[clave] = pm
        return self._hechas[clave]

    def _lienzo(self, w, h):
        d = self.devicePixelRatioF()
        pm = QPixmap(round(w * d), round(h * d))
        pm.setDevicePixelRatio(d)
        pm.fill(Qt.GlobalColor.transparent)
        p = QPainter(pm)
        p.setRenderHints(QPainter.RenderHint.Antialiasing | QPainter.RenderHint.SmoothPixmapTransform)
        return pm, p, d

    @staticmethod
    def medida_video(ruta):
        """Ancho y alto con que se enseña un vídeo en el chat, según su forma."""
        import generador
        forma = generador.ficha(ruta).get("formato", "horizontal")
        return {"horizontal": (400, 224), "vertical": (168, 300)}.get(forma, (240, 240))

    def _mini(self, que, resto):
        numero, _, dato = resto.partition(":")
        ruta = QUrl.fromPercentEncoding(dato.encode())
        w, h = self.medida_video(ruta) if que == "video" else (self.LADO, self.LADO)
        pm, p, d = self._lienzo(w, h)
        forma = QPainterPath()
        forma.addRoundedRect(0.0, 0.0, w, h, 12, 12)
        p.setClipPath(forma)
        p.fillRect(0, 0, w, h, QColor(255, 255, 255, 18) if self.oscuro else QColor(0, 0, 0, 14))
        im = QPixmap()
        if que == "vista":
            im.loadFromData(self.vistas.get(numero, b""))
        elif que == "foto":
            im.load(ruta)
        elif que == "video":
            import generador
            im.load(generador.miniatura(ruta))
        if not im.isNull():
            im = im.scaled(round(w * d), round(h * d), Qt.AspectRatioMode.KeepAspectRatioByExpanding, Qt.TransformationMode.SmoothTransformation)
            im.setDevicePixelRatio(d)
            p.drawPixmap(QPointF((w - im.width() / d) / 2, (h - im.height() / d) / 2), im)
        if que == "video":                       # botón de reproducir en el centro
            p.setPen(Qt.PenStyle.NoPen)
            p.setBrush(QColor(16, 14, 30, 150))
            p.drawEllipse(QPointF(w / 2, h / 2), 23, 23)
            flecha = QPainterPath(QPointF(w / 2 - 5.5, h / 2 - 8.5))
            flecha.lineTo(w / 2 + 9, h / 2)
            flecha.lineTo(w / 2 - 5.5, h / 2 + 8.5)
            flecha.closeSubpath()
            p.setBrush(QColor("white"))
            p.setPen(QPen(QColor("white"), 2, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
            p.drawPath(flecha)
        if que == "foto" and numero != "0":
            p.setPen(Qt.PenStyle.NoPen)
            p.setBrush(QColor(0, 0, 0, 125))
            p.drawEllipse(QRectF(8, 8, 23, 23))
            f = QFont("Inter")
            f.setPixelSize(12)
            f.setWeight(QFont.Weight.Bold)
            p.setFont(f)
            p.setPen(QColor("white"))
            p.drawText(QRectF(8, 8, 23, 23), Qt.AlignmentFlag.AlignCenter, numero)
        p.end()
        return pm

    def _boton(self, texto):
        f = QFont("Inter")
        f.setPixelSize(13)
        f.setWeight(QFont.Weight.DemiBold)
        ancho = QFontMetricsF(f).horizontalAdvance(texto) + 28
        pm, p, _ = self._lienzo(ancho, 32)
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(QColor(255, 255, 255, 26) if self.oscuro else QColor(22, 21, 43, 18))
        p.drawRoundedRect(QRectF(0, 0, ancho, 32), 16, 16)
        p.setFont(f)
        p.setPen(QColor("#F2F2FA") if self.oscuro else QColor("#1D1D2B"))
        p.drawText(QRectF(0, 0, ancho, 32), Qt.AlignmentFlag.AlignCenter, texto)
        p.end()
        return pm


# ---------------------------------------------------------------- ventana principal
class Auraxia(QWidget):
    ANCHO, ALTO = 760, 560

    def __init__(self):
        super().__init__()
        self.conf = leer_conf()
        self.historial = []
        self.respuesta = ""
        self.ocupado = False
        self.oscuro = tema_oscuro()
        self.motor = Motor()
        self.motor.trozo.connect(self._trozo)
        self.motor.fin.connect(self._fin)
        self.motor.fallo.connect(self._fallo)
        self._arrastre = None
        # control del PC
        self.agente = None
        self._imagenes_recientes = False
        self.bloques = []           # lo que se ve en modo control: yo / pasos / permiso / texto
        self.puente = PuenteControl()
        self.puente.evento.connect(self._evento_control)

        # Ventana normal, con los botones de colores de Aurora: se mueve, cambia de tamaño,
        # se minimiza, se maximiza y se coloca a media pantalla (Super+flechas o arrastrando al borde)
        self.setWindowTitle("Auraxia")
        self.setWindowIcon(logo_auraxia())
        self.setMinimumSize(520, 420)
        self.ajustes_ventana = QSettings("aurora", "auraxia-ventana")
        self._colocada = False
        if not self.restoreGeometry(self.ajustes_ventana.value("geometria", b"") or b""):
            self.resize(self.ANCHO, self.ALTO)
        else:
            self._colocada = True
        self._construir()
        self._estilo()
        if self.conf.get("tutora") and not self.conf.get("control") and self.width() < self.ANCHO + 200:
            import tutora_ui
            self.resize(self.ANCHO + tutora_ui.ANCHO_PANEL + 120, max(self.height(), 640))
        # modo claro/oscuro en directo (sin cerrar Auraxia)
        QGuiApplication.styleHints().colorSchemeChanged.connect(lambda *_: QTimer.singleShot(150, self._revisar_tema))

    # ----- interfaz
    def _construir(self):
        # columna de apuntes (modo Tutora) a la izquierda; el chat de siempre a la derecha
        import tutora_ui
        tutora_ui.md_a_html, tutora_ui.avisar_isla = md_a_html, avisar_isla
        raiz = QHBoxLayout(self)
        raiz.setContentsMargins(0, 0, 0, 0)
        raiz.setSpacing(0)
        self.panel = tutora_ui.PanelApuntes(self)
        self.panel.elegida.connect(lambda _: self._asignatura_cambiada())
        raiz.addWidget(self.panel)
        principal = QWidget(self)
        raiz.addWidget(principal, 1)
        self.tutora = tutora_ui.Tutora(self)
        v = QVBoxLayout(principal)
        v.setContentsMargins(26, 22, 26, 22)
        v.setSpacing(14)

        cab = QHBoxLayout()
        logo = QLabel()
        logo.setPixmap(logo_auraxia().pixmap(34, 34))   # nítida también en pantallas 2K/4K
        titulo = QLabel("Auraxia")
        titulo.setObjectName("titulo")
        self.estado = QLabel("")
        self.estado.setObjectName("estado")
        self.estado.setSizePolicy(QSizePolicy.Policy.Ignored, QSizePolicy.Policy.Preferred)   # cede sitio a los botones
        cab.addWidget(logo)
        cab.addSpacing(6)
        cab.addWidget(titulo)
        cab.addSpacing(10)
        cab.addWidget(self.estado, 1)
        self.b_tutora = QPushButton("Tutora")
        self.b_tutora.setObjectName("control")
        self.b_tutora.setCheckable(True)
        self.b_tutora.setCursor(Qt.CursorShape.PointingHandCursor)
        self.b_tutora.setToolTip("Auraxia contesta con tus apuntes de clase y te ayuda a estudiar.\n"
                                 "Tus apuntes no salen del PC.")
        self.b_tutora.clicked.connect(self._alternar_tutora)
        cab.addWidget(self.b_tutora)
        cab.addSpacing(8)
        self.b_control = QPushButton("  Control del PC")
        self.b_control.setObjectName("control")
        self.b_control.setCheckable(True)
        self.b_control.setCursor(Qt.CursorShape.PointingHandCursor)
        self.b_control.setToolTip("Auraxia hace lo que le pides en el PC.\n"
                                  "Lo que borra, instala o usa la contraseña siempre te lo pregunta antes.")
        self.b_control.clicked.connect(self._alternar_control)
        cab.addWidget(self.b_control)
        for b in (self.b_tutora, self.b_control):
            b.setSizePolicy(QSizePolicy.Policy.Fixed, QSizePolicy.Policy.Fixed)   # nunca se cortan
        cab.addSpacing(8)
        self.b_local = QPushButton("Local")
        self.b_nube = QPushButton("Nube")
        for b, m in ((self.b_local, "local"), (self.b_nube, "nube")):
            b.setCheckable(True)
            b.setObjectName("pildora")
            b.setCursor(Qt.CursorShape.PointingHandCursor)
            b.clicked.connect(lambda _=False, m=m: self._modo(m))
            cab.addWidget(b)
        cab.addSpacing(6)
        for txt, fn, tip in (("⚙", self._ajustes, "Ajustes"), ("↺", self._nueva, "Nueva conversación")):
            b = QPushButton(txt)
            b.setObjectName("icono")
            b.setToolTip(tip)
            b.setCursor(Qt.CursorShape.PointingHandCursor)
            b.clicked.connect(fn)
            cab.addWidget(b)
        v.addLayout(cab)
        # «Preguntando sobre Redes locales» (solo en modo Tutora)
        self.l_asig = QLabel("")
        self.l_asig.setObjectName("estado")
        self.l_asig.setTextFormat(Qt.TextFormat.RichText)
        v.addWidget(self.l_asig)

        self.chat = Chat()
        self.chat.setOpenLinks(False)
        self.chat.anchorClicked.connect(self._enlace)
        self.chat.setObjectName("chat")
        v.addWidget(self.chat, 1)

        sug = QHBoxLayout()
        sug.setSpacing(8)
        self.b_sugerencias = []
        for txt, prompt in (
            ("📋 Explicar lo copiado", "__PORTAPAPELES__"),
            ("🐧 Comando de Linux", "Necesito un comando de Linux para: "),
            ("✉️ Escribir un correo", "Escríbeme un correo profesional para: "),
            ("🧩 Idea de automatización", "Dame una idea de automatización con n8n para: "),
        ):
            b = QPushButton(txt)
            b.setObjectName("sugerencia")
            b.setCursor(Qt.CursorShape.PointingHandCursor)
            b.clicked.connect(lambda _=False, p=prompt: self._sugerencia(p))
            sug.addWidget(b)
            self.b_sugerencias.append(b)
        # botones para estudiar (modo Tutora)
        self.b_estudio = []
        for txt, modo, pedido in (("☑  Hazme un test", "test", "Hazme un test"),
                                  ("💡  Más fácil, porfa", "facil", "Explícamelo más fácil"),
                                  ("☰  Resumen del tema", "resumen", "Resumen del tema"),
                                  ("❐  Tarjetas de repaso", "tarjetas", "Tarjetas de repaso")):
            b = QPushButton(txt)
            b.setObjectName("sugerencia")
            b.setCursor(Qt.CursorShape.PointingHandCursor)
            b.clicked.connect(lambda _=False, m=modo, t=pedido: self.tutora.preguntar(t, m))
            sug.addWidget(b)
            self.b_estudio.append(b)
        sug.addStretch(1)
        v.addLayout(sug)

        fila = QHBoxLayout()
        self.entrada = QLineEdit()
        self.entrada.setObjectName("entrada")
        self.entrada.setPlaceholderText("Pregúntale a Auraxia…")
        self.entrada.returnPressed.connect(self.enviar)
        self.b_enviar = QPushButton("➤")
        self.b_enviar.setObjectName("enviar")
        self.b_enviar.setCursor(Qt.CursorShape.PointingHandCursor)
        self.b_enviar.clicked.connect(self.enviar)
        fila.addWidget(self.entrada, 1)
        fila.addWidget(self.b_enviar)
        v.addLayout(fila)

        self._modo(self.conf["modo"], guardar=False)
        self.b_control.setChecked(bool(self.conf.get("control")))
        self.b_tutora.setChecked(bool(self.conf.get("tutora")))
        self._bienvenida()

    def _estilo(self):
        o = self.oscuro
        self.chat.oscuro = o
        texto = "#F2F2FA" if o else "#1D1D2B"     # colores del estilo común de Aurora
        suave = "#9a9ac0" if o else "#5f5f7e"
        caja = "rgba(255,255,255,0.06)" if o else "rgba(255,255,255,0.75)"
        borde = "rgba(255,255,255,0.10)" if o else "rgba(0,0,0,0.07)"
        acento = "#a58bff" if o else "#7b4dff"
        self.setStyleSheet(f"""
            QWidget {{ color:{texto}; font-family:'Inter','Noto Sans',sans-serif; font-size:14px; }}
            QLabel#titulo {{ font-size:19px; font-weight:700; }}
            QLabel#estado {{ color:{suave}; font-size:12px; }}
            QTextBrowser#chat {{ background:transparent; border:none; font-size:14.5px; selection-background-color:{acento}; }}
            QTextBrowser#chat QScrollBar:vertical {{ background:transparent; width:8px; margin:0; border:none; }}
            QTextBrowser#chat QScrollBar::handle:vertical {{ background:{suave}; border-radius:3px; min-height:36px; margin:0 1px; }}
            QTextBrowser#chat QScrollBar::add-line:vertical, QTextBrowser#chat QScrollBar::sub-line:vertical {{ height:0; }}
            QTextBrowser#chat QScrollBar::add-page:vertical, QTextBrowser#chat QScrollBar::sub-page:vertical {{ background:transparent; }}
            QPushButton#pildora {{ background:{caja}; border:1px solid {borde}; border-radius:13px; padding:4px 14px; font-weight:600; }}
            QPushButton#pildora:checked {{ background:{acento}; color:white; border-color:{acento}; }}
            QPushButton#control {{ background:{caja}; border:1px solid {borde}; border-radius:13px; padding:4px 14px 4px 10px; font-weight:600; color:{suave}; }}
            QPushButton#control:checked {{ background:rgba(165,139,255,0.22); color:{texto}; border-color:{acento}; }}
            QPushButton#icono {{ background:transparent; border:none; font-size:16px; padding:4px 8px; color:{suave}; }}
            QPushButton#icono:hover {{ color:{texto}; }}
            QPushButton#sugerencia {{ background:{caja}; border:1px solid {borde}; border-radius:12px; padding:6px 12px; font-size:12.5px; }}
            QPushButton#sugerencia:hover {{ border-color:{acento}; }}
            QLineEdit#entrada {{ background:{caja}; border:1px solid {borde}; border-radius:16px; padding:12px 16px; font-size:15px; }}
            QLineEdit#entrada:focus {{ border:1.5px solid {acento}; }}
            QPushButton#enviar {{ background:{acento}; color:white; border:none; border-radius:16px; min-width:48px; min-height:44px; font-size:17px; }}
            QPushButton#enviar:disabled {{ background:{borde}; }}
        """)
        if hasattr(self, "panel"):
            self.panel.estilo(o)

    def paintEvent(self, _):
        """Fondo de Aurora con un velo de color muy suave (cian → magenta) y una línea de luz arriba.
        Las esquinas redondeadas y la sombra las pone el sistema, como en cualquier ventana."""
        p = QPainter(self)
        fondo = QColor(22, 21, 42) if self.oscuro else QColor(250, 250, 253)
        p.fillRect(self.rect(), fondo)
        brillo = QLinearGradient(0, 0, self.width(), self.height())
        brillo.setColorAt(0, QColor(63, 224, 255, 20 if self.oscuro else 14))
        brillo.setColorAt(1, QColor(224, 64, 251, 20 if self.oscuro else 14))
        p.fillRect(self.rect(), QBrush(brillo))
        g = QLinearGradient(0, 0, self.width(), 0)
        g.setColorAt(0, QColor(63, 224, 255, 0))
        g.setColorAt(0.5, QColor(139, 92, 255, 150))
        g.setColorAt(1, QColor(224, 64, 251, 0))
        p.fillRect(0, 0, self.width(), 2, QBrush(g))

    def _revisar_tema(self):
        o = tema_oscuro()
        if o != self.oscuro:
            self.oscuro = o
            self._estilo()
            if self.bloques:
                self._pintar_control()
            self.update()

    def changeEvent(self, e):
        # Plasma avisa a las apps cuando cambia la paleta (modo claro/oscuro)
        if e.type() in (QEvent.Type.PaletteChange, QEvent.Type.ApplicationPaletteChange):
            QTimer.singleShot(150, self._revisar_tema)
        super().changeEvent(e)

    def _nueva(self):
        if self.ocupado:
            self.motor.cancelado = True
            self.ocupado = False
            self.b_enviar.setEnabled(True)
            avisar_isla("fin")
        if self.agente:
            self.agente.parar.set()
        self.historial = []
        self.bloques = []
        self.respuesta = ""
        self.tutora.nueva()
        self._bienvenida()
        self.entrada.setFocus()

    # ----- lógica
    def _bienvenida(self):
        tut = bool(self.conf.get("tutora")) and not self.conf.get("control")
        self.panel.setVisible(tut)
        self.l_asig.setVisible(tut)
        for b in getattr(self, "b_estudio", []):
            b.setVisible(tut)
        for b in getattr(self, "b_sugerencias", []):
            b.setVisible(not self.conf.get("control") and not tut)
        if tut:
            self._asignatura_cambiada()
            self.entrada.setPlaceholderText("Pregunta sobre tus apuntes…")
            self.tutora.pintar()
            return
        if self.conf.get("control"):
            self.chat.setMarkdown(
                "### Control del PC 🦋\n\n"
                "Dime qué hago en tu ordenador y lo hago yo. Por ejemplo:\n\n"
                "- *Pon el modo oscuro y baja el volumen a 30*\n"
                "- *Abre VS Code con el proyecto de la panadería*\n"
                "- *¿Qué es lo que más espacio ocupa en Descargas?*\n"
                "- *Recuérdame en 20 minutos que llame a Marta*\n\n"
                "Lo que solo mira, abre o ajusta lo hago al momento. **Lo que borra, instala o usa tu "
                "contraseña siempre te lo pregunto antes.** Funciona con la IA de tu PC (gratis y sin internet)."
            )
            self.entrada.setPlaceholderText("Dile a Auraxia qué hacer en el PC…")
            return
        self.entrada.setPlaceholderText("Pregúntale a Auraxia…")
        self.chat.setMarkdown(
            "### Hola, soy Auraxia 🦋\n\n"
            "Pregúntame lo que quieras: un comando de Linux, un error que no entiendes, "
            "un correo para un cliente o una idea de automatización. También creo imágenes y vídeos cortos: "
            "*«hazme una foto de…»*, *«4 ideas de logo para…»*.\n\n"
            "- **Local**: funciona en tu PC, gratis y sin internet (Ollama).\n"
            "- **Nube**: más potente (Claude), necesita internet y tu clave.\n\n"
            "**Consejo:** copia un texto o un error y pulsa «Explicar lo copiado»."
        )

    def _modo(self, m, guardar=True):
        self.conf["modo"] = m
        self.b_local.setChecked(m == "local")
        self.b_nube.setChecked(m == "nube")
        modelo = self.conf["modelo_local"] if m == "local" else self.conf["modelo_nube"]
        self.estado.setText(("● En tu PC · " if m == "local" else "☁ Nube · ") + modelo)
        if guardar:
            guardar_conf(self.conf)

    def _ajustes(self):
        d = Ajustes(self, self.conf)
        if d.exec():
            d.aplicar()
            self._modo(self.conf["modo"])

    def _sugerencia(self, prompt):
        if prompt == "__PORTAPAPELES__":
            txt = QGuiApplication.clipboard().text().strip()
            if not txt:
                self._fallo("El portapapeles está vacío. Copia algo primero (Ctrl+C).")
                return
            self.entrada.setText("Explícame esto de forma sencilla:\n\n" + txt[:6000])
            self.enviar()
            return
        self.entrada.setText(prompt)
        self.entrada.setFocus()
        self.entrada.end(False)

    def enviar(self):
        texto = self.entrada.text().strip()
        if not texto or self.ocupado:
            return
        if self.conf.get("control"):
            self._enviar_control(texto)
            return
        if self.conf.get("tutora"):
            self.entrada.clear()
            modo = "test" if re.match(r"(?i)hazme un test\b", texto) else "pregunta"
            self.tutora.preguntar(texto, modo)
            return
        # «hazme un logo…»: lo crea la IA de tu PC. Mientras haya imágenes en la conversación, lo que sigas
        # diciendo («la 2 en vertical») también va por ahí
        import control
        if control.pide_imagen(texto) or any(b["tipo"] == "imagenes" for b in self.bloques):
            if not self.bloques:
                self.bloques = [{"tipo": "yo" if m["role"] == "user" else "texto", "texto": m["content"]} for m in self.historial]
            self._enviar_control(texto, solo_imagenes=True)
            return
        if self.bloques:                    # pidió una imagen y no llegó a salir: se sigue como siempre
            self.bloques = []
        if not self.historial:
            self.chat.clear()
        self.entrada.clear()
        self.historial.append({"role": "user", "content": texto})
        self.respuesta = ""
        self._ultimo_isla = 0.0
        self.ocupado = True
        self.b_enviar.setEnabled(False)
        self._pintar(pensando=True)
        avisar_isla("pensando")
        self.motor.preguntar(dict(self.conf), list(self.historial))

    def _pintar(self, pensando=False):
        if self.conf.get("tutora") and not self.conf.get("control"):
            self.tutora.pintar()
            return
        acento = "#a58bff" if self.oscuro else "#7b4dff"
        md = []
        for m in self.historial:
            if m["role"] == "user":
                md.append(f"**Tú:** {m['content']}")
            else:
                md.append(m["content"])
        if self.ocupado:
            md.append(self.respuesta or "_Pensando…_")
        self.chat.setMarkdown("\n\n---\n\n".join(md))
        self.chat.verticalScrollBar().setValue(self.chat.verticalScrollBar().maximum())

    def _trozo(self, t):
        self.respuesta += t
        self._pintar()
        # la isla enseña la respuesta mientras se escribe (si no estás mirando esta ventana)
        ahora = time.monotonic()
        if ahora - self._ultimo_isla > 0.4 and not (self.isVisible() and self.isActiveWindow()):
            self._ultimo_isla = ahora
            avisar_isla("escribiendo", re.sub(r"[*_#`>\[\]]", "", self.respuesta)[-200:])

    def _fin(self):
        if self.conf.get("tutora") and not self.conf.get("control"):
            self.tutora.fin(self.respuesta or "_(sin respuesta)_")
        else:
            self.historial.append({"role": "assistant", "content": self.respuesta or "_(sin respuesta)_"})
        # en la isla: «lista» con el principio de la respuesta (solo si no la estás viendo ya)
        if self.isVisible() and self.isActiveWindow():
            avisar_isla("fin")
        else:
            limpio = re.sub(r"[*_#`>\[\]]", "", self.respuesta).strip()
            avisar_isla("lista", limpio.split("\n")[0][:140], self.respuesta)
        self.ocupado = False
        self.b_enviar.setEnabled(True)
        self._pintar()
        self.entrada.setFocus()

    def _fallo(self, msg):
        if self.conf.get("tutora") and not self.conf.get("control"):
            self.ocupado = False
            avisar_isla("fin")
            self.b_enviar.setEnabled(True)
            self.tutora.fallo(msg)
            self.tutora.pintar()
            return
        # La pregunta que falló se enseña, pero se quita del historial para poder repetirla
        fallida = None
        if self.ocupado and self.historial and self.historial[-1]["role"] == "user":
            fallida = self.historial.pop()["content"]
            self.entrada.setText(fallida)
        self.ocupado = False
        avisar_isla("fin")
        self.b_enviar.setEnabled(True)
        partes = [f"**Tú:** {m['content']}" if m["role"] == "user" else m["content"] for m in self.historial]
        if fallida:
            partes.append(f"**Tú:** {fallida}")
        partes.append("⚠️ " + msg)
        self.chat.setMarkdown("\n\n---\n\n".join(partes))
        self.chat.verticalScrollBar().setValue(self.chat.verticalScrollBar().maximum())

    # ----- tutora (tus apuntes)
    def _alternar_tutora(self, activa=None):
        tut = self.b_tutora.isChecked() if activa is None else activa
        self.b_tutora.setChecked(tut)
        antes = bool(self.conf.get("tutora")) and not self.conf.get("control")
        self.conf["tutora"] = tut
        if tut and self.conf.get("control"):
            self.conf["control"] = False
            self.b_control.setChecked(False)
        guardar_conf(self.conf)
        # la ventana crece lo que ocupa la columna de apuntes (y vuelve a su tamaño al quitarla)
        import tutora_ui
        if tut and not antes and not self.isMaximized():
            self.resize(self.width() + tutora_ui.ANCHO_PANEL, self.height())
        elif antes and not tut and not self.isMaximized():
            self.resize(max(self.minimumWidth(), self.width() - tutora_ui.ANCHO_PANEL), self.height())
        if tut:
            self.panel.construir()
            self.panel.leer_todo()
        if not self.ocupado:
            self.historial = []
            self._bienvenida()
        self.entrada.setFocus()

    def _asignatura_cambiada(self):
        nombre, color = self.panel.nombre_actual()
        otra = "cambia de asignatura a la izquierda" + (" o pregunta sobre todas" if nombre != "todas tus asignaturas" else "")
        self.l_asig.setText(f"<span style='color:{color}'>■</span>&nbsp; Preguntando sobre <b>{esc(nombre)}</b> · {otra}")

    # ----- control del PC
    def _alternar_control(self):
        if self.b_control.isChecked() and self.conf.get("tutora"):
            self._alternar_tutora(False)
        self.conf["control"] = self.b_control.isChecked()
        guardar_conf(self.conf)
        if not self.ocupado:
            self.historial, self.bloques = [], []
            self._bienvenida()
        self.entrada.setFocus()

    def _enviar_control(self, texto, solo_imagenes=False):
        import control
        if not self.bloques:
            self.chat.clear()
        self.entrada.clear()
        self.bloques.append({"tipo": "yo", "texto": texto})
        self.bloques.append({"tipo": "pasos", "lista": {}})
        self.ocupado = True
        self.b_enviar.setEnabled(False)
        self._pintar_control()
        if solo_imagenes:
            avisar_isla("pensando")
        else:
            avisar_isla_control("marcha", "Auraxia está usando el PC")
        self.agente = control.Agente(self.conf["modelo_local"], self.puente.evento.emit, solo_imagenes=solo_imagenes)
        previo = list(self.historial)
        self.historial.append({"role": "user", "content": texto})
        threading.Thread(target=self.agente.hacer, args=(texto, previo), daemon=True).start()

    def parar_control(self):
        if self.agente:
            self.agente.parar.set()

    def _evento_control(self, e):
        t = e.get("tipo")
        pasos = next((b for b in reversed(self.bloques) if b["tipo"] == "pasos"), None)
        if t == "paso" and pasos is not None:
            pasos["lista"][e["id"]] = e
        elif t == "permiso":
            self.bloques.append({"tipo": "permiso", **e, "respondido": None})
            # si no la estás mirando, que se vea: la pregunta no puede esperar escondida
            self.mostrar()
            QApplication.alert(self)
        elif t in ("imagen-vista", "imagen-lista", "imagenes-fin"):
            self._evento_imagen(t, e)
        elif t == "texto":
            self.bloques.append({"tipo": "texto", "texto": e.get("texto", "")})
            # para poder decir después «la 2 pero con fondo blanco», la IA recuerda qué imágenes hay
            imgs = next((b for b in reversed(self.bloques) if b["tipo"] == "imagenes"), None)
            nota = ""
            if imgs and not imgs.get("contada") and imgs["rutas"]:
                imgs["contada"] = True
                if imgs["rutas"][0].endswith(".mp4"):
                    import generador
                    desde = generador.ficha(imgs["rutas"][0]).get("desde", "")
                    nota = f"\n\n[Vídeo enseñado: {imgs['rutas'][0]}; empieza en la imagen {desde}]"
                else:
                    nota = "\n\n[Imágenes enseñadas: " + "; ".join(f"{i + 1} = {x}" for i, x in enumerate(imgs["rutas"])) + "]"
            self.historial.append({"role": "assistant", "content": e.get("texto", "") + nota})
        elif t == "fin":
            self.ocupado = False
            self.b_enviar.setEnabled(True)
            avisar_isla_control("fin")
            if self.agente and self.agente.solo_imagenes:
                avisar_isla("fin")
            con_imagen = bool(self.bloques) and self.bloques[-1]["tipo"] == "texto" and self._imagenes_recientes
            self._imagenes_recientes = False
            if not con_imagen and not (self.isVisible() and self.isActiveWindow()):
                ultimo = next((b["texto"] for b in reversed(self.bloques) if b["tipo"] == "texto"), "Hecho")
                avisar_isla("lista", re.sub(r"[*_#`>\[\]]", "", ultimo).split("\n")[0][:140], ultimo)
            self.entrada.setFocus()
        self._pintar_control()

    def _evento_imagen(self, t, e):
        """Imágenes del generador: un hueco por imagen, la vista previa mientras se crea y luego la buena."""
        b = next((b for b in self.bloques if b["tipo"] == "imagenes" and b["id"] == e["id"] and b.get("viva")), None)
        if b is None:
            if t == "imagenes-fin":
                return
            b = {"tipo": "imagenes", "id": e["id"], "rutas": [], "de": e.get("de", 1), "viva": True}
            self.bloques.append(b)
        if t == "imagen-vista":
            self.chat.vistas["viva"] = e["jpeg"]
            b["con_vista"] = True
        elif t == "imagen-lista":
            b["rutas"].append(e["ruta"])
            b["con_vista"] = False
        else:
            b["viva"] = False
            if not b["rutas"]:
                self.bloques.remove(b)
            elif not (self.isVisible() and self.isActiveWindow()):
                self._imagenes_recientes = True         # no la estás mirando: que lo diga la isla
                import generador
                generador.isla_lista(b["rutas"], e.get("segundos", 0))

    def _accion_imagen(self, u):
        partes = u.split(":", 3)
        que, i = partes[2], int(partes[3])
        rutas = self._imagenes()[i]["rutas"] if que != "ver" else None
        if que == "ver":
            ruta = self._todas_las_rutas()[i]
            subprocess.Popen(["aurora-imagenes", ruta], start_new_session=True)
        elif que == "fondo":
            subprocess.Popen(["aurora-fondo", "imagen", rutas[-1]], start_new_session=True)
        elif que == "abrir":
            subprocess.Popen(["aurora-imagenes", rutas[-1]], start_new_session=True)
        elif que == "carpeta":
            subprocess.Popen(["dolphin", "--select", rutas[-1]], start_new_session=True)
        elif que == "animar":
            self.entrada.setText("Anima esta imagen: ")
            self.entrada.setFocus()
        elif que == "otra" and not self.ocupado:
            self.entrada.setText("Hazme otra versión del vídeo" if rutas[-1].endswith(".mp4") else "Hazme otra versión" if len(rutas) == 1 else "Hazme otra tanda distinta")
            self.enviar()

    def _imagenes(self):
        return [b for b in self.bloques if b["tipo"] == "imagenes"]

    def _todas_las_rutas(self):
        return [r for b in self._imagenes() for r in b["rutas"]]

    def _html_imagenes(self, b, suave):
        lado = Chat.LADO
        todas = self._todas_las_rutas()
        por_fila = max(1, (self.chat.viewport().width() - 40) // (lado + 12))
        celdas = []
        for i, ruta in enumerate(b["rutas"]):
            numero = i + 1 if b["de"] > 1 else 0
            video = ruta.endswith(".mp4")
            w, h = Chat.medida_video(ruta) if video else (lado, lado)
            src = f"aurora-img:{'video' if video else 'foto'}:{numero}:" + bytes(QUrl.toPercentEncoding(ruta)).decode()
            celdas.append(f"<a href='auraxia:imagen:ver:{todas.index(ruta)}'><img src='{src}' width='{w}' height='{h}'></a>")
        if b.get("viva"):
            faltan = max(0, b["de"] - len(b["rutas"]))
            for k in range(faltan):
                que = "vista:viva" if k == 0 and b.get("con_vista") else "hueco:0"
                celdas.append(f"<img src='aurora-img:{que}' width='{lado}' height='{lado}'>")
        filas = ["<tr>" + "".join(f"<td style='padding:6px'>{c}</td>" for c in celdas[k:k + por_fila]) + "</tr>"
                 for k in range(0, len(celdas), por_fila)]
        html = "<table cellspacing='0' cellpadding='0' style='margin-left:20px; margin-top:4px'>" + "".join(filas) + "</table>"
        if not b.get("viva"):
            i = self._imagenes().index(b)
            botones = [("Otra versión" if len(b["rutas"]) == 1 else "Otra tanda", "otra"), ("Abrir en Imágenes", "abrir")]
            if len(b["rutas"]) == 1 and not b["rutas"][0].endswith(".mp4"):
                botones.insert(0, ("Poner de fondo", "fondo"))
                import generador
                if generador.instalado_video():
                    botones.insert(1, ("Animar", "animar"))
            botones.append(("Abrir carpeta", "carpeta"))
            html += "<p style='margin-left:26px; margin-top:6px; margin-bottom:8px'>" + "&nbsp;&nbsp;".join(
                f"<a href='auraxia:imagen:{que}:{i}'><img src='aurora-img:boton:{bytes(QUrl.toPercentEncoding(t)).decode()}'></a>"
                for t, que in botones) + "</p>"
        return html

    def _enlace(self, url):
        u = url.toString()
        if u.startswith("auraxia:imagen:"):
            self._accion_imagen(u)
            return
        if self.tutora.enlace(u):
            return
        if u.startswith("auraxia:permiso:"):
            _, _, ident, si = u.split(":")
            for b in self.bloques:
                if b["tipo"] == "permiso" and str(b["id"]) == ident and b["respondido"] is None:
                    b["respondido"] = si == "si"
                    if self.agente:
                        self.agente.responder(int(ident), si == "si")
            self._pintar_control()
        elif u.startswith("auraxia:ver:"):
            ident = u.split(":")[2]
            for b in self.bloques:
                if b["tipo"] == "permiso" and str(b["id"]) == ident:
                    b["ver"] = not b.get("ver")
            self._pintar_control()
        else:
            QDesktopServices.openUrl(url)

    def _pintar_control(self):
        o = self.oscuro
        acento = "#a58bff" if o else "#7b4dff"
        suave = "#9a9ac0" if o else "#6a6a88"
        texto_c = "#F2F2FA" if o else "#1D1D2B"
        burbuja = "#3a3360" if o else "#e9e3ff"
        html = [f"<div style='color:{texto_c}'>"]
        for b in self.bloques:
            if b["tipo"] == "yo":
                html.append(f"<table width='100%' cellspacing='0' cellpadding='0' style='margin-top:{16 if html else 6}px; margin-bottom:10px'><tr><td width='18%'></td>"
                            f"<td bgcolor='{burbuja}' style='padding:10px 14px'>{esc(b['texto'])}</td></tr></table>")
            elif b["tipo"] == "pasos" and b["lista"]:
                html.append(f"<p style='color:{suave}; font-size:12px; margin-bottom:2px'>Auraxia</p>")
                html.append("<table width='100%' cellspacing='0' cellpadding='5'>")
                for p in b["lista"].values():
                    marca = {"hecho": f"<span style='color:{acento}; font-weight:700'>✓</span>",
                             "marcha": f"<span style='color:{suave}'>◌</span>",
                             "error": "<span style='color:#ff453a; font-weight:700'>✕</span>",
                             "no": f"<span style='color:{suave}'>–</span>"}.get(p["estado"], "")
                    detalle = esc(p.get("detalle", ""))
                    if len(detalle) > 48:
                        detalle = detalle[:46] + "…"
                    html.append(f"<tr><td width='22' align='center'>{marca}</td><td>{esc(p['texto'])}</td>"
                                f"<td align='right' style='color:{suave}; font-family:JetBrains Mono,monospace; font-size:11px'>{detalle}</td></tr>")
                html.append("</table>")
            elif b["tipo"] == "permiso":
                fondo = "#3b2c1c" if o else "#fff3e0"
                if b["respondido"] is None:
                    botones = (f"<a href='auraxia:permiso:{b['id']}:si' style='text-decoration:none'>"
                               f"<span style='background-color:{acento}; color:#16152a; font-weight:700'>&nbsp;&nbsp;Sí, hazlo&nbsp;&nbsp;</span></a>"
                               f"&nbsp;&nbsp;&nbsp;<a href='auraxia:permiso:{b['id']}:no' style='text-decoration:none'>"
                               f"<span style='background-color:{burbuja}; color:{texto_c}; font-weight:600'>&nbsp;&nbsp;No&nbsp;&nbsp;</span></a>")
                else:
                    botones = (f"<span style='color:{acento}; font-weight:600'>Permitido</span>" if b["respondido"]
                               else f"<span style='color:{suave}'>No lo he hecho</span>")
                html.append(f"<table width='100%' cellspacing='0' cellpadding='12' style='margin-top:8px; margin-bottom:8px'>"
                            f"<tr><td bgcolor='{fondo}' style='border:1px solid #ff9f0a'>"
                            f"<b style='color:#ff9f0a'>⚠</b>&nbsp; <b>{esc(b.get('titulo') or '¿Hago esto?')}</b><br>"
                            f"<span style='color:{suave}; font-size:12.5px'>Para seguir necesito hacer esto (puede borrar, instalar o cambiar algo importante):</span><br>"
                            f"<code style='font-family:JetBrains Mono,monospace; font-size:12.5px'>{esc(b.get('comando', ''))}</code><br><br>"
                            f"{botones}</td></tr></table>")
            elif b["tipo"] == "imagenes":
                html.append(self._html_imagenes(b, suave))
            elif b["tipo"] == "texto":
                html.append(md_a_html(b["texto"]))
        if self.ocupado and not any(b["tipo"] == "permiso" and b["respondido"] is None for b in self.bloques):
            html.append(f"<p style='color:{suave}'><i>Trabajando…</i></p>" if not any(b.get("viva") for b in self.bloques) else "")
        html.append("</div>")
        self.chat.setHtml("".join(html))
        self.chat.verticalScrollBar().setValue(self.chat.verticalScrollBar().maximum())

    # ----- mostrar / esconder
    def mostrar(self):
        self._revisar_tema()
        if self.conf.get("tutora") and not self.conf.get("control"):
            self.panel.leer_todo()        # solo lee lo nuevo o cambiado de tus carpetas
        if not self._colocada:
            # la primera vez, centrada un poco por encima de la mitad (luego, donde la dejes)
            pantalla = QGuiApplication.primaryScreen()
            g = pantalla.availableGeometry()
            self.move(g.x() + (g.width() - self.width()) // 2, g.y() + int(g.height() * 0.14))
            self._colocada = True
        if self.isMinimized():
            self.showNormal()
        else:
            self.show()
        self.raise_()
        self.activateWindow()
        self.entrada.setFocus()

    def _guardar_ventana(self):
        self.ajustes_ventana.setValue("geometria", self.saveGeometry())

    def esconder(self):
        # la respuesta que se esté escribiendo sigue (y se ve en la isla); solo se esconde la ventana
        self._guardar_ventana()
        self.hide()

    def closeEvent(self, e):
        # el botón rojo la esconde: así vuelve a abrirse al instante y no pierdes la conversación
        e.ignore()
        self.esconder()

    def moveEvent(self, e):
        super().moveEvent(e)
        if self.isVisible():
            QTimer.singleShot(0, self._guardar_ventana)

    def resizeEvent(self, e):
        super().resizeEvent(e)
        if self.isVisible():
            QTimer.singleShot(0, self._guardar_ventana)

    def alternar(self):
        if self.isVisible() and self.isActiveWindow() and not self.isMinimized():
            self.esconder()
        else:
            self.mostrar()

    def keyPressEvent(self, e):
        if e.key() == Qt.Key.Key_Escape:
            self.esconder()
        else:
            super().keyPressEvent(e)

    # mover la ventana arrastrando desde cualquier zona vacía (además de la barra de título)
    def mousePressEvent(self, e):
        if e.button() == Qt.MouseButton.LeftButton:
            h = self.windowHandle()
            if h is not None and h.startSystemMove():
                return
            self._arrastre = e.globalPosition().toPoint() - self.pos()

    def mouseMoveEvent(self, e):
        if self._arrastre is not None:
            self.move(e.globalPosition().toPoint() - self._arrastre)

    def mouseReleaseEvent(self, _):
        self._arrastre = None


def main():
    # Si ya hay una Auraxia abierta, solo le decimos que se muestre/esconda.
    # «auraxia --escribir "texto"»: abre Auraxia con esa pregunta ya escrita (lo usan los widgets)
    # «auraxia --preguntar "texto"»: la abre y lo pregunta directamente (lo usa el Buscador)
    texto, enviar_ya = "", False
    for opcion in ("--escribir", "--preguntar"):
        if opcion in sys.argv:
            i = sys.argv.index(opcion)
            texto = sys.argv[i + 1] if i + 1 < len(sys.argv) else ""
            enviar_ya = opcion == "--preguntar"
    tutora_ya = "--tutora" in sys.argv
    s = QLocalSocket()
    s.connectToServer(NOMBRE_SOCKET)
    if s.waitForConnected(300):
        if tutora_ya:
            s.write(b"tutora\n")
        if texto:
            s.write((b"preguntar:" if enviar_ya else b"escribir:") + texto.encode())
        else:
            s.write(b"mostrar" if "--mostrar" in sys.argv else b"alternar")
        s.flush()
        s.waitForBytesWritten(300)
        return 0

    app = QApplication(sys.argv)
    app.setApplicationName("Auraxia")
    app.setDesktopFileName("auraxia")
    app.setWindowIcon(logo_auraxia())
    app.setQuitOnLastWindowClosed(False)
    w = Auraxia()

    QLocalServer.removeServer(NOMBRE_SOCKET)
    servidor = QLocalServer()
    servidor.listen(NOMBRE_SOCKET)

    def nueva_conexion():
        c = servidor.nextPendingConnection()
        c.waitForReadyRead(300)
        orden = bytes(c.readAll())
        if orden.startswith(b"tutora\n"):
            # «auraxia --tutora --preguntar …»: abre en modo Tutora (lo usa el resumen del día)
            orden = orden[7:]
            if not w.conf.get("tutora"):
                w._alternar_tutora(True)
            if not orden:
                w.mostrar()
        if orden.startswith((b"escribir:", b"preguntar:")):
            w.mostrar()
            w.entrada.setText(orden.split(b":", 1)[1].decode(errors="ignore"))
            w.entrada.setFocus()
            if orden.startswith(b"preguntar:"):
                w.enviar()
        elif orden == b"parar":
            w.parar_control()
        elif orden == b"mostrar":
            w.mostrar()
        else:
            w.alternar()
        c.disconnectFromServer()

    servidor.newConnection.connect(nueva_conexion)
    if tutora_ya and not w.conf.get("tutora"):
        w._alternar_tutora(True)
    w.mostrar()
    if texto:
        w.entrada.setText(texto)
        w.entrada.setFocus()
        if enviar_ya:
            QTimer.singleShot(0, w.enviar)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
