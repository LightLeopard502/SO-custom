#!/usr/bin/env python3
"""Control del PC: Auraxia hace en el ordenador lo que le pides.

Usa la IA local (Qwen 3.5 en Ollama, gratis y sin internet) con «herramientas»: ejecutar un
comando, abrir una app/archivo/web, mirar la pantalla, escribir texto y pulsar teclas.

Seguridad (lo importante):
  - Lo que solo mira, abre o ajusta (volumen, modo oscuro, abrir VS Code...) lo hace al momento.
  - Lo que borra, mueve, instala, usa la contraseña (sudo), apaga, mata programas o envía algo
    fuera del PC SIEMPRE te lo pregunta antes, enseñándote el comando exacto.
  - Lo que se borra va a la papelera (se puede recuperar).
  - Como mucho 15 pasos por petición; la isla avisa mientras actúa y «Parar» lo corta al momento.
"""
import base64
import json
import os
import re
import shutil
import subprocess
import tempfile
import threading
import time
import urllib.request
from pathlib import Path

OLLAMA = os.environ.get("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
if not OLLAMA.startswith("http"):
    OLLAMA = "http://" + OLLAMA
MAX_PASOS = 15

SISTEMA = """Eres Auraxia, la IA del sistema operativo Aurora (Kubuntu 26.04, escritorio KDE Plasma 6 en Wayland).
Tienes el CONTROL DEL PC del usuario: usa las herramientas para hacer lo que te pide, paso a paso, y al final
responde en español de España con una frase corta de lo que has hecho (o de lo que no has podido hacer y por qué).

Reglas:
- Haz exactamente lo que se pide; no hagas cosas de más. Si algo es ambiguo, haz lo más razonable.
- Para abrir apps, archivos, carpetas o webs usa la herramienta «abrir» (no ejecutar).
- Para borrar usa SIEMPRE «gio trash RUTA» (va a la papelera), nunca rm.
- Antes de tocar archivos, míralos (ls, find) para usar las rutas exactas. Usa comillas en rutas con espacios.
- No uses sudo salvo que sea imprescindible. No inventes rutas: compruébalas.
- Si un comando falla, lee el error e inténtalo de otra forma (como mucho 2 veces).
- En «que_hace» describe el resultado en pocas palabras, como «Volumen al 30 %».

Datos útiles del sistema:
- Carpeta personal: {home}. Carpetas: Descargas, Documentos, Imágenes, Vídeos, Música, Escritorio, Proyectos.
- Modo claro/oscuro: aurora-tema claro | oscuro | auto
- Volumen: aurora-control volumen 0-100 · silenciar: aurora-control mudo · brillo: aurora-control brillo 0-100
- Wi-Fi: aurora-control wifi · Bluetooth: aurora-control bluetooth · No molestar: aurora-control no-molestar
- Música: aurora-control musica play|siguiente|anterior
- Fondo de pantalla: aurora-fondo dinamico | clasico
- Aviso en la isla: aurora-isla aviso "Título" "Texto"
- Recordatorio dentro de N minutos: systemd-run --user --on-active=Nm aurora-isla aviso "Recordatorio" "texto"
- VS Code en una carpeta: code RUTA · Terminal: konsole --workdir RUTA
- Modo juego / rendimiento: aurora-rendimiento estado · aurora-juego estado
- Modos: aurora-modo examen [MINUTOS] | cine | concentracion [MINUTOS] | fin · cómo está: aurora-modo estado
- Espacio en disco: df -h /  · Memoria: free -h · Lo que más gasta: ps aux --sort=-%mem | head
Hoy es {fecha}."""

HERRAMIENTAS = [
    {"type": "function", "function": {
        "name": "ejecutar",
        "description": "Ejecuta un comando de bash en el PC y devuelve lo que escribe. Para mirar archivos, cambiar ajustes, etc.",
        "parameters": {"type": "object", "properties": {
            "comando": {"type": "string", "description": "El comando de bash"},
            "que_hace": {"type": "string", "description": "Resultado en pocas palabras, p. ej. 'Volumen al 30 %'"}},
            "required": ["comando", "que_hace"]}}},
    {"type": "function", "function": {
        "name": "abrir",
        "description": "Abre una aplicación (por su nombre, p. ej. 'Spotify', 'Visual Studio Code', 'Dolphin'), un archivo, una carpeta o una web (URL).",
        "parameters": {"type": "object", "properties": {
            "que": {"type": "string", "description": "Nombre de la app, ruta o URL"},
            "que_hace": {"type": "string"}},
            "required": ["que", "que_hace"]}}},
    {"type": "function", "function": {
        "name": "ver_pantalla",
        "description": "Hace una captura de la pantalla y te la enseña, para ver qué hay abierto o qué pone.",
        "parameters": {"type": "object", "properties": {}}}},
    {"type": "function", "function": {
        "name": "escribir_texto",
        "description": "Escribe un texto en la ventana que está activa, donde esté el cursor (como si lo tecleara el usuario).",
        "parameters": {"type": "object", "properties": {
            "texto": {"type": "string"}, "que_hace": {"type": "string"}},
            "required": ["texto", "que_hace"]}}},
    {"type": "function", "function": {
        "name": "pulsar_teclas",
        "description": "Pulsa una combinación de teclas en la ventana activa, p. ej. 'ctrl+s', 'enter', 'ctrl+t', 'alt+tab'.",
        "parameters": {"type": "object", "properties": {
            "teclas": {"type": "string"}, "que_hace": {"type": "string"}},
            "required": ["teclas", "que_hace"]}}},
]

# --- qué necesita permiso -------------------------------------------------------------------
# Programas que cambian o borran cosas, instalan, usan la contraseña, apagan o envían fuera
PELIGROSOS = set("""
    rm rmdir shred unlink dd mkfs fdisk parted wipefs mkswap swapoff
    sudo pkexec su doas passwd chpasswd useradd userdel usermod
    apt apt-get aptitude dpkg snap flatpak pip pip3 pipx npm npx pnpm yarn bun cargo gem
    chmod chown chattr chgrp setfacl kill pkill killall xkill
    shutdown reboot poweroff halt systemctl loginctl crontab at
    mv cp truncate gio trash-put trash-empty find ln install dconf gsettings
    ssh scp rsync sftp ftp nc ncat telnet curl wget mail sendmail
    git docker podman kubectl ufw iptables nft nmcli mount umount sed tee python python3 node perl
""".split())
# programas que ejecutan otro: se mira lo que ejecutan
ENVOLTORIOS = {"env", "nohup", "timeout", "nice", "ionice", "xargs", "time", "systemd-run", "setsid", "watch",
               "bash", "sh", "zsh", "dash", "exec", "command"}
# formas de los peligrosos que solo miran (no necesitan permiso)
SOLO_MIRA = [
    r"^systemctl\s+(--user\s+)?(status|is-active|is-enabled|list-units|list-timers|show)\b",
    r"^(apt|apt-cache)\s+(list|show|search|policy)\b", r"^dpkg\s+(-l|-s|-L|--list|--status)\b",
    r"^flatpak\s+(list|info|search|run)\b", r"^snap\s+(list|info|find)\b",
    r"^pip3?\s+(list|show|freeze)\b", r"^npm\s+(ls|list|view|outdated|run|start|test)\b",
    r"^git\s+(status|log|diff|show|branch(\s+-[avr]+)?$|remote\s+-v|rev-parse|config\s+--get)",
    r"^docker\s+(ps|images|logs|inspect|stats\s+--no-stream|version|info|compose\s+(ps|logs))\b",
    r"^nmcli\s+(device(\s+status)?|connection\s+show|general|radio)\s*$",
    r"^find\s+(?!.*\s-(delete|exec|execdir|ok|okdir|fprint|fprintf|fls)\b)",
    r"^sed\s+(?!(.*\s)?(--in-place|-[a-zA-Z]*i))",r"^cp\s+(-n|--no-clobber|--update=none)\b",
    r"^curl\s+(-[sSIfL]+\s+)*(https?://(localhost|127\.0\.0\.1)|wttr\.in)\S*\s*$",
    r"^loginctl\s+(list|show|session-status)", r"^gio\s+(info|list|mime)\b",
    r"^(python3?|node)\s+(-V|--version)\s*$",
    r"^systemd-run\s+--user\s+(--on-active=\S+\s+)+(aurora-isla\s+aviso|notify-send)\s",
]


def _palabras(trozo):
    import shlex
    try:
        return shlex.split(trozo)
    except ValueError:
        return trozo.split()


def _programa_peligroso(trozo):
    t = trozo.strip()
    if not t or any(re.match(p, t) for p in SOLO_MIRA):
        return False
    pal = _palabras(t)
    while pal and re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", pal[0]):      # VAR=valor delante
        pal = pal[1:]
    if not pal:
        return False
    prog = os.path.basename(pal[0])
    if prog in ENVOLTORIOS:
        # bash -c "..." / xargs rm / timeout 5 algo...: lo que se ejecuta dentro
        resto = [p for p in pal[1:] if not p.startswith("-") and not re.match(r"^\d+[smh]?$", p)]
        if prog in ("bash", "sh", "zsh", "dash") and "-c" in pal:
            dentro = pal[pal.index("-c") + 1] if pal.index("-c") + 1 < len(pal) else ""
            return necesita_permiso(dentro)
        return bool(resto) and _programa_peligroso(" ".join(resto)) or prog in ("xargs", "systemd-run", "watch")
    return prog in PELIGROSOS or prog.startswith("mkfs")


def necesita_permiso(comando):
    """True si el comando puede borrar, cambiar cosas importantes, instalar, usar sudo o enviar fuera."""
    c = comando.strip()
    if re.search(r"\|\s*(ba|z|da)?sh\b|\beval\b|(^|[;&|]\s*)(source|\.)\s", c):
        return True
    if re.search(r"[`]|\$\(", c):          # comandos dentro de comandos: mejor preguntar
        return True
    # redirigir a un archivo (salvo /dev/null) puede machacarlo
    if re.search(r">\s*(?!/dev/null|&\d)[^\s>]", re.sub(r"\d?>&\d", "", c)):
        return True
    return any(_programa_peligroso(t) for t in re.split(r"\s*(?:&&|\|\||;|\||&)\s*", c))


# --- herramientas -----------------------------------------------------------------------------
def _apps():
    dirs = [Path.home() / ".local/share/applications", Path("/usr/local/share/applications"),
            Path("/usr/share/applications"), Path("/var/lib/flatpak/exports/share/applications"),
            Path.home() / ".local/share/flatpak/exports/share/applications"]
    vistos = {}
    for d in dirs:
        for f in sorted(d.glob("*.desktop")) if d.is_dir() else []:
            if f.name in vistos:
                continue
            try:
                txt = f.read_text(errors="ignore")
            except OSError:
                continue
            if re.search(r"^NoDisplay=true", txt, re.M) or "[Desktop Entry]" not in txt:
                continue
            nombres = re.findall(r"^(?:Name|Name\[es\]|GenericName|GenericName\[es\]|Keywords|Keywords\[es\])=(.*)$", txt, re.M)
            vistos[f.name] = (f, " ".join(nombres).lower())
    return vistos


def _quitar_acentos(t):
    import unicodedata
    return "".join(c for c in unicodedata.normalize("NFD", t.lower()) if unicodedata.category(c) != "Mn")


def buscar_app(que):
    """El .desktop de la app que mejor encaja con el nombre (o None si no hay ninguna)."""
    buscado = _quitar_acentos(que)
    mejor, nota = None, 0
    for nombre, (f, texto) in _apps().items():
        texto = _quitar_acentos(texto)
        n = 0
        if buscado in texto.split("  ")[0] or buscado == texto.split(" ")[0]:
            n = 3
        elif buscado in texto or buscado in nombre.lower():
            n = 2
        elif all(p in texto for p in buscado.split()):
            n = 1
        if n > nota:
            mejor, nota = f, n
    return mejor


def abrir(que):
    que = que.strip().strip('"\'')
    ruta = Path(os.path.expanduser(que))
    if re.match(r"^[a-z]+://", que) or re.match(r"^www\.", que):
        url = que if "://" in que else "https://" + que
        subprocess.Popen(["xdg-open", url], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return f"Abierta la web {url}"
    if ruta.exists():
        subprocess.Popen(["xdg-open", str(ruta)], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return f"Abierto {ruta}"
    mejor = buscar_app(que)
    if not mejor:
        return f"No encuentro ninguna app que se llame «{que}»."
    lanzador = shutil.which("kioclient") or shutil.which("kioclient6")
    orden = [lanzador, "exec", str(mejor)] if lanzador else ["gio", "launch", str(mejor)]
    subprocess.Popen(orden, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return f"Abierta la app {mejor.stem}"


def ejecutar(comando, parar):
    """Ejecuta el comando; si tarda más de 25 s, lo deja funcionando aparte."""
    p = subprocess.Popen(["bash", "-lc", comando], cwd=str(Path.home()), stdout=subprocess.PIPE,
                         stderr=subprocess.STDOUT, start_new_session=True, text=True)
    fin = time.time() + 25
    while p.poll() is None and time.time() < fin:
        if parar.is_set():
            p.kill()
            return "(Parado por el usuario)"
        time.sleep(0.1)
    if p.poll() is None:
        return "(Sigue funcionando en segundo plano)"
    salida = p.stdout.read() if p.stdout else ""
    if len(salida) > 4000:
        salida = salida[:1800] + "\n[...]\n" + salida[-1800:]
    return f"(código de salida {p.returncode})\n{salida}".strip()


def ver_pantalla():
    tmp = Path(tempfile.mkdtemp(prefix="auraxia-pantalla-"))
    ruta = tmp / "p.png"
    try:
        subprocess.run(["spectacle", "-b", "-n", "-f", "-o", str(ruta)], capture_output=True, timeout=15)
        for _ in range(30):
            if ruta.exists() and ruta.stat().st_size:
                break
            time.sleep(0.05)
        from PyQt6.QtGui import QImage
        from PyQt6.QtCore import Qt
        img = QImage(str(ruta))
        if img.isNull():
            return None
        if img.width() > 1600:
            img = img.scaledToWidth(1600, Qt.TransformationMode.SmoothTransformation)
        img.save(str(tmp / "p.jpg"), "JPG", 85)
        return base64.b64encode((tmp / "p.jpg").read_bytes()).decode()
    except Exception:
        return None
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def _escribir():
    import importlib.util
    for d in (Path("/usr/local/share/aurora/dictado"), Path(__file__).resolve().parent.parent / "dictado"):
        f = d / "escribir.py"
        if f.exists():
            spec = importlib.util.spec_from_file_location("escribir", f)
            m = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(m)
            return m
    return None


# --- el bucle -------------------------------------------------------------------------------
class Agente:
    """Habla con la IA local y ejecuta lo que pide. Todo lo que pasa se cuenta con «avisar(evento)»:
        {"tipo": "paso", "id": n, "texto": ..., "detalle": ..., "estado": "hecho"|"marcha"|"error"|"no"}
        {"tipo": "permiso", "id": n, "titulo": ..., "detalle": ..., "comando": ...}   → responder(id, bool)
        {"tipo": "texto", "texto": ...}      respuesta final
        {"tipo": "fin"}
    """

    def __init__(self, modelo, avisar, voz=False):
        # voz=True (órdenes por voz): además se pregunta antes de pulsar Intro, que suele ENVIAR
        # (un WhatsApp, un correo...), porque no estás mirando lo que se ha escrito
        self.voz = voz
        self.modelo = modelo
        self.avisar = avisar
        self.parar = threading.Event()
        self._respuestas = {}
        self._esperas = {}
        self.mensajes = []

    def responder(self, ident, si):
        self._respuestas[ident] = si
        ev = self._esperas.get(ident)
        if ev:
            ev.set()

    def _pedir_permiso(self, ident, titulo, detalle, comando):
        ev = threading.Event()
        self._esperas[ident] = ev
        self.avisar({"tipo": "permiso", "id": ident, "titulo": titulo, "detalle": detalle, "comando": comando})
        while not ev.wait(0.2):
            if self.parar.is_set():
                return False
        return bool(self._respuestas.get(ident))

    def _llamar(self):
        cuerpo = {"model": self.modelo, "messages": self.mensajes, "tools": HERRAMIENTAS, "stream": False,
                  "think": False, "options": {"num_ctx": 16384, "temperature": 0.2}}
        req = urllib.request.Request(OLLAMA + "/api/chat", data=json.dumps(cuerpo).encode(),
                                     headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=300) as r:
            d = json.load(r)
        if d.get("error"):
            raise RuntimeError(d["error"])
        return d.get("message", {})

    def hacer(self, peticion, historial=None):
        self.parar.clear()
        hoy = time.strftime("%A %d/%m/%Y %H:%M")
        self.mensajes = [{"role": "system", "content": SISTEMA.format(home=Path.home(), fecha=hoy)}]
        for m in (historial or [])[-6:]:
            self.mensajes.append({"role": m["role"], "content": m["content"]})
        self.mensajes.append({"role": "user", "content": peticion})
        n = 0
        try:
            for _ in range(MAX_PASOS):
                if self.parar.is_set():
                    break
                msg = self._llamar()
                llamadas = msg.get("tool_calls") or []
                self.mensajes.append({"role": "assistant", "content": msg.get("content", ""),
                                      **({"tool_calls": llamadas} if llamadas else {})})
                if not llamadas:
                    texto = re.sub(r"<think>.*?</think>", "", msg.get("content", ""), flags=re.S).strip()
                    self.avisar({"tipo": "texto", "texto": texto or "Hecho."})
                    break
                for ll in llamadas:
                    if self.parar.is_set():
                        break
                    n += 1
                    f = ll.get("function", {})
                    nombre, args = f.get("name", ""), f.get("arguments") or {}
                    if isinstance(args, str):
                        try:
                            args = json.loads(args)
                        except ValueError:
                            args = {}
                    try:
                        resultado = self._herramienta(n, nombre, args)
                    except Exception as e:          # p. ej. falta un programa: se le cuenta a la IA
                        self.avisar({"tipo": "paso", "id": n, "texto": args.get("que_hace") or nombre,
                                     "detalle": str(e)[:60], "estado": "error"})
                        resultado = f"Error: {e}"
                    if isinstance(resultado, tuple):          # ver_pantalla: texto + imagen
                        texto, imagen = resultado
                        self.mensajes.append({"role": "tool", "content": texto, "tool_name": nombre})
                        if imagen:
                            self.mensajes.append({"role": "user", "content": "Esta es la pantalla ahora:",
                                                  "images": [imagen]})
                    else:
                        self.mensajes.append({"role": "tool", "content": resultado, "tool_name": nombre})
            else:
                self.avisar({"tipo": "texto", "texto": "He llegado al límite de pasos. Dime si sigo."})
        except (urllib.error.URLError, ConnectionError):
            self.avisar({"tipo": "texto", "texto": "La IA local (Ollama) no está en marcha. Ábrela con:\n\n"
                         "```\nsudo systemctl start ollama\n```"})
        except urllib.error.HTTPError as e:
            self.avisar({"tipo": "texto", "texto": (f"No tienes descargado el modelo **{self.modelo}**. En una terminal:\n\n"
                                                    f"```\nollama pull {self.modelo}\n```") if e.code == 404
                         else f"La IA local ha respondido con un error ({e.code})."})
        except Exception as e:
            self.avisar({"tipo": "texto", "texto": f"Algo ha fallado: {e}"})
        if self.parar.is_set():
            self.avisar({"tipo": "texto", "texto": "Parado. No he hecho nada más."})
        self.avisar({"tipo": "fin"})

    def _herramienta(self, n, nombre, args):
        que_hace = (args.get("que_hace") or "").strip()
        if nombre == "ejecutar":
            cmd = (args.get("comando") or "").strip()
            if not cmd:
                return "Falta el comando."
            if necesita_permiso(cmd):
                self.avisar({"tipo": "paso", "id": n, "texto": "Esperando tu permiso…", "detalle": cmd, "estado": "marcha"})
                if not self._pedir_permiso(n, que_hace or "¿Hago esto?", "", cmd):
                    self.avisar({"tipo": "paso", "id": n, "texto": f"No hecho: {que_hace or cmd}", "detalle": cmd, "estado": "no"})
                    return "El usuario NO ha dado permiso. No lo hagas; pregúntale qué prefiere o termina."
            self.avisar({"tipo": "paso", "id": n, "texto": que_hace or "Ejecutando…", "detalle": cmd, "estado": "marcha"})
            salida = ejecutar(cmd, self.parar)
            ok = salida.startswith("(código de salida 0)") or salida.startswith("(Sigue")
            self.avisar({"tipo": "paso", "id": n, "texto": que_hace or cmd, "detalle": cmd, "estado": "hecho" if ok else "error"})
            return salida
        if nombre == "abrir":
            que = args.get("que", "")
            self.avisar({"tipo": "paso", "id": n, "texto": que_hace or f"Abriendo {que}", "detalle": f"abrir {que}", "estado": "marcha"})
            r = abrir(que)
            self.avisar({"tipo": "paso", "id": n, "texto": que_hace or r, "detalle": f"abrir {que}",
                         "estado": "error" if r.startswith("No ") else "hecho"})
            return r
        if nombre == "ver_pantalla":
            self.avisar({"tipo": "paso", "id": n, "texto": "Mirando la pantalla", "detalle": "captura", "estado": "marcha"})
            img = ver_pantalla()
            self.avisar({"tipo": "paso", "id": n, "texto": "He mirado la pantalla" if img else "No he podido ver la pantalla",
                         "detalle": "captura", "estado": "hecho" if img else "error"})
            return ("Captura hecha." if img else "No se pudo hacer la captura.", img)
        if nombre in ("escribir_texto", "pulsar_teclas"):
            esc = _escribir()
            if nombre == "escribir_texto":
                texto = args.get("texto", "")
                self.avisar({"tipo": "paso", "id": n, "texto": que_hace or "Escribiendo", "detalle": texto[:60], "estado": "marcha"})
                ok = bool(esc and esc.escribir(texto))
            else:
                teclas = args.get("teclas", "")
                if self.voz and re.search(r"(^|\+)(enter|return|intro)$", teclas.strip().lower()):
                    if not self._pedir_permiso(n, que_hace or "¿Lo envío?", "", f"pulsar {teclas}"):
                        self.avisar({"tipo": "paso", "id": n, "texto": "No enviado", "detalle": teclas, "estado": "no"})
                        return "El usuario NO ha dado permiso para enviarlo. No lo envíes y termina."
                self.avisar({"tipo": "paso", "id": n, "texto": que_hace or f"Pulsando {teclas}", "detalle": teclas, "estado": "marcha"})
                ok = bool(esc and esc.pulsar(teclas))
            self.avisar({"tipo": "paso", "id": n, "texto": que_hace or nombre, "detalle": "", "estado": "hecho" if ok else "error"})
            return "Hecho." if ok else "No se ha podido (falta el teclado virtual)."
        return f"No conozco la herramienta {nombre}."
