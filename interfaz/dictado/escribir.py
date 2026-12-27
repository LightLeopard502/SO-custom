#!/usr/bin/env python3
"""Escribir texto y pulsar teclas en la ventana activa (lo usan el dictado y Auraxia).

  aurora-escribir "texto"            lo escribe donde esté el cursor (también ñ, tildes y emojis)
  aurora-escribir --teclas ctrl+s    pulsa una combinación de teclas (enter, tab, ctrl+shift+t...)
  aurora-escribir --atras 20 "texto" lo escribe en lugar de los 20 caracteres anteriores al cursor

Cómo: el texto se pone un momento en el portapapeles y se pega (Ctrl+V; en las terminales,
Ctrl+Mayús+V), y luego se deja el portapapeles como estaba. Las teclas las «pulsa» ydotool,
un teclado virtual del sistema (servicio aurora-ydotoold). Si no está, el texto se queda
copiado y la isla avisa para pegarlo con Ctrl+V.
"""
import os
import shutil
import subprocess
import sys
import tempfile
import time

SOCKET = os.environ.get("YDOTOOL_SOCKET", "/run/aurora-ydotool.sock")
TERMINALES = ("konsole", "yakuake", "kitty", "alacritty", "foot", "wezterm", "gnome-terminal",
              "xterm", "tilix", "terminator", "ptyxis", "ghostty", "kgx", "warp")

TECLAS = {"ctrl": 29, "control": 29, "shift": 42, "mayus": 42, "mayús": 42, "alt": 56, "altgr": 100,
          "super": 125, "meta": 125, "win": 125, "windows": 125, "enter": 28, "intro": 28, "return": 28,
          "tab": 15, "tabulador": 15, "esc": 1, "escape": 1, "backspace": 14, "retroceso": 14,
          "delete": 111, "supr": 111, "suprimir": 111, "up": 103, "arriba": 103, "down": 108, "abajo": 108,
          "left": 105, "izquierda": 105, "right": 106, "derecha": 106, "home": 102, "inicio": 102,
          "end": 107, "fin": 107, "pageup": 104, "repag": 104, "pagedown": 109, "avpag": 109,
          "space": 57, "espacio": 57, "insert": 110, "print": 99, "impr": 99}
for _l, _c in zip("qwertyuiop", range(16, 26)):
    TECLAS[_l] = _c
for _l, _c in zip("asdfghjkl", range(30, 39)):
    TECLAS[_l] = _c
for _l, _c in zip("zxcvbnm", range(44, 51)):
    TECLAS[_l] = _c
for _i in range(1, 10):
    TECLAS[str(_i)] = _i + 1
TECLAS["0"] = 11
for _i in range(1, 11):
    TECLAS[f"f{_i}"] = 58 + _i
TECLAS["f11"], TECLAS["f12"] = 87, 88


def _ydotool(*args):
    if not shutil.which("ydotool") or not os.path.exists(SOCKET):
        return False
    env = dict(os.environ, YDOTOOL_SOCKET=SOCKET)
    try:
        return subprocess.run(["ydotool", *args], env=env, capture_output=True, timeout=5).returncode == 0
    except Exception:
        return False


def pulsar(combinacion):
    """«ctrl+shift+t» → pulsa y suelta. Devuelve False si no se puede."""
    codigos = []
    for parte in combinacion.lower().replace(" ", "").split("+"):
        if parte not in TECLAS:
            return False
        codigos.append(TECLAS[parte])
    secuencia = [f"{c}:1" for c in codigos] + [f"{c}:0" for c in reversed(codigos)]
    return _ydotool("key", *secuencia)


def seleccionar_atras(n):
    """Selecciona los n caracteres que hay antes del cursor (Mayús + ←)."""
    izq = TECLAS["izquierda"]
    ok = True
    for i in range(0, n, 100):
        veces = min(100, n - i)
        ok = _ydotool("key", "--key-delay", "2", "42:1", *[f"{izq}:1", f"{izq}:0"] * veces, "42:0") and ok
    return ok


def clase_ventana_activa():
    """Clase de la ventana activa (p. ej. «org.kde.konsole»)."""
    return preguntar_kwin("workspace.activeWindow ? workspace.activeWindow.resourceClass : ''").lower()


def preguntar_kwin(que):
    """Lo que vale una expresión dentro de KWin (con un script de un solo uso); «» si no contesta."""
    try:
        from PyQt6.QtCore import QCoreApplication, QEventLoop, QObject, QTimer, pyqtSlot, pyqtClassInfo
        from PyQt6.QtDBus import QDBusConnection, QDBusInterface
    except Exception:
        return ""
    app = QCoreApplication.instance() or QCoreApplication(sys.argv[:1])
    bus = QDBusConnection.sessionBus()
    if not bus.isConnected():
        return ""
    resultado = {"clase": None}
    bucle = QEventLoop()

    @pyqtClassInfo("D-Bus Interface", "org.aurora.Escribir")
    class Receptor(QObject):

        @pyqtSlot(str)
        def clase(self, c):
            resultado["clase"] = c
            bucle.quit()

    receptor = Receptor()
    if not bus.registerObject("/aurora/escribir", receptor, QDBusConnection.RegisterOption.ExportAllSlots):
        return ""
    js = ("callDBus('%s', '/aurora/escribir', 'org.aurora.Escribir', 'clase', String(%s));"
          % (bus.baseService(), que))
    with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as f:
        f.write(js)
        ruta = f.name
    nombre = f"aurora-escribir-{os.getpid()}"
    try:
        kwin = QDBusInterface("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting", bus)
        r = kwin.call("loadScript", ruta, nombre)
        args = r.arguments()
        if args and isinstance(args[0], int) and args[0] >= 0:
            QDBusInterface("org.kde.KWin", f"/Scripting/Script{args[0]}", "org.kde.kwin.Script", bus).call("run")
            QTimer.singleShot(500, bucle.quit)
            bucle.exec()
        kwin.call("unloadScript", nombre)
    except Exception:
        pass
    finally:
        bus.unregisterObject("/aurora/escribir")
        try:
            os.unlink(ruta)
        except OSError:
            pass
    return resultado["clase"] or ""


def _leer_portapapeles():
    try:
        if os.environ.get("WAYLAND_DISPLAY"):
            r = subprocess.run(["wl-paste", "-n", "-t", "text"], capture_output=True, timeout=2)
        else:
            r = subprocess.run(["xclip", "-o", "-selection", "clipboard"], capture_output=True, timeout=2)
        return r.stdout if r.returncode == 0 else None
    except Exception:
        return None


def _poner_portapapeles(datos):
    try:
        if os.environ.get("WAYLAND_DISPLAY"):
            subprocess.run(["wl-copy"], input=datos, timeout=3)
        else:
            subprocess.run(["xclip", "-selection", "clipboard"], input=datos, timeout=3)
        return True
    except Exception:
        return False


def avisar_isla(titulo, texto, icono="copiar"):
    try:
        subprocess.Popen(["aurora-isla", "aviso", titulo, texto], stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL)
    except OSError:
        pass


def escribir(texto, restaurar=True):
    """Escribe el texto en la ventana activa. Devuelve True si se ha pegado solo."""
    if not texto:
        return True
    antes = _leer_portapapeles() if restaurar else None
    if not _poner_portapapeles(texto.encode()):
        return False
    time.sleep(0.06)
    clase = clase_ventana_activa()
    terminal = any(t in clase for t in TERMINALES)
    ok = pulsar("ctrl+shift+v" if terminal else "ctrl+v")
    if not ok:
        avisar_isla("Texto copiado", "Pégalo con Ctrl+V")
        return False
    if antes is not None:
        time.sleep(0.45)        # que la app termine de leer el portapapeles antes de devolverlo
        _poner_portapapeles(antes)
    return True


def main():
    a = sys.argv[1:]
    if not a or a[0] in ("-h", "--help", "ayuda"):
        print(__doc__)
        return 0
    if a[0] == "--teclas":
        return 0 if all(pulsar(c) for c in a[1:]) else 1
    if a[0] == "--atras" and len(a) > 2 and a[1].isdigit():
        if not seleccionar_atras(int(a[1])):
            return 1
        a = a[2:]
    if a[0] == "--":
        a = a[1:]
    return 0 if escribir(" ".join(a)) else 1


if __name__ == "__main__":
    sys.exit(main())
