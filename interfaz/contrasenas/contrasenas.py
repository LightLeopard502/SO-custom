#!/usr/bin/env python3
"""Contraseñas de Aurora: tu gestor de contraseñas, local y cifrado.

  aurora-contrasenas              abre la ventana (si ya está abierta, la trae delante)
  aurora-contrasenas generar [N]  imprime una contraseña nueva de N caracteres (20 por defecto)
  aurora-contrasenas bloquear     bloquea la ventana (vuelve a pedir PIN, huella o maestra)

Cómo está hecho
  - Las contraseñas se guardan en UN archivo cifrado de tu PC (formato KDBX 4 de KeePass,
    AES-256 + Argon2): ~/.local/share/aurora/contrasenas/Contraseñas.kdbx. Nada va a la nube.
  - La ventana es de Aurora; el cifrado lo hace pykeepass (libre y muy usado), no algo inventado.
  - Para rellenar en Chrome se usa KeePassXC (libre, auditado) con su extensión oficial: al abrir
    Contraseñas con la contraseña maestra, se le pasa también a KeePassXC (que queda escondido)
    y la extensión de Chrome rellena usuario y contraseña.
  - PIN: se guarda DENTRO del archivo cifrado (solo su huella Argon2, nunca el PIN). Sirve para
    volver a abrir la ventana mientras dure la sesión; al encender el PC hace falta la maestra.
    5 fallos de PIN y vuelve a pedir la maestra.
  - Huella: con lector de huellas y un dedo registrado (fprintd), igual que el PIN.
"""
import base64
import csv
import hashlib
import hmac
import math
import os
import re
import secrets
import struct
import sys
import threading
import time
import urllib.parse
from pathlib import Path

DIR = Path(__file__).resolve().parent
CARPETA = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "aurora" / "contrasenas"
ARCHIVO = Path(os.environ.get("AURORA_CONTRASENAS_ARCHIVO", CARPETA / "Contraseñas.kdbx"))
CONF_KDE = Path.home() / ".config"
NOMBRE_SOCKET = f"aurora-contrasenas-{os.getuid()}"
BLOQUEO_MIN = 10            # se bloquea a los 10 minutos sin usarla
BORRAR_PORTAPAPELES = 30    # la contraseña copiada se borra del portapapeles a los 30 s
MAX_FALLOS_PIN = 5
GRUPOS = [("Webs", "mundo"), ("Clientes", "user"), ("Correo", "correo"), ("Servidores", "servidor"),
          ("Wi-Fi", "wifi"), ("Bancos", "banco"), ("Notas seguras", "nota")]
ICONO_GRUPO = dict(GRUPOS)
COLORES = ["#e8710a", "#7b4dff", "#1f8a3a", "#673de6", "#13a37f", "#c2410c", "#2f7cf6", "#0061fe",
           "#d6336c", "#0891b2", "#9333ea", "#ca8a04"]
PARECIDAS = set("lI1O0o|`'\"")


# ----------------------------------------------------------------- utilidades sin Qt
def tema_oscuro():
    if os.environ.get("AURORA_CONTRASENAS_OSCURO") in ("0", "1"):      # para capturas de prueba
        return os.environ["AURORA_CONTRASENAS_OSCURO"] == "1"
    try:
        kg = (CONF_KDE / "kdeglobals").read_text()
        m = re.search(r"^LookAndFeelPackage=(.*)$", kg, re.M)
        if m:
            return m.group(1).strip() == "org.aurora.oscuro"
        return bool(re.search(r"^ColorScheme=AuroraOscuro", kg, re.M))
    except OSError:
        return False


def generar(longitud=20, mayus=True, minus=True, numeros=True, simbolos=True, sin_parecidas=True):
    grupos = []
    if mayus:
        grupos.append("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
    if minus:
        grupos.append("abcdefghijklmnopqrstuvwxyz")
    if numeros:
        grupos.append("0123456789")
    if simbolos:
        grupos.append("#%!?*@$&+=-_.")
    if not grupos:
        grupos.append("abcdefghijklmnopqrstuvwxyz")
    if sin_parecidas:
        grupos = ["".join(c for c in g if c not in PARECIDAS) for g in grupos]
    longitud = max(len(grupos), int(longitud))
    todo = "".join(grupos)
    while True:
        p = "".join(secrets.choice(todo) for _ in range(longitud))
        if all(any(c in g for c in p) for g in grupos):      # al menos uno de cada tipo
            return p


def generar_leible(longitud=16):
    """Que se pueda decir en voz alta: sílabas, una mayúscula y números al final."""
    cons, voc = "bcdfghjkmnprstvz", "aeiou"
    trozos = []
    while sum(len(t) for t in trozos) < max(8, longitud - 2):
        trozos.append(secrets.choice(cons) + secrets.choice(voc))
    p = "".join(trozos)[:max(6, longitud - 2)]
    p = p[0].upper() + p[1:]
    return p + "".join(secrets.choice("23456789") for _ in range(max(2, longitud - len(p))))


def palabras():
    try:
        return [l.strip() for l in (DIR / "palabras.txt").read_text().splitlines() if l.strip()]
    except OSError:
        return ["sol", "luna", "mar", "rio", "nube", "pino", "roca", "flor"]


def generar_frase(n=6, separador="-", mayuscula=True, numero=True):
    lista = palabras()
    ws = [secrets.choice(lista) for _ in range(max(3, int(n)))]
    if mayuscula:
        i = secrets.randbelow(len(ws))
        ws[i] = ws[i].capitalize()
    if numero:
        ws.append(str(secrets.randbelow(90) + 10))
    return separador.join(ws)


def entropia(p, frase_n=0):
    if not p:
        return 0.0
    if frase_n:
        return frase_n * math.log2(len(palabras())) + 7
    pool = 0
    if re.search(r"[a-z]", p):
        pool += 26
    if re.search(r"[A-Z]", p):
        pool += 26
    if re.search(r"\d", p):
        pool += 10
    if re.search(r"[^a-zA-Z0-9]", p):
        pool += 20
    bits = len(p) * math.log2(max(pool, 2))
    # castigos: repeticiones, secuencias y palabras/años típicos
    unicos = len(set(p))
    if unicos < len(p) / 2:
        bits *= 0.6
    if re.search(r"(0123|1234|2345|3456|4567|5678|6789|abcd|qwer|asdf|zxcv)", p.lower()):
        bits -= 20
    if re.search(r"(contrase|password|qwerty|admin|hola|1234|amor|(19|20)\d\d)", p.lower()):
        bits -= 18
    return max(0.0, bits)


def fuerza(p, frase_n=0):
    b = entropia(p, frase_n)
    if b < 40:
        nivel, texto, n = "Débil", "se adivina en poco tiempo", 1
    elif b < 60:
        nivel, texto, n = "Normal", "aguanta, pero mejor más larga", 2
    elif b < 80:
        nivel, texto, n = "Buena", "tardarían siglos en adivinarla", 3
    else:
        nivel, texto, n = "Excelente", "tardarían miles de millones de años en adivinarla", 4
    color = {1: "#ff453a", 2: "#ff9f0a", 3: "#30b15a", 4: "#30b15a"}[n]
    return {"nivel": nivel, "texto": texto, "barras": n, "color": color, "bits": round(b)}


def totp(otp):
    """Código de 2 pasos (TOTP) a partir del «otpauth://...» que guarda KeePassXC."""
    if not otp:
        return None
    try:
        if otp.startswith("otpauth://"):
            q = urllib.parse.parse_qs(urllib.parse.urlparse(otp).query)
            secreto = q.get("secret", [""])[0]
            periodo = int(q.get("period", ["30"])[0])
            cifras = int(q.get("digits", ["6"])[0])
            algo = q.get("algorithm", ["SHA1"])[0].upper()
        else:
            secreto, periodo, cifras, algo = otp, 30, 6, "SHA1"
        clave = base64.b32decode(secreto.replace(" ", "").upper() + "=" * (-len(secreto.replace(" ", "")) % 8))
        ahora = time.time()
        contador = int(ahora // periodo)
        h = hmac.new(clave, struct.pack(">Q", contador), getattr(hashlib, algo.lower(), hashlib.sha1)).digest()
        o = h[-1] & 0x0F
        num = (struct.unpack(">I", h[o:o + 4])[0] & 0x7FFFFFFF) % (10 ** cifras)
        c = str(num).zfill(cifras)
        return {"codigo": c[:3] + " " + c[3:] if cifras == 6 else c,
                "resta": periodo - (ahora % periodo), "periodo": periodo}
    except Exception:
        return None


def dominio(url):
    u = (url or "").strip()
    if not u:
        return ""
    if "://" not in u:
        u = "https://" + u
    try:
        d = urllib.parse.urlparse(u).netloc
    except ValueError:
        return url
    d = d[4:] if d.startswith("www.") else d
    p = urllib.parse.urlparse(u).path.rstrip("/")
    return d + (p if p and len(p) < 24 else "")


# ----------------------------------------------------------------- la caja cifrada
class Caja:
    """Abrir, leer y guardar el archivo cifrado (pykeepass)."""

    def __init__(self, ruta=ARCHIVO):
        self.ruta = Path(ruta)
        self.kp = None

    def existe(self):
        return self.ruta.exists()

    def crear(self, maestra):
        from pykeepass import create_database
        self.ruta.parent.mkdir(parents=True, exist_ok=True)
        os.chmod(self.ruta.parent, 0o700)
        kp = create_database(str(self.ruta), password=maestra)
        for nombre, _ in GRUPOS:
            kp.add_group(kp.root_group, nombre)
        kp.root_group.name = "Contraseñas"
        kp.save()
        os.chmod(self.ruta, 0o600)
        self.kp = kp

    def abrir(self, maestra):
        from pykeepass import PyKeePass
        self.kp = PyKeePass(str(self.ruta), password=maestra)

    def cerrar(self):
        self.kp = None

    def guardar(self):
        tmp_mtime = self.ruta.stat().st_mtime if self.ruta.exists() else 0
        self.kp.save()
        os.chmod(self.ruta, 0o600)
        return tmp_mtime

    # --- datos propios de Aurora dentro del archivo (Meta/CustomData): el PIN
    def dato(self, clave):
        cd = self.kp.tree.find("Meta/CustomData")
        if cd is None:
            return ""
        for it in cd.findall("Item"):
            if it.findtext("Key") == clave:
                return it.findtext("Value") or ""
        return ""

    def poner_dato(self, clave, valor):
        from lxml import etree
        meta = self.kp.tree.find("Meta")
        cd = meta.find("CustomData")
        if cd is None:
            cd = etree.SubElement(meta, "CustomData")
        for it in cd.findall("Item"):
            if it.findtext("Key") == clave:
                if valor is None:
                    cd.remove(it)
                else:
                    it.find("Value").text = valor
                return
        if valor is not None:
            it = etree.SubElement(cd, "Item")
            etree.SubElement(it, "Key").text = clave
            etree.SubElement(it, "Value").text = valor

    # --- entradas
    def entradas(self):
        if not self.kp:
            return []
        papelera = self.kp.recyclebin_group
        out = []
        for e in self.kp.entries:
            if e.is_a_history_entry:
                continue
            g = e.group
            if papelera is not None and g is not None and (g.uuid == papelera.uuid or
                                                           str(g.path or "").startswith(str(papelera.path or "?"))):
                continue
            out.append(e)
        return out

    def grupo(self, nombre):
        for g in self.kp.groups:
            if g.name == nombre and g.parentgroup is not None and g.parentgroup.uuid == self.kp.root_group.uuid:
                return g
        return self.kp.add_group(self.kp.root_group, nombre)


def color_de(texto):
    return COLORES[int(hashlib.md5((texto or "?").lower().encode()).hexdigest(), 16) % len(COLORES)]


def fecha_corta(dt):
    if not dt:
        return ""
    import datetime
    try:
        hoy = datetime.datetime.now(dt.tzinfo).date()
        d = dt.astimezone().date() if dt.tzinfo else dt.date()
    except Exception:
        return ""
    if d == hoy:
        return "hoy"
    if (hoy - d).days == 1:
        return "ayer"
    meses = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
    return f"{d.day} {meses[d.month - 1]}" + ("" if d.year == hoy.year else f" {d.year}")


# ----------------------------------------------------------------- ventana
def main_ventana():
    from PyQt6.QtCore import (QMimeData, QObject, QTimer, QUrl, pyqtProperty, pyqtSignal,
                              pyqtSlot, QFileSystemWatcher)
    from PyQt6.QtGui import QGuiApplication, QIcon
    from PyQt6.QtNetwork import QLocalServer, QLocalSocket
    from PyQt6.QtQml import QQmlApplicationEngine
    from PyQt6.QtQuick import QQuickWindow  # noqa: F401  (la ventana llega como QQuickWindow)
    from PyQt6.QtDBus import QDBusConnection, QDBusMessage, QDBusInterface

    # ¿ya está abierta? entonces que se enseñe la que hay
    s = QLocalSocket()
    s.connectToServer(NOMBRE_SOCKET)
    if s.waitForConnected(300):
        s.write(b"mostrar\n")
        s.flush()
        s.waitForBytesWritten(300)
        return 0

    app = QGuiApplication(sys.argv)
    app.setApplicationName("Contraseñas")
    app.setDesktopFileName("aurora-contrasenas")
    app.setWindowIcon(QIcon.fromTheme("aurora-contrasenas", QIcon(str(DIR / "aurora-contrasenas.svg"))))
    app.setQuitOnLastWindowClosed(False)

    # --------------------------------------------------- huella (fprintd)
    class Huella(QObject):
        """Lector de huellas por fprintd (bus del sistema). Solo si hay lector y un dedo registrado."""

        def __init__(self, padre):
            super().__init__(padre)
            self.padre = padre
            self.bus = QDBusConnection.systemBus()
            self.dispositivo = ""
            self.disponible = False
            self.activa = False
            self.ok = self.mal = None
            try:
                m = QDBusMessage.createMethodCall("net.reactivated.Fprint", "/net/reactivated/Fprint/Manager",
                                                  "net.reactivated.Fprint.Manager", "GetDefaultDevice")
                r = self.bus.call(m, timeout=1500)
                if r.type() == QDBusMessage.MessageType.ReplyMessage and r.arguments():
                    self.dispositivo = str(r.arguments()[0].path() if hasattr(r.arguments()[0], "path")
                                           else r.arguments()[0])
                    dedos = self._llamar("ListEnrolledFingers", os.environ.get("USER", ""))
                    self.disponible = bool(dedos and dedos[0])
            except Exception:
                self.disponible = False

        def _llamar(self, metodo, *args):
            m = QDBusMessage.createMethodCall("net.reactivated.Fprint", self.dispositivo,
                                              "net.reactivated.Fprint.Device", metodo)
            if args:
                m.setArguments(list(args))
            r = self.bus.call(m, timeout=3000)
            return r.arguments() if r.type() == QDBusMessage.MessageType.ReplyMessage else None

        def empezar(self, ok, mal):
            if not self.disponible or self.activa:
                return
            self.ok, self.mal = ok, mal
            if self._llamar("Claim", "") is None:
                return
            self.bus.connect("net.reactivated.Fprint", self.dispositivo, "net.reactivated.Fprint.Device",
                             "VerifyStatus", self._estado)
            if self._llamar("VerifyStart", "any") is not None:
                self.activa = True

        @pyqtSlot(str, bool)
        def _estado(self, resultado, terminado):
            if resultado == "verify-match":
                self.parar()
                self.ok()
            elif resultado == "verify-no-match":
                self.mal("Esa huella no coincide; prueba otra vez")
                self.parar()
                QTimer.singleShot(600, lambda: self.padre.empezarHuella())
            elif terminado:
                self.parar()

        def parar(self):
            if self.activa:
                self._llamar("VerifyStop")
                self._llamar("Release")
                self.activa = False

    class Gestor(QObject):
        cambio = pyqtSignal()
        listas = pyqtSignal()
        detalle = pyqtSignal()
        aviso = pyqtSignal(str)
        mostrar = pyqtSignal()
        hecho = pyqtSignal(object)

        def __init__(self):
            super().__init__(app)
            self.hecho.connect(lambda f: f())
            self.caja = Caja()
            self._estado = "nueva" if not self.caja.existe() else "maestra"
            self._error = ""
            self._ocupado = False
            self._oscuro = tema_oscuro()
            self.maestra = None             # en memoria mientras dure la sesión (para PIN y huella)
            self.pin_hash = ""
            self.fallos = 0
            self._grupo = "Todas"
            self._buscar = ""
            self._sel = ""
            self._lista = []
            self._grupos = []
            self._revision = {}
            self.copiado_texto = None
            self.huella = Huella(self)
            self.bloqueo = QTimer(self, singleShot=True, interval=BLOQUEO_MIN * 60_000, timeout=self.bloquear)
            QTimer(self, interval=3000, timeout=self._mirar_tema).start()
            self.vigia = QFileSystemWatcher(self)
            self.vigia.fileChanged.connect(self._archivo_cambiado)
            self._guardando_hasta = 0

        # ------------------------------------------------ propiedades
        @pyqtProperty(str, notify=cambio)
        def estado(self):
            return self._estado

        @pyqtProperty(str, notify=cambio)
        def error(self):
            return self._error

        @pyqtProperty(bool, notify=cambio)
        def ocupado(self):
            return self._ocupado

        @pyqtProperty(bool, notify=cambio)
        def oscuro(self):
            return self._oscuro

        @pyqtProperty(bool, notify=cambio)
        def hayPin(self):
            return bool(self.pin_hash)

        @pyqtProperty(bool, notify=cambio)
        def hayHuella(self):
            return self.huella.disponible

        @pyqtProperty(str, notify=cambio)
        def archivo(self):
            return str(self.caja.ruta)

        @pyqtProperty("QVariantList", notify=listas)
        def grupos(self):
            return self._grupos

        @pyqtProperty("QVariantList", notify=listas)
        def lista(self):
            return self._lista

        @pyqtProperty(str, notify=listas)
        def grupoActual(self):
            return self._grupo

        @pyqtProperty("QVariantMap", notify=listas)
        def revision(self):
            return self._revision

        @pyqtProperty("QVariantMap", notify=detalle)
        def sel(self):
            e = self._entrada(self._sel)
            if not e:
                return {}
            p = e.password or ""
            return {"uuid": str(e.uuid), "titulo": e.title or "(sin título)", "usuario": e.username or "",
                    "web": e.url or "", "webCorta": dominio(e.url), "notas": e.notes or "",
                    "grupo": e.group.name if e.group else "", "letra": (e.title or "?")[:1].upper(),
                    "color": color_de(e.title), "tieneOtp": bool(e.otp), "largo": len(p),
                    "fuerza": fuerza(p), "favorita": "favorita" in (e.tags or [])}

        # ------------------------------------------------ utilidades
        def _poner(self, estado=None, error=None, ocupado=None):
            if estado is not None:
                self._estado = estado
            if error is not None:
                self._error = error
            if ocupado is not None:
                self._ocupado = ocupado
            self.cambio.emit()

        def en_hilo(self, fn, luego):
            def correr():
                try:
                    r = fn()
                except Exception as e:          # contraseña mal, archivo dañado...
                    r = e
                self.hecho.emit(lambda: luego(r))
            threading.Thread(target=correr, daemon=True).start()

        def _mirar_tema(self):
            o = tema_oscuro()
            if o != self._oscuro:
                self._oscuro = o
                self.cambio.emit()

        def _entrada(self, uuid):
            if not uuid or not self.caja.kp:
                return None
            for e in self.caja.entradas():
                if str(e.uuid) == uuid:
                    return e
            return None

        @pyqtSlot()
        def actividad(self):
            if self._estado == "abierta":
                self.bloqueo.start()

        # ------------------------------------------------ crear, abrir, bloquear
        @pyqtSlot(str, str)
        def crear(self, maestra, pin):
            if len(maestra) < 8:
                return self._poner(error="La contraseña maestra necesita 8 caracteres o más")
            self._poner(ocupado=True, error="")

            def hacer():
                self.caja.crear(maestra)
                if pin:
                    self._guardar_pin(pin)
                    self.caja.guardar()
                return True

            def luego(r):
                if isinstance(r, Exception):
                    return self._poner(ocupado=False, error=f"No se pudo crear: {r}")
                self._abierta(maestra)
            self.en_hilo(hacer, luego)

        @pyqtSlot(str)
        def abrirMaestra(self, maestra):
            if not maestra:
                return
            self._poner(ocupado=True, error="")

            def luego(r):
                if isinstance(r, Exception):
                    msg = "Esa no es la contraseña maestra" if "credential" in str(r).lower() or "checksum" in str(r).lower() \
                        or "Invalid" in type(r).__name__ else f"No se pudo abrir: {r}"
                    return self._poner(ocupado=False, error=msg)
                self._abierta(maestra)
            self.en_hilo(lambda: self.caja.abrir(maestra), luego)

        def _guardar_pin(self, pin):
            from argon2 import PasswordHasher
            self.caja.poner_dato("aurora.pin", PasswordHasher().hash(pin) if pin else None)

        @pyqtSlot(str)
        def abrirPin(self, pin):
            if not self.maestra or not self.pin_hash:
                return self._poner(estado="maestra")
            self._poner(ocupado=True, error="")

            def comprobar():
                from argon2 import PasswordHasher
                try:
                    return PasswordHasher().verify(self.pin_hash, pin)
                except Exception:
                    return False

            def luego(ok):
                if ok is True:
                    self.fallos = 0
                    return self._reabrir()
                self.fallos += 1
                if self.fallos >= MAX_FALLOS_PIN:
                    self.maestra = None
                    self.fallos = 0
                    return self._poner(estado="maestra", ocupado=False,
                                       error="Demasiados fallos: escribe la contraseña maestra")
                quedan = MAX_FALLOS_PIN - self.fallos
                self._poner(ocupado=False, error=f"PIN incorrecto · te quedan {quedan} intento{'s' if quedan > 1 else ''}")
            self.en_hilo(comprobar, luego)

        def _reabrir(self):
            m = self.maestra

            def luego(r):
                if isinstance(r, Exception):
                    self.maestra = None
                    return self._poner(estado="maestra", ocupado=False, error="Vuelve a escribir la contraseña maestra")
                self._abierta(m)
            self._poner(ocupado=True)
            self.en_hilo(lambda: self.caja.abrir(m), luego)

        def _abierta(self, maestra):
            self.maestra = maestra
            self.pin_hash = self.caja.dato("aurora.pin")
            self.huella.parar()
            self._poner(estado="abierta", ocupado=False, error="")
            self.refrescar()
            self.bloqueo.start()
            if str(self.caja.ruta) not in self.vigia.files():
                self.vigia.addPath(str(self.caja.ruta))
            motor_kpxc.abrir(str(self.caja.ruta), maestra)

        @pyqtSlot()
        def bloquear(self):
            if self._estado != "abierta":
                return
            self.caja.cerrar()
            self._sel = ""
            self._lista = []
            self._poner(estado="pin" if (self.maestra and self.pin_hash) else "maestra", error="")
            self.listas.emit()
            self.detalle.emit()
            self.empezarHuella()

        @pyqtSlot()
        def empezarHuella(self):
            if self._estado == "pin" and self.huella.disponible:
                self.huella.empezar(lambda: self._reabrir(), lambda t: self._poner(error=t))

        @pyqtSlot()
        def pararHuella(self):
            self.huella.parar()

        @pyqtSlot(str, result=bool)
        def cambiarPin(self, pin):
            if self._estado != "abierta" or (pin and not re.fullmatch(r"\d{6}", pin)):
                return False
            self._guardar_pin(pin)
            self._guardar()
            self.pin_hash = self.caja.dato("aurora.pin")
            self.cambio.emit()
            return True

        # ------------------------------------------------ lista y detalle
        @pyqtSlot()
        def refrescar(self):
            if not self.caja.kp:
                return
            todas = self.caja.entradas()
            cuenta = {}
            for e in todas:
                n = e.group.name if e.group else ""
                cuenta[n] = cuenta.get(n, 0) + 1
            favs = sum(1 for e in todas if "favorita" in (e.tags or []))
            # revisión de seguridad: repetidas y débiles
            por_pass = {}
            for e in todas:
                if e.password:
                    por_pass.setdefault(e.password, []).append(str(e.uuid))
            repetidas = {u for us in por_pass.values() if len(us) > 1 for u in us}
            debiles = {str(e.uuid) for e in todas if e.password and entropia(e.password) < 40}
            self._revision = {"repetidas": len(repetidas), "debiles": len(debiles)}
            self._marcadas = repetidas | debiles
            nombres = [n for n, _ in GRUPOS] + sorted(n for n in cuenta if n and n not in ICONO_GRUPO
                                                      and n != self.caja.kp.root_group.name)
            self._grupos = ([{"nombre": "Todas", "icono": "llave", "n": len(todas)},
                             {"nombre": "Favoritas", "icono": "estrella", "n": favs}]
                            + [{"nombre": n, "icono": ICONO_GRUPO.get(n, "carpeta"), "n": cuenta.get(n, 0)}
                               for n in nombres])
            b = self._buscar.lower()
            out = []
            for e in todas:
                g = e.group.name if e.group else ""
                if self._grupo == "Favoritas" and "favorita" not in (e.tags or []):
                    continue
                if self._grupo == "Revisión" and str(e.uuid) not in self._marcadas:
                    continue
                if self._grupo not in ("Todas", "Favoritas", "Revisión") and g != self._grupo:
                    continue
                if b and b not in " ".join([e.title or "", e.username or "", e.url or "", e.notes or ""]).lower():
                    continue
                out.append({"uuid": str(e.uuid), "titulo": e.title or "(sin título)", "usuario": e.username or "",
                            "web": dominio(e.url) or "—", "fecha": fecha_corta(e.mtime),
                            "letra": (e.title or "?")[:1].upper(), "color": color_de(e.title),
                            "orden": (e.mtime.timestamp() if e.mtime else 0)})
            out.sort(key=lambda d: -d["orden"])
            self._lista = out
            if self._sel not in {d["uuid"] for d in out}:
                self._sel = out[0]["uuid"] if out else ""
            self.listas.emit()
            self.detalle.emit()

        @pyqtSlot(str)
        def grupo(self, nombre):
            self._grupo = nombre
            self.actividad()
            self.refrescar()

        @pyqtSlot(str)
        def buscar(self, texto):
            self._buscar = texto
            self.actividad()
            self.refrescar()

        @pyqtSlot(str)
        def elegir(self, uuid):
            self._sel = uuid
            self.actividad()
            self.detalle.emit()

        @pyqtSlot(str, result=str)
        def contrasena(self, uuid):
            """Para el ojo de «ver contraseña» (solo mientras se mira)."""
            e = self._entrada(uuid)
            self.actividad()
            return (e.password or "") if e else ""

        @pyqtSlot(str, result="QVariantMap")
        def codigo(self, uuid):
            e = self._entrada(uuid)
            return (totp(e.otp) or {}) if e else {}

        @pyqtSlot(str, str)
        def copiar(self, uuid, que):
            e = self._entrada(uuid)
            if not e:
                return
            self.actividad()
            if que == "usuario":
                QGuiApplication.clipboard().setText(e.username or "")
                return self.aviso.emit("Usuario copiado")
            if que == "codigo":
                t = totp(e.otp)
                if t:
                    self._copiar_secreto(t["codigo"].replace(" ", ""))
                    return self.aviso.emit("Código copiado")
                return
            self._copiar_secreto(e.password or "")
            self.aviso.emit(f"Contraseña copiada · se borra en {BORRAR_PORTAPAPELES} s")

        @pyqtSlot(str)
        def copiarTexto(self, texto):
            self._copiar_secreto(texto)
            self.aviso.emit(f"Copiada · se borra en {BORRAR_PORTAPAPELES} s")

        def _copiar_secreto(self, texto):
            # «x-kde-passwordManagerHint: secret»: el historial del portapapeles (y la isla) no la guardan
            m = QMimeData()
            m.setText(texto)
            m.setData("x-kde-passwordManagerHint", b"secret")
            QGuiApplication.clipboard().setMimeData(m)
            self.copiado_texto = texto

            def borrar():
                if self.copiado_texto == texto and QGuiApplication.clipboard().text() == texto:
                    QGuiApplication.clipboard().clear()
                    self.copiado_texto = None
            QTimer.singleShot(BORRAR_PORTAPAPELES * 1000, borrar)

        # ------------------------------------------------ editar
        @pyqtSlot(str, result="QVariantMap")
        def paraEditar(self, uuid):
            e = self._entrada(uuid)
            if not e:
                return {"titulo": "", "usuario": "", "contrasena": generar(20), "web": "",
                        "grupo": self._grupo if self._grupo in ICONO_GRUPO else "Webs", "notas": "", "otp": ""}
            return {"uuid": uuid, "titulo": e.title or "", "usuario": e.username or "", "contrasena": e.password or "",
                    "web": e.url or "", "grupo": e.group.name if e.group else "Webs", "notas": e.notes or "",
                    "otp": e.otp or ""}

        @pyqtSlot("QVariantMap", result=bool)
        def guardarEntrada(self, d):
            if not self.caja.kp:
                return False
            titulo = (d.get("titulo") or "").strip() or dominio(d.get("web")) or "Sin título"
            otp = (d.get("otp") or "").strip()
            if otp and not otp.startswith("otpauth://"):
                otp = f"otpauth://totp/{urllib.parse.quote(titulo)}?secret={otp.replace(' ', '').upper()}&period=30&digits=6"
            if otp and not totp(otp):
                self.aviso.emit("La clave de 2 pasos no es válida")
                return False
            g = self.caja.grupo(d.get("grupo") or "Webs")
            e = self._entrada(d.get("uuid", ""))
            if e:
                e.save_history()
                e.title, e.username, e.password = titulo, d.get("usuario") or "", d.get("contrasena") or ""
                e.url, e.notes = d.get("web") or "", d.get("notas") or ""
                e.otp = otp or None
                if e.group is None or e.group.uuid != g.uuid:
                    self.caja.kp.move_entry(e, g)
                e.touch(modify=True)
            else:
                e = self.caja.kp.add_entry(g, titulo, d.get("usuario") or "", d.get("contrasena") or "",
                                           url=d.get("web") or None, notes=d.get("notas") or None, force_creation=True)
                if otp:
                    e.otp = otp
            self._sel = str(e.uuid)
            self._guardar()
            self.refrescar()
            self.aviso.emit("Guardada")
            return True

        @pyqtSlot(str)
        def borrar(self, uuid):
            e = self._entrada(uuid)
            if e:
                self.caja.kp.trash_entry(e)
                self._sel = ""
                self._guardar()
                self.refrescar()
                self.aviso.emit("Movida a la papelera de Contraseñas")

        @pyqtSlot(str)
        def favorita(self, uuid):
            e = self._entrada(uuid)
            if e:
                tags = list(e.tags or [])
                tags = [t for t in tags if t != "favorita"] if "favorita" in tags else tags + ["favorita"]
                e.tags = tags
                self._guardar()
                self.refrescar()

        def _guardar(self):
            self._guardando_hasta = time.time() + 2
            self.caja.guardar()
            motor_kpxc.recargar()

        def _archivo_cambiado(self, ruta):
            # KeePassXC (Chrome) ha guardado una cuenta nueva: se vuelve a leer
            if ruta not in self.vigia.files() and os.path.exists(ruta):
                self.vigia.addPath(ruta)
            if time.time() < self._guardando_hasta or self._estado != "abierta" or not self.maestra:
                return
            m = self.maestra

            def luego(r):
                if not isinstance(r, Exception):
                    self.refrescar()
            QTimer.singleShot(400, lambda: self.en_hilo(lambda: self.caja.abrir(m), luego))

        # ------------------------------------------------ generador e importar
        @pyqtSlot("QVariantMap", result="QVariantMap")
        def generar(self, o):
            if o.get("frase"):
                n = int(o.get("palabras", 6))
                p = generar_frase(n)
                f = fuerza(p, frase_n=n)
            elif o.get("leible"):
                p = generar_leible(int(o.get("largo", 16)))
                f = fuerza(p)
            else:
                p = generar(int(o.get("largo", 20)), o.get("mayus", True), o.get("minus", True),
                            o.get("numeros", True), o.get("simbolos", True), o.get("parecidas", True))
                f = fuerza(p)
            return {"texto": p, "fuerza": f}

        @pyqtSlot(str, result="QVariantMap")
        def fuerzaDe(self, p):
            return fuerza(p)

        @pyqtSlot(str)
        def importarChrome(self, url):
            ruta = QUrl(url).toLocalFile() or url
            try:
                with open(ruta, newline="", encoding="utf-8-sig") as f:
                    filas = list(csv.DictReader(f))
            except OSError as e:
                return self.aviso.emit(f"No se pudo leer: {e}")
            ya = {((e.url or "").lower(), (e.username or "").lower()) for e in self.caja.entradas()}
            g = self.caja.grupo("Webs")
            n = 0
            for r in filas:
                url_, usu, pw = r.get("url", ""), r.get("username", ""), r.get("password", "")
                if not pw or (url_.lower(), usu.lower()) in ya:
                    continue
                titulo = r.get("name") or dominio(url_) or "Web"
                self.caja.kp.add_entry(g, titulo, usu, pw, url=url_ or None, notes=r.get("note") or None,
                                       force_creation=True)
                ya.add((url_.lower(), usu.lower()))
                n += 1
            if n:
                self._guardar()
                self.refrescar()
            self.aviso.emit(f"Importadas {n} contraseñas de Chrome. Borra el archivo CSV que exportaste: no está cifrado."
                            if n else "No había contraseñas nuevas en ese archivo")

    # --------------------------------------------------- KeePassXC (para Chrome)
    class MotorKeePassXC:
        SERVICIO = "org.keepassxc.KeePassXC.MainWindow"

        def __init__(self):
            self.ruta = self.maestra = None
            self.intentos = 0
            self.temporizador = QTimer(app, interval=500, timeout=self._probar)

        def _hay(self):
            return QDBusConnection.sessionBus().interface().isServiceRegistered(self.SERVICIO).value()

        def abrir(self, ruta, maestra):
            import shutil
            if not shutil.which("keepassxc"):
                return
            self.ruta, self.maestra, self.intentos = ruta, maestra, 0
            if not self._hay():
                from PyQt6.QtCore import QProcess
                QProcess.startDetached("keepassxc", [])
            self.temporizador.start()

        def _probar(self):
            self.intentos += 1
            if self._hay():
                self.temporizador.stop()
                i = QDBusInterface(self.SERVICIO, "/keepassxc", "org.keepassxc.KeePassXC.MainWindow",
                                   QDBusConnection.sessionBus())
                i.asyncCall("openDatabase", self.ruta, self.maestra)
            elif self.intentos > 40:
                self.temporizador.stop()

        def recargar(self):
            pass        # KeePassXC vuelve a leer el archivo solo al cambiar (AutoReloadOnChange)

    motor_kpxc = MotorKeePassXC()
    g = Gestor()

    servidor = QLocalServer(app)
    QLocalServer.removeServer(NOMBRE_SOCKET)
    servidor.listen(NOMBRE_SOCKET)

    def conexion():
        c = servidor.nextPendingConnection()

        def leer():
            for linea in bytes(c.readAll()).decode(errors="ignore").split():
                if linea == "mostrar":
                    g.mostrar.emit()
                elif linea == "bloquear":
                    g.bloquear()
        c.readyRead.connect(leer)
    servidor.newConnection.connect(conexion)

    motor = QQmlApplicationEngine()
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):
        if (comun / "Aurora" / "qmldir").is_file():
            motor.addImportPath(str(comun))
            break
    motor.rootContext().setContextProperty("g", g)
    motor.rootContext().setContextProperty("dirApp", QUrl.fromLocalFile(str(DIR) + "/"))
    motor.load(QUrl.fromLocalFile(str(DIR / "Contrasenas.qml")))
    if not motor.rootObjects():
        return 1
    captura = os.environ.get("AURORA_CONTRASENAS_CAPTURA")      # para capturas de prueba
    if captura:
        v = motor.rootObjects()[0]
        QTimer.singleShot(int(os.environ.get("AURORA_CONTRASENAS_ESPERA", "2500")),
                          lambda: (v.grabWindow().save(captura), app.quit()))
    return app.exec()


def preparar():
    """Deja KeePassXC listo para Chrome (lo ejecuta el instalador; se puede repetir sin miedo):
    escondido en segundo plano, sin abrir bases de datos por su cuenta, sin bloquearse solo
    (de eso se encarga la ventana de Contraseñas) y con la integración del navegador activada."""
    import configparser
    import json
    ini = Path.home() / ".config/keepassxc/keepassxc.ini"
    ini.parent.mkdir(parents=True, exist_ok=True)
    c = configparser.ConfigParser(interpolation=None, strict=False)
    c.optionxform = str
    try:
        c.read(ini, encoding="utf-8")
    except configparser.Error:
        c = configparser.ConfigParser(interpolation=None)
        c.optionxform = str
    valores = {
        "General": {"AutoReloadOnChange": "true", "OpenPreviousDatabasesOnStartup": "false",
                    "RememberLastDatabases": "false", "AutoSaveAfterEveryChange": "true"},
        "GUI": {"ShowTrayIcon": "true", "MinimizeToTray": "true", "MinimizeOnStartup": "true",
                "MinimizeOnClose": "true", "CheckForUpdates": "false"},
        "Security": {"LockDatabaseIdle": "false", "LockDatabaseScreenLock": "false",
                     "ClearClipboardTimeout": str(BORRAR_PORTAPAPELES)},
        "Browser": {"Enabled": "true", "AlwaysAllowAccess": "true", "ShowNotification": "false",
                    "UpdateBinaryPath": "true", "UnlockDatabase": "true"},
        "FdoSecrets": {"Enabled": "false"},
    }
    for sec, kv in valores.items():
        if not c.has_section(sec):
            c.add_section(sec)
        for k, val in kv.items():
            c.set(sec, k, val)
    with open(ini, "w", encoding="utf-8") as f:
        c.write(f, space_around_delimiters=False)
    # Chrome habla con KeePassXC a través de keepassxc-proxy («native messaging»)
    proxy = next((p for p in ("/usr/bin/keepassxc-proxy", "/usr/local/bin/keepassxc-proxy") if os.path.exists(p)),
                 "/usr/bin/keepassxc-proxy")
    manifiesto = {"name": "org.keepassxc.keepassxc_browser",
                  "description": "KeePassXC integration with native messaging support",
                  "path": proxy, "type": "stdio",
                  "allowed_origins": ["chrome-extension://pdffhmdngciaglkoonimfcmckehcpafo/",
                                      "chrome-extension://oboonakemofpalcgghocfoadofidjkkk/"]}
    for nav in ("google-chrome", "chromium"):
        d = Path.home() / ".config" / nav / "NativeMessagingHosts"
        if nav == "google-chrome" or d.parent.exists():
            d.mkdir(parents=True, exist_ok=True)
            (d / "org.keepassxc.keepassxc_browser.json").write_text(json.dumps(manifiesto, indent=2) + "\n")
    print("KeePassXC listo para rellenar en Chrome")
    return 0


def main():
    a = sys.argv[1:]
    if a and a[0] == "preparar":
        return preparar()
    if a and a[0] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if a and a[0] == "generar":
        print(generar(int(a[1]) if len(a) > 1 and a[1].isdigit() else 20))
        return 0
    if a and a[0] == "bloquear":
        from PyQt6.QtNetwork import QLocalSocket
        s = QLocalSocket()
        s.connectToServer(NOMBRE_SOCKET)
        if s.waitForConnected(300):
            s.write(b"bloquear\n")
            s.flush()
            s.waitForBytesWritten(300)
        return 0
    os.environ.pop("QT_WAYLAND_SHELL_INTEGRATION", None)      # ventana normal, nunca de capa
    return main_ventana()


if __name__ == "__main__":
    sys.exit(main())
