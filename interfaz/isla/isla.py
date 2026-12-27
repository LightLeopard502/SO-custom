#!/usr/bin/env python3
"""Isla dinámica de Aurora.

Pastilla negra en el centro de la barra de arriba que crece cuando pasa algo:
  - música (cualquier reproductor: Spotify, Chrome, VLC...) con controles al pasar el ratón
  - volumen cuando lo cambias
  - descargas en curso (carpeta Descargas) y «Descarga completa»
  - Auraxia pensando / respuesta lista
  - tus servidores (VPS / n8n) cuando se caen o vuelven
  - avisos propios:  aurora-isla aviso "Título" "Texto"

Los avisos normales de las apps siguen saliendo en la esquina (tienen botones,
respuestas, etc.). Configuración: ~/.config/aurora/isla.conf
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

# Qué reproductores enseña la isla (isla.conf REPRODUCTORES): de serie solo Spotify, así no sale
# música de Chrome, del móvil, etc. Con REPRODUCTORES=todos enseña el último usado (playerctld).
# Los controles (play/pausa, siguiente...) van al mismo reproductor.
JUGADOR = ["--player", "spotify"]


def iniciales(nombre):
    """«Laura Gómez» → «LG»; «Mamá» → «M». Para el círculo gris de las personas sin foto."""
    partes = [p for p in str(nombre or "").replace("~", " ").split() if p[:1].isalnum()]
    if not partes:
        return ""
    return (partes[0][0] + (partes[1][0] if len(partes) > 1 else "")).upper()


def icono_pregunta(pregunta):
    """Icono de la tarjeta «¿Lo hago?» según lo que se pregunta."""
    import unicodedata
    p = "".join(c for c in unicodedata.normalize("NFD", pregunta.lower()) if unicodedata.category(c) != "Mn")
    if "reinici" in p:
        return "reiniciar"
    if "apag" in p or "sesion" in p:
        return "apagar"
    if "envi" in p or "mand" in p:
        return "enviar"
    if "borr" in p or "papelera" in p or "elimin" in p:
        return "borrar"
    return "alerta"

DIR = Path(__file__).resolve().parent
NOMBRE_SOCKET = f"aurora-isla-{os.getuid()}"
PAUSA_MAX = 60 * 60   # segundos que una canción en pausa sigue en la isla antes de volver a Auraxia
CONF = Path.home() / ".config" / "aurora" / "isla.conf"
TEMPORALES = (".crdownload", ".part", ".download", ".partial", ".opdownload")


# ----------------------------------------------------------------- utilidades
def leer_conf():
    conf = leer_conf_defecto()
    try:
        for linea in CONF.read_text().splitlines():
            if "=" in linea and not linea.lstrip().startswith("#"):
                k, v = linea.split("=", 1)
                conf[k.strip()] = v.strip()
    except FileNotFoundError:
        CONF.parent.mkdir(parents=True, exist_ok=True)
        CONF.write_text(
            "# Isla dinámica de Aurora (1 = sí, 0 = no). Cambia y ejecuta: aurora-isla reiniciar\n"
            "# Para cambiarlo con ventanas: aurora-isla ajustes\n"
            + "".join(f"{k}={v}\n" for k, v in conf.items()))
        return conf
    # instalaciones antiguas: añadir al archivo las opciones nuevas (sin tocar lo que ya tenía)
    try:
        texto = CONF.read_text()
        faltan = [k for k in conf if not any(l.split("=", 1)[0].strip() == k for l in texto.splitlines())]
        if faltan:
            nuevos = leer_conf_defecto()
            CONF.write_text(texto.rstrip("\n") + "\n" + "".join(f"{k}={nuevos[k]}\n" for k in faltan))
            for k in faltan:
                conf[k] = nuevos[k]
    except OSError:
        pass
    return conf


def leer_conf_defecto():
    return {"MOSTRAR_SIEMPRE": "1", "MUSICA": "1", "VOLUMEN": "1", "DESCARGAS": "1",
            "SERVIDORES": "1", "IA": "1", "WHATSAPP": "1", "AVISOS": "1", "LLAMADAS": "1", "PRIVACIDAD": "1",
            "TAREAS": "1", "GPU": "1", "FOCO": "1", "BATERIA": "1", "BLUETOOTH": "1",
            "CAPTURAS": "1", "PORTAPAPELES": "1", "SMS": "1", "CLIMA": "1", "RESUMEN": "1", "RESUMEN_NOCHE": "0", "RESUMEN_FRASE": "1", "ONDAS": "1", "CIUDAD": "", "REPRODUCTORES": "spotify",
            "CIUDADES": "Nueva York=America/New_York,Tokio=Asia/Tokyo", "CALENDARIO_URL": "",
            # barras de progreso con textura viva (Ajustes › Isla)
            "BARRA_ESTILO": "aurora", "BARRA_MOVER": "1", "BARRA_RODAR": "1", "BARRA_QUIETA": "1"}


FIN_MENU = os.path.join(os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/aurora-{os.getuid()}", "aurora-fin-menu")


def datetime_hora():
    return time.localtime().tm_hour


def leer_fin_menu():
    try:
        with open(FIN_MENU) as f:
            return max(0.0, min(1.0, float(f.read().strip() or 0)))
    except (OSError, ValueError):
        return 0.0


def enviar(msg):
    """Manda un mensaje a la isla que ya está en marcha. Devuelve True si había isla."""
    from PyQt6.QtNetwork import QLocalSocket
    s = QLocalSocket()
    s.connectToServer(NOMBRE_SOCKET)
    if not s.waitForConnected(300):
        return False
    s.write((json.dumps(msg, ensure_ascii=False) + "\n").encode())
    s.flush()
    s.waitForBytesWritten(300)
    s.disconnectFromServer()
    return True


def carpeta_descargas():
    try:
        r = subprocess.run(["xdg-user-dir", "DOWNLOAD"], capture_output=True, text=True, timeout=2)
        p = Path(r.stdout.strip())
        if r.stdout.strip() and p.is_dir() and p != Path.home():
            return p
    except Exception:
        pass
    for n in ("Descargas", "Downloads"):
        if (Path.home() / n).is_dir():
            return Path.home() / n
    return None


def copiar_texto(texto):
    """Copia texto al portapapeles sin necesitar una ventana activa (Klipper, wl-copy o xclip)."""
    for orden in (["qdbus6", "org.kde.klipper", "/klipper", "setClipboardContents", texto],
                  ["wl-copy", texto], ["xclip", "-selection", "clipboard"]):
        if not shutil.which(orden[0]):
            continue
        try:
            if orden[0] == "xclip":
                subprocess.run(orden, input=texto.encode(), timeout=2)
            else:
                subprocess.run(orden, timeout=2, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return True
        except Exception:
            continue
    return False


def tema_oscuro_ahora():
    """¿El sistema está en modo oscuro ahora? Se mira el color real de las ventanas
    ([Colors:Window] BackgroundNormal de kdeglobals); si no está, el tema global y el esquema."""
    grupos = {}
    try:
        grupo = ""
        for linea in (Path.home() / ".config/kdeglobals").read_text(errors="ignore").splitlines():
            linea = linea.strip()
            if linea.startswith("[") and linea.endswith("]"):
                grupo = linea[1:-1]
            elif "=" in linea:
                k, v = linea.split("=", 1)
                grupos.setdefault(grupo, {})[k.strip()] = v.strip()
    except OSError:
        return False
    fondo = grupos.get("Colors:Window", {}).get("BackgroundNormal", "")
    try:
        r, g, b = (int(x) for x in fondo.split(",")[:3])
        return 0.299 * r + 0.587 * g + 0.114 * b < 128
    except ValueError:
        pass
    tema = grupos.get("KDE", {}).get("LookAndFeelPackage", "").lower()
    if tema.startswith("org.aurora."):
        return tema.endswith("oscuro")
    esquema = grupos.get("General", {}).get("ColorScheme", "").lower()
    return "oscuro" in esquema or "dark" in esquema

CACHE_PORTADA = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "aurora" / "portada.json"


def color_portada(url):
    """Color principal de la portada de la canción, ya ajustado para verse bien
    sobre negro (tono vivo, ni muy claro ni muy oscuro). None si es gris o no se puede leer."""
    import colorsys
    import urllib.request
    from PyQt6.QtGui import QImage
    try:
        if url.startswith("file://"):
            datos = Path(urllib.request.url2pathname(url[7:])).read_bytes()
        elif url.startswith(("http://", "https://")):
            with urllib.request.urlopen(url, timeout=4) as r:
                datos = r.read(4_000_000)
        else:
            return None
    except Exception:
        return None
    img = QImage()
    if not img.loadFromData(datos):
        return None
    img = img.scaled(32, 32)
    cubos = [[0.0, 0.0, 0.0, 0.0] for _ in range(12)]   # peso, r, g, b por tono
    for y in range(img.height()):
        for x in range(img.width()):
            c = img.pixelColor(x, y)
            r, g, b = c.redF(), c.greenF(), c.blueF()
            h, s, v = colorsys.rgb_to_hsv(r, g, b)
            peso = s * v * v
            if peso < 0.04:
                continue
            k = int(h * 12) % 12
            cubos[k][0] += peso
            cubos[k][1] += r * peso
            cubos[k][2] += g * peso
            cubos[k][3] += b * peso
    mejor = max(cubos, key=lambda c: c[0])
    if mejor[0] < 3:          # portada casi gris: se queda el violeta de siempre
        return None
    r, g, b = (mejor[i] / mejor[0] for i in (1, 2, 3))
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    r, g, b = colorsys.hls_to_rgb(h, 0.56, min(0.85, max(0.45, s)))
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


def tam_legible(b):
    for u in ("B", "KB", "MB", "GB"):
        if b < 1024 or u == "GB":
            return f"{b:.0f} {u}" if u in ("B", "KB") else f"{b:.1f} {u}".replace(".", ",")
        b /= 1024


# ----------------------------------------------------------------- la isla
def main_isla():
    if os.environ.get("XDG_SESSION_TYPE") == "wayland" or os.environ.get("WAYLAND_DISPLAY"):
        wayland = True
        # Superficie «layer-shell»: encima de la barra, debajo de juegos/vídeos a pantalla completa
        os.environ.setdefault("QT_WAYLAND_SHELL_INTEGRATION", "layer-shell")
        # ...pero solo para la isla: lo que se abre desde aquí (Auraxia, Archivos, el navegador...)
        # tiene que ser una ventana normal. Si heredara la variable, saldría a pantalla completa
        # sin poder moverse ni minimizarse.
        limpio = {k: v for k, v in os.environ.items() if k != "QT_WAYLAND_SHELL_INTEGRATION"}
        popen_original = subprocess.Popen.__init__

        def popen_limpio(self, *a, **k):
            if k.get("env") is None:
                k["env"] = limpio
            popen_original(self, *a, **k)
        subprocess.Popen.__init__ = popen_limpio
    else:
        wayland = False

    from PyQt6.QtCore import (QObject, QProcess, QRect, QTimer, QUrl, pyqtProperty, pyqtSignal,
                              pyqtSlot)
    from PyQt6.QtGui import QGuiApplication, QRegion
    from PyQt6.QtNetwork import QLocalServer
    from PyQt6.QtQml import QQmlApplicationEngine

    conf = leer_conf()
    activo = lambda k: conf.get(k, "1") != "0"  # noqa: E731

    class Isla(QObject):
        cambio = pyqtSignal()
        colorPortada = pyqtSignal(str, str)     # (url de la portada, color) desde el hilo que la lee
        golpe = pyqtSignal(str, float)          # golpe de la música (bombo / palma): onda de cristal
        listoResumen = pyqtSignal(str)          # resumen del día preparado (resumen.py, en otro hilo)

        def __init__(self):
            super().__init__()
            self._estado = "reposo"
            self._burbuja = ""              # lo que va aparte en la gota (con la música en la isla)
            self._musica = {}
            self._aviso = {}
            self._volumen = {"valor": 0, "silencio": False}
            self._descarga = {}
            self._ia = {}
            self._progreso = {}           # tareas largas: git, instalaciones, GPU...
            self._imagen = {}             # imagen que se está creando (generador local, con vista previa)
            import barra_progreso
            self._barra = barra_progreso.ajustes(conf)   # estilo de las barras de progreso
            self.lanzador = {}            # % que anuncian las apps por D-Bus (barra_progreso.py)
            self._llamada = {}            # llamada de WhatsApp en curso
            self._foco = {}               # temporizador Foco
            self._grabacion = {}          # grabando la pantalla con aurora-captura: {activa, desde}
            self._privacidad = {"micro": False, "camara": False, "pantalla": False, "apps": []}
            self._entorno = {}            # clima y hora de otras ciudades
            self._dictado = {}            # dictado por voz (aurora-dictado): escuchando / escribiendo
            self._control = {}            # Auraxia usando el PC (modo «Control del PC»)
            self._orden = {}              # órdenes por voz (Super+Mayús+D): escuchando / pensando / trabajando
            self._oyente = {}             # «Oye Auraxia»: activo (puntito cian) / pausa / apagado
            self._nivel = {}              # volumen o brillo cambiado desde el Centro de control
            self.nivel_hasta = 0          # mientras tanto, el indicador de arriba a la derecha no sale
            self._confirmar = {}          # «¿Apago el ordenador?» de una orden por voz (hasta que respondas)
            self._movil = {}              # tu móvil (puente_movil.py): llamada, SMS, código, copiado
            self.manejadores = {}         # tipo de mensaje -> función (los añaden módulos como puente_movil)
            self._resumen = {}            # resumen del día (resumen.py): tiempo, calendario, tareas, frase
            self.resumen_mini_hasta = 0   # después se queda pequeño en la isla un rato
            self.pedir_resumen = None
            self._subtitulos = {}         # subtítulos en directo puestos (aurora-subtitulos)
            self.listoResumen.connect(self._mostrar_resumen)
            self._colocar = {}            # arrastrando una ventana hacia la isla (colocar.py): hueco bajo el ratón
            self.colocar_visto = 0
            self.botones = {}             # id -> función de los botones del aviso actual
            self.ia_completa = ""
            self.ventana = None
            self.indicador = None         # indicador de volumen/brillo (indicador.py)
            self.base_musica = False      # hay música (sonando o en pausa) en un reproductor abierto
            self.pausa_desde = 0
            self._musica_previa = None
            self.descargando = False
            self.ia_pensando = False
            self.temporal_fin = 0         # hasta cuándo dura el estado temporal actual
            self.temporal = None
            self.escondida_hasta = 0      # «Esconder la isla 10 minutos» (menú del clic derecho)
            self.no_molestar = None       # permiso de «No molestar» (mientras la isla siga abierta)
            self._menu_fin = leer_fin_menu()  # dónde acaba el menú de la app (0..1 del ancho de la barra)
            self.reloj = QTimer(self, interval=250, timeout=self._tic)
            self.reloj.start()

        # --- propiedades para QML
        @pyqtProperty(str, notify=cambio)
        def estado(self):
            return self._estado

        @pyqtProperty(str, notify=cambio)
        def burbuja(self):
            return self._burbuja

        @pyqtProperty("QVariantMap", notify=cambio)
        def musica(self):
            return self._musica

        @pyqtProperty("QVariantMap", notify=cambio)
        def aviso(self):
            return self._aviso

        @pyqtProperty("QVariantMap", notify=cambio)
        def volumen(self):
            return self._volumen

        @pyqtProperty("QVariantMap", notify=cambio)
        def descarga(self):
            return self._descarga

        @pyqtProperty("QVariantMap", notify=cambio)
        def ia(self):
            return self._ia

        @pyqtProperty("QVariantMap", notify=cambio)
        def progreso(self):
            return self._progreso

        @pyqtProperty("QVariantMap", notify=cambio)
        def imagen(self):
            return self._imagen

        @pyqtProperty("QVariantMap", notify=cambio)
        def barra(self):
            return self._barra

        def _pct_navegador(self):
            """% de la descarga si el navegador lo anuncia (Chrome, Firefox...); si no, -1."""
            import barra_progreso
            ahora = time.time()
            for u, e in self.lanzador.items():
                if (e["visible"] and e["pct"] >= 0 and ahora - e["hora"] < 30
                        and any(n in u.lower() for n in barra_progreso.NAVEGADORES)):
                    return round(e["pct"], 1)
            return -1

        @pyqtProperty("QVariantMap", notify=cambio)
        def llamada(self):
            return self._llamada

        @pyqtProperty("QVariantMap", notify=cambio)
        def movil(self):
            return self._movil

        @pyqtProperty("QVariantMap", notify=cambio)
        def foco(self):
            return self._foco

        @pyqtProperty("QVariantMap", notify=cambio)
        def grabacion(self):
            return self._grabacion

        @pyqtProperty("QVariantMap", notify=cambio)
        def privacidad(self):
            return self._privacidad

        @pyqtProperty("QVariantMap", notify=cambio)
        def entorno(self):
            return self._entorno

        @pyqtProperty("QVariantMap", notify=cambio)
        def dictado(self):
            return self._dictado

        @pyqtProperty("QVariantMap", notify=cambio)
        def control(self):
            return self._control

        @pyqtProperty("QVariantMap", notify=cambio)
        def orden(self):
            return self._orden

        @pyqtProperty("QVariantMap", notify=cambio)
        def oyente(self):
            return self._oyente

        @pyqtProperty("QVariantMap", notify=cambio)
        def nivel(self):
            return self._nivel

        @pyqtProperty("QVariantMap", notify=cambio)
        def confirmar(self):
            return self._confirmar

        @pyqtProperty("QVariantMap", notify=cambio)
        def resumen(self):
            return self._resumen

        @pyqtProperty("QVariantMap", notify=cambio)
        def subtitulos(self):
            return self._subtitulos

        @pyqtProperty("QVariantMap", notify=cambio)
        def colocar(self):
            return self._colocar

        def _mostrar_resumen(self, datos):
            try:
                self._resumen = json.loads(datos)
            except ValueError:
                return
            self.resumen_mini_hasta = time.time() + 20 + 10 * 60
            self.cambio.emit()
            self.temporal_("resumen", 20)

        @pyqtProperty(float, notify=cambio)
        def menuFin(self):
            return self._menu_fin

        @pyqtProperty(bool, constant=True)
        def mostrarEnReposo(self):
            return activo("MOSTRAR_SIEMPRE")

        @pyqtProperty(bool, notify=cambio)
        def escondida(self):
            return time.time() < self.escondida_hasta

        # --- menú del clic derecho: acciones útiles según lo que enseña la isla
        @pyqtSlot(str, result="QVariantList")
        def menu(self, vista):
            m = []

            def op(ident, texto, icono):
                m.append({"id": ident, "texto": texto, "icono": icono})
            silencio = bool(self._volumen.get("silencio"))
            if vista in ("musica", "musicaGrande"):
                op("play-pause", "Pausar" if self._musica.get("sonando") else "Reproducir",
                   "pausa" if self._musica.get("sonando") else "play")
                op("next", "Siguiente canción", "sig")
                op("previous", "Canción anterior", "ant")
                op("abrir-musica", "Abrir el reproductor", "musica")
            elif vista in ("descarga", "descargaLista"):
                if self._descarga.get("ruta"):
                    op("abrir-descarga", "Abrir el archivo", "abrir")
                    op("mostrar-descarga", "Mostrar en la carpeta", "carpeta")
                op("carpeta-descargas", "Abrir Descargas", "bajar")
            elif vista in ("dictado", "dictadoHecho"):
                op("parar-dictado", "Terminar el dictado", "micro")
            elif vista in ("orden", "ordenHecha", "ordenConfirmar"):
                if vista == "ordenConfirmar":
                    op("orden-no", "Cancelar", "cerrar")
                else:
                    op("parar-orden", "Parar", "cerrar")
                op("abrir-auraxia", "Abrir Auraxia", "auraxia")
            elif vista == "control":
                op("parar-control", "Parar a Auraxia", "cerrar")
                op("abrir-auraxia", "Abrir Auraxia", "auraxia")
            elif vista in ("ia", "iaLista"):
                op("abrir-auraxia", "Abrir Auraxia", "auraxia")
                if self.ia_completa or self._ia.get("texto"):
                    op("copiar-ia", "Copiar la respuesta", "copiar")
            elif vista == "llamada":
                op("volver-llamada", "Volver a la llamada", "telefono")
                op("micro", "Silenciar / activar el micro", "micro")
            elif vista in ("aviso", "avisoBotones", "hecho", "copiado", "volumen"):
                op("cerrar", "Descartar", "cerrar")
            elif vista in ("imagen", "imagenGrande"):
                op("cancelar-imagen", "Cancelar el vídeo" if self._imagen.get("que") == "vídeo" else "Cancelar la imagen", "cerrar")
            elif vista == "progreso":
                op("quitar-progreso", "Ocultar esta tarea", "cerrar")
            elif vista == "subtitulos":
                op("quitar-subtitulos", "Quitar los subtítulos", "cerrar")
            elif vista in ("resumen", "resumenMini"):
                op("resumen", "Ver el resumen", "calendario")
                op("cerrar-resumen", "Quitar de la isla", "cerrar")
            elif vista == "foco":
                if self._foco.get("nombre", "Foco") != "Foco":      # un modo de Aurora (aurora-modo)
                    op("terminar-modo", "Terminar el modo " + self._foco["nombre"].lower(), "cerrar")
                else:
                    op("quitar-foco", "Ocultar el Foco de la isla", "cerrar")
            else:
                op("abrir-auraxia", "Preguntar a Auraxia", "auraxia")
                op("captura", "Hacer una captura", "foto")
                op("resumen", "Resumen del día", "calendario")
                op("traducir", "Traducir lo seleccionado", "globo")
            # siempre: sonido, no molestar, tema y ajustes
            op("silencio", "Activar el sonido" if silencio else "Silenciar el sonido",
               "volumen" if silencio else "mudo")
            op("no-molestar", "Quitar «No molestar»" if self.no_molestar is not None else "No molestar",
               "luna")
            op("tema", "Cambiar a modo " + ("claro" if tema_oscuro_ahora() else "oscuro"), "tema")
            op("esconder", "Esconder la isla 10 minutos", "ojo")
            op("ajustes", "Ajustes de la isla…", "ajustes")
            return m

        def _no_molestar(self):
            """«No molestar» de Plasma (los avisos se guardan sin salir) mientras no lo quites."""
            try:
                from PyQt6.QtDBus import QDBusConnection, QDBusInterface
                n = QDBusInterface("org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                                   "org.freedesktop.Notifications", QDBusConnection.sessionBus())
                if self.no_molestar is None:
                    r = n.call("Inhibit", "aurora-isla", "No molestar (desde la isla)", {})
                    args = r.arguments()
                    if args:
                        self.no_molestar = args[0]
                        self.avisar("No molestar", "Los avisos esperan en la campana hasta que lo quites",
                                    "luna", "#6366f1", 2.5)
                else:
                    n.call("UnInhibit", self.no_molestar)
                    self.no_molestar = None
                    self.avisar("No molestar desactivado", "", "ok", "#22c55e", 2)
            except Exception as e:
                print("No molestar:", e, file=sys.stderr)

        # --- decidir qué se ve
        def temporal_(self, estado, seg):
            self.temporal = estado
            self.temporal_fin = time.time() + seg
            self._decidir()

        def _tic(self):
            if self.temporal and time.time() > self.temporal_fin:
                self.temporal = None
            # una canción en pausa se queda en la isla mientras el reproductor siga abierto;
            # solo se vuelve a Auraxia si se cierra o si lleva mucho rato en pausa (1 hora)
            if self.base_musica and not self._musica.get("sonando") and time.time() - self.pausa_desde > PAUSA_MAX:
                self.base_musica = False
            self._decidir()

        def _decidir(self):
            # orden de importancia: aviso momentáneo > llamada > Auraxia > descargas y tareas
            # > Foco > música > reposo
            if self._colocar.get("activo"):
                nuevo = "colocar"                # llevas una ventana en la mano: solo mientras dura
            elif self._confirmar.get("id") and time.time() < self._confirmar.get("hasta", 0):
                nuevo = "ordenConfirmar"         # una pregunta de seguridad gana a todo
            elif self._movil.get("llamada"):
                nuevo = "movilLlamada"           # te están llamando al móvil
            elif self.temporal:
                nuevo = self.temporal
            elif self._imagen and time.time() - self._imagen["hora"] < (900 if self._imagen["que"] == "vídeo" else 180):
                nuevo = "imagen"                 # creando una imagen (también si se pidió por voz)
            elif self._orden.get("estado") in ("escuchando", "pensando", "trabajando"):
                nuevo = "orden"
            elif self._dictado.get("estado") in ("escuchando", "escribiendo"):
                nuevo = "dictado"
            elif self._control.get("activo"):
                nuevo = "control"
            elif self._llamada.get("activa"):
                nuevo = "llamada"
            elif self.ia_pensando:
                nuevo = "ia"
            elif self._grabacion.get("activa"):
                nuevo = "grabando"               # el tiempo y el botón de parar, siempre a mano
            elif self.descargando:
                nuevo = "descarga"
            elif self._progreso.get("activo"):
                nuevo = "progreso"
            elif self._subtitulos.get("activo"):
                nuevo = "subtitulos"
            elif self._foco.get("activo"):
                nuevo = "foco"
            elif self.base_musica:
                nuevo = "musica"
            elif self._resumen and time.time() < self.resumen_mini_hasta:
                nuevo = "resumenMini"
            else:
                nuevo = "reposo"
            # Con música sonando y otra cosa a la vez (descarga, tarea, Auraxia pensando o Foco),
            # la isla se queda con la música y la otra cosa sale aparte en una burbuja que se
            # separa como una gota (y vuelve a fundirse al acabar)
            burbuja = ""
            if self.base_musica and nuevo in ("descarga", "progreso", "ia", "foco"):
                burbuja, nuevo = nuevo, "musica"
            if nuevo != self._estado or burbuja != self._burbuja:
                self._estado = nuevo
                self._burbuja = burbuja
                self.cambio.emit()

        # --- acciones desde QML
        @pyqtSlot(str)
        def accion(self, que):
            nulo = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}
            if que.startswith("movil:") and "movil" in self.manejadores:
                self.manejadores["movil"]({"que": que[6:]})       # botones de llamada, SMS, código...
                return
            if que == "silencio":
                subprocess.Popen(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"], **nulo)
                return
            if que == "micro":
                subprocess.Popen(["pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle"], **nulo)
                return
            if que == "no-molestar":
                self._no_molestar()
                return
            if que == "tema":
                subprocess.Popen(["aurora-tema", "alternar"], **nulo)
                return
            if que == "captura":
                subprocess.Popen(["spectacle", "-r"], **nulo)
                return
            if que == "ajustes":
                subprocess.Popen(["aurora-isla", "ajustes"], **nulo)
                return
            if que in ("orden-si", "orden-no"):
                ident = self._confirmar.get("id")
                if ident:
                    subprocess.Popen(["aurora-dictado", "permiso", str(ident), "si" if que == "orden-si" else "no"], **nulo)
                self._confirmar = {}
                self.cambio.emit()
                self._decidir()
                return
            if que == "parar-orden":
                subprocess.Popen(["aurora-dictado", "parar-orden"], **nulo)
                self._orden = {}
                self._confirmar = {}
                self.cambio.emit()
                self._decidir()
                return
            if que.startswith("cortar:") and "permiso" in self.manejadores:
                self.manejadores["permiso"]({"quitar": que[7:]})
                return
            if que == "ver-permisos":
                subprocess.Popen(["aurora-ajustes", "privacidad"], **nulo)
                return
            if que == "parar-grabacion":
                subprocess.Popen(["aurora-captura", "parar"], **nulo)
                return
            if que == "parar-dictado":
                subprocess.Popen(["aurora-dictado", "parar"], **nulo)
                return
            # resumen del día y subtítulos
            if que == "resumen":
                if self._resumen and time.time() - self._resumen.get("_cuando", time.time()) < 3 * 3600:
                    self.resumen_mini_hasta = max(self.resumen_mini_hasta, time.time() + 20 + 120)
                    self.temporal_("resumen", 20)
                elif self.pedir_resumen:
                    self.pedir_resumen(datetime_hora() >= 21)
                return
            if que == "cerrar-resumen":
                self.resumen_mini_hasta = 0
                if self.temporal == "resumen":
                    self.temporal = None
                self._decidir()
                return
            if que == "listo-resumen":
                if self.temporal == "resumen":
                    self.temporal = None
                self._decidir()
                return
            if que.startswith("tarea:"):
                try:
                    import tareas
                    ident = int(que[6:])
                    tareas.marcar(ident)
                    r = dict(self._resumen)
                    r["tareas"] = [dict(t, hecha=True) if t.get("id") == ident else t for t in r.get("tareas", [])]
                    self._resumen = r
                    self.cambio.emit()
                except (ValueError, OSError):
                    pass
                return
            if que.startswith("evento:"):
                try:
                    e = self._resumen.get("eventos", [])[int(que[7:])]
                    subprocess.Popen(["xdg-open", e.get("enlace") or "https://calendar.google.com"], **nulo)
                except (ValueError, IndexError):
                    pass
                return
            if que == "resumen-test":
                tema = self._resumen.get("test") or ""
                subprocess.Popen(["auraxia", "--tutora", "--preguntar",
                                  f"Hazme un test de 5 preguntas para repasar: {tema}"], **nulo)
                self.temporal = None
                self._decidir()
                return
            if que == "traducir":
                subprocess.Popen(["aurora-traducir"], **nulo)
                return
            if que == "subtitulos":
                subprocess.Popen(["aurora-subtitulos"], **nulo)
                return
            if que == "quitar-subtitulos":
                subprocess.Popen(["aurora-subtitulos", "quitar"], **nulo)
                self._subtitulos = {}
                self.cambio.emit()
                self._decidir()
                return
            if que == "parar-control":
                # Auraxia escucha en su propio socket: «parar» corta lo que esté haciendo
                from PyQt6.QtNetwork import QLocalSocket
                sk = QLocalSocket()
                sk.connectToServer(f"auraxia-{os.getuid()}")
                if sk.waitForConnected(200):
                    sk.write(b"parar")
                    sk.flush()
                    sk.waitForBytesWritten(200)
                    sk.disconnectFromServer()
                self._control = {}
                self.cambio.emit()
                self._decidir()
                return
            if que == "esconder":
                self.escondida_hasta = time.time() + 600
                self.temporal = None
                self.cambio.emit()
                QTimer.singleShot(601_000, self.cambio.emit)
                return
            if que == "abrir-musica":
                destino = "playerctld" if JUGADOR == ["--player", "playerctld"] else "spotify"
                subprocess.Popen(["gdbus", "call", "--session", "--dest", f"org.mpris.MediaPlayer2.{destino}",
                                  "--object-path", "/org/mpris/MediaPlayer2", "--method",
                                  "org.mpris.MediaPlayer2.Raise"], **nulo)
                return
            if que == "carpeta-descargas" and self.dir_desc:
                subprocess.Popen(["xdg-open", str(self.dir_desc)], **nulo)
                return
            if que == "mostrar-descarga" and self._descarga.get("ruta"):
                subprocess.Popen(["dolphin", "--select", self._descarga["ruta"]], **nulo)
                return
            if que == "cancelar-imagen":
                self._imagen = {}
                self.cambio.emit()
                subprocess.Popen(["aurora-imagen", "cancelar"], **nulo)
            elif que == "quitar-progreso":
                self._progreso = {}
                self.cambio.emit()
            elif que == "terminar-modo":
                subprocess.Popen(["aurora-modo", "fin"], start_new_session=True, **nulo)
            elif que == "quitar-foco":
                self._foco = {}
                self.cambio.emit()
            if que in ("play-pause", "next", "previous"):
                subprocess.Popen(["playerctl", *JUGADOR, que], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            elif que == "abrir-descarga" and self._descarga.get("ruta"):
                subprocess.Popen(["xdg-open", self._descarga["ruta"]])
                self.temporal = None
            elif que == "abrir-auraxia":
                subprocess.Popen(["auraxia", "--mostrar"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                self.temporal = None
            elif que == "cerrar":
                # tocar la tarjeta: si el aviso sabe qué abrir (la captura, el chat...), lo abre
                fn, self.al_tocar = getattr(self, "al_tocar", None), None
                if fn and self.temporal in ("aviso", "avisoBotones"):
                    try:
                        fn()
                    except Exception:
                        pass
                self.temporal = None
            elif que == "copiar-ia":
                copiar_texto(self.ia_completa or self._ia.get("texto", ""))
                self.avisar("Respuesta copiada", "", "copiar", segundos=1.6)
                return
            elif que == "volver-llamada" and self._llamada.get("abrir"):
                subprocess.Popen(self._llamada["abrir"], shell=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            elif que.startswith("boton:"):
                fn = self.botones.get(que[6:])
                self.temporal = None
                if fn:
                    try:
                        fn()
                    except Exception:
                        pass
            self._decidir()

        # --- para los vigilantes (vigilantes.py)
        def poner(self, que, valor):
            setattr(self, "_" + que, valor)
            self.cambio.emit()
            self._decidir()

        def avisar(self, titulo, texto="", icono="bolt", color="#8b5cff", segundos=4.5,
                   botones=None, imagen="", dato="", persona="", app="", cuando="",
                   principal=False, al_pasar=False, al_tocar=None):
            """Aviso en la isla.
            Sin texto ni botones (o con «dato»: 14 s, 80 %...) cabe en la isla pequeña: icono, frase y
            el dato a la derecha. Si no, tarjeta: persona (iniciales + icono de la app), imagen o icono,
            título con «cuándo» a la derecha y el texto debajo.
            botones: [(texto, función), ...] (como mucho 3); principal = el primero va en blanco;
            al_pasar = los botones solo salen con el ratón encima; al_tocar = qué hace tocar la tarjeta."""
            self.botones = {}
            self.al_tocar = al_tocar
            lista = []
            for i, (t, fn) in enumerate((botones or [])[:3]):
                self.botones[str(i)] = fn
                lista.append({"texto": t, "id": str(i)})
            compacto = not lista and not imagen and not persona and (bool(dato) or not texto)
            self._aviso = {"titulo": titulo, "texto": texto, "icono": icono, "color": color,
                           "botones": lista, "imagen": imagen, "dato": dato, "persona": persona,
                           "iniciales": iniciales(persona), "app": app, "cuando": cuando,
                           "principal": principal, "alPasar": bool(al_pasar and lista)}
            self.cambio.emit()
            self.temporal_("hecho" if compacto else "avisoBotones" if lista else "aviso", segundos)

        @pyqtSlot(int, int, int, int)
        def zona(self, x, y, w, h):
            """Solo la pastilla recibe el ratón; el resto de la ventana deja pasar los clics."""
            if self.ventana is not None:
                self.ventana.setMask(QRegion(QRect(x, y, max(w, 1), max(h, 1))))

        @pyqtSlot(result=int)
        def posicion(self):
            try:
                r = subprocess.run(["playerctl", *JUGADOR, "position"], capture_output=True, text=True, timeout=1)
                return int(float(r.stdout.strip() or 0))
            except Exception:
                return 0

        # --- mensajes de otros programas (Auraxia, aurora-isla aviso...)
        def mensaje(self, m):
            tipo = m.get("tipo")
            if tipo == "menu":       # lo manda el widget «Fin del menú» de la barra
                try:
                    fin = float(m.get("fin", 0))
                except (TypeError, ValueError):
                    fin = 0.0
                if abs(fin - self._menu_fin) > 0.0005:
                    self._menu_fin = fin
                    self.cambio.emit()
            elif tipo in self.manejadores:  # p. ej. «movil» (puente_movil.py): aurora-isla movil pegar
                self.manejadores[tipo](m)
            elif tipo == "accion":     # lo usa el Centro de control (aurora-control): no molestar, etc.
                self.accion(str(m.get("que", "")))
            elif tipo == "aviso":
                self.avisar(m.get("titulo", ""), m.get("texto", ""), m.get("icono", "bolt"),
                            m.get("color", "#8b5cff"), float(m.get("segundos", 4.5)), dato=m.get("dato", ""))
            elif tipo == "progreso" and activo("TAREAS"):
                # aurora-isla progreso "Texto" [porcentaje] / aurora-isla progreso fin ["Texto"]
                if m.get("fin"):
                    self._progreso = {}
                    self.cambio.emit()
                    if m.get("texto"):
                        self.avisar(m["texto"], "", "ok", "#22c55e", 3, dato=m.get("dato", ""))
                    self._decidir()
                else:
                    self._progreso = {"activo": True, "texto": m.get("texto", "Trabajando…"),
                                      "porcentaje": m.get("porcentaje", -1), "icono": m.get("icono", "rayo"),
                                      "desde": self._progreso.get("desde") or time.time(), "origen": "orden"}
                    self.cambio.emit()
                    self._decidir()
            elif tipo == "imagen":
                self._mensaje_imagen(m)
            elif tipo == "automatizacion":     # el aviso de «Probar» en la ventana Automatizaciones
                self.avisar(str(m.get("texto", ""))[:80], "", str(m.get("icono") or "ok"), segundos=4.5, dato=str(m.get("dato", ""))[:40])
            elif tipo == "grabacion":
                if m.get("estado") == "marcha":
                    self._grabacion = {"activa": True, "desde": float(m.get("desde") or time.time())}
                else:
                    self._grabacion = {}
                self.cambio.emit()
                self._decidir()
            elif tipo == "foco" and activo("FOCO"):
                if m.get("estado") == "marcha":
                    # «nombre» y «color»: los modos examen y concentración (aurora-modo) usan esta misma cuenta atrás
                    self._foco = {"activo": True, "fin": time.time() + float(m.get("quedan", 0)),
                                  "total": float(m.get("total", 1500)),
                                  "nombre": str(m.get("nombre") or "Foco"), "color": str(m.get("color") or "#ff9f0a")}
                else:
                    self._foco = {}
                self.cambio.emit()
                self._decidir()
            elif tipo == "dictado":
                # aurora-dictado: escuchando (con los niveles del micro) → escribiendo → hecho
                est = m.get("estado")
                if est == "hecho":
                    self._dictado = {"estado": "hecho", "palabras": int(m.get("palabras", 0)),
                                     "texto": m.get("texto", "")}
                    self.cambio.emit()
                    self.temporal_("dictadoHecho", 2.2)
                elif est in ("escuchando", "escribiendo"):
                    self._dictado = {"estado": est, "niveles": m.get("niveles") or [],
                                     "seg": int(m.get("seg", 0))}
                    self.cambio.emit()
                    self._decidir()
                else:
                    self._dictado = {}
                    self.cambio.emit()
                    self._decidir()
            elif tipo == "nivel":
                # volumen o brillo movido en el Centro de control: su panel tapa el indicador de arriba
                # a la derecha, así que se enseña en la isla (al subir y al bajar)
                que = "brillo" if m.get("que") == "brillo" else "volumen"
                try:
                    valor = max(0, min(100, int(m.get("valor", 0))))
                except (TypeError, ValueError):
                    valor = 0
                self._nivel = {"que": que, "valor": valor, "silencio": bool(m.get("silencio"))}
                if que == "volumen":
                    self._volumen = {"valor": valor, "silencio": bool(m.get("silencio"))}
                self.nivel_hasta = time.time() + 1.5
                self.cambio.emit()
                self.temporal_("volumen", 1.8)
            elif tipo == "orden":
                # órdenes por voz (aurora-dictado orden): escuchando → pensando → trabajando → hecho
                est = m.get("estado")
                if est == "confirmar":
                    seg = float(m.get("segundos", 20))
                    self._confirmar = {"id": int(m.get("id", 0)), "pregunta": m.get("pregunta") or "¿Lo hago?",
                                       "boton": m.get("boton") or "Sí", "detalle": m.get("detalle") or "",
                                       "segundos": seg, "desde": time.time(), "hasta": time.time() + seg + 1,
                                       "icono": icono_pregunta(m.get("pregunta") or "")}
                    QTimer.singleShot(int(seg * 1000) + 1200, self._decidir)
                    self._orden = {}
                elif est in ("escuchando", "pensando", "trabajando"):
                    self._confirmar = {}
                    if self.temporal == "ordenHecha":     # «¿Algo más?» tras responder: deja de enseñar el «hecho»
                        self.temporal = None
                    self._orden = {"estado": est, "niveles": m.get("niveles") or [], "seg": int(m.get("seg", 0)),
                                   "texto": m.get("texto") or "", "titulo": m.get("titulo") or ""}
                elif est in ("hecho", "error"):
                    self._confirmar = {}
                    self._orden = {"estado": est, "texto": m.get("texto") or ("Hecho" if est == "hecho" else "No he podido"),
                                   "icono": m.get("icono") or ("ok" if est == "hecho" else "alerta"),
                                   "app": m.get("app") or ""}
                    if m.get("completa"):
                        self.ia_completa = m["completa"]
                    self.cambio.emit()
                    self.temporal_("ordenHecha", 2.4 if est == "hecho" else 3.5)
                    return
                else:                               # «nada»: se quita sin más
                    self._orden = {}
                    self._confirmar = {}
                self.cambio.emit()
                self._decidir()
            elif tipo == "subtitulos":
                # aurora-subtitulos: mientras están puestos, la isla lo enseña (CC · EN→ES)
                if m.get("estado") == "marcha":
                    self._subtitulos = {"activo": True, "texto": m.get("texto") or ""}
                else:
                    self._subtitulos = {}
                self.cambio.emit()
                self._decidir()
            elif tipo == "resumen":
                # aurora-isla resumen [noche]: lo prepara y lo enseña ahora
                if m.get("datos") and os.environ.get("AURORA_ISLA_PRUEBAS") == "1":
                    self._mostrar_resumen(json.dumps(m["datos"]))   # datos inventados para las capturas
                elif self.pedir_resumen:
                    self.pedir_resumen(bool(m.get("noche")))
            elif tipo == "oyente":
                # «Oye Auraxia» (aurora-oyente): mientras escucha su nombre, puntito cian en la isla
                nuevo = {"estado": m.get("estado") or "apagado", "motivo": m.get("motivo") or ""}
                if nuevo != self._oyente:
                    self._oyente = nuevo
                    self.cambio.emit()
            elif tipo == "control":
                # Auraxia usando el PC: la isla lo avisa con «Parar» mientras dure
                if m.get("estado") == "marcha":
                    self._control = {"activo": True, "texto": m.get("texto") or "Auraxia está usando el PC"}
                else:
                    self._control = {}
                self.cambio.emit()
                self._decidir()
            elif tipo == "ia" and m.get("estado") == "escribiendo" and activo("IA"):
                self.ia_pensando = True
                self.ia_desde = time.time()
                self._ia = {"parcial": " ".join((m.get("texto") or "").split())[-90:]}
                self.cambio.emit()
                self._decidir()
            elif tipo == "ia" and activo("IA"):
                if m.get("estado") == "pensando":
                    self.ia_pensando = True
                    self.ia_desde = time.time()
                    self._ia = {}
                    self.cambio.emit()
                    self._decidir()
                elif m.get("estado") == "lista":
                    self.ia_pensando = False
                    self.ia_completa = m.get("completa") or m.get("texto") or ""
                    texto = " ".join((m.get("texto") or "Respuesta lista").split())
                    self._ia = {"texto": texto[:160]}
                    self.cambio.emit()
                    self.temporal_("iaLista", 7)
                else:
                    self.ia_pensando = False
                    self._decidir()

        def _mensaje_imagen(self, m):
            """Generador de imágenes (imagenes/generador.py): progreso con vista previa y aviso final."""
            if m.get("estado") == "marcha":
                self._imagen = {k: m.get(k) for k in ("texto", "frase", "detalle", "porcentaje", "vista", "formato", "grande")}
                self._imagen["hora"], self._imagen["que"] = time.time(), m.get("que") or "imagen"
                self.cambio.emit()
                self._decidir()
                return
            self._imagen = {}
            rutas = [r for r in m.get("rutas") or [] if os.path.isfile(r)]
            if m.get("estado") != "lista" or not rutas:
                self.cambio.emit()
                self._decidir()
                return
            nulo = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}
            ultima = rutas[-1]

            def ver():
                subprocess.Popen(["aurora-imagenes", ultima], **nulo)

            def fondo():
                subprocess.Popen(["aurora-fondo", "imagen", ultima], **nulo)

            def carpeta():
                subprocess.Popen(["dolphin", "--select", ultima], **nulo)
            seg = float(m.get("segundos") or 0)
            tardo = f"{int(seg // 60)} min {int(seg % 60)} s" if seg >= 60 else f"{seg:.0f} s"
            if m.get("que") == "vídeo":
                mini = m.get("miniatura") or ""
                self.avisar("Vídeo listo", "Guardado en Vídeos › Creados", "imagen", segundos=12, cuando=tardo,
                            imagen=Path(mini).as_uri() if mini else "", al_tocar=ver,
                            botones=[("Ver", ver), ("Carpeta", carpeta)])
                return
            self.avisar("Imagen lista" if len(rutas) == 1 else f"{len(rutas)} imágenes listas",
                        "Guardada en Imágenes › Creadas", "imagen", segundos=9, cuando=tardo,
                        imagen=Path(ultima).as_uri(), al_tocar=ver,
                        botones=[("Ver", ver), ("Poner de fondo", fondo), ("Carpeta", carpeta)])

        # --- música (MPRIS a través de playerctl)
        def linea_musica(self, linea):
            p = linea.split("\x1f")
            if len(p) < 6 or not p[1].strip():
                if getattr(self, "ritmo", None):
                    self.ritmo.apagar()
                self._musica_previa = None
                self._musica = {}
                self.base_musica = False
                self.cambio.emit()
                self._decidir()
                return
            estado, titulo, artista, arte, largo, reproductor = p[:6]
            sonando = estado == "Playing"
            if getattr(self, "ritmo", None):
                self.ritmo.poner(sonando)      # solo se escucha el ritmo mientras suena
            try:
                dur = int(int(largo) / 1_000_000) if largo else 0
            except ValueError:
                dur = 0
            self._musica = {"titulo": titulo, "artista": artista or reproductor.split(".")[0].capitalize(),
                            "arte": arte, "sonando": sonando, "duracion": dur}
            # color de la portada (la tarjeta de música se tiñe con él); se lee aparte para no frenar
            if arte and arte == getattr(self, "_arte_leido", None):
                if self._color_arte:
                    self._musica["color"] = self._color_arte
            elif arte:
                self._arte_leido, self._color_arte = arte, None
                import threading
                threading.Thread(target=lambda u=arte: self.colorPortada.emit(u, color_portada(u) or ""),
                                 daemon=True).start()
            antes = self._musica_previa
            self._musica_previa = (titulo, sonando)
            if sonando:
                self.base_musica = True
            elif antes != (titulo, False):
                # se acaba de pausar (o se abre con una canción en pausa): se queda en la isla
                self.pausa_desde = time.time()
                self.base_musica = True
            self.cambio.emit()
            self._decidir()

        def _color_listo(self, url, color):
            if url != getattr(self, "_arte_leido", None):
                return
            self._color_arte = color or None
            try:
                CACHE_PORTADA.parent.mkdir(parents=True, exist_ok=True)
                CACHE_PORTADA.write_text(json.dumps({"arte": url, "color": color}))
            except OSError:
                pass
            if self._musica.get("arte") == url and color:
                self._musica = dict(self._musica, color=color)
                self.cambio.emit()

        # --- volumen (PipeWire / PulseAudio)
        def leer_volumen(self, mostrar=True):
            try:
                v = subprocess.run(["pactl", "get-sink-volume", "@DEFAULT_SINK@"],
                                   capture_output=True, text=True, timeout=1).stdout
                s = subprocess.run(["pactl", "get-sink-mute", "@DEFAULT_SINK@"],
                                   capture_output=True, text=True, timeout=1).stdout
            except Exception:
                return
            m = re.search(r"(\d+)%", v)
            if not m:
                return
            nuevo = {"valor": int(m.group(1)), "silencio": "yes" in s or "sí" in s}
            if nuevo != self._volumen:
                cambio_real = bool(self._volumen.get("valor") or self._volumen.get("silencio")) or not mostrar
                self._volumen = nuevo
                self.cambio.emit()
                if mostrar and cambio_real and time.time() < self.nivel_hasta:
                    pass                # ya lo enseña la isla (cambio desde el Centro de control)
                elif mostrar and cambio_real:
                    self._nivel = {}
                    if self.indicador is not None:
                        # arriba a la derecha (indicador de Aurora), no en la isla
                        self.indicador.mostrar("volumen", nuevo["valor"], nuevo["silencio"])
                    else:
                        self.temporal_("volumen", 1.8)

        # --- descargas (Chrome, Firefox... dejan un archivo temporal mientras descargan)
        def revisar_descargas(self):
            d = self.dir_desc
            if not d:
                return
            try:
                archivos = list(d.iterdir())
            except OSError:
                return
            temporales = [f for f in archivos if f.suffix.lower() in TEMPORALES]
            if temporales:
                f = max(temporales, key=lambda x: x.stat().st_mtime if x.exists() else 0)
                try:
                    tam = f.stat().st_size
                except OSError:
                    tam = 0
                nombre = f.stem
                if nombre.lower().startswith(("unconfirmed", "sin confirmar")):
                    nombre = "archivo"
                self._descarga = {"nombre": nombre, "tam": tam_legible(tam),
                                  "cuantas": len(temporales), "ruta": "",
                                  "porcentaje": self._pct_navegador()}
                self.descargando = True
                self.cambio.emit()
            elif self.descargando:
                self.descargando = False
                # el archivo terminado es el más reciente de la carpeta
                hechos = [f for f in archivos if f.is_file() and not f.name.startswith(".")]
                if hechos:
                    f = max(hechos, key=lambda x: x.stat().st_mtime)
                    if time.time() - f.stat().st_mtime < 15:
                        self._descarga = {"nombre": f.name, "tam": tam_legible(f.stat().st_size),
                                          "ruta": str(f), "cuantas": 0}
                        self.cambio.emit()
                        self.temporal_("descargaLista", 4.5)
                self._decidir()

        # --- servidores (los mismos del widget «Servidores»)
        def servidores_ok(self, salida):
            try:
                datos = json.loads(salida)["servidores"]
            except Exception:
                return
            for s in datos:
                vivo = bool(s.get("ok")) and s.get("web_ok") is not False
                antes = self.servidores.get(s["nombre"])
                self.servidores[s["nombre"]] = vivo
                if antes is None or antes == vivo:
                    continue
                if vivo:
                    self.mensaje({"tipo": "aviso", "titulo": f"{s['nombre']} · vuelve a funcionar",
                                  "texto": f"Responde otra vez ({s.get('ping', 0)} ms)", "color": "#22c55e",
                                  "icono": "ok", "segundos": 6})
                else:
                    self.mensaje({"tipo": "aviso", "titulo": f"{s['nombre']} · no responde",
                                  "texto": "Tu servidor o tu n8n no contesta. Échale un vistazo.",
                                  "color": "#ef4444", "icono": "alerta", "segundos": 8})

    app = QGuiApplication(sys.argv)
    app.setApplicationName("Isla de Aurora")
    app.setDesktopFileName("aurora-isla")
    isla = Isla()
    isla.colorPortada.connect(isla._color_listo)
    isla.setParent(app)       # que lo guarde Qt (si no, a veces QML lo ve vacío al arrancar)

    # ventana
    motor = QQmlApplicationEngine()
    # iconos de apps del tema (image://icono/spotify): vectoriales, se dibujan al tamaño que se pide
    from PyQt6.QtQuick import QQuickImageProvider
    from PyQt6.QtGui import QIcon, QPixmap

    class Iconos(QQuickImageProvider):
        def __init__(self):
            super().__init__(QQuickImageProvider.ImageType.Pixmap)

        def requestPixmap(self, ident, pedido):
            lado = max(pedido.width(), pedido.height(), 64) if pedido.isValid() else 64
            nombre = ident.split("?")[0]
            ico = QIcon(nombre) if nombre.startswith("/") else QIcon.fromTheme(nombre)
            # sin icono: imagen vacía → la isla pone el círculo de «hecho» en su lugar
            pm = ico.pixmap(lado, lado) if not ico.isNull() else QPixmap()
            return pm, pm.size()

    motor.addImageProvider("icono", Iconos())
    # estilo común de Aurora (cristal, colores, deslizadores...): módulo «Aurora»
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):
        if (comun / "Aurora" / "qmldir").is_file():
            motor.addImportPath(str(comun))
            break
    motor.rootContext().setContextProperty("isla", isla)
    motor.rootContext().setContextProperty("enWayland", wayland)
    motor.load(QUrl.fromLocalFile(str(DIR / ("IslaWayland.qml" if wayland else "IslaX11.qml"))))
    if not motor.rootObjects():
        print("No se pudo cargar la isla", file=sys.stderr)
        return 1
    ventana = motor.rootObjects()[0]
    isla.ventana = ventana
    ventana.show()

    # indicador de volumen y brillo (arriba a la derecha); si fallara, el volumen sale en la isla
    if activo("VOLUMEN"):
        try:
            import indicador
            isla.indicador = indicador.arrancar(app, motor, isla, wayland, DIR, tema_oscuro_ahora)
        except Exception as e:
            print("Indicador de volumen/brillo:", e, file=sys.stderr)

    # avisos de las apps (sustituye a la campana de Plasma): tarjetas de cristal arriba a la derecha
    isla.avisos = None
    if activo("AVISOS"):
        try:
            import avisos
            avisos.arrancar(app, motor, isla, wayland, DIR, tema_oscuro_ahora, activo)
        except Exception as e:
            print("Avisos de Aurora:", e, file=sys.stderr)

    if not wayland:
        # En X11 la ventana va fuera del gestor de ventanas: se centra a mano arriba de la
        # pantalla principal, también si la pantalla aún no estaba lista o cambia de tamaño.
        def centrar(*_):
            pantalla = app.primaryScreen()
            if pantalla is None:
                return
            g = pantalla.geometry()
            if g.width() > 0:
                # arriba del todo: la isla queda dentro de la barra, en el centro
                ventana.setPosition(g.x() + (g.width() - ventana.width()) // 2, g.y())
        centrar()
        for ms in (500, 2000, 6000):
            QTimer.singleShot(ms, centrar)
        app.primaryScreenChanged.connect(lambda *_: (centrar(), app.primaryScreen().geometryChanged.connect(centrar)))
        if app.primaryScreen() is not None:
            app.primaryScreen().geometryChanged.connect(centrar)

    # mensajes de otros programas
    QLocalServer.removeServer(NOMBRE_SOCKET)
    servidor = QLocalServer()
    servidor.listen(NOMBRE_SOCKET)

    def conexion():
        c = servidor.nextPendingConnection()
        c.waitForReadyRead(300)
        datos = bytes(c.readAll())
        while datos[:1] == b"{" and not datos.endswith(b"\n") and c.waitForReadyRead(100):
            datos += bytes(c.readAll())           # mensajes largos (las vistas previas de imágenes) llegan a trozos
        for linea in datos.decode(errors="replace").splitlines():
            if linea.strip() == "salir":
                app.quit()
            if linea.startswith("captura-prueba ") and os.environ.get("AURORA_ISLA_PRUEBAS") == "1":
                ventana.grabWindow().save(linea.split(" ", 1)[1].strip())     # capturas para enseñar cambios
                continue
            try:
                isla.mensaje(json.loads(linea))
            except Exception:
                pass
        c.disconnectFromServer()

    servidor.newConnection.connect(conexion)

    # música
    if activo("MUSICA") and shutil.which("playerctl"):
        global JUGADOR
        quien = (leer_conf().get("REPRODUCTORES") or "spotify").strip().lower()
        if quien == "todos" and shutil.which("playerctld"):
            # playerctld recuerda qué reproductor se usó el último (Spotify, Chrome, VLC...)
            subprocess.Popen(["playerctld", "daemon"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            JUGADOR = ["--player", "playerctld"]
        elif quien != "todos":
            JUGADOR = ["--player", quien.replace(" ", "")]
        else:
            JUGADOR = []
        fmt = "\x1f".join(["{{status}}", "{{title}}", "{{artist}}", "{{mpris:artUrl}}",
                           "{{mpris:length}}", "{{playerName}}"])
        pm = QProcess(app)
        # si Spotify no está abierto no llega nada (y al cerrarlo llega una línea vacía): la isla vuelve a Auraxia
        argumentos_pm = JUGADOR + ["--follow", "metadata", "--format", fmt]

        def leer_pm():
            while pm.canReadLine():
                isla.linea_musica(bytes(pm.readLine()).decode(errors="replace").rstrip("\n"))

        # onda de cristal: los golpes de la música (solo escucha mientras suena)
        if activo("ONDAS"):
            try:
                import ritmo
                isla.ritmo = ritmo.Ritmo(app)
                isla.ritmo.golpe.connect(isla.golpe)
            except Exception as e:
                print("Ritmo de la isla:", e, file=sys.stderr)

        pm.readyReadStandardOutput.connect(leer_pm)
        # si se cierra (p. ej. reinicio del audio), se vuelve a abrir
        pm.finished.connect(lambda *a: QTimer.singleShot(3000, lambda: pm.start(
            "playerctl", argumentos_pm)))
        pm.start("playerctl", argumentos_pm)

    # volumen
    if activo("VOLUMEN") and shutil.which("pactl"):
        isla.leer_volumen(mostrar=False)
        retraso = QTimer(app, singleShot=True, interval=60, timeout=isla.leer_volumen)
        pv = QProcess(app)

        def leer_pv():
            hay = False
            while pv.canReadLine():
                if "on sink #" in bytes(pv.readLine()).decode(errors="replace"):
                    hay = True
            if hay:
                retraso.start()

        pv.readyReadStandardOutput.connect(leer_pv)
        pv.finished.connect(lambda *a: QTimer.singleShot(3000, lambda: pv.start("pactl", ["subscribe"])))
        pv.start("pactl", ["subscribe"])

    # descargas
    isla.dir_desc = carpeta_descargas() if activo("DESCARGAS") else None
    if isla.dir_desc:
        QTimer(app, interval=1000, timeout=isla.revisar_descargas).start()

    # barras de progreso: % de las apps por D-Bus y textura quieta en modo juego/cine/batería
    try:
        import barra_progreso
        barra_progreso.arrancar(app, isla, conf)
    except Exception as e:  # sin D-Bus la isla sigue igual (barras sin porcentaje)
        print("barra_progreso:", e, file=sys.stderr)

    # colocar ventanas: la isla enseña los repartos al arrastrar una ventana hacia ella
    if wayland:
        try:
            import colocar
            colocar.arrancar(app, isla)
        except Exception as e:
            print("Colocar ventanas:", e, file=sys.stderr)

    # servidores
    isla.servidores = {}
    if activo("SERVIDORES") and shutil.which("aurora-estado"):
        ps = QProcess(app)
        ps.finished.connect(lambda *a: isla.servidores_ok(bytes(ps.readAllStandardOutput()).decode()))
        revisar = lambda: ps.state() == QProcess.ProcessState.NotRunning and ps.start("aurora-estado", ["servidores"])  # noqa: E731
        QTimer(app, interval=60000, timeout=revisar).start()
        QTimer.singleShot(5000, revisar)

    # el resto: WhatsApp, llamadas, cámara/micro, tareas largas, GPU, batería, auriculares,
    # capturas, portapapeles, clima y calendario (cada uno se puede desactivar en isla.conf)
    try:
        import vigilantes
        vigilantes.arrancar(app, isla, conf, activo)
    except Exception as e:  # que un vigilante roto nunca tumbe la isla
        print("Vigilantes de la isla:", e, file=sys.stderr)

    # resumen del día por la mañana (y repaso de mañana por la noche, si se activa)
    try:
        import resumen
        resumen.arrancar(app, isla, conf)
    except Exception as e:
        print("Resumen del día:", e, file=sys.stderr)

    # automatizaciones descritas con palabras (la ventana Automatizaciones las crea; aquí se hacen)
    try:
        sys.path.insert(0, str(DIR.parent / "automatizaciones"))
        import hacer
        hacer.arrancar(app, isla)
    except Exception as e:
        print("Automatizaciones:", e, file=sys.stderr)

    # «Oye Auraxia»: si está encendido en Ajustes pero el servicio no está en marcha (no arrancó al entrar,
    # o se cerró), la isla lo arranca. Así nunca pone «Escuchando» sin escuchar de verdad.
    def guardian_oyente():
        try:
            import fcntl
            texto = (Path.home() / ".config/aurora/oyente.conf").read_text() if (Path.home() / ".config/aurora/oyente.conf").exists() else ""
            if re.search(r"^ACTIVO\s*=\s*0", texto, re.M) or not shutil.which("aurora-oyente"):
                return
            run = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
            with open(run / "aurora-oyente.lock", "a") as f:
                try:
                    fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    fcntl.flock(f, fcntl.LOCK_UN)
                except OSError:
                    return                                  # ya está escuchando
            subprocess.Popen(["aurora-oyente"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             start_new_session=True)
        except Exception as e:
            print("Oye Auraxia:", e, file=sys.stderr)
    QTimer.singleShot(8000, guardian_oyente)
    QTimer(app, interval=60000, timeout=guardian_oyente).start()

    # si Auraxia se queda «pensando» mucho rato (se cerró a medias), se quita
    QTimer(app, interval=5000, timeout=lambda: (
        isla.ia_pensando and time.time() - getattr(isla, "ia_desde", 0) > 180
        and isla.mensaje({"tipo": "ia", "estado": "fin"}))).start()

    # al salir, cerrar ordenadamente los procesos que vigilan música y volumen
    def al_salir():
        for p in app.findChildren(QProcess):
            try:
                p.finished.disconnect()
            except TypeError:
                pass
            p.kill()
            p.waitForFinished(500)
    app.aboutToQuit.connect(al_salir)

    return app.exec()


# ----------------------------------------------------------------- órdenes
AYUDA = """Isla dinámica de Aurora
  aurora-isla                      arranca la isla (se abre sola al entrar)
  aurora-isla aviso TÍTULO [TEXTO] muestra un aviso en la isla
  aurora-isla progreso TEXTO [%]   muestra una tarea larga (p. ej. desde tus scripts)
  aurora-isla progreso fin [TEXTO] la quita (y enseña TEXTO como «listo»)
  aurora-isla foco SEG TOTAL | fin temporizador Foco (lo usa el widget Foco)
  aurora-isla movil pegar          pega lo último que copiaste en el móvil (Super+Mayús+V)
  aurora-isla ajustes              elige qué enseña la isla (ventana sencilla)
  aurora-isla calendario           conecta tu Google Calendar (avisos 5 min antes)
  aurora-isla resumen [noche]      enseña ahora el resumen del día (o el repaso de mañana)
  aurora-isla reiniciar            vuelve a arrancarla (tras cambiar ~/.config/aurora/isla.conf)
  aurora-isla salir                la cierra
"""


def main():
    a = sys.argv[1:]
    if a and a[0] in ("-h", "--help", "ayuda"):
        print(AYUDA)
        return 0
    if a and a[0] == "aviso":
        if len(a) < 2:
            print(AYUDA)
            return 1
        ok = enviar({"tipo": "aviso", "titulo": a[1], "texto": " ".join(a[2:])})
        if not ok:
            print("La isla no está en marcha (ábrela con: aurora-isla &)", file=sys.stderr)
        return 0 if ok else 1
    if a and a[0] == "progreso":
        if len(a) > 1 and a[1] == "fin":
            enviar({"tipo": "progreso", "fin": True, "texto": " ".join(a[2:])})
        else:
            pct = -1
            if len(a) > 2:
                try:
                    pct = float(a[-1].rstrip("%"))
                    a = a[:-1]
                except ValueError:
                    pass
            enviar({"tipo": "progreso", "texto": " ".join(a[1:]) or "Trabajando…", "porcentaje": pct})
        return 0
    if a and a[0] == "foco":
        # lo usa el widget Foco: aurora-isla foco SEGUNDOS_QUE_QUEDAN TOTAL | aurora-isla foco fin
        if len(a) > 2 and a[1] != "fin":
            enviar({"tipo": "foco", "estado": "marcha", "quedan": a[1], "total": a[2]})
        else:
            enviar({"tipo": "foco", "estado": "fin"})
        return 0
    if a and a[0] in ("ajustes", "calendario"):
        import ajustes
        return ajustes.main(a[0])
    if a and a[0] == "menu" and len(a) > 2:
        # lo usa el widget «Fin del menú»: aurora-isla menu X_DONDE_ACABA ANCHO_BARRA
        try:
            fin = max(0.0, min(1.0, float(a[1]) / max(1.0, float(a[2]))))
        except ValueError:
            return 1
        try:
            os.makedirs(os.path.dirname(FIN_MENU), exist_ok=True)
            with open(FIN_MENU, "w") as f:
                f.write(f"{fin:.4f}")
        except OSError:
            pass
        enviar({"tipo": "menu", "fin": fin})
        return 0
    if a and a[0] == "eventos":
        # el calendario de la barra (widget org.aurora.reloj): eventos del mes en JSON
        import calendario
        return calendario.main(a[1:])
    if a and a[0] == "movil" and len(a) > 1:
        # Super+Mayús+V: aurora-isla movil pegar (pega lo último que copiaste en el móvil)
        return 0 if enviar({"tipo": "movil", "que": a[1]}) else 1
    if a and a[0] == "resumen":
        return 0 if enviar({"tipo": "resumen", "noche": len(a) > 1 and a[1] == "noche"}) else 1
    if a and a[0] == "accion" and len(a) > 1:
        return 0 if enviar({"tipo": "accion", "que": a[1]}) else 1
    if a and a[0] == "ia":
        enviar({"tipo": "ia", "estado": a[1] if len(a) > 1 else "fin", "texto": " ".join(a[2:])})
        return 0
    if a and a[0] in ("salir", "reiniciar"):
        from PyQt6.QtNetwork import QLocalSocket
        s = QLocalSocket()
        s.connectToServer(NOMBRE_SOCKET)
        if s.waitForConnected(300):
            s.write(b"salir\n")
            s.flush()
            s.waitForBytesWritten(300)
            s.disconnectFromServer()
            time.sleep(0.6)
        if a[0] == "salir":
            return 0
        subprocess.Popen([sys.executable, __file__], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return 0
    # ¿ya está en marcha?
    from PyQt6.QtNetwork import QLocalSocket
    s = QLocalSocket()
    s.connectToServer(NOMBRE_SOCKET)
    if s.waitForConnected(200):
        return 0
    return main_isla()


if __name__ == "__main__":
    sys.exit(main())
