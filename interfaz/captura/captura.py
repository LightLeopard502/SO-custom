#!/usr/bin/env python3
"""Captura inteligente de Aurora (Super+Shift+S).

La pantalla se congela, eliges una zona arrastrando y decides qué hacer con ella:
  Copiar texto        lee el texto de la imagen (también sin internet) y lo copia
  Traducir            lo traduce al español (o al inglés, si ya está en español)
  Preguntar a Auraxia la IA local mira la imagen y te explica qué es o cómo arreglarlo
  Copiar imagen       la imagen al portapapeles, para pegarla en WhatsApp, un correo...
  Guardar             en Imágenes/Capturas
o, en «Vídeo», la grabas con el sonido del PC y tu micro (en Vídeos/Grabaciones). Mientras graba, la isla
enseña el tiempo y el botón de parar; Super+Shift+S también para.
  aurora-captura video   empieza en «Vídeo»        aurora-captura parar   para la grabación
Esc cancela. Todo funciona en tu PC (la IA es Qwen 3.5 en Ollama, la misma de Auraxia).
"""
import base64
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import urllib.request
from pathlib import Path

import grabadora

DIR = Path(__file__).resolve().parent
COMUN = DIR.parent / "comun"
OLLAMA = os.environ.get("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
if not OLLAMA.startswith("http"):
    OLLAMA = "http://" + OLLAMA
CONF_AURAXIA = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "auraxia" / "config.json"

SISTEMA = ("Eres Auraxia, la IA del sistema operativo Aurora. El usuario ha seleccionado una zona de su pantalla. "
           "Responde siempre en español de España, claro y breve (como mucho 6 frases). Si es un error, di qué "
           "significa y cómo arreglarlo, con el comando exacto en un bloque de código si hace falta. "
           "El usuario está aprendiendo informática y crea webs y automatizaciones para empresas.")


def modelos():
    try:
        with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=2) as r:
            return [m["name"] for m in json.load(r).get("models", [])]
    except Exception:
        return []


def modelo_local():
    hay = modelos()
    try:
        elegido = json.loads(CONF_AURAXIA.read_text()).get("modelo_local", "")
    except Exception:
        elegido = ""
    if elegido and (elegido in hay or not hay):
        return elegido
    for pref in ("qwen3.5:9b", "qwen3.5", "gemma4", "qwen3", "llama3.1"):
        for m in hay:
            if m.startswith(pref):
                return m
    return hay[0] if hay else "qwen3.5:9b"


def ocr(ruta):
    if not shutil.which("tesseract"):
        return None
    r = subprocess.run(["tesseract", str(ruta), "stdout", "-l", "spa+eng", "--psm", "6"],
                       capture_output=True, text=True, timeout=60)
    return re.sub(r"\n{3,}", "\n\n", r.stdout).strip()


def copiar(datos, tipo="text/plain"):
    if os.environ.get("WAYLAND_DISPLAY"):
        subprocess.run(["wl-copy", "--type", tipo], input=datos, timeout=5)
    else:
        subprocess.run(["xclip", "-selection", "clipboard", "-t", tipo], input=datos, timeout=5)


def aviso_isla(titulo, texto):
    subprocess.Popen(["aurora-isla", "aviso", titulo, texto], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def carpeta_capturas():
    try:
        base = subprocess.run(["xdg-user-dir", "PICTURES"], capture_output=True, text=True).stdout.strip()
    except OSError:
        base = ""
    d = Path(base or Path.home() / "Imágenes") / "Capturas"
    d.mkdir(parents=True, exist_ok=True)
    return d


def tema_oscuro():
    try:
        for l in (Path.home() / ".config/kdeglobals").read_text(errors="ignore").splitlines():
            if l.startswith("ColorScheme="):
                return "oscuro" in l.lower() or "dark" in l.lower()
    except OSError:
        pass
    return True


def hacer_captura(ruta):
    """Foto de la pantalla donde está el ratón, con Spectacle (sin ventana ni aviso)."""
    if not shutil.which("spectacle"):
        return False
    subprocess.run(["spectacle", "-b", "-n", "-m", "-o", str(ruta)], capture_output=True, timeout=15)
    for _ in range(30):          # Spectacle a veces termina un pelín antes de escribir el archivo
        if ruta.exists() and ruta.stat().st_size > 0:
            return True
        time.sleep(0.05)
    return False


def main():
    if len(sys.argv) > 1 and sys.argv[1] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if grabadora.parar():          # ya se está grabando: el mismo atajo la termina
        return 0
    if len(sys.argv) > 1 and sys.argv[1] == "parar":
        return 0
    tmp = Path(tempfile.mkdtemp(prefix="aurora-captura-"))
    pantalla = tmp / "pantalla.png"
    en_video = "video" in sys.argv[1:]
    if len(sys.argv) > 2 and sys.argv[1] == "--imagen":       # para pruebas: usar una imagen ya hecha
        shutil.copy(sys.argv[2], pantalla)
    elif not hacer_captura(pantalla):
        aviso_isla("Captura", "No se pudo hacer la captura (falta Spectacle)")
        return 1

    wayland = os.environ.get("XDG_SESSION_TYPE") == "wayland" or bool(os.environ.get("WAYLAND_DISPLAY"))
    if wayland:
        os.environ.setdefault("QT_WAYLAND_SHELL_INTEGRATION", "layer-shell")
    from PyQt6.QtCore import QObject, QRect, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QGuiApplication, QImage
    from PyQt6.QtQml import QQmlApplicationEngine

    app = QGuiApplication(sys.argv)
    app.setApplicationName("aurora-captura")
    app.setDesktopFileName("aurora-captura")
    app.setQuitOnLastWindowClosed(False)

    class Captura(QObject):
        cambio = pyqtSignal()
        trozoListo = pyqtSignal(str)
        finListo = pyqtSignal(str)
        videoListo = pyqtSignal(str, str)

        def __init__(self):
            super().__init__()
            self._estado = "eligiendo"     # eligiendo → pensando → respuesta, o eligiendo → grabando
            self._sonido = grabadora.sonido_elegido()
            self._guardando = False
            self.grabacion = None
            self._video = {}
            self.videoListo.connect(self._video_listo)
            self._titulo = ""
            self._respuesta = ""
            self._comando = ""
            self._oscuro = tema_oscuro()
            self.recorte = tmp / "recorte.png"
            self.historial = []
            self.imagen_b64 = ""
            self.cancelado = False
            self.trozoListo.connect(self._trozo)
            self.finListo.connect(self._fin)

        @pyqtProperty(str, constant=True)
        def imagen(self):
            return QUrl.fromLocalFile(str(pantalla)).toString()

        @pyqtProperty(str, notify=cambio)
        def estado(self):
            return self._estado

        @pyqtProperty(str, notify=cambio)
        def titulo(self):
            return self._titulo

        @pyqtProperty(str, notify=cambio)
        def respuesta(self):
            return self._respuesta

        @pyqtProperty(str, notify=cambio)
        def comando(self):
            return self._comando

        @pyqtProperty(bool, constant=True)
        def oscuro(self):
            return self._oscuro

        def _poner(self, **k):
            for a, v in k.items():
                setattr(self, "_" + a, v)
            self.cambio.emit()

        # --- vídeo
        @pyqtProperty(bool, constant=True)
        def empiezaEnVideo(self):
            return en_video

        @pyqtProperty(bool, notify=cambio)
        def sonidoPc(self):
            return self._sonido["pc"]

        @pyqtProperty(bool, notify=cambio)
        def sonidoMicro(self):
            return self._sonido["micro"]

        @pyqtProperty(bool, notify=cambio)
        def guardando(self):
            return self._guardando

        @pyqtProperty(str, notify=cambio)
        def miniatura(self):
            return self._video.get("miniatura", "")

        @pyqtProperty(str, notify=cambio)
        def duracion(self):
            return self._video.get("duracion", "")

        @pyqtProperty(str, notify=cambio)
        def carpetaVideo(self):
            return self._video.get("carpeta", "")

        @pyqtSlot(str, bool)
        def ponerSonido(self, cual, si):
            self._sonido[cual] = si
            grabadora.guardar_sonido(self._sonido)
            self.cambio.emit()

        @pyqtSlot(float, float, float, float, int, int, float)
        def grabar(self, x, y, w, h, dx, dy, escala):
            if self._estado != "eligiendo":
                return
            self._poner(estado="grabando")
            self.grabacion = grabadora.Grabacion(dx + round(x), dy + round(y), round(w), round(h), escala, dict(self._sonido), wayland)
            # el velo se va primero (y con él la foto de la pantalla), y entonces empieza
            QTimer.singleShot(260, self._empezar)

        def _empezar(self):
            error = self.grabacion.empezar()
            if error:
                aviso_isla("No se pudo grabar", error)
                app.quit()
                return
            signal.signal(signal.SIGINT, lambda *_: self._parar())
            signal.signal(signal.SIGTERM, lambda *_: self._parar())
            self.vigila = QTimer(self, interval=200, timeout=self._vigilar)     # también deja que lleguen las señales
            self.vigila.start()

        def _vigilar(self):
            if not self._guardando and self.grabacion.se_ha_parado():
                self._parar()

        def _parar(self):
            if self._guardando:
                return
            self._poner(guardando=True)
            threading.Thread(target=lambda: self.videoListo.emit(*self.grabacion.terminar(tmp)), daemon=True).start()

        def _video_listo(self, ruta, error):
            self.vigila.stop()
            for v in motor.rootObjects():
                v.setProperty("visible", False)
            if error:
                aviso_isla("No se pudo grabar", error)
                app.quit()
                return
            self._video = {"ruta": ruta, "miniatura": QUrl.fromLocalFile(str(tmp / "miniatura.png")).toString(),
                           "duracion": self.grabacion.duracion(), "carpeta": " › ".join(Path(ruta).parent.parts[-2:])}
            self.cambio.emit()
            motor.load(QUrl.fromLocalFile(str(DIR / ("GuardadaWayland.qml" if wayland else "GuardadaX11.qml"))))

        @pyqtSlot()
        def abrirVideo(self):
            subprocess.Popen(["xdg-open", self._video["ruta"]], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        # --- recorte
        def _recortar(self, x, y, w, h):
            img = QImage(str(pantalla))
            r = QRect(int(x), int(y), max(1, int(w)), max(1, int(h))).intersected(img.rect())
            img.copy(r).save(str(self.recorte))
            return r.width() > 4 and r.height() > 4

        @pyqtSlot(str, float, float, float, float)
        def accion(self, que, x, y, w, h):
            if not self._recortar(x, y, w, h):
                return
            if que == "copiar-imagen":
                copiar(self.recorte.read_bytes(), "image/png")
                aviso_isla("Imagen copiada", "Pégala donde quieras con Ctrl+V")
                app.quit()
            elif que == "guardar":
                destino = carpeta_capturas() / time.strftime("Captura %Y-%m-%d %H.%M.%S.png")
                shutil.copy(self.recorte, destino)
                aviso_isla("Captura guardada", f"En Imágenes/Capturas")
                app.quit()
            elif que == "copiar-texto":
                texto = ocr(self.recorte)
                if texto is None:
                    self._poner(estado="respuesta", titulo="Copiar texto",
                                respuesta="Falta el lector de texto (tesseract). Instálalo con:\n\n```\nsudo apt install tesseract-ocr-spa\n```")
                    return
                if not texto:
                    self._poner(estado="respuesta", titulo="Copiar texto", respuesta="No he encontrado texto en esa zona.")
                    return
                copiar(texto.encode())
                aviso_isla("Texto copiado", " ".join(texto.split())[:80])
                app.quit()
            elif que == "traducir":
                self._poner(estado="pensando", titulo="Traducir", respuesta="", comando="")
                threading.Thread(target=self._traducir, daemon=True).start()
            elif que == "preguntar":
                self._poner(estado="pensando", titulo="Auraxia", respuesta="", comando="")
                self.imagen_b64 = base64.b64encode(self.recorte.read_bytes()).decode()
                self.historial = [{"role": "user", "content": "¿Qué es esto? Explícamelo y, si es un problema, dime cómo arreglarlo.",
                                   "images": [self.imagen_b64]}]
                threading.Thread(target=self._preguntar, daemon=True).start()

        @pyqtSlot(str)
        def preguntarMas(self, texto):
            if not texto.strip() or self._estado == "pensando":
                return
            self.historial.append({"role": "assistant", "content": self._respuesta})
            self.historial.append({"role": "user", "content": texto.strip()})
            self._poner(estado="pensando", respuesta="", comando="")
            threading.Thread(target=self._preguntar, daemon=True).start()

        # --- IA (en otro hilo; los trozos llegan a QML por señales)
        def _chat(self, mensajes):
            cuerpo = {"model": modelo_local(), "messages": [{"role": "system", "content": SISTEMA}] + mensajes,
                      "stream": True, "think": False, "options": {"num_ctx": 8192}}
            req = urllib.request.Request(OLLAMA + "/api/chat", data=json.dumps(cuerpo).encode(),
                                         headers={"Content-Type": "application/json"})
            texto = ""
            try:
                with urllib.request.urlopen(req, timeout=300) as r:
                    for linea in r:
                        if self.cancelado:
                            return
                        if not linea.strip():
                            continue
                        d = json.loads(linea)
                        if d.get("error"):
                            raise RuntimeError(d["error"])
                        t = d.get("message", {}).get("content", "")
                        if t:
                            texto += t
                            self.trozoListo.emit(texto)
                        if d.get("done"):
                            break
            except urllib.error.HTTPError as e:
                texto = (f"No tienes descargado el modelo de Auraxia. En una terminal:\n\n```\nollama pull {modelo_local()}\n```"
                         if e.code == 404 else f"La IA local ha respondido con un error ({e.code}).")
            except (urllib.error.URLError, ConnectionError):
                texto = "La IA local (Ollama) no está en marcha. En una terminal:\n\n```\nsudo systemctl start ollama\n```"
            except Exception as e:
                texto = f"Algo ha fallado con la IA local: {e}"
            self.finListo.emit(texto)

        def _preguntar(self):
            self._chat(self.historial)

        def _traducir(self):
            texto = ocr(self.recorte)
            if texto:
                pedido = [{"role": "user", "content": "Traduce este texto al español. Si ya está en español, tradúcelo al inglés. "
                           "Responde solo con la traducción, sin comentarios:\n\n" + texto}]
            else:
                pedido = [{"role": "user", "content": "Traduce al español el texto de esta imagen. Responde solo con la traducción.",
                           "images": [base64.b64encode(self.recorte.read_bytes()).decode()]}]
            self._chat(pedido)

        def _trozo(self, texto):
            self._poner(respuesta=texto)

        def _fin(self, texto):
            bloques = re.findall(r"```(?:bash|sh|shell|console)?\n(.+?)```", texto, re.S)
            cmd = bloques[0].strip() if bloques else ""
            if cmd.count("\n") > 3:
                cmd = ""          # solo se ofrece «Ejecutar» para comandos cortos
            self._poner(estado="respuesta", respuesta=texto, comando=cmd)

        @pyqtSlot()
        def copiarRespuesta(self):
            limpio = re.sub(r"```\w*\n?", "", self._respuesta).strip()
            copiar(limpio.encode())
            aviso_isla("Copiado", "La respuesta está en el portapapeles")

        @pyqtSlot()
        def ejecutarComando(self):
            if not self._comando:
                return
            # se abre una terminal que enseña el comando y lo ejecuta (lo has pedido tú con el botón)
            guion = f'echo "$ {self._comando}" | sed "s/^/  /"; echo; {self._comando}; echo; read -p "Pulsa Intro para cerrar..."'
            subprocess.Popen(["konsole", "-e", "bash", "-c", guion], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            app.quit()

        @pyqtSlot()
        def cerrar(self):
            self.cancelado = True
            app.quit()

    cap = Captura()
    cap.setParent(app)          # que lo guarde Qt (si no, a veces QML lo ve vacío)
    motor = QQmlApplicationEngine()
    motor.addImportPath(str(COMUN))
    motor.addImportPath("/usr/local/share/aurora/comun")
    motor.rootContext().setContextProperty("captura", cap)
    motor.load(QUrl.fromLocalFile(str(DIR / ("CapturaWayland.qml" if wayland else "CapturaX11.qml"))))
    if not motor.rootObjects():
        return 1
    r = app.exec()
    shutil.rmtree(tmp, ignore_errors=True)
    return r


if __name__ == "__main__":
    sys.exit(main())
