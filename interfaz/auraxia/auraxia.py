#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Auraxia: el asistente de IA del sistema.

- Modo LOCAL: usa Ollama en tu PC (gratis, privado, sin internet).
- Modo NUBE: usa Claude a través de la API de Anthropic (necesita clave).

Atajo: Super + A (o desde el Buscador, Super + Espacio). Es una ventana normal: se mueve, cambia de tamaño, se minimiza,
se maximiza y se coloca a media pantalla como cualquier otra. Esc o el botón rojo la
esconden (sigue preparada para abrirse al momento). Solo hay una ventana a la vez.
Sigue al modo claro/oscuro en directo y recuerda su tamaño y su sitio.
"""
import json
import re
import os
import sys
import threading
import time
import urllib.request
from pathlib import Path

from PyQt6.QtCore import Qt, QObject, QEvent, QSettings, pyqtSignal, QPoint, QPropertyAnimation, QEasingCurve, QTimer
from PyQt6.QtGui import QColor, QPainter, QPainterPath, QLinearGradient, QPixmap, QIcon, QGuiApplication, QPen, QBrush
from PyQt6.QtNetwork import QLocalServer, QLocalSocket
from PyQt6.QtWidgets import (
    QApplication, QWidget, QVBoxLayout, QHBoxLayout, QLabel, QLineEdit, QPushButton,
    QTextBrowser, QDialog, QFormLayout, QComboBox, QDialogButtonBox, QGraphicsOpacityEffect,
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
    "modelo_local": "qwen3:8b",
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
    return c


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


class Motor(QObject):
    trozo = pyqtSignal(str)
    fin = pyqtSignal()
    fallo = pyqtSignal(str)

    def __init__(self):
        super().__init__()
        self.cancelado = False

    def preguntar(self, conf, historial):
        self.cancelado = False
        destino = self._nube if conf["modo"] == "nube" else self._local
        threading.Thread(target=destino, args=(conf, historial), daemon=True).start()

    def _local(self, conf, historial):
        cuerpo = {
            "model": conf["modelo_local"],
            "messages": [{"role": "system", "content": SISTEMA}] + historial,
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
                system=SISTEMA,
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
        # modo claro/oscuro en directo (sin cerrar Auraxia)
        QGuiApplication.styleHints().colorSchemeChanged.connect(lambda *_: QTimer.singleShot(150, self._revisar_tema))

    # ----- interfaz
    def _construir(self):
        v = QVBoxLayout(self)
        v.setContentsMargins(26, 22, 26, 22)
        v.setSpacing(14)

        cab = QHBoxLayout()
        logo = QLabel()
        logo.setPixmap(logo_auraxia().pixmap(34, 34))   # nítida también en pantallas 2K/4K
        titulo = QLabel("Auraxia")
        titulo.setObjectName("titulo")
        self.estado = QLabel("")
        self.estado.setObjectName("estado")
        cab.addWidget(logo)
        cab.addSpacing(6)
        cab.addWidget(titulo)
        cab.addSpacing(10)
        cab.addWidget(self.estado)
        cab.addStretch(1)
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

        self.chat = QTextBrowser()
        self.chat.setOpenExternalLinks(True)
        self.chat.setObjectName("chat")
        v.addWidget(self.chat, 1)

        sug = QHBoxLayout()
        sug.setSpacing(8)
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
        self._bienvenida()

    def _estilo(self):
        o = self.oscuro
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
            QPushButton#pildora {{ background:{caja}; border:1px solid {borde}; border-radius:13px; padding:4px 14px; font-weight:600; }}
            QPushButton#pildora:checked {{ background:{acento}; color:white; border-color:{acento}; }}
            QPushButton#icono {{ background:transparent; border:none; font-size:16px; padding:4px 8px; color:{suave}; }}
            QPushButton#icono:hover {{ color:{texto}; }}
            QPushButton#sugerencia {{ background:{caja}; border:1px solid {borde}; border-radius:12px; padding:6px 12px; font-size:12.5px; }}
            QPushButton#sugerencia:hover {{ border-color:{acento}; }}
            QLineEdit#entrada {{ background:{caja}; border:1px solid {borde}; border-radius:16px; padding:12px 16px; font-size:15px; }}
            QLineEdit#entrada:focus {{ border:1.5px solid {acento}; }}
            QPushButton#enviar {{ background:{acento}; color:white; border:none; border-radius:16px; min-width:48px; min-height:44px; font-size:17px; }}
            QPushButton#enviar:disabled {{ background:{borde}; }}
        """)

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
        self.historial = []
        self.respuesta = ""
        self._bienvenida()
        self.entrada.setFocus()

    # ----- lógica
    def _bienvenida(self):
        self.chat.setMarkdown(
            "### Hola, soy Auraxia 🦋\n\n"
            "Pregúntame lo que quieras: un comando de Linux, un error que no entiendes, "
            "un correo para un cliente o una idea de automatización.\n\n"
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

    # ----- mostrar / esconder
    def mostrar(self):
        self._revisar_tema()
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
    s = QLocalSocket()
    s.connectToServer(NOMBRE_SOCKET)
    if s.waitForConnected(300):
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
        if orden.startswith((b"escribir:", b"preguntar:")):
            w.mostrar()
            w.entrada.setText(orden.split(b":", 1)[1].decode(errors="ignore"))
            w.entrada.setFocus()
            if orden.startswith(b"preguntar:"):
                w.enviar()
        elif orden == b"mostrar":
            w.mostrar()
        else:
            w.alternar()
        c.disconnectFromServer()

    servidor.newConnection.connect(nueva_conexion)
    w.mostrar()
    if texto:
        w.entrada.setText(texto)
        w.entrada.setFocus()
        if enviar_ya:
            QTimer.singleShot(0, w.enviar)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
