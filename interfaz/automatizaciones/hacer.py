"""Hace las automatizaciones encendidas. Va dentro de la isla: vigila las carpetas, la hora y los USB."""
import json
import os
import re
import shutil
import subprocess
import threading
import time
from pathlib import Path

import recetas

NADA = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL, "stdin": subprocess.DEVNULL, "start_new_session": True}
A_MEDIAS = (".crdownload", ".part", ".partial", ".download", ".tmp", ".opdownload")
USB = Path("/run/media") / os.environ.get("USER", "")
MARCA = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp") / "aurora-automatizaciones.json"      # lo hecho desde que se encendió el PC


# ------------------------------------------------------------------ ¿es este archivo?
def _texto_de(f):
    """Lo que pone dentro de un archivo (las primeras páginas)."""
    ext = f.suffix.lower()
    try:
        if ext == ".pdf" and shutil.which("pdftotext"):
            return subprocess.run(["pdftotext", "-l", "5", str(f), "-"], capture_output=True, text=True, errors="replace", timeout=20).stdout
        if ext in (".docx", ".odt", ".xlsx", ".ods", ".pptx", ".odp"):
            import zipfile
            with zipfile.ZipFile(f) as z:
                nombres = [n for n in z.namelist() if n in ("word/document.xml", "content.xml", "xl/sharedStrings.xml") or n.startswith("ppt/slides/slide")][:20]
                return " ".join(re.sub(r"<[^>]+>", " ", z.read(n)[:3_000_000].decode(errors="replace")) for n in nombres)
        if ext in (".txt", ".md", ".csv", ".rtf"):
            with open(f, errors="replace") as t:
                return t.read(400_000)
    except Exception as e:  # noqa: BLE001  (un archivo roto no para la automatización)
        print("automatizaciones, leer", f.name, e)
    return ""


def encaja(cuando, f):
    extensiones = recetas.CLASES.get(cuando.get("clase"), recetas.CLASES["cualquiera"])[1].split()
    if f.name.startswith(".") or f.suffix.lower() in A_MEDIAS or extensiones and f.suffix.lower().lstrip(".") not in extensiones:
        return False
    busca = recetas.simple(cuando.get("contiene"))
    return not busca or busca in recetas.simple(f.name) or busca in recetas.simple(_texto_de(f))


# ------------------------------------------------------------------ los pasos
def libre(ruta):
    """Un nombre que no pise nada: «Factura.pdf», «Factura 2.pdf»..."""
    n, r = 2, ruta
    while r.exists():
        r = ruta.with_name(f"{ruta.stem} {n}{ruta.suffix}")
        n += 1
    return r


def paso(p, archivo, avisar, probando=False):
    """Hace un paso. Devuelve (qué ha pasado, dónde está ahora el archivo). Al probar, los archivos no se tocan."""
    t = p["tipo"]
    if t in ("mover", "copiar"):
        if not archivo:
            return "No hay ningún archivo así ahora mismo", None
        destino = libre(Path(p["carpeta"]) / recetas.nombre_final(p["nombre"], archivo.name))
        if probando:
            return f"«{archivo.name}» quedaría como «{destino.name}»", archivo
        destino.parent.mkdir(parents=True, exist_ok=True)
        if t == "mover":
            shutil.move(str(archivo), str(destino))
        else:
            shutil.copy2(archivo, destino)
        return f"En {recetas.bonita(destino.parent)}", destino
    if t == "copia":
        o = Path(p["origen"])
        if not o.is_dir():
            raise OSError(f"no encuentro {recetas.bonita(o)}")
        d = Path(p["carpeta"]) / f"{o.name} {time.strftime('%Y-%m-%d')}"
        if probando:
            n = sum(len(fs) for _, _, fs in os.walk(o))
            return f"Copiaría {n} archivo{'s' if n != 1 else ''} en «{d.name}»", None
        # si la copia queda dentro de lo copiado, no se copia a sí misma
        dentro = Path(p["carpeta"]).resolve()
        shutil.copytree(o, libre(d), symlinks=True, ignore_dangling_symlinks=True,
                        ignore=lambda c, ns: [n for n in ns if n == "node_modules" or (Path(c) / n).resolve() == dentro])
        return f"En {recetas.bonita(p['carpeta'])}", None
    if t == "avisar":
        avisar(p["texto"], archivo)
        return "Mira la isla", archivo
    if t == "abrir":
        _abrir(p["que"])
    elif t == "modo":
        subprocess.Popen(["aurora-modo", p["que"], *([str(p["minutos"])] if p["minutos"] and p["que"] != "cine" else [])], **NADA)
    elif t == "tema":
        subprocess.Popen(["aurora-tema", p["que"]], **NADA)
    elif t == "volumen":
        subprocess.Popen(["aurora-control", "volumen", str(p["valor"])], **NADA)
    return "Hecho", archivo


def _abrir(que):
    if re.match(r"https?://", que):
        subprocess.Popen(["xdg-open", que], **NADA)
        return
    busca = recetas.simple(que)
    carpetas = [Path(d) / "applications" for d in [os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share")),
                *os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":"), "/var/lib/flatpak/exports/share",
                str(Path.home() / ".local/share/flatpak/exports/share")]]
    mejor = None
    for d in carpetas:
        for f in sorted(d.glob("*.desktop")) if d.is_dir() else []:
            try:
                texto = f.read_text(errors="ignore").split("\n[Desktop Action", 1)[0]
            except OSError:
                continue
            if re.search(r"^(NoDisplay|Hidden)=true", texto, re.M):
                continue
            nombres = [recetas.simple(n) for n in re.findall(r"^Name(?:\[es\])?=(.+)", texto, re.M)]
            nota = 0 if busca in nombres else 1 if any(n.startswith(busca) for n in nombres) else 2 if any(busca in n.split() for n in nombres) else 9
            if nota < 9 and (mejor is None or nota < mejor[0]):
                mejor = (nota, f)
    if mejor:
        subprocess.Popen(["kioclient", "exec", str(mejor[1])] if shutil.which("kioclient") else ["gtk-launch", mejor[1].stem], **NADA)
        return
    c = recetas.carpeta(que, existe=True)
    if not c:
        raise OSError(f"no encuentro «{que}»")
    subprocess.Popen(["xdg-open", str(c)], **NADA)


def de_prueba(auto):
    """El último archivo que valdría para esta automatización, para probarla."""
    c = auto["cuando"]
    if c["tipo"] != "archivo":
        return None
    try:
        fs = sorted((f for f in Path(c["carpeta"]).iterdir() if f.is_file()), key=lambda f: -f.stat().st_mtime)
    except OSError:
        return None
    return next((f for f in fs[:60] if encaja(c, f)), None)


# ------------------------------------------------------------------ vigilar (dentro de la isla)
def arrancar(app, isla):
    from PyQt6.QtCore import QFileSystemWatcher, QObject, QTimer, pyqtSignal

    class Avisa(QObject):       # lo que pasa en otro hilo se cuenta en el de la isla
        texto = pyqtSignal(str, str, str)

    avisa = Avisa(app)
    avisa.texto.connect(lambda t, icono, dato: isla.avisar(t, "", icono, segundos=4.5, dato=dato))
    mira = QFileSystemWatcher(app)
    estado = {"autos": [], "vistos": {}, "usbs": None, "en marcha": False}
    llave = threading.Lock()
    try:
        hechas = json.loads(MARCA.read_text())
    except (OSError, ValueError):
        hechas = {}

    def apuntar(auto):
        def fn(lista):
            for a in lista:
                if a["id"] == auto["id"]:
                    a["veces"], a["ultima"] = a.get("veces", 0) + 1, int(time.time())
            return lista
        recetas.cambiar(fn)

    def lanzar(auto, archivo=None):
        def trabajo():
            with llave:                 # de una en una: dos automatizaciones no se quitan el archivo
                donde = archivo
                iconos = {"imagen": "imagen", "video": "pantalla", "audio": "musica", "comprimido": "caja"}
                clase = auto["cuando"].get("clase")

                def avisar(texto, f):
                    avisa.texto.emit(texto, iconos.get(clase, "documento") if f else "ok", f.parent.name if f else "")
                try:
                    for p in auto["pasos"]:
                        _, donde = paso(p, donde, avisar)
                        if donde and donde != archivo:
                            vistos(donde.parent).add(donde.name)      # lo que mueve una automatización no despierta a otra
                    apuntar(auto)
                except Exception as e:  # noqa: BLE001
                    print("automatizaciones:", auto["nombre"], e)
                    avisa.texto.emit(f"{auto['nombre']}: no se ha podido", "alerta", "")
        threading.Thread(target=trabajo, daemon=True).start()

    def vistos(d):
        d = str(d)
        if d not in estado["vistos"]:
            try:
                estado["vistos"][d] = {f.name for f in Path(d).iterdir()}
            except OSError:
                estado["vistos"][d] = set()
        return estado["vistos"][d]

    def cargar():
        estado["autos"] = [a for a in recetas.leer() if a.get("encendida")]
        carpetas = {a["cuando"]["carpeta"] for a in estado["autos"] if a["cuando"]["tipo"] == "archivo"}
        ahora = set(mira.directories())
        if ahora - carpetas - {str(recetas.CONF.parent)}:
            for d in ahora - carpetas - {str(recetas.CONF.parent)}:
                mira.removePath(d)
                estado["vistos"].pop(d, None)
        for d in carpetas - ahora:
            if Path(d).is_dir():
                vistos(d)
                mira.addPath(d)
        # recién encendida, «al encender el PC» es la próxima vez, no ahora
        if estado["en marcha"]:
            for a in estado["autos"]:
                if a["cuando"]["tipo"] == "inicio" and a["id"] not in hechas:
                    marcar(a, "1")
        # sin nada que hacer a su hora ni con un USB, el reloj ni se mueve
        if any(a["cuando"]["tipo"] in ("hora", "usb") for a in estado["autos"]):
            reloj.start()
        else:
            reloj.stop()

    pendientes = {}             # archivo -> tamaño: se espera a que acabe de llegar

    def cambio(d):
        if d == str(recetas.CONF.parent):
            recargar.start()
            return
        try:
            hay = {f.name for f in Path(d).iterdir()}
        except OSError:
            return
        ya = vistos(d)
        for n in hay - ya:
            if not n.lower().endswith(A_MEDIAS) and not n.startswith("."):
                pendientes[str(Path(d) / n)] = -1
                ya.add(n)
        ya &= hay
        if pendientes:
            espera.start()

    def comprobar():
        for ruta, antes in list(pendientes.items()):
            f = Path(ruta)
            try:
                tam = f.stat().st_size
            except OSError:
                del pendientes[ruta]
                continue
            if tam != antes or tam == 0 and time.time() - f.stat().st_mtime < 10:
                pendientes[ruta] = tam
                continue
            del pendientes[ruta]
            if f.is_file():
                autos = [a for a in estado["autos"] if a["cuando"]["tipo"] == "archivo" and a["cuando"]["carpeta"] == str(f.parent)]

                def buscar(f=f, autos=autos):
                    for a in autos:
                        if encaja(a["cuando"], f):
                            lanzar(a, f)
                            break               # la primera que encaje; así no compiten por el mismo archivo
                if autos:
                    threading.Thread(target=buscar, daemon=True).start()
        if not pendientes:
            espera.stop()

    def cada_rato():
        hoy, ahora = time.strftime("%Y-%m-%d"), time.localtime()
        for a in estado["autos"]:
            c = a["cuando"]
            if c["tipo"] != "hora" or c["dias"] and ahora.tm_wday not in c["dias"] or a.get("dia") == hoy or hechas.get(a["id"]) == hoy:
                continue
            tarde = ahora.tm_hour * 60 + ahora.tm_min - int(c["hora"][:2]) * 60 - int(c["hora"][3:])
            # una copia que se perdió por estar apagado el PC se hace después; un aviso o un modo, ya no
            if 0 <= tarde <= (1440 if any(p["tipo"] == "copia" for p in a["pasos"]) else 5):
                if a.get("creada", 0) > time.time() - tarde * 60:
                    continue                    # se encendió después de su hora: hoy no toca
                marcar(a, hoy)
                lanzar(a)
        try:
            usbs = {d.name for d in USB.iterdir()}
        except OSError:
            usbs = set()
        if estado["usbs"] is not None and usbs - estado["usbs"]:
            for a in estado["autos"]:
                if a["cuando"]["tipo"] == "usb":
                    lanzar(a)
        estado["usbs"] = usbs

    def marcar(a, valor):
        hechas[a["id"]] = valor
        try:
            MARCA.write_text(json.dumps(hechas))
        except OSError:
            pass
        if a["cuando"]["tipo"] == "hora":
            recetas.cambiar(lambda lista: [dict(x, dia=valor) if x["id"] == a["id"] else x for x in lista])

    recargar = QTimer(app, interval=150, singleShot=True, timeout=cargar)
    espera = QTimer(app, interval=700, timeout=comprobar)
    reloj = QTimer(app, interval=5000, timeout=cada_rato)
    recetas.CONF.parent.mkdir(parents=True, exist_ok=True)
    mira.addPath(str(recetas.CONF.parent))
    mira.directoryChanged.connect(cambio)
    cargar()

    def al_empezar():
        for a in estado["autos"]:
            if a["cuando"]["tipo"] == "inicio" and a["id"] not in hechas:
                lanzar(a)
        for a in estado["autos"]:           # la isla puede volver a abrirse: solo una vez por encendido
            if a["cuando"]["tipo"] == "inicio":
                marcar(a, "1")
        estado["en marcha"] = True
    QTimer.singleShot(4000, al_empezar)
