"""Avisos de Aurora: el servidor de notificaciones del sistema (va dentro de la isla).

Hace el trabajo que antes hacía la campana de Plasma, pero con el aspecto de Aurora:
  - Recibe los avisos de todas las apps (org.freedesktop.Notifications, el estándar de Linux:
    Chrome, WhatsApp, KDE Connect, Spotify, Steam...).
  - Los enseña arriba a la derecha, debajo de la barra, en tarjetas de cristal (Avisos.qml):
    icono de la app, foto o iniciales de la persona, botones útiles y «Responder…» cuando la app
    lo permite (por ejemplo, WhatsApp del móvil por KDE Connect).
  - Guarda la lista para la campana de la barra (widget org.aurora.avisos), que la lee con
    qdbus6 org.freedesktop.Notifications /org/aurora/Avisos org.aurora.Avisos.Estado
  - «No molestar»: el mismo de siempre (Inhibit / UnInhibit), lo usan la isla, el Centro de
    control y los modos. Con él no sale nada (salvo lo urgente) y todo espera en la campana.

Para que funcione, la campana de Plasma tiene que estar fuera de la barra (disposicion.js): si no,
Plasma se queda con el servicio y aquí no se hace nada (los avisos salen como antes).

El D-Bus va con jeepney (Python puro) en un hilo aparte: PyQt6 no sabe leer las imágenes que
mandan las apps (image-data). La lista se guarda en ~/.local/state/aurora/avisos.json (3 días).
"""
import html
import json
import os
import re
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

from PyQt6.QtCore import QObject, QRect, Qt, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
from PyQt6.QtGui import QImage, QRegion

NOMBRE = "org.freedesktop.Notifications"
RUTA = "/org/freedesktop/Notifications"
RUTA_AURORA = "/org/aurora/Avisos"
IFZ_AURORA = "org.aurora.Avisos"
ESTADO = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "aurora" / "avisos.json"
IMAGENES = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "aurora" / "avisos"
ANCHO = 414                    # ventana de los avisos (tarjeta de 372 + 10 a la derecha + sitio para la sombra)
MAX_LISTA = 120                # avisos que se guardan para la campana
DIAS = 3
SEG_NORMAL, SEG_BAJO = 6.5, 4.0

INTROSPECCION = """<!DOCTYPE node PUBLIC "-//freedesktop//DTD D-BUS Object Introspection 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/introspect.dtd">
<node>
 <interface name="org.freedesktop.Notifications">
  <method name="Notify"><arg type="s" direction="in"/><arg type="u" direction="in"/><arg type="s" direction="in"/>
   <arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="as" direction="in"/>
   <arg type="a{sv}" direction="in"/><arg type="i" direction="in"/><arg type="u" direction="out"/></method>
  <method name="CloseNotification"><arg type="u" direction="in"/></method>
  <method name="GetCapabilities"><arg type="as" direction="out"/></method>
  <method name="GetServerInformation"><arg type="s" direction="out"/><arg type="s" direction="out"/>
   <arg type="s" direction="out"/><arg type="s" direction="out"/></method>
  <method name="Inhibit"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="a{sv}" direction="in"/>
   <arg type="u" direction="out"/></method>
  <method name="UnInhibit"><arg type="u" direction="in"/></method>
  <property name="Inhibited" type="b" access="read"/>
  <signal name="NotificationClosed"><arg type="u"/><arg type="u"/></signal>
  <signal name="ActionInvoked"><arg type="u"/><arg type="s"/></signal>
  <signal name="NotificationReplied"><arg type="u"/><arg type="s"/></signal>
  <signal name="ActivationToken"><arg type="u"/><arg type="s"/></signal>
 </interface>
 <interface name="org.aurora.Avisos">
  <method name="Estado"><arg type="s" direction="out"/></method>
  <method name="Orden"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
 </interface>
 <interface name="org.freedesktop.DBus.Properties">
  <method name="Get"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="out"/></method>
  <method name="GetAll"><arg type="s" direction="in"/><arg type="a{sv}" direction="out"/></method>
 </interface>
 <interface name="org.freedesktop.DBus.Introspectable">
  <method name="Introspect"><arg type="s" direction="out"/></method>
 </interface>
</node>"""

CAPACIDADES = ["body", "body-markup", "body-hyperlinks", "icon-static", "actions", "persistence",
               "inline-reply", "x-kde-display-appname", "x-kde-origin-name", "x-kde-urls", "inhibitions"]

# Apps del móvil (KDE Connect manda el nombre de la app del móvil en x-kde-display-appname)
ICONOS_APPS = [
    (re.compile(r"tel[eé]fono|phone|dialer|llamadas?$", re.I), "aurora:telefono"),
    (re.compile(r"whatsapp", re.I), "aurora-whatsapp"),
    (re.compile(r"mensajes|messages|\bsms\b", re.I), "aurora:mensajes"),
    (re.compile(r"telegram", re.I), "telegram"),
    (re.compile(r"gmail|correo|mail", re.I), "aurora:correo"),
    (re.compile(r"instagram", re.I), "instagram"),
]


def _limpiar(texto):
    """Quita el HTML sencillo que mandan algunas apps (<b>, <a href>, <br>)."""
    t = re.sub(r"<br\s*/?>", "\n", texto or "", flags=re.I)
    t = re.sub(r"<[^>]+>", "", t)
    return html.unescape(t).strip()


def _cuando(t):
    d = time.time() - t
    if d < 60:
        return "ahora"
    if d < 3600:
        return f"hace {int(d // 60)} min"
    hoy = time.localtime()
    lt = time.localtime(t)
    if lt.tm_yday == hoy.tm_yday and lt.tm_year == hoy.tm_year:
        return time.strftime("%H:%M", lt)
    return ("ayer, " if hoy.tm_yday - lt.tm_yday == 1 else time.strftime("%d/%m, ", lt)) + time.strftime("%H:%M", lt)


def _icono_desktop(entrada):
    """Icono de una app por su .desktop (desktop-entry: «org.telegram.desktop» → su Icon=)."""
    if not entrada:
        return ""
    datos = os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":")
    datos = [os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))] + datos + [
        "/var/lib/flatpak/exports/share", str(Path.home() / ".local/share/flatpak/exports/share")]
    for d in datos:
        f = Path(d) / "applications" / f"{entrada}.desktop"
        try:
            for linea in f.read_text(errors="ignore").splitlines():
                if linea.startswith("Icon="):
                    return linea[5:].strip()
        except OSError:
            continue
    return entrada


def _guardar_imagen(ident, img):
    """image-data (ancho, alto, fila, alfa, bits, canales, bytes) → PNG en la caché."""
    try:
        w, h, fila, alfa, _bits, canales, datos = img
        formato = QImage.Format.Format_RGBA8888 if alfa else QImage.Format.Format_RGB888
        q = QImage(bytes(datos), w, h, fila, formato)
        if q.isNull():
            return ""
        lado = 128
        q = q.scaled(lado, lado, Qt.AspectRatioMode.KeepAspectRatioByExpanding,
                     Qt.TransformationMode.SmoothTransformation)
        IMAGENES.mkdir(parents=True, exist_ok=True)
        f = IMAGENES / f"{ident}-{int(time.time() * 1000) % 100000}.png"
        q.save(str(f))
        return str(f)
    except Exception as e:
        print("Avisos: imagen", e, file=sys.stderr)
        return ""


class Servidor(QObject):
    """Lo que ven Avisos.qml (las tarjetas) y la campana."""
    cambio = pyqtSignal()
    llegado = pyqtSignal(object)         # del hilo de D-Bus al de Qt
    cerrar_pedido = pyqtSignal(int, int)
    orden_pedida = pyqtSignal(str)

    def __init__(self, isla, oscuro_fn, activo):
        super().__init__()
        self.isla = isla
        self.oscuro_fn = oscuro_fn
        self.activo = activo
        self.cerrojo = threading.Lock()
        self.siguiente = 1
        self.lista = []                  # todos (lo que enseña la campana), el más nuevo al final
        self.visibles = []               # ids de las tarjetas que se ven ahora
        self.inhibiciones = {}           # cookie -> (quién, motivo)
        self.cookie = 0
        self.nm_propio = False           # «No molestar» puesto desde la campana
        self._oscuro = oscuro_fn()
        self.conexion = None
        self.enviar_lock = threading.Lock()
        self.win = None
        self.arriba = 0
        self.encima_raton = False
        self.escribiendo = False
        self.zona = QRect()
        self.cristal = None              # última zona difuminada (para no repetir)
        self._desenfoque = False         # KWin difumina detrás de las tarjetas
        self.llegado.connect(self._nuevo)
        self.cerrar_pedido.connect(self._cerrar)
        self.orden_pedida.connect(self.orden)
        self.relojes = {}
        self._cargar()

    # ------------------------------------------------------------------ lo que lee QML
    @pyqtProperty("QVariantList", notify=cambio)
    def tarjetas(self):
        por_id = {a["id"]: a for a in self.lista}
        return [dict(por_id[i], cuando=_cuando(por_id[i]["t"])) for i in self.visibles if i in por_id]

    @pyqtProperty(bool, notify=cambio)
    def oscuro(self):
        return self._oscuro

    @pyqtProperty(bool, notify=cambio)
    def hayTarjetas(self):
        if not self.visibles:
            self.cristal = None      # la ventana se esconde: al volver hay que pedir el desenfoque otra vez
        return bool(self.visibles)

    @pyqtProperty(bool, notify=cambio)
    def desenfoque(self):
        return self._desenfoque

    @pyqtProperty(int, notify=cambio)
    def arribaBarra(self):
        return self.arriba

    def no_molestar(self):
        return bool(self.inhibiciones) or self.nm_propio

    # ------------------------------------------------------------------ guardar y cargar
    def _cargar(self):
        try:
            datos = json.loads(ESTADO.read_text())
            limite = time.time() - DIAS * 86400
            self.lista = [a for a in datos.get("lista", []) if a.get("t", 0) > limite][-MAX_LISTA:]
            for a in self.lista:
                a["acciones"] = []          # las acciones solo valen mientras la app sigue abierta
                a["responder"] = False
            self.siguiente = max([a["id"] for a in self.lista] + [datos.get("siguiente", 0)]) + 1
        except (OSError, ValueError, KeyError):
            self.lista = []
        self._limpiar_imagenes()

    def _limpiar_imagenes(self):
        try:
            usadas = {a.get("imagen") for a in self.lista}
            for f in IMAGENES.glob("*.png"):
                if str(f) not in usadas and time.time() - f.stat().st_mtime > 600:
                    f.unlink()
        except OSError:
            pass

    def _guardar(self):
        try:
            ESTADO.parent.mkdir(parents=True, exist_ok=True)
            tmp = ESTADO.with_suffix(".tmp")
            guardar = [a for a in self.lista if not a.get("transitorio")]
            tmp.write_text(json.dumps({"siguiente": self.siguiente, "lista": guardar}, ensure_ascii=False))
            os.chmod(tmp, 0o600)
            tmp.replace(ESTADO)
        except OSError:
            pass

    # ------------------------------------------------------------------ llega un aviso (hilo D-Bus)
    def notify(self, remitente, app, reemplaza, icono, titulo, cuerpo, acciones, pistas, caduca):
        with self.cerrojo:
            if reemplaza and any(a["id"] == reemplaza for a in self.lista):
                ident = reemplaza
            else:
                ident = self.siguiente
                self.siguiente += 1
        pista = {k: v[1] for k, v in (pistas or {}).items()}
        imagen = ""
        for clave in ("image-data", "image_data", "icon_data"):
            if clave in pista:
                imagen = _guardar_imagen(ident, pista[clave])
                break
        if not imagen:
            ruta = pista.get("image-path") or pista.get("image_path") or ""
            if ruta.startswith("file://"):
                ruta = QUrl(ruta).toLocalFile()
            if ruta.startswith("/") and Path(ruta).is_file():
                imagen = ruta
            elif ruta and not icono:
                icono = ruta
        if icono.startswith("file://"):
            icono = QUrl(icono).toLocalFile()
        visible = str(pista.get("x-kde-display-appname") or "") or app or "Aviso"
        entrada = str(pista.get("desktop-entry") or "")
        if not icono:
            icono = _icono_desktop(entrada)
        for patron, ic in ICONOS_APPS:
            if patron.search(visible):
                icono = ic
                break
        if not icono:
            icono = "dialog-information"
        pares = list(acciones or [])
        lista_acc, por_defecto, responder = [], False, False
        for i in range(0, len(pares) - 1, 2):
            clave, texto = str(pares[i]), str(pares[i + 1])
            if clave == "default":
                por_defecto = True
            elif clave == "inline-reply":
                responder = True
            elif texto:
                lista_acc.append([clave, texto])
        urgencia = int(pista.get("urgency", 1)) if str(pista.get("urgency", "1")).isdigit() else 1
        imagenes = [QUrl(u).toLocalFile() for u in (pista.get("x-kde-urls") or [])
                    if re.search(r"\.(png|jpe?g|webp|gif)$", str(u), re.I)]
        aviso = {
            "id": ident, "app": visible, "origen": str(pista.get("x-kde-origin-name") or ""),
            "icono": icono, "imagen": imagen, "miniatura": imagenes[0] if imagenes else "",
            "titulo": _limpiar(titulo) or visible, "texto": _limpiar(cuerpo),
            "acciones": lista_acc[:3], "porDefecto": por_defecto, "responder": responder,
            "placeholder": str(pista.get("x-kde-reply-placeholder-text") or "Responder…"),
            "urgencia": urgencia, "caduca": caduca, "t": time.time(), "leido": False,
            "remitente": remitente, "entrada": entrada,
            "transitorio": bool(pista.get("transient")),
        }
        self.llegado.emit(aviso)
        return ident

    # ------------------------------------------------------------------ (hilo de Qt)
    def _nuevo(self, a):
        self._oscuro = self.oscuro_fn()
        with self.cerrojo:
            viejo = next((x for x in self.lista if x["id"] == a["id"]), None)
            if viejo:
                self.lista.remove(viejo)
            self.lista.append(a)        # los «transitorios» se borran al irse (_ocultar)
            self.lista = self.lista[-MAX_LISTA:]
        nm = self.no_molestar() and a["urgencia"] < 2
        if not nm and not self._lo_enseña_la_isla(a):
            if a["id"] in self.visibles:
                self.visibles.remove(a["id"])
            self.visibles.insert(0, a["id"])
            self.visibles = self.visibles[:4]
            self._programar(a)
        self.cambio.emit()
        self._guardar()
        self._abrir_ventana()

    def _lo_enseña_la_isla(self, a):
        """La isla ya enseña las llamadas del móvil: no se repiten en tarjeta."""
        if not self.activo("LLAMADAS"):
            return False
        return a["icono"] == "aurora:telefono" and re.search(r"entrante|incoming|en curso|ongoing", a["titulo"] + " " + a["texto"], re.I)

    def _programar(self, a):
        if a["urgencia"] >= 2 and a["caduca"] <= 0:
            return                              # urgente: se queda hasta que la cierres
        seg = a["caduca"] / 1000 if a["caduca"] and a["caduca"] > 0 else (SEG_BAJO if a["urgencia"] == 0 else SEG_NORMAL)
        seg = max(3.0, min(seg, 30.0))
        if a["responder"] or a["acciones"]:
            seg += 3                            # tiempo para leer los botones
        r = self.relojes.get(a["id"])
        if r is None:
            r = QTimer(self, singleShot=True)
            r.timeout.connect(lambda i=a["id"]: self._expira(i))
            self.relojes[a["id"]] = r
        r.start(int(seg * 1000))

    def _expira(self, ident):
        if self.encima_raton:
            self.relojes[ident].start(1500)     # con el ratón encima no se va
            return
        self._ocultar(ident)

    def _ocultar(self, ident):
        if ident in self.visibles:
            self.visibles.remove(ident)
        a = next((x for x in self.lista if x["id"] == ident), None)
        if a and a.get("transitorio"):
            self.lista.remove(a)
        self.relojes.pop(ident, None)
        self.cambio.emit()
        if not self.visibles:
            QTimer.singleShot(450, self._cerrar_ventana)

    def _cerrar(self, ident, motivo):
        """Cerrado por la app (CloseNotification) o por ti."""
        self._ocultar(ident)
        with self.cerrojo:
            self.lista = [a for a in self.lista if a["id"] != ident]
        self._senal("NotificationClosed", "uu", (ident, motivo))
        self.cambio.emit()
        self._guardar()

    # ------------------------------------------------------------------ ventana
    def _abrir_ventana(self):
        if self.win is not None and self.visibles:
            self.win.setProperty("visible", True)

    def _cerrar_ventana(self):
        if self.win is not None and not self.visibles:
            self.win.setProperty("visible", False)

    @pyqtSlot(int, int, int, int)
    def zonaRaton(self, x, y, w, h):
        """Solo las tarjetas reciben el ratón; el resto de la ventana deja pasar los clics."""
        if self.win is not None:
            self.win.setMask(QRegion(QRect(x, y, max(w, 1), max(h, 1))))

    @pyqtSlot("QVariantList", int)
    def zonaCristal(self, zonas, radio):
        """KWin difumina lo que hay detrás de cada tarjeta (con sus esquinas redondas)."""
        clave = (tuple(tuple(int(v) for v in z) for z in zonas), int(radio))
        if self.win is None or clave == self.cristal or _difuminar is None:
            return
        self.cristal = clave
        region = QRegion()
        for x, y, w, h in clave[0]:
            region = region.united(_redondo(x, y, w, h, min(clave[1], w // 2, h // 2)))
        try:
            _difuminar(self.win, region)
        except Exception as e:      # nunca tirar la isla por esto
            print("Avisos de Aurora: sin desenfoque:", e, file=sys.stderr)

    @pyqtSlot(bool)
    def encima(self, si):
        self.encima_raton = si or self.escribiendo

    @pyqtSlot(bool)
    def escribir(self, si):
        """Mientras escribes una respuesta, la tarjeta no se va."""
        self.escribiendo = si
        self.encima_raton = si

    # ------------------------------------------------------------------ lo que haces tú
    @pyqtSlot(int, str)
    def accion(self, ident, clave):
        a = next((x for x in self.lista if x["id"] == ident), None)
        if not a:
            return
        if clave == "default" and not a.get("porDefecto"):
            # sin acción por defecto: abrir la app (si se sabe cuál)
            if a.get("entrada") and shutil.which("gtk-launch"):
                subprocess.Popen(["gtk-launch", a["entrada"]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            elif a.get("miniatura"):
                subprocess.Popen(["xdg-open", a["miniatura"]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        else:
            self._senal("ActivationToken", "us", (ident, ""), destino=a.get("remitente"))
            self._senal("ActionInvoked", "us", (ident, clave), destino=a.get("remitente"))
        self._cerrar(ident, 2)

    @pyqtSlot(int, str)
    def responder(self, ident, texto):
        a = next((x for x in self.lista if x["id"] == ident), None)
        if not a or not texto.strip():
            return
        self._senal("NotificationReplied", "us", (ident, texto.strip()), destino=a.get("remitente"))
        self._cerrar(ident, 2)
        try:
            self.isla.avisar("Enviado", "", "enviar", "#30c85a", 1.6)
        except Exception:
            pass

    @pyqtSlot(int)
    def cerrarTarjeta(self, ident):
        """La X de la tarjeta: se quita de la vista pero sigue en la campana."""
        self._ocultar(ident)

    @pyqtSlot(str)
    def orden(self, texto):
        """Órdenes de la campana: borrar ID · borrar-todo · leidos · nm on|off · accion ID CLAVE · responder ID texto"""
        partes = texto.split(" ", 2)
        que = partes[0]
        if que == "borrar" and len(partes) > 1 and partes[1].isdigit():
            self._cerrar(int(partes[1]), 2)
        elif que == "borrar-app" and len(partes) > 1:
            app = texto.split(" ", 1)[1]
            for a in [x for x in self.lista if x["app"] == app]:
                self._cerrar(a["id"], 2)
        elif que == "borrar-todo":
            for a in list(self.lista):
                self._senal("NotificationClosed", "uu", (a["id"], 2))
            with self.cerrojo:
                self.lista = []
            self.visibles = []
            self.cambio.emit()
            self._guardar()
            self._cerrar_ventana()
        elif que == "leidos":
            for a in self.lista:
                a["leido"] = True
            self._guardar()
        elif que == "nm" and len(partes) > 1:
            self.nm_propio = partes[1] in ("on", "1", "true")
            if not self.nm_propio:
                # quitarlo desde la campana lo quita del todo (también el que puso la isla o un modo)
                with self.cerrojo:
                    self.inhibiciones.clear()
                if getattr(self.isla, "no_molestar", None) is not None:
                    self.isla.no_molestar = None
            self._senal_propiedad()
        elif que == "accion" and len(partes) > 2 and partes[1].isdigit():
            self.accion(int(partes[1]), partes[2])
        elif que == "responder" and len(partes) > 2 and partes[1].isdigit():
            self.responder(int(partes[1]), partes[2])

    def estado(self):
        with self.cerrojo:
            lista = [dict(a, cuando=_cuando(a["t"])) for a in self.lista]
        for a in lista:
            a.pop("remitente", None)
        return json.dumps({"nm": self.no_molestar(), "nuevos": sum(1 for a in lista if not a["leido"]),
                           "lista": lista[::-1]}, ensure_ascii=False)

    # ------------------------------------------------------------------ D-Bus (jeepney)
    def _senal(self, nombre, firma, args, destino=None):
        if self.conexion is None:
            return
        from jeepney import DBusAddress, new_signal
        from jeepney.low_level import HeaderFields
        m = new_signal(DBusAddress(RUTA, interface=NOMBRE), nombre, firma, args)
        if destino:
            m.header.fields[HeaderFields.destination] = destino
        try:
            with self.enviar_lock:
                self.conexion.send(m)
        except Exception as e:
            print("Avisos: señal", nombre, e, file=sys.stderr)

    def _senal_propiedad(self):
        if self.conexion is None:
            return
        from jeepney import DBusAddress, new_signal
        m = new_signal(DBusAddress(RUTA, interface="org.freedesktop.DBus.Properties"), "PropertiesChanged",
                       "sa{sv}as", (NOMBRE, {"Inhibited": ("b", self.no_molestar())}, []))
        try:
            with self.enviar_lock:
                self.conexion.send(m)
        except Exception:
            pass

    def bucle(self, conn):
        """Hilo de D-Bus: contesta a las apps al momento; lo que se ve pasa al hilo de Qt."""
        from jeepney import MessageType, new_error, new_method_return
        from jeepney.low_level import HeaderFields
        self.conexion = conn

        def contestar(m, firma, args):
            with self.enviar_lock:
                conn.send(new_method_return(m, firma, args))

        while True:
            try:
                m = conn.receive()
            except Exception as e:
                print("Avisos: D-Bus cerrado", e, file=sys.stderr)
                self.conexion = None
                return
            if m.header.message_type != MessageType.method_call:
                continue
            f = m.header.fields
            metodo = f.get(HeaderFields.member, "")
            ifz = f.get(HeaderFields.interface, "")
            remitente = f.get(HeaderFields.sender, "")
            try:
                if metodo == "Notify":
                    contestar(m, "u", (self.notify(remitente, *m.body),))
                elif metodo == "CloseNotification":
                    contestar(m, "", ())
                    self.cerrar_pedido.emit(int(m.body[0]), 3)
                elif metodo == "GetCapabilities":
                    contestar(m, "as", (CAPACIDADES,))
                elif metodo == "GetServerInformation":
                    contestar(m, "ssss", ("Aurora", "Aurora", "1.0", "1.2"))
                elif metodo == "Inhibit":
                    with self.cerrojo:
                        self.cookie += 1
                        self.inhibiciones[self.cookie] = (str(m.body[0]), str(m.body[1]), remitente)
                        c = self.cookie
                    contestar(m, "u", (c,))
                    self._senal_propiedad()
                elif metodo == "UnInhibit":
                    with self.cerrojo:
                        self.inhibiciones.pop(int(m.body[0]), None)
                    contestar(m, "", ())
                    self._senal_propiedad()
                elif metodo == "Get" and ifz == "org.freedesktop.DBus.Properties":
                    contestar(m, "v", (("b", self.no_molestar()),))
                elif metodo == "GetAll" and ifz == "org.freedesktop.DBus.Properties":
                    contestar(m, "a{sv}", ({"Inhibited": ("b", self.no_molestar())},))
                elif metodo == "Introspect":
                    contestar(m, "s", (INTROSPECCION,))
                elif metodo == "Estado":
                    contestar(m, "s", (self.estado(),))
                elif metodo == "Orden":
                    contestar(m, "s", ("ok",))
                    self.orden_pedida.emit(str(m.body[0]))
                elif metodo == "Ping" or ifz == "org.freedesktop.DBus.Peer":
                    contestar(m, "", ())
                else:
                    with self.enviar_lock:
                        conn.send(new_error(m, "org.freedesktop.DBus.Error.UnknownMethod", "s", (f"No existe {metodo}",)))
            except Exception as e:
                print("Avisos:", metodo, e, file=sys.stderr)
                try:
                    with self.enviar_lock:
                        conn.send(new_error(m, "org.freedesktop.DBus.Error.Failed", "s", (str(e),)))
                except Exception:
                    pass


def _redondo(x, y, w, h, r):
    """Rectángulo con esquinas redondas como QRegion (KWin solo entiende regiones)."""
    if r <= 0:
        return QRegion(x, y, w, h)
    z = QRegion(x + r, y, w - 2 * r, h).united(QRegion(x, y + r, w, h - 2 * r))
    d = 2 * r
    for cx, cy in ((x, y), (x + w - d, y), (x, y + h - d), (x + w - d, y + h - d)):
        z = z.united(QRegion(cx, cy, d, d, QRegion.RegionType.Ellipse))
    return z


def _preparar_desenfoque():
    """KWindowEffects::enableBlurBehind de KDE (libKF6WindowSystem) por ctypes: PyQt no lo trae.
    Devuelve una función (ventana, región) o None si no se puede (sin KDE o sin el efecto «blur»)."""
    try:
        import ctypes
        import ctypes.util
        from PyQt6 import sip
        from PyQt6.QtDBus import QDBusConnection, QDBusInterface
        kwin = QDBusInterface("org.kde.KWin", "/Effects", "org.kde.kwin.Effects", QDBusConnection.sessionBus())
        def cargado(efecto):
            r = kwin.call("isEffectLoaded", efecto)
            return bool(r.arguments() and r.arguments()[0] is True)
        # el normal de KWin o el de Aurora (aurora-vidrio), que hace lo mismo y además dobla el canto
        if not (cargado("blur") or cargado("aurora_vidrio")):
            return None
        nombre = ctypes.util.find_library("KF6WindowSystem") or "libKF6WindowSystem.so.6"
        lib = ctypes.CDLL(nombre)
        f = lib._ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion
        f.argtypes = [ctypes.c_void_p, ctypes.c_bool, ctypes.c_void_p]
        f.restype = None

        def difuminar(ventana, region):
            f(sip.unwrapinstance(ventana), True, sip.unwrapinstance(region))
        return difuminar
    except Exception as e:
        print("Avisos de Aurora: sin desenfoque de KWin:", e, file=sys.stderr)
        return None


_difuminar = None


def arrancar(app, motor, isla, wayland, directorio, oscuro_fn, activo):
    try:
        from jeepney.bus_messages import message_bus
        from jeepney.io.blocking import open_dbus_connection
    except ImportError:
        print("Avisos de Aurora: falta python3-jeepney; siguen los avisos de Plasma", file=sys.stderr)
        return None
    conn = open_dbus_connection(bus="SESSION")
    r = conn.send_and_get_reply(message_bus.RequestName(NOMBRE, 4))      # 4 = no esperar en cola
    if r.body[0] not in (1, 4):
        # la campana de Plasma tiene el servicio: no se toca nada (avisos como siempre)
        print("Avisos de Aurora: el servicio de avisos ya es de otro programa (¿campana de Plasma en la barra?)",
              file=sys.stderr)
        conn.close()
        return None
    # nombre propio para la campana de la barra
    conn.send_and_get_reply(message_bus.RequestName("org.aurora.Avisos", 4))
    srv = Servidor(isla, oscuro_fn, activo)
    srv.setParent(app)
    global _difuminar
    _difuminar = _preparar_desenfoque()
    srv._desenfoque = _difuminar is not None
    motor.rootContext().setContextProperty("avisos", srv)
    antes = len(motor.rootObjects())
    motor.load(QUrl.fromLocalFile(str(directorio / ("AvisosWayland.qml" if wayland else "AvisosX11.qml"))))
    if len(motor.rootObjects()) > antes:
        srv.win = motor.rootObjects()[-1]
        srv.arriba = 28 if wayland else 0
        if not wayland:
            def colocar(*_):
                p = app.primaryScreen()
                if p is not None:
                    g = p.availableGeometry()
                    srv.win.setPosition(g.x() + g.width() - ANCHO, g.y())
            colocar()
            QTimer.singleShot(3000, colocar)
    else:
        print("Avisos de Aurora: no se pudo cargar Avisos.qml", file=sys.stderr)
    # el tema (claro/oscuro) puede cambiar con el fondo dinámico
    QTimer(app, interval=20000, timeout=lambda: (setattr(srv, "_oscuro", oscuro_fn()), srv.cambio.emit()) if srv.visibles else None).start()
    threading.Thread(target=srv.bucle, args=(conn,), daemon=True).start()
    isla.avisos = srv
    return srv
