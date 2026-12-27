#!/usr/bin/env python3
"""Aspecto de Aurora: una ventana para elegir, sin terminal, lo que antes se hacía con órdenes.

  - Modo claro, oscuro o automático (y a qué hora cambia)        -> aurora-tema
  - Estilo de los iconos: color, tintado (con su color) o cristal  -> aurora-iconos
  - Cómo se comporta el dock                                       -> aurora-dock
  - Cuánto se ve el fondo a través del cristal                     -> aurora-cristal
  - Fondo dinámico (cambia con la luz del día) o el clásico         -> aurora-fondo

Se abre desde Aplicaciones («Aspecto»), desde el buscador o con: aurora-aspecto
"""
import importlib.util
import os
import re
import shutil
import subprocess
import sys
from importlib.machinery import SourceFileLoader
from pathlib import Path

DIR = Path(__file__).resolve().parent
CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "aurora"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "aurora" / "aspecto"
FONDOS = [Path("/usr/local/share/wallpapers/Aurora/contents"), DIR.parent / "fondos/Aurora/contents"]
DINAMICO = [Path("/usr/local/share/aurora/fondo-dinamico"), DIR.parent / "fondos/dinamico"]
MUESTRA = ["aurora-files", "aurora-web", "aurora-music", "aurora-settings"]   # iconos de la vista previa


def buscar_orden(nombre):
    """La orden instalada o, si se prueba desde el repositorio, la de interfaz/bin."""
    return shutil.which(nombre) or str(DIR.parent / "bin" / nombre)


def leer_conf(nombre, defecto):
    c = dict(defecto)
    try:
        for linea in (CONF / nombre).read_text().splitlines():
            if "=" in linea and not linea.lstrip().startswith("#"):
                k, v = linea.split("=", 1)
                c[k.strip()] = v.strip()
    except OSError:
        pass
    return c


def iconos_mod():
    """El propio aurora-iconos, cargado como módulo (para las vistas previas)."""
    try:
        cargador = SourceFileLoader("aurora_iconos", buscar_orden("aurora-iconos"))
        spec = importlib.util.spec_from_loader("aurora_iconos", cargador)
        mod = importlib.util.module_from_spec(spec)
        cargador.exec_module(mod)
        return mod
    except Exception:  # noqa: BLE001
        return None


def fondo(oscuro):
    for f in FONDOS:
        for nombre in ("images_dark" if oscuro else "images",):
            d = f / nombre
            if d.is_dir():
                imgs = sorted(d.iterdir())
                if imgs:
                    return imgs[0].as_uri()
    return ""


def miniatura(nombre):
    """Miniatura (480 px) de una imagen del fondo dinámico, para que la ventana abra rápido."""
    for d in DINAMICO:
        f = d / f"{nombre}.jpg"
        if f.is_file():
            try:
                from PIL import Image
                CACHE.mkdir(parents=True, exist_ok=True)
                m = CACHE / f"fondo-{nombre}.jpg"
                if not m.exists() or m.stat().st_mtime < f.stat().st_mtime:
                    with Image.open(f) as im:
                        im.thumbnail((480, 270))
                        im.save(m, quality=88)
                return m.as_uri()
            except Exception:  # noqa: BLE001  (sin Pillow: la imagen grande)
                return f.as_uri()
    return ""


def main():
    from PyQt6.QtCore import QObject, QTimer, QUrl, pyqtProperty, pyqtSignal, pyqtSlot
    from PyQt6.QtGui import QGuiApplication, QIcon
    from PyQt6.QtQml import QQmlApplicationEngine

    class Aspecto(QObject):
        cambiado = pyqtSignal()

        def __init__(self):
            super().__init__()
            self._mod = iconos_mod()
            self._leer()
            self._previas = {}
            self._hacer_previas()
            self._reloj = QTimer(self, interval=1500, singleShot=True, timeout=self._releer)

        # --- estado --------------------------------------------------------------------
        def _leer(self):
            t = leer_conf("tema.conf", {"MODO": "auto", "CLARO_DESDE": "8", "OSCURO_DESDE": "20"})
            self._modo = t["MODO"] if t["MODO"] in ("auto", "claro", "oscuro") else "auto"
            self._claro = int(t["CLARO_DESDE"] or 8)
            self._oscuro_h = int(t["OSCURO_DESDE"] or 20)
            i = leer_conf("iconos.conf", {"ESTILO": "normal", "COLOR": "#A58BFF"})
            self._estilo = i["ESTILO"] if i["ESTILO"] in ("normal", "tintado", "cristal") else "normal"
            self._color = i["COLOR"].upper()
            self._dock = leer_conf("dock.conf", {"MODO": "inteligente"})["MODO"]
            self._fondo = leer_conf("fondo.conf", {"FONDO": "dinamico"})["FONDO"]
            c = leer_conf("cristal.conf", {"NIVEL": "50"})["NIVEL"]
            self._cristal = min(100, int(c)) if c.isdigit() else 50
            self._oscuro = self._esta_oscuro()

        @staticmethod
        def _esta_oscuro():
            try:
                kg = (Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "kdeglobals").read_text()
                m = re.search(r"^LookAndFeelPackage=(.*)$", kg, re.M)
                if m:
                    return m.group(1).strip() == "org.aurora.oscuro"
                return bool(re.search(r"^ColorScheme=AuroraOscuro", kg, re.M))
            except OSError:
                return False

        def _releer(self):
            antes = self._oscuro
            self._leer()
            if antes != self._oscuro:
                self._hacer_previas()
            self.cambiado.emit()

        def _hacer_previas(self):
            """Vista previa de los 3 estilos con 4 iconos, en el modo (claro/oscuro) de ahora."""
            prev = {}
            m = self._mod
            origen = None
            if m:
                origen = m.base("AuroraOscuro" if self._oscuro else "Aurora")
            for estilo in ("normal", "tintado", "cristal"):
                urls = []
                for n in MUESTRA:
                    if not origen or not (origen / "scalable/apps" / f"{n}.svg").exists():
                        continue
                    f = origen / "scalable/apps" / f"{n}.svg"
                    if estilo == "normal":
                        urls.append(f.as_uri())
                        continue
                    CACHE.mkdir(parents=True, exist_ok=True)
                    color = self._color.lstrip("#")
                    dst = CACHE / f"{estilo}-{'o' if self._oscuro else 'c'}-{color}-{n}.svg"
                    if not dst.exists():
                        dst.write_text(m.convertir_svg(f.read_text(), estilo, self._oscuro, m.a_rgb(self._color)))
                    urls.append(dst.as_uri())
                prev[estilo] = urls
            self._previas = prev

        def _lanzar(self, *orden):
            try:
                subprocess.Popen([buscar_orden(orden[0]), *orden[1:]], stdout=subprocess.DEVNULL,
                                 stderr=subprocess.DEVNULL, start_new_session=True)
            except OSError:
                pass
            self._reloj.start()

        # --- propiedades para la ventana ------------------------------------------------
        @pyqtProperty(str, notify=cambiado)
        def modo(self): return self._modo

        @pyqtProperty(bool, notify=cambiado)
        def oscuro(self): return self._oscuro

        @pyqtProperty(int, notify=cambiado)
        def claroDesde(self): return self._claro

        @pyqtProperty(int, notify=cambiado)
        def oscuroDesde(self): return self._oscuro_h

        @pyqtProperty(str, notify=cambiado)
        def estilo(self): return self._estilo

        @pyqtProperty(str, notify=cambiado)
        def color(self): return self._color

        @pyqtProperty(str, notify=cambiado)
        def dock(self): return self._dock

        @pyqtProperty("QVariantMap", notify=cambiado)
        def previas(self): return self._previas

        @pyqtProperty("QVariantList", constant=True)
        def colores(self):
            if self._mod:
                return [{"nombre": k, "hex": v} for k, v in self._mod.COLORES.items()]
            return []

        @pyqtProperty(str, notify=cambiado)
        def fondo(self): return self._fondo

        @pyqtProperty("QVariantList", constant=True)
        def momentos(self):
            """4 momentos del fondo dinámico para la vista previa (amanecer, mediodía, atardecer, noche)."""
            return [miniatura(n) for n in ("2-amanecer", "4-mediodia", "6-atardecer", "8-noche")]

        @pyqtProperty(str, notify=cambiado)
        def fondoClaro(self):
            return (miniatura("4-mediodia") if self._fondo == "dinamico" else "") or fondo(False)

        @pyqtProperty(str, notify=cambiado)
        def fondoOscuro(self):
            return (miniatura("8-noche") if self._fondo == "dinamico" else "") or fondo(True)

        @pyqtProperty(str, constant=True)
        def fondoClasico(self): return fondo(False)

        @pyqtProperty(int, notify=cambiado)
        def cristal(self): return self._cristal

        # --- acciones ------------------------------------------------------------------
        @pyqtSlot(str)
        def ponerModo(self, m):
            if m == self._modo:
                return
            self._modo = m
            self.cambiado.emit()
            self._lanzar("aurora-tema", m)

        @pyqtSlot(int, int)
        def ponerHoras(self, claro, oscuro):
            claro, oscuro = max(0, min(23, claro)), max(0, min(23, oscuro))
            if claro == oscuro:
                return
            f = CONF / "tema.conf"
            try:
                texto = f.read_text()
            except OSError:
                texto = "MODO=auto\n"
            for k, v in (("CLARO_DESDE", claro), ("OSCURO_DESDE", oscuro), ("HORARIO", "horas")):
                if re.search(rf"^{k}=", texto, re.M):
                    texto = re.sub(rf"^{k}=.*$", f"{k}={v}", texto, flags=re.M)
                else:
                    texto += f"{k}={v}\n"
            CONF.mkdir(parents=True, exist_ok=True)
            f.write_text(texto)
            self._claro, self._oscuro_h = claro, oscuro
            self.cambiado.emit()
            if self._modo == "auto":
                self._lanzar("aurora-tema", "auto")

        @pyqtSlot(str)
        def ponerIconos(self, estilo):
            self._estilo = estilo
            self.cambiado.emit()
            if estilo == "tintado":
                self._lanzar("aurora-iconos", "tintado", self._color)
            else:
                self._lanzar("aurora-iconos", estilo)

        @pyqtSlot(str)
        def ponerColor(self, hexa):
            self._color = hexa.upper()
            self._hacer_previas()
            self.cambiado.emit()
            if self._estilo == "tintado":
                self._lanzar("aurora-iconos", "tintado", self._color)
            else:   # se recuerda para cuando elija «Tintado»
                c = leer_conf("iconos.conf", {"ESTILO": "normal"})
                CONF.mkdir(parents=True, exist_ok=True)
                (CONF / "iconos.conf").write_text(
                    "# Estilo de los iconos: normal, tintado o cristal (cámbialo con aurora-iconos)\n"
                    f"ESTILO={c['ESTILO']}\nCOLOR={self._color}\n")

        @pyqtSlot(str)
        def ponerFondo(self, m):
            if m == self._fondo:
                return
            self._fondo = m
            self.cambiado.emit()
            self._lanzar("aurora-fondo", m)

        @pyqtSlot(int)
        def ponerCristal(self, nivel):
            if nivel == self._cristal:
                return
            self._cristal = nivel
            self.cambiado.emit()
            self._lanzar("aurora-cristal", str(nivel))

        @pyqtSlot(str)
        def ponerDock(self, m):
            self._dock = m
            self.cambiado.emit()
            self._lanzar("aurora-dock", m)

    app = QGuiApplication(sys.argv)
    app.setApplicationName("Aspecto de Aurora")
    app.setDesktopFileName("aurora-aspecto")
    app.setWindowIcon(QIcon.fromTheme("preferences-desktop-theme"))
    aspecto = Aspecto()
    aspecto.setParent(app)    # que lo guarde Qt (si no, a veces QML lo ve vacío al arrancar)
    motor = QQmlApplicationEngine()
    for comun in (Path("/usr/local/share/aurora/comun"), DIR.parent / "comun"):   # estilo común de Aurora
        if (comun / "Aurora" / "qmldir").is_file():
            motor.addImportPath(str(comun))
            break
    motor.rootContext().setContextProperty("aspecto", aspecto)
    motor.load(QUrl.fromLocalFile(str(DIR / "Aspecto.qml")))
    if not motor.rootObjects():
        sys.exit(1)
    sys.exit(app.exec())


if __name__ == "__main__":
    os.environ.pop("QT_WAYLAND_SHELL_INTEGRATION", None)   # ventana normal, nunca de capa
    main()
