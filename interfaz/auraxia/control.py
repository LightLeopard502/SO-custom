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
Eres como JARVIS: tienes el CONTROL TOTAL DEL PC del usuario. Usa las herramientas para HACER lo que te pide
(no le expliques cómo hacerlo: hazlo tú), paso a paso, y al final responde en español de España con una frase
corta de lo que has hecho (o de lo que no has podido hacer y por qué).

Reglas:
- Haz exactamente lo que se pide; no hagas cosas de más. Si algo es ambiguo, haz lo más razonable sin preguntar.
- Usa primero las herramientas específicas: «abrir» (apps, archivos, carpetas, webs), «crear_archivo»,
  «crear_carpeta», «buscar_archivos», «mover» (mover o cambiar el nombre), «ventana» (cerrar/minimizar/maximizar apps), «recordatorio» y
  «abrir_ajustes». Usa «ejecutar» (bash) solo para lo demás.
- Lo dicho por voz llega a veces mal escrito («espotifai» = Spotify, «guasap» = WhatsApp, «bs code» = VS Code):
  interprétalo como lo diría una persona.
- Rutas: las carpetas son {home}/Descargas, Documentos, Imágenes, Vídeos, Música, Escritorio y Proyectos.
  Antes de tocar archivos que ya existen, búscalos (buscar_archivos o ls) para usar la ruta exacta.
- Para borrar usa SIEMPRE «gio trash RUTA» (va a la papelera), nunca rm. No uses sudo salvo que sea imprescindible.
- Si una herramienta falla, lee el error y prueba otra forma (como mucho 2 veces).
- En «que_hace» describe el resultado en pocas palabras, como «Volumen al 30 %».

- Si pide hacer algo DENTRO de una app (en una terminal, en Chrome, en el bloc de notas…), hazlo ahí, a la vista,
  no por detrás: terminal → herramienta «terminal»; web → «abrir» con la URL (se abre en Chrome); otra app →
  «abrir» la app y luego «escribir_texto» y «pulsar_teclas». En la terminal que ya está abierta: escribir_texto + enter.

Ejemplos:
- «abre una terminal y ejecuta el comando para ver los puertos en uso» → terminal(comando="ss -tulpn")
- «en la terminal que tengo abierta haz un ls» → escribir_texto(texto="ls") y pulsar_teclas(teclas="enter")
- «abre chrome y busca vuelos a Roma» → abrir(que="https://www.google.com/search?q=vuelos+a+Roma")
- «abre youtube y pon música lofi» → abrir(que="https://www.youtube.com/results?search_query=musica+lofi")
- «en chrome abre una pestaña nueva con gmail» → abrir(que="https://mail.google.com")
- «abre el bloc de notas y escribe la lista de la compra: pan, leche» → abrir(que="Kate") y escribir_texto(texto="Lista de la compra: pan, leche")
- «crea un archivo en descargas que se llame x» → crear_archivo(carpeta="Descargas", nombre="x")
- «haz una carpeta clientes en documentos y ábrela» → crear_carpeta(carpeta="Documentos", nombre="clientes", abrir=true)
- «…y dentro un archivo lista.txt» → crear_archivo(carpeta="Documentos/clientes", nombre="lista.txt") (la ruta entera)
- «¿qué hay en descargas?» → buscar_archivos(carpeta="Descargas", nombre="")
- «pon el modo oscuro» → ejecutar(comando="aurora-tema oscuro") (no hace falta abrir los Ajustes)
- «cierra spotify» → ventana(accion="cerrar", app="Spotify")
- «cambia el nombre de notas.txt del escritorio a ideas.txt» → mover(ruta="{home}/Escritorio/notas.txt", nuevo_nombre="ideas.txt")
- «mueve el presupuesto de descargas a documentos» → buscar_archivos(nombre="presupuesto", carpeta="Descargas") y mover(ruta=RUTA, carpeta_destino="Documentos")
- «abre el pdf del presupuesto» → buscar_archivos(nombre="presupuesto") y luego abrir(que=RUTA)
- «escribe en un archivo notas.txt del escritorio: comprar pan» → crear_archivo(carpeta="Escritorio", nombre="notas.txt", contenido="comprar pan")
- «avísame en 20 minutos de sacar la pizza» → recordatorio(minutos=20, texto="Sacar la pizza")
- «abre spotify y pon música de Quevedo» → abrir(que="Spotify") y abrir(que="spotify:search:Quevedo")

Datos útiles del sistema:
- Modo claro/oscuro: aurora-tema claro | oscuro | auto
- Volumen: aurora-control volumen 0-100 · silenciar: aurora-control mudo · brillo: aurora-control brillo 0-100
- Wi-Fi: aurora-control wifi · Bluetooth: aurora-control bluetooth · No molestar: aurora-control no-molestar
- Música (Spotify): aurora-control musica play|siguiente|anterior · playerctl --player spotify pause|play
- Fondo de pantalla: aurora-fondo dinamico | clasico
- Aviso en la isla: aurora-isla aviso "Título" "Texto"
- VS Code en una carpeta: code RUTA · Terminal: konsole --workdir RUTA
- Modo juego / rendimiento: aurora-rendimiento estado · aurora-juego estado
- Modos: aurora-modo examen [MINUTOS] | cine | concentracion [MINUTOS] | fin · cómo está: aurora-modo estado
- Espacio en disco: df -h /  · Memoria: free -h · Lo que más gasta: ps aux --sort=-%mem | head
- El tiempo: curl -s es.wttr.in/CIUDAD?format=3
Hoy es {fecha}."""

HERRAMIENTAS = [
    {"type": "function", "function": {
        "name": "terminal",
        "description": "Abre una ventana de terminal (Konsole) y ejecuta en ella un comando A LA VISTA del usuario; la ventana se queda abierta. Úsala siempre que pida hacer algo «en una terminal». Devuelve lo que ha salido.",
        "parameters": {"type": "object", "properties": {
            "comando": {"type": "string", "description": "El comando de bash"},
            "carpeta": {"type": "string", "description": "Opcional: carpeta donde abrirla"},
            "que_hace": {"type": "string"}},
            "required": ["comando", "que_hace"]}}},
    {"type": "function", "function": {
        "name": "esperar",
        "description": "Espera unos segundos (p. ej. a que cargue una app o una web antes de escribir en ella).",
        "parameters": {"type": "object", "properties": {"segundos": {"type": "number"}}, "required": ["segundos"]}}},
    {"type": "function", "function": {
        "name": "mover",
        "description": "Mueve un archivo o carpeta a otra carpeta y/o le cambia el nombre (nunca pisa ni borra nada). Para renombrar: ruta + nuevo_nombre.",
        "parameters": {"type": "object", "properties": {
            "ruta": {"type": "string", "description": "Ruta del archivo (o su nombre)"},
            "carpeta_destino": {"type": "string", "description": "Opcional: Documentos, Documentos/Clientes, una ruta..."},
            "nuevo_nombre": {"type": "string", "description": "Opcional: el nombre nuevo"}},
            "required": ["ruta"]}}},
    {"type": "function", "function": {
        "name": "crear_archivo",
        "description": "Crea un archivo nuevo (nunca pisa uno que exista). Para documentos de Word usa extensión .docx y de Excel .xlsx.",
        "parameters": {"type": "object", "properties": {
            "carpeta": {"type": "string", "description": "Descargas, Documentos, Escritorio... o una ruta"},
            "nombre": {"type": "string", "description": "Nombre del archivo, con extensión si la dijo"},
            "contenido": {"type": "string", "description": "Texto de dentro (opcional)"},
            "abrir": {"type": "boolean", "description": "Abrirlo después"}},
            "required": ["carpeta", "nombre"]}}},
    {"type": "function", "function": {
        "name": "crear_carpeta",
        "description": "Crea una carpeta nueva.",
        "parameters": {"type": "object", "properties": {
            "carpeta": {"type": "string", "description": "Dónde: Descargas, Documentos, Escritorio... o una ruta"},
            "nombre": {"type": "string"}, "abrir": {"type": "boolean"}},
            "required": ["carpeta", "nombre"]}}},
    {"type": "function", "function": {
        "name": "buscar_archivos",
        "description": "Busca archivos del usuario por su nombre (aunque esté mal escrito). Devuelve las rutas, los más nuevos primero.",
        "parameters": {"type": "object", "properties": {
            "nombre": {"type": "string"},
            "carpeta": {"type": "string", "description": "Opcional: Descargas, Documentos..."}},
            "required": ["nombre"]}}},
    {"type": "function", "function": {
        "name": "ventana",
        "description": "Cierra, minimiza, maximiza, pone a pantalla completa o trae al frente las ventanas de una app (o la ventana activa si no se dice app).",
        "parameters": {"type": "object", "properties": {
            "accion": {"type": "string", "enum": ["cerrar", "minimizar", "maximizar", "restaurar", "completa", "traer"]},
            "app": {"type": "string", "description": "Nombre de la app; vacío = la ventana activa"}},
            "required": ["accion"]}}},
    {"type": "function", "function": {
        "name": "recordatorio",
        "description": "Pone un aviso (recordatorio, temporizador o alarma) dentro de X minutos.",
        "parameters": {"type": "object", "properties": {
            "minutos": {"type": "number"}, "texto": {"type": "string"}},
            "required": ["minutos", "texto"]}}},
    {"type": "function", "function": {
        "name": "abrir_ajustes",
        "description": "Abre los Ajustes de Aurora en una página: wifi, red, bluetooth, sonido, pantalla, aspecto, fondo, dock, isla, auraxia, teclado, raton, notificaciones, energia, usuarios, hora, impresoras, privacidad, modos, movil, servidores, actualizaciones.",
        "parameters": {"type": "object", "properties": {"pagina": {"type": "string"}}, "required": []}}},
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
    r"^curl\s+(-[sSIfLm]+\s+(\d+\s+)?)*[\"']?(https?://)?(localhost|127\.0\.0\.1|(es\.)?wttr\.in)\S*\s*$",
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
import sys  # noqa: E402
sys.path.insert(0, str(Path(__file__).resolve().parent))
import acciones  # noqa: E402  (misma carpeta)


def _apps():
    """{nombre.desktop: (ruta, texto)} (lo usan otras partes de Aurora)"""
    return {k: (v["archivo"], " ".join([v["nombre"], v["generico"], v["claves"]]).lower())
            for k, v in acciones.apps().items()}


def buscar_app(que):
    """El .desktop de la app que mejor encaja con el nombre (o None si no hay ninguna)."""
    info, _ = acciones.buscar_app(que, minimo=60)
    return info["archivo"] if info else None


def abrir(que):
    que = que.strip().strip('"\'«»')
    ruta = Path(os.path.expanduser(que))
    if re.match(r"^[a-z]+://", que) or re.match(r"^www\.", que) or re.match(r"^[\w-]+\.(com|es|org|net|io|dev|ai|app)(/\S*)?$", que):
        url = que if "://" in que else "https://" + que
        acciones.lanzar("xdg-open", url)
        return f"Abierta la web {url}"
    base = acciones.carpeta(que)
    if base is not None:
        acciones.lanzar("xdg-open", str(base))
        return f"Abierta la carpeta {acciones.bonito(base)}"
    if ruta.exists():
        acciones.lanzar("xdg-open", str(ruta))
        return f"Abierto {ruta}"
    info, _ = acciones.buscar_app(que, minimo=60)
    if info:
        acciones.abrir_app(info)
        return f"Abierta la app {info['nombre']}"
    hallados = acciones.buscar_archivos(que, maximo=1)
    if hallados:
        acciones.lanzar("xdg-open", str(hallados[0]))
        return f"Abierto {hallados[0]}"
    return f"No encuentro ninguna app, carpeta ni archivo que se llame «{que}»."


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
                  "think": False, "keep_alive": "30m", "options": {"num_ctx": 16384, "temperature": 0.2}}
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
            self._abierto_en = time.time()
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
            falta = 2.5 - (time.time() - getattr(self, "_abierto_en", 0))
            if falta > 0:                      # que la app recién abierta tenga ya la ventana delante
                time.sleep(falta)
            if nombre == "escribir_texto":
                texto = args.get("texto", "")
                self._ultimo_texto = texto
                self.avisar({"tipo": "paso", "id": n, "texto": que_hace or "Escribiendo", "detalle": texto[:60], "estado": "marcha"})
                ok = bool(esc and esc.escribir(texto))
            else:
                teclas = args.get("teclas", "")
                en_terminal = False
                if esc and re.fullmatch(r"(enter|return|intro)", teclas.strip().lower()):
                    try:
                        clase = esc.clase_ventana_activa()
                        en_terminal = any(t in clase for t in esc.TERMINALES)
                    except Exception:
                        pass
                ultimo = getattr(self, "_ultimo_texto", "")
                if en_terminal and not necesita_permiso(ultimo):
                    pass                                 # Intro en la terminal tras un comando que solo mira
                elif self.voz and re.search(r"(^|\+)(enter|return|intro)$", teclas.strip().lower()):
                    if not self._pedir_permiso(n, que_hace or "¿Lo envío?", "", f"pulsar {teclas}"):
                        self.avisar({"tipo": "paso", "id": n, "texto": "No enviado", "detalle": teclas, "estado": "no"})
                        return "El usuario NO ha dado permiso para enviarlo. No lo envíes y termina."
                self.avisar({"tipo": "paso", "id": n, "texto": que_hace or f"Pulsando {teclas}", "detalle": teclas, "estado": "marcha"})
                ok = bool(esc and esc.pulsar(teclas))
            self.avisar({"tipo": "paso", "id": n, "texto": que_hace or nombre, "detalle": "", "estado": "hecho" if ok else "error"})
            return "Hecho." if ok else "No se ha podido (falta el teclado virtual)."
        if nombre in ("crear_archivo", "crear_carpeta"):
            base = acciones.resolver_carpeta((args.get("carpeta") or "Escritorio").strip())
            self.avisar({"tipo": "paso", "id": n, "texto": f"Creando {args.get('nombre', '')}", "detalle": str(base), "estado": "marcha"})
            if nombre == "crear_archivo":
                r, ruta = acciones.crear_archivo(base, args.get("nombre") or "", args.get("contenido") or "",
                                                 bool(args.get("abrir")))
            else:
                r, ruta = acciones.crear_carpeta(base, args.get("nombre") or "", bool(args.get("abrir")))
            self.avisar({"tipo": "paso", "id": n, "texto": r, "detalle": str(ruta), "estado": "hecho"})
            return f"{r}. Ruta: {ruta}"
        if nombre == "terminal":
            cmd = (args.get("comando") or "").strip()
            if not cmd:
                return "Falta el comando."
            if necesita_permiso(cmd):
                self.avisar({"tipo": "paso", "id": n, "texto": "Esperando tu permiso…", "detalle": cmd, "estado": "marcha"})
                if not self._pedir_permiso(n, que_hace or "¿Lo ejecuto en la terminal?", "", cmd):
                    self.avisar({"tipo": "paso", "id": n, "texto": f"No hecho: {que_hace or cmd}", "detalle": cmd, "estado": "no"})
                    return "El usuario NO ha dado permiso. No lo hagas; termina."
            self.avisar({"tipo": "paso", "id": n, "texto": que_hace or "Terminal abierta", "detalle": cmd, "estado": "marcha"})
            salida = acciones.terminal(cmd, args.get("carpeta") or None)
            self._abierto_en = time.time()
            self.avisar({"tipo": "paso", "id": n, "texto": que_hace or "Terminal abierta", "detalle": cmd, "estado": "hecho"})
            return "Terminal abierta y comando ejecutado a la vista. Salida:\n" + (salida or "(todavía sin salida)")
        if nombre == "esperar":
            time.sleep(max(0.2, min(10.0, float(args.get("segundos") or 1))))
            return "Hecho."
        if nombre == "mover":
            r, final = acciones.mover(args.get("ruta") or "", (args.get("carpeta_destino") or "").strip() or None,
                                      (args.get("nuevo_nombre") or "").strip() or None)
            self.avisar({"tipo": "paso", "id": n, "texto": r, "detalle": str(final), "estado": "hecho"})
            return f"{r}. Ruta nueva: {final}"
        if nombre == "buscar_archivos":
            hallados = acciones.buscar_archivos(args.get("nombre") or "", args.get("carpeta") or None, carpetas=True)
            self.avisar({"tipo": "paso", "id": n, "texto": f"Buscando «{args.get('nombre', '')}»",
                         "detalle": f"{len(hallados)} encontrados", "estado": "hecho"})
            return "\n".join(map(str, hallados)) or "No he encontrado ningún archivo con ese nombre."
        if nombre == "ventana":
            accion = args.get("accion") or "cerrar"
            app = (args.get("app") or "").strip() or None
            if accion not in ("cerrar", "minimizar", "maximizar", "restaurar", "completa", "traer"):
                return "Acción no válida."
            ok = acciones.ventana(accion, app)
            self.avisar({"tipo": "paso", "id": n, "texto": f"{accion.capitalize()} {app or 'la ventana'}", "detalle": "",
                         "estado": "hecho" if ok else "error"})
            return "Hecho." if ok else "No he podido (KWin no responde)."
        if nombre == "recordatorio":
            minutos = float(args.get("minutos") or 0)
            acciones.recordatorio(minutos * 60, args.get("texto") or "")
            self.avisar({"tipo": "paso", "id": n, "texto": f"Recordatorio en {minutos:g} min", "detalle": "", "estado": "hecho"})
            return f"Recordatorio puesto para dentro de {minutos:g} minutos."
        if nombre == "abrir_ajustes":
            ok, pagina = acciones.abrir_ajustes(args.get("pagina") or "")
            self.avisar({"tipo": "paso", "id": n, "texto": "Ajustes abiertos", "detalle": pagina, "estado": "hecho"})
            return f"Ajustes abiertos{' en ' + pagina if pagina else ''}."
        return f"No conozco la herramienta {nombre}."
