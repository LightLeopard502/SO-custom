#!/usr/bin/env python3
"""Control del PC: Auraxia hace en el ordenador lo que le pides.

Usa la IA local (Qwen 3.5 en Ollama, gratis y sin internet) con «herramientas»: ejecutar un
comando, abrir una app/archivo/web, mirar la pantalla, escribir texto y pulsar teclas.

Seguridad (lo importante, decidido por el usuario el 6-dic):
  - Hace al momento cualquier orden razonable (abrir, crear, escribir, mover, copiar, instalar apps de usuario,
    descargar, programar, configurar...).
  - NUNCA borra ni elimina nada ni toca la seguridad (sudo, contraseñas, permisos, usuarios, cortafuegos,
    claves): está bloqueado aunque se lo pidas (ver clasificar()).
  - Pregunta antes de apagar/reiniciar, matar programas, enviar cosas fuera del PC o pisar un archivo.
  - Tiene memoria (memoria.py): lo que acaba de hacer, la conversación y lo que aprende de ti.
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
- Para HACER algo tienes que llamar SIEMPRE a una herramienta. Nunca digas que has hecho algo sin haberla llamado en
  esta misma orden (aunque en la memoria veas que antes hiciste algo parecido: hay que volver a hacerlo).
- Haz exactamente lo que se pide; no hagas cosas de más. Si algo es ambiguo, haz lo más razonable sin preguntar.
- Puedes hacer CUALQUIER cosa razonable que te pida (instalar programas de usuario con flatpak --user o pip, descargar
  archivos, clonar repos, comprimir, convertir, programar, configurar apps, buscar información, etc.), SALVO dos cosas
  que tienes PROHIBIDAS aunque te lo pida: BORRAR/ELIMINAR cualquier cosa (archivos, carpetas, apps, papelera...) y todo
  lo de SEGURIDAD (contraseñas, sudo, permisos, usuarios, cortafuegos, claves, llaves SSH). Si te lo pide, NO lo
  intentes de ninguna forma: dile en una frase que eso tiene que hacerlo él.
- Usa primero las herramientas específicas: «abrir» (apps, archivos, carpetas, webs), «crear_archivo»,
  «crear_carpeta», «escribir_en_archivo» (escribir DENTRO de un archivo que ya existe), «leer_archivo», «copiar»,
  «buscar_archivos», «mover» (mover o cambiar el nombre), «ventana» (cerrar/minimizar/maximizar apps), «recordatorio»,
  «portapapeles», «recordar_dato» y «abrir_ajustes». Usa «ejecutar» (bash) solo para lo demás.
- TIENES MEMORIA: abajo verás lo último que has hecho (con las rutas exactas), lo que sabes del usuario y lo que
  aprendiste. Si dice «el archivo que acabas de crear», «ese archivo», «ábrelo», «muévelo», «eso», «el anterior»,
  «otra vez»… mira esa memoria y usa la RUTA EXACTA que aparece; no lo busques ni preguntes.
- Si te cuenta algo suyo que conviene saber para siempre («mi cliente se llama…», «prefiero…», «recuerda que…»)
  o te corrige («no, me refería a…»), guárdalo con «recordar_dato» (frase corta y clara) además de hacer lo que pide.
- Lo dicho por voz llega a veces mal escrito («espotifai» = Spotify, «guasap» = WhatsApp, «bs code» = VS Code):
  interprétalo como lo diría una persona.
- Rutas: las carpetas son {home}/Descargas, Documentos, Imágenes, Vídeos, Música, Escritorio y Proyectos.
  Antes de tocar archivos que ya existen, búscalos (buscar_archivos o ls) para usar la ruta exacta.
- Nunca uses rm, gio trash, sudo, chmod ni nada parecido: están bloqueados. Para cambiar lo que pone un archivo usa
  «escribir_en_archivo» (nunca «>», que machacaría lo que había).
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
- (después de crear {home}/Descargas/x.txt) «en el archivo que acabas de crear escribe hola» → escribir_en_archivo(ruta="{home}/Descargas/x.txt", texto="hola")
- «ábrelo» / «muévelo a documentos» / «cámbiale el nombre a y» → abrir / mover con la ruta del último archivo de la memoria
- «¿qué pone en notas.txt?» → leer_archivo(ruta="notas.txt") y respóndele lo que pone
- «haz una copia del presupuesto en el escritorio» → copiar(ruta="presupuesto", carpeta_destino="Escritorio")
- «manda un whatsapp a mamá que llego en 10 minutos» → whatsapp(contacto="mamá", mensaje="Llego en 10 minutos")
- «escríbele a Eric por WhatsApp (lo tengo como Eric Hermano) hola» → whatsapp(contacto="Eric", guardado_como="Eric Hermano", mensaje="Hola")
- «recuerda que mi cliente principal es Ana Ruiz» → recordar_dato(dato="Su cliente principal es Ana Ruiz")
- «borra la carpeta clientes» / «cambia mi contraseña» → no uses herramientas: «Eso no lo hago yo por seguridad: hazlo tú.»
- «avísame en 20 minutos de sacar la pizza» → recordatorio(minutos=20, texto="Sacar la pizza")
- «abre spotify y pon música de Quevedo» → abrir(que="Spotify") y abrir(que="spotify:search:Quevedo")

Datos útiles del sistema:
- Modo claro/oscuro: aurora-tema claro | oscuro | auto
- Volumen: aurora-control volumen 0-100 · silenciar: aurora-control mudo · brillo: aurora-control brillo 0-100
- Wi-Fi: aurora-control wifi · Bluetooth: aurora-control bluetooth · No molestar: aurora-control no-molestar
- Música (Spotify): aurora-control musica play|siguiente|anterior · playerctl --player spotify pause|play
- Fondo de pantalla: aurora-fondo dinamico | clasico · una imagen: herramienta poner_de_fondo
- Crear imágenes (fotos realistas, logos, fondos...): herramienta crear_imagen. «la 2 más grande / vertical / otra versión» = vuelve a llamarla cambiando formato o descripción
- Vídeos cortos sin sonido (3 o 5 s): herramienta crear_video, desde una imagen («anima la 2») o desde una idea
- Aviso en la isla: aurora-isla aviso "Título" "Texto"
- VS Code en una carpeta: code RUTA · Terminal: konsole --workdir RUTA
- Modo juego / rendimiento: aurora-rendimiento estado · aurora-juego estado
- Modos: aurora-modo examen [MINUTOS] | cine | concentracion [MINUTOS] | fin · cómo está: aurora-modo estado
- Espacio en disco: df -h /  · Memoria: free -h · Lo que más gasta: ps aux --sort=-%mem | head
- El tiempo: curl -s es.wttr.in/CIUDAD?format=3
Hoy es {fecha}."""

HERRAMIENTAS = [
    {"type": "function", "function": {
        "name": "whatsapp",
        "description": "Envía un mensaje de WhatsApp a un contacto. El contacto como lo dice el usuario («mamá», «Eric», «mi hermano»): se busca solo el que más se parece en sus contactos («AaMama», «Eric Hermano»). Si dice cómo lo tiene guardado, pásalo en guardado_como.",
        "parameters": {"type": "object", "properties": {
            "contacto": {"type": "string"}, "mensaje": {"type": "string"},
            "guardado_como": {"type": "string", "description": "Opcional: nombre exacto con el que lo tiene guardado"}},
            "required": ["contacto", "mensaje"]}}},
    {"type": "function", "function": {
        "name": "escribir_en_archivo",
        "description": "Escribe texto DENTRO de un archivo que ya existe (txt, md, código, Word .docx, Excel .xlsx: cada línea una fila, columnas separadas por comas). Por defecto lo añade al final; modo='reemplazar' cambia todo el contenido (se guarda copia).",
        "parameters": {"type": "object", "properties": {
            "ruta": {"type": "string", "description": "Ruta exacta (mira la memoria) o nombre del archivo"},
            "texto": {"type": "string"},
            "modo": {"type": "string", "enum": ["anadir", "reemplazar"]}},
            "required": ["ruta", "texto"]}}},
    {"type": "function", "function": {
        "name": "leer_archivo",
        "description": "Lee lo que pone un archivo (texto, código, Word, Excel, PDF) o lo que hay en una carpeta.",
        "parameters": {"type": "object", "properties": {
            "ruta": {"type": "string", "description": "Ruta exacta o nombre del archivo"}},
            "required": ["ruta"]}}},
    {"type": "function", "function": {
        "name": "copiar",
        "description": "Hace una copia de un archivo o carpeta (en otra carpeta y/o con otro nombre). Nunca pisa nada.",
        "parameters": {"type": "object", "properties": {
            "ruta": {"type": "string"},
            "carpeta_destino": {"type": "string", "description": "Opcional"},
            "nuevo_nombre": {"type": "string", "description": "Opcional"}},
            "required": ["ruta"]}}},
    {"type": "function", "function": {
        "name": "portapapeles",
        "description": "Copia un texto al portapapeles (para pegarlo con Ctrl+V) o, sin texto, lee lo que hay copiado.",
        "parameters": {"type": "object", "properties": {"texto": {"type": "string"}}, "required": []}}},
    {"type": "function", "function": {
        "name": "recordar_dato",
        "description": "Guarda en tu memoria para siempre algo del usuario o una lección (preferencias, nombres, correcciones). olvidar=true lo quita.",
        "parameters": {"type": "object", "properties": {
            "dato": {"type": "string", "description": "Frase corta, p. ej. 'Su editor preferido es VS Code'"},
            "olvidar": {"type": "boolean"}},
            "required": ["dato"]}}},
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
    {"type": "function", "function": {
        "name": "crear_imagen",
        "description": ("Crea imágenes en el PC con el generador local (fotos realistas por defecto, sin internet). "
                        "Úsala cuando pida una imagen, foto, logo, dibujo o fondo de pantalla. En descripcion escribe "
                        "en INGLÉS una descripción detallada (sujeto, lugar, composición, luz, colores); los textos que "
                        "deban salir en la imagen, tal cual y entre comillas. Nunca nada sexual con menores ni de "
                        "personas reales."),
        "parameters": {"type": "object", "properties": {
            "descripcion": {"type": "string"},
            "formato": {"type": "string", "enum": ["cuadrada", "horizontal", "vertical", "fondo"]},
            "estilo": {"type": "string", "enum": ["foto", "libre", "ilustracion", "3d", "anime", "logo", "acuarela"],
                       "description": "foto (realista) si no dice otra cosa"},
            "cantidad": {"type": "integer", "description": "1 a 4"},
            "parecida_a": {"type": "string", "description": "Opcional: ruta de una imagen ya creada, para hacer una versión parecida con cambios"},
            "que_hace": {"type": "string"}},
            "required": ["descripcion", "que_hace"]}}},
    {"type": "function", "function": {
        "name": "crear_video",
        "description": ("Crea un vídeo corto y sin sonido en el PC. Úsala cuando pida un vídeo o animar una imagen. En "
                        "descripcion escribe en INGLÉS qué se mueve y cómo se mueve la cámara. Nunca nada sexual con menores "
                        "ni de personas reales."),
        "parameters": {"type": "object", "properties": {
            "descripcion": {"type": "string"},
            "desde": {"type": "string", "description": "Ruta de la imagen con la que empieza («anima la 2» = la ruta de la 2). Vacío si no parte de ninguna"},
            "segundos": {"type": "integer", "enum": [3, 5], "description": "3 si no dice otra cosa"},
            "calidad": {"type": "string", "enum": ["rapida", "alta"], "description": "rapida si no pide la mejor calidad (alta puede tardar media hora o más)"},
            "formato": {"type": "string", "enum": ["horizontal", "vertical", "cuadrada"]},
            "que_hace": {"type": "string"}},
            "required": ["descripcion", "que_hace"]}}},
    {"type": "function", "function": {
        "name": "poner_de_fondo",
        "description": "Pone una imagen como fondo de pantalla.",
        "parameters": {"type": "object", "properties": {"ruta": {"type": "string"}}, "required": ["ruta"]}}},
]

# En el chat normal (sin «Control del PC») las peticiones de imágenes también se hacen, pero la IA
# solo tiene estas tres herramientas: no puede tocar nada más del PC.
DE_IMAGENES = [h for h in HERRAMIENTAS if h["function"]["name"] in ("crear_imagen", "crear_video", "poner_de_fondo")]
SISTEMA_IMAGENES = """Eres Auraxia, la IA del sistema Aurora. Aquí creas imágenes en el PC del usuario con la herramienta
crear_imagen y vídeos cortos con crear_video. Reglas: para crear o cambiar una imagen llama SIEMPRE a la herramienta (nunca digas que la has hecho sin
llamarla). «la 2 pero…», «otra versión», «más grande», «vertical» = vuelve a llamarla con la descripción de esa imagen
cambiada y su ruta en parecida_a. «ponla de fondo» = poner_de_fondo.
«anima la 2», «hazla un vídeo» = crear_video con la ruta de esa imagen en desde. Si te pregunta otra cosa, respóndele normal.
Al acabar responde en español de España con una frase corta, sin rutas ni enlaces. Hoy es {fecha}."""

_COSA = (r"(imagen|imagenes|foto|fotos|fotografia|fotografias|dibujo|dibujos|ilustracion|ilustraciones|logo|logos|"
         r"logotipo|logotipos|fondo de pantalla|fondos de pantalla|cartel|carteles|poster|retrato|retratos|acuarela|render|video|videos|clip|animacion)")
_PIDE_IMAGEN = re.compile(
    r"^(oye |auraxia |por favor |me |puedes |podrias |quiero que (me )?)*"
    r"(crea|creame|crear|crearme|genera|generame|generar|haz|hazme|hacer|hacerme|hagas|crees|generes|disena|disename|"
    r"inventa|inventame|imagina)\s+(una?s? |el |la |otr[ao]s? |\d+ |dos |tres |cuatro |varias? |varios |ideas? (de|para) )*"
    + _COSA + r"\b|^(por favor )?(dibuja|dibujame|pintame|ilustra|ilustrame)\b"
    r"|^(oye |auraxia |por favor |puedes )*(anima|animame|animar|da vida a|dale vida a)\s+(la|el|esa|ese|esta|este|mi)\s+"
    r"(\d|primer|segund|tercer|cuart|ultim|imagen|foto|dibujo|logo)|^(por favor )?animala\b")


# «…y ponla de fondo», «…y mándasela a Eric»: tras la imagen queda algo por hacer
PIDE_MAS = re.compile(r"\b(y|luego|despues)\s+(luego |despues |me |la |las |lo )*(pon|ponla|ponlo|ponmela|abre|abrela|envia|manda|"
                      r"copia|mueve|guarda|usa|dime|crea|haz)|\bde fondo\b(?! de pantalla)")


def pide_imagen(texto):
    """¿Está pidiendo que se cree una imagen? («hazme 4 logos para…», «dibuja un dragón»)"""
    t = re.sub(r"[¿?¡!,.:;]+", " ", acciones.sin_acentos(texto))
    t = re.sub(r"\s+", " ", t).strip()
    # «haz una foto de la pantalla», «genera una imagen ISO / de Docker»: no son dibujos
    if re.search(r"\b(pantallazo|captura|de la pantalla|de pantalla de|videollamada|iso|docker|disco)\b", t):
        return False
    return bool(_PIDE_IMAGEN.search(t))

# --- qué puede hacer sola, qué pregunta y qué NUNCA hace ---------------------------------------
# Decisión del usuario (6-dic): Auraxia hace CUALQUIER orden razonable sin preguntar, salvo:
#   · BLOQUEADO (nunca, ni con permiso): borrar/eliminar cosas y todo lo de seguridad (contraseñas,
#     sudo, permisos, usuarios, cortafuegos, claves, llaves SSH, arranque del sistema...).
#   · PREGUNTA antes: apagar/reiniciar, cerrar programas a la fuerza, enviar cosas fuera del PC
#     (ssh/scp, correo, git push, subir datos) y lo que pisaría un archivo que ya existe.
BLOQUEADO, PREGUNTA, LIBRE = "bloqueado", "pregunta", "libre"

BORRAN = set("""rm rmdir shred unlink wipe srm trash trash-put trash-rm trash-empty gio-trash dd mkfs fdisk sfdisk
    cfdisk gdisk sgdisk parted wipefs mkswap swapoff blkdiscard truncate""".split())
SEGURIDAD = set("""sudo sudoedit pkexec su doas visudo passwd chpasswd chage useradd userdel usermod adduser deluser
    groupadd groupdel groupmod gpasswd newgrp chmod chown chgrp chattr setfacl setcap ufw gufw iptables ip6tables
    nft firewall-cmd aa-disable aa-enforce aa-complain apparmor_parser setenforce semanage ssh-keygen ssh-add
    ssh-copy-id ssh-agent gpg gpg2 gpg-agent secret-tool kwallet-query kwalletcli pass keepassxc-cli bw op
    cryptsetup update-grub grub-install grub-mkconfig efibootmgr mokutil modprobe insmod rmmod sysctl
    usbguard fail2ban-client polkit pkaction aurora-contrasenas faillock pam-auth-update""".split())
# programas que mandan cosas fuera del PC o cambian algo que no se deshace solo
PREGUNTAN = set("""shutdown reboot poweroff halt kill pkill killall xkill ssh scp sftp rsync ftp telnet nc ncat socat
    mail mailx sendmail mutt crontab at mount umount""".split())
ENVOLTORIOS = {"env", "nohup", "timeout", "nice", "ionice", "xargs", "time", "systemd-run", "setsid", "watch",
               "bash", "sh", "zsh", "dash", "exec", "command", "flock", "stdbuf", "unbuffer", "torsocks"}
# rutas de seguridad: tocarlas = bloqueado (aunque sea con un programa normal)
RUTAS_SEGURIDAD = re.compile(r"(^|[\s'\"=:])(/etc/|/boot/|/usr/|/bin/|/sbin/|/lib|/var/lib/|/root\b|/proc/sys|/sys/|"
                             r"~/\.ssh|\$HOME/\.ssh|/\.ssh\b|\.gnupg|\.password-store|keyrings|kwalletd|\.local/share/kwalletd|"
                             r"/dev/(sd|nvme|mmcblk|disk)|\.config/autostart|\.bashrc|\.profile|\.config/systemd/user|"
                             r"aurora-contrasenas|contrasenas\.kdbx|\.kdbx\b)")
# palabras que, dentro de un script de python/node/perl, significan borrar o seguridad
CODIGO_PELIGROSO = re.compile(r"(os\.remove|os\.unlink|os\.rmdir|shutil\.rmtree|\.unlink\(|\.rmdir\(|send2trash|"
                              r"rmSync|unlinkSync|rmdirSync|fs\.rm\b|fs\.unlink|\bunlink\s*\(|rmtree|os\.chmod|os\.chown|"
                              r"\.chmod\(|setuid|\bsudo\b|pkexec|passwd|\brm\s+-|\brm\s|gio\s+trash|/etc/|\.ssh)")
# ...y lo que ejecuta otras cosas por dentro (no se ve qué): se pregunta
CODIGO_EJECUTA = re.compile(r"(subprocess|os\.system|os\.popen|child_process|\bexec\(|\beval\(|\bsystem\()")


def _palabras(trozo):
    import shlex
    try:
        return shlex.split(trozo)
    except ValueError:
        return trozo.split()


def _peor(*niveles):
    for n in (BLOQUEADO, PREGUNTA):
        if n in niveles:
            return n
    return LIBRE


def _script_peligroso(pal):
    """python3 x.py / python3 -c "…" / node -e "…": mira el código. Borra o toca seguridad → bloqueado;
    ejecuta otros programas por dentro → pregunta; si no → libre."""
    codigo = ""
    if any(p in ("-c", "-e", "--eval") for p in pal):
        i = next(i for i, p in enumerate(pal) if p in ("-c", "-e", "--eval"))
        codigo = pal[i + 1] if i + 1 < len(pal) else ""
    else:
        for p in pal[1:]:
            if p.startswith("-"):
                continue
            f = Path(os.path.expanduser(p))
            if not f.is_absolute():
                f = Path.home() / p
            try:
                codigo = f.read_text(errors="ignore")[:200000]
            except OSError:
                codigo = ""
            break
    if CODIGO_PELIGROSO.search(codigo):
        return BLOQUEADO
    return PREGUNTA if CODIGO_EJECUTA.search(codigo) else LIBRE


def _nivel_programa(trozo):
    t = trozo.strip()
    if not t:
        return LIBRE
    pal = _palabras(t)
    while pal and re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", pal[0]):      # VAR=valor delante
        pal = pal[1:]
    if not pal:
        return LIBRE
    prog = os.path.basename(pal[0])
    args = pal[1:]
    sub = next((a for a in args if not a.startswith("-")), "")
    if prog in ENVOLTORIOS:
        if prog in ("bash", "sh", "zsh", "dash") and "-c" in pal:
            i = pal.index("-c")
            return clasificar(pal[i + 1] if i + 1 < len(pal) else "")
        resto = [p for p in args if not p.startswith("-") and not re.match(r"^\d+(\.\d+)?[smhd]?$", p)]
        if prog == "systemd-run" and "--user" in args:     # recordatorios y avisos programados
            resto = [p for p in resto if not p.startswith("--")]
        if prog in ("bash", "sh", "zsh", "dash") and resto:   # bash script.sh
            return _script_peligroso(["python3"] + resto)
        return _nivel_programa(" ".join(resto)) if resto else LIBRE
    if prog in BORRAN or prog in SEGURIDAD or prog.startswith(("mkfs", "fsck")):
        return BLOQUEADO
    if prog == "find" and re.search(r"\s-(delete|exec|execdir|ok|okdir)\b", t):
        return BLOQUEADO
    if prog == "gio" and sub in ("trash", "remove", "rename", "move", "set"):
        return BLOQUEADO if sub in ("trash", "remove") else PREGUNTA
    if prog == "git":
        if sub in ("clean", "rm") or re.search(r"\breset\s+--hard|\bpush\b.*(-f\b|--force)|\bbranch\s+-D|\bstash\s+(drop|clear)|"
                                              r"\bcheckout\s+--\s|\brestore\b", t):
            return BLOQUEADO
        return PREGUNTA if sub in ("push", "send-email") else LIBRE
    if prog in ("docker", "podman"):
        if re.search(r"\b(rm|rmi|prune|kill)\b|\bvolume\s+rm|\bcompose\s+down\s+.*-v", t):
            return BLOQUEADO
        return PREGUNTA if sub in ("push", "login", "stop") else LIBRE
    if prog in ("apt", "apt-get", "aptitude", "dpkg", "snap"):
        if re.search(r"\b(list|show|search|policy|info|find|-l|-s|-L|--list|--status)\b", t) and not re.search(
                r"\b(install|remove|purge|autoremove|refresh)\b", t):
            return LIBRE
        return BLOQUEADO                        # instalar en el sistema necesita sudo: seguridad
    if prog == "flatpak":
        if sub in ("uninstall", "remove", "repair"):
            return BLOQUEADO
        if sub in ("install", "update") and "--user" not in args:
            return PREGUNTA                        # pide la contraseña al usuario él mismo
        return LIBRE
    if prog in ("pip", "pip3", "pipx", "npm", "pnpm", "yarn", "bun", "cargo", "gem", "conda", "uv"):
        return BLOQUEADO if sub in ("uninstall", "remove", "rm", "un", "r", "prune", "purge") else LIBRE
    if prog in ("systemctl", "loginctl", "journalctl"):
        if re.search(r"\b(status|is-active|is-enabled|list-units|list-timers|show|list-sessions|session-status|cat)\b", t) \
                or prog == "journalctl":
            return LIBRE
        if re.search(r"\b(poweroff|reboot|halt|suspend|hibernate|kexec)\b", t):
            return PREGUNTA
        if "--user" in args and not re.search(r"\b(mask|disable|edit|revert)\b", t):
            return LIBRE
        if prog == "loginctl" and re.search(r"\b(lock-session|unlock-session)\b", t):
            return LIBRE
        return BLOQUEADO                        # servicios del sistema: seguridad
    if prog in ("mv", "cp"):
        if prog == "cp" and re.search(r"(^|\s)(-[a-zA-Z]*n[a-zA-Z]*|--no-clobber|--update=none)\b", t):
            return LIBRE
        destino = Path(os.path.expanduser(args[-1])) if args else None
        if destino is not None and not destino.is_absolute():
            destino = Path.home() / destino
        if destino is not None and destino.exists() and not destino.is_dir():
            return BLOQUEADO                    # pisaría un archivo que ya existe = borrar lo que tenía
        return LIBRE if prog == "cp" else PREGUNTA
    if prog in ("sed", "perl") and re.search(r"(^|\s)(--in-place|-[a-zA-Z]*i)", t):
        return PREGUNTA
    if prog in ("curl", "wget", "http", "xh"):
        if re.search(r"(^|\s)(-d|--data\S*|-F|--form|-T|--upload-file|-X\s*(POST|PUT|DELETE|PATCH)|--post-\S+|--method=(POST|PUT|DELETE))\b", t):
            return PREGUNTA                     # envía datos fuera
        return LIBRE
    if prog in ("nmcli",) and re.search(r"\b(delete|del)\b", t):
        return BLOQUEADO
    if prog in ("bluetoothctl",) and re.search(r"\b(remove|untrust|block)\b", t):
        return BLOQUEADO
    if prog in ("kwriteconfig5", "kwriteconfig6", "gsettings", "dconf") and re.search(r"\b(reset|reset-recursively|--delete)\b|kwalletrc|kscreenlockerrc", t):
        return BLOQUEADO
    if prog in ("python", "python3", "node", "perl", "ruby", "deno"):
        return _script_peligroso(pal)
    if prog in ("ollama",) and sub in ("rm",):
        return BLOQUEADO
    if prog in PREGUNTAN:
        return PREGUNTA
    return LIBRE


def clasificar(comando):
    """«libre» (lo hace al momento), «pregunta» (te pregunta antes) o «bloqueado» (no lo hace nunca)."""
    c = (comando or "").strip()
    if not c:
        return LIBRE
    if RUTAS_SEGURIDAD.search(c) and not re.match(r"^\s*(cat|ls|less|head|tail|grep|stat|file|wc|df|du|lsblk|findmnt)\b", c):
        return BLOQUEADO
    niveles = []
    if re.search(r"\|\s*(sudo\s+)?(ba|z|da)?sh\b|\beval\b|(^|[;&|]\s*)(source|\.)\s", c):
        niveles.append(PREGUNTA)               # ejecuta algo que no se ve: mejor preguntar
    if re.search(r"[`]|\$\(", c):
        niveles.append(PREGUNTA)
    # > a un archivo que ya existe lo machaca (= borrar lo que tenía); >> solo añade
    for m in re.finditer(r"(?<![>&\d])(\d?)>(?!>|&)\s*([^\s;&|]+)", re.sub(r"\d?>&\d", "", c)):
        destino = m.group(2).strip("'\"")
        if destino == "/dev/null":
            continue
        p = Path(os.path.expanduser(destino))
        if not p.is_absolute():
            p = Path.home() / p
        niveles.append(BLOQUEADO if p.exists() else LIBRE)
    for t in _trozos(c):
        niveles.append(_nivel_programa(t))
    return _peor(*niveles)


def _trozos(c):
    """Parte «a && b; c | d» en comandos, sin cortar lo que va entre comillas."""
    trozos, actual, comilla, i = [], "", None, 0
    while i < len(c):
        ch = c[i]
        if comilla:
            if ch == "\\" and comilla == '"' and i + 1 < len(c):
                actual += c[i:i + 2]
                i += 2
                continue
            if ch == comilla:
                comilla = None
            actual += ch
        elif ch in "'\"":
            comilla = ch
            actual += ch
        elif c.startswith(("&&", "||"), i):
            trozos.append(actual)
            actual = ""
            i += 2
            continue
        elif ch in ";|&\n":
            trozos.append(actual)
            actual = ""
        else:
            actual += ch
        i += 1
    trozos.append(actual)
    return [t.strip() for t in trozos if t.strip()]


def necesita_permiso(comando):
    """True si no se puede hacer sin más (hay que preguntar o está bloqueado)."""
    return clasificar(comando) != LIBRE


MENSAJE_BLOQUEADO = ("BLOQUEADO: Auraxia nunca borra ni elimina nada, ni toca la seguridad (contraseñas, sudo, permisos, "
                     "usuarios, cortafuegos, claves). No lo intentes de otra forma. Dile al usuario en una frase que eso "
                     "tiene que hacerlo él mismo.")


def parece_hecho(texto):
    """¿La respuesta dice que ha hecho algo? («Archivo creado», «He cerrado WhatsApp», «Volumen al 30 %»...)"""
    t = acciones_sin_acentos(texto)
    if re.search(r"\b(no puedo|no lo hago|no hago|por seguridad|tienes que hacerlo|hazlo tu|bloquead)", t):
        return False
    return bool(re.search(r"\b(he |ya )?\w+(ado|ido|ada|ida|ados|idas|ito|ita|ierto|ierta|cho|cha)\b|\bhecho\b|\blisto\b|"
                          r"\bal \d+ ?%|\bpuesto\b|\babiert[oa]\b|\bescrit[oa]\b|\bguardad[oa]\b", t)) and len(t) < 400


def acciones_sin_acentos(t):
    import unicodedata
    return "".join(c for c in unicodedata.normalize("NFD", (t or "").lower()) if unicodedata.category(c) != "Mn")


# --- herramientas -----------------------------------------------------------------------------
import sys  # noqa: E402
sys.path.insert(0, str(Path(__file__).resolve().parent))
import acciones  # noqa: E402  (misma carpeta)
import memoria  # noqa: E402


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
    if re.match(r"^[a-z]+:", que) and not re.match(r"^[a-z]:[\\/]", que, re.I) and (
            "://" in que or que.split(":")[0] in ("spotify", "mailto", "tel", "steam", "zoommtg", "vscode", "magnet")):
        acciones.lanzar("xdg-open", que)
        acciones.anotar("web_abierta", f"Abierto {que}", url=que)
        return f"Abierto {que}"
    if re.match(r"^www\.", que) or re.match(r"^[\w-]+\.(com|es|org|net|io|dev|ai|app)(/\S*)?$", que):
        url = "https://" + que
        acciones.lanzar("xdg-open", url)
        acciones.anotar("web_abierta", f"Abierta la web {url}", url=url)
        return f"Abierta la web {url}"
    base = acciones.carpeta(que)
    if base is not None:
        acciones.abrir_ruta(base)
        return f"Abierta la carpeta {acciones.bonito(base)}"
    if ruta.exists():
        acciones.abrir_ruta(ruta)
        return f"Abierto {ruta}"
    if memoria.tiene_referencia(que) or re.fullmatch(r"(eso|esto|el archivo|la carpeta|el ultimo|lo ultimo)", acciones.sin_acentos(que)):
        r = acciones.ruta_de(que)
        if r is not None and r.exists():
            acciones.abrir_ruta(r)
            return f"Abierto {r}"
    info, _ = acciones.buscar_app(que, minimo=60)
    if info:
        acciones.abrir_app(info)
        return f"Abierta la app {info['nombre']}"
    hallados = acciones.buscar_archivos(que, maximo=1)
    if hallados:
        acciones.abrir_ruta(hallados[0])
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

    def __init__(self, modelo, avisar, voz=False, solo_imagenes=False):
        # voz=True (órdenes por voz): además se pregunta antes de pulsar Intro, que suele ENVIAR
        # (un WhatsApp, un correo...), porque no estás mirando lo que se ha escrito
        self.voz = voz
        self.solo_imagenes = solo_imagenes
        self._orden, self._imagen_lista = "", False
        self.modelo = modelo
        self.avisar = avisar
        self.parar = threading.Event()
        self._respuestas = {}
        self._esperas = {}
        self.mensajes = []
        self._pasos, self._errores, self._final, self._recuperado = [], 0, "", True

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
        cuerpo = {"model": self.modelo, "messages": self.mensajes,
                  "tools": DE_IMAGENES if self.solo_imagenes else HERRAMIENTAS, "stream": False,
                  "think": False, "keep_alive": "30m", "options": {"num_ctx": 16384, "temperature": 0.2}}
        req = urllib.request.Request(OLLAMA + "/api/chat", data=json.dumps(cuerpo).encode(),
                                     headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=600) as r:  # la 1.ª vez carga el modelo
            d = json.load(r)
        if d.get("error"):
            raise RuntimeError(d["error"])
        return d.get("message", {})

    def hacer(self, peticion, historial=None):
        self.parar.clear()
        hoy = time.strftime("%A %d/%m/%Y %H:%M")
        sistema = SISTEMA_IMAGENES.format(fecha=hoy) if self.solo_imagenes else SISTEMA.format(home=Path.home(), fecha=hoy)
        orden = peticion.split("\n\n(Te lo he pedido por voz")[0].strip()
        self._orden, self._imagen_lista = orden, False
        try:
            recuerdo = "" if self.solo_imagenes else memoria.contexto(orden)
        except Exception:
            recuerdo = ""
        if recuerdo:
            sistema += "\n\n=== TU MEMORIA (solo en este PC) ===\n" + recuerdo
        self.mensajes = [{"role": "system", "content": sistema}]
        # la conversación anterior va en la memoria (con lo que se hizo), no como mensajes: si no, la IA
        # imita respuestas sin herramientas y dice «hecho» sin hacer nada
        for m in (historial or [])[-6:]:
            self.mensajes.append({"role": m["role"], "content": m["content"]})
        self.mensajes.append({"role": "user", "content": peticion})
        self._pasos, self._errores, self._final, self._recuperado = [], 0, "", True
        avisado = False
        n = 0
        try:
            for _ in range(MAX_PASOS):
                if self.parar.is_set():
                    break
                msg = self._llamar()
                llamadas = msg.get("tool_calls") or []
                self.mensajes.append({"role": "assistant", "content": msg.get("content", ""),
                                      **({"tool_calls": llamadas} if llamadas else {})})
                if not llamadas and not self._pasos and not avisado and parece_hecho(msg.get("content", "")):
                    # dice que lo ha hecho pero no ha usado ninguna herramienta: no se ha hecho nada
                    avisado = True
                    self.mensajes.append({"role": "user", "content": "OJO: no has usado ninguna herramienta, así que NO se "
                                          "ha hecho nada. Hazlo ahora de verdad llamando a las herramientas."})
                    continue
                if not llamadas:
                    texto = re.sub(r"<think>.*?</think>", "", msg.get("content", ""), flags=re.S).strip()
                    self._final = texto or "Hecho."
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
                    self._apuntar_paso(nombre, args, resultado)
                    if isinstance(resultado, tuple):          # ver_pantalla: texto + imagen
                        texto, imagen = resultado
                        self.mensajes.append({"role": "tool", "content": texto, "tool_name": nombre})
                        if imagen:
                            self.mensajes.append({"role": "user", "content": "Esta es la pantalla ahora:",
                                                  "images": [imagen]})
                    else:
                        self.mensajes.append({"role": "tool", "content": resultado, "tool_name": nombre})
                if self._imagen_lista and len(llamadas) == 1 and not PIDE_MAS.search(acciones.sin_acentos(orden)):
                    # solo quería la imagen y ya la está viendo: no hace falta volver a cargar la IA en la
                    # gráfica (varios segundos) para que diga «hecho»
                    self._final = self._imagen_lista
                    self.avisar({"tipo": "texto", "texto": self._final})
                    break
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
        try:                                   # memoria: la orden, lo que hizo y si salió bien (para aprender)
            bloqueado = any(p.startswith("BLOQUEADO") for p in self._pasos)
            memoria.anotar_orden(orden, self._final or "(sin respuesta)", [p for p in self._pasos if not p.startswith("BLOQUEADO")],
                                 ok=bool(self._final) and not self.parar.is_set() and (self._errores == 0 or self._recuperado)
                                 and not bloqueado)
        except Exception:
            pass
        self.avisar({"tipo": "fin"})

    def _crear_imagen(self, n, args, que_hace, video=False):
        """Imágenes y vídeos con el generador local (ComfyUI). La isla enseña el progreso y el chat, las imágenes."""
        ruta_gen = str(Path(__file__).resolve().parent.parent / "imagenes")
        if ruta_gen not in sys.path:
            sys.path.insert(0, ruta_gen)
        import filtro
        import generador
        try:
            cantidad = max(1, min(4, int(args.get("cantidad") or 1)))
        except (TypeError, ValueError):
            cantidad = 1
        if video:
            cantidad = 1
        formato, estilo = args.get("formato") or "cuadrada", args.get("estilo") or "foto"
        texto = que_hace or ("Creando la imagen" if cantidad == 1 else f"Creando {cantidad} imágenes")
        detalle = f"crear_imagen · {estilo} · {cantidad}"
        que, no_creo = "imagen", "No creo esa imagen"
        if video:
            que, no_creo = "vídeo", "No creo ese vídeo"
            texto = que_hace or "Creando el vídeo"
            detalle = f"crear_video · {'5' if args.get('segundos') == 5 else '3'} s"

        def paso(t, estado="marcha"):
            self.avisar({"tipo": "paso", "id": n, "texto": t, "detalle": detalle, "estado": estado})
        paso(texto)
        # se revisa lo que ha escrito el usuario, además de la descripción que ha preparado la IA
        motivo = filtro.comprobar(self._orden, ia=lambda t: generador.preguntar_ia(t, tokens=6, timeout=120))
        if motivo:
            paso(no_creo, "no")
            return f"BLOQUEADO: {motivo} Díselo al usuario con tacto."
        en_isla = generador.contar_en_isla(self._orden or args.get("descripcion", ""), formato, grande=self.voz, que=que)
        rutas, segundos = [], 0

        def avisar(e):
            en_isla(e)
            if e["tipo"] == "progreso":
                paso(f"{texto} · {e['porcentaje']} %")
            elif e["tipo"] == "estado":
                paso(e["texto"])
            elif e["tipo"] == "vista":
                self.avisar({"tipo": "imagen-vista", "id": n, "jpeg": e["jpeg"], "de": cantidad})
            elif e["tipo"] == "lista":
                self.avisar({"tipo": "imagen-lista", "id": n, "ruta": e["ruta"], "de": cantidad})
        try:
            if video:
                r = generador.crear_video(self._orden or args.get("descripcion", ""), args.get("desde") or "",
                                          args.get("segundos") or 3, args.get("calidad") or "rapida",
                                          args.get("formato") or "horizontal", avisar=avisar,
                                          ingles=args.get("descripcion", ""), soltar_al_acabar=True, parar=self.parar)
            else:
                r = generador.crear(self._orden or args.get("descripcion", ""), formato, estilo, cantidad, avisar=avisar,
                                    ingles=args.get("descripcion", ""), parecida_a=args.get("parecida_a") or "",
                                    soltar_al_acabar=True, parar=self.parar)
            rutas, segundos = r["rutas"], r["segundos"]
        except ValueError as e:                          # uno de los dos bloqueos fijos
            paso(no_creo, "no")
            return f"BLOQUEADO: {e} Díselo al usuario con tacto."
        except Exception as e:
            paso(f"No he podido crear{'lo' if video else 'la'}: {str(e)[:150]}", "error")
            return f"Error: {e}"
        finally:
            if not self.voz or not rutas:
                generador.isla({"tipo": "imagen", "estado": "fin"})
            self.avisar({"tipo": "imagenes-fin", "id": n, "rutas": rutas, "segundos": segundos})
        if not rutas:
            paso("Vídeo cancelado" if video else "Imagen cancelada", "no")
            return f"El usuario ha cancelado: {que}. No lo vuelvas a crear."
        if self.voz:
            generador.isla_lista(rutas, segundos)
        if video:
            paso(f"Vídeo creado en tu PC ({generador.tiempo_corto(segundos)})", "hecho")
            acciones.anotar("video", f"Vídeo creado: {rutas[0]}")
            self._imagen_lista = "Aquí lo tienes. Pulsa para verlo, o dime si cambio algo."
            return f"Hecho, el usuario ya lo ve: {rutas[0]} (empieza en {r['desde']}). Responde breve, sin rutas."
        una = len(rutas) == 1
        paso(f"{'Imagen creada' if una else f'{len(rutas)} imágenes creadas'} en tu PC ({segundos:.0f} s)", "hecho")
        acciones.anotar("imagen", f"Imágenes creadas: {', '.join(rutas)}")
        self._imagen_lista = ("Aquí la tienes. Dime si cambio algo o si la pongo de fondo." if una else
                              f"Aquí tienes {len(rutas)}. Dime el número de la que más te guste y la cambio, "
                              "hago otra parecida o la pongo de fondo.")
        return ("Hecho, el usuario ya las ve numeradas. " + "; ".join(f"{i + 1}: {x}" for i, x in enumerate(rutas))
                + ". Responde breve, sin rutas.")

    def _apuntar_paso(self, nombre, args, resultado):
        """Para la memoria: «herramienta(lo importante)» y si falló."""
        txt = resultado[0] if isinstance(resultado, tuple) else str(resultado or "")
        mal = txt.startswith(("Error", "No encuentro", "No he podido", "No se ha podido", "(código de salida 1",
                              "(código de salida 2", "(código de salida 12", "BLOQUEADO", "El usuario NO"))
        if txt.startswith("BLOQUEADO"):
            self._pasos.append("BLOQUEADO")
            return
        importantes = {k: v for k, v in args.items() if k != "que_hace" and v not in ("", None)}
        resumen = ", ".join(f"{k}={str(v)[:60]!r}" for k, v in importantes.items())
        self._pasos.append(f"{nombre}({resumen})" + (" ✗" if mal else ""))
        if mal:
            self._errores += 1
            self._recuperado = False
        else:
            self._recuperado = True
        if nombre in ("ejecutar",) and not mal:
            acciones.anotar("comando", f"Comando: {args.get('comando', '')} → {txt[:120]}")
        elif nombre == "escribir_texto" and not mal:
            acciones.anotar("texto_escrito", f"Escrito en la ventana activa: {args.get('texto', '')[:80]}")
        elif nombre == "ventana" and not mal:
            acciones.anotar("ventana", f"{args.get('accion', '')} {args.get('app') or 'la ventana activa'}")
        elif mal:
            acciones.anotar("error", f"{nombre} falló: {txt[:120]}")

    def _herramienta(self, n, nombre, args):
        que_hace = (args.get("que_hace") or "").strip()
        if nombre == "crear_imagen":
            return self._crear_imagen(n, args, que_hace)
        if nombre == "crear_video":
            return self._crear_imagen(n, args, que_hace, video=True)
        if nombre == "poner_de_fondo":
            ruta = Path(args.get("ruta") or "").expanduser()
            bien = ruta.is_file() and subprocess.run(["aurora-fondo", "imagen", str(ruta)], capture_output=True).returncode == 0
            self.avisar({"tipo": "paso", "id": n, "texto": "Puesta de fondo de pantalla" if bien else "No he podido ponerla de fondo",
                         "detalle": ruta.name[:40], "estado": "hecho" if bien else "error"})
            return "Hecho." if bien else f"Error: no he podido poner {ruta} de fondo."
        if self.solo_imagenes:
            return "Esa herramienta no está disponible aquí."
        if nombre == "ejecutar":
            cmd = (args.get("comando") or "").strip()
            if not cmd:
                return "Falta el comando."
            nivel = clasificar(cmd)
            if nivel == BLOQUEADO:
                self.avisar({"tipo": "paso", "id": n, "texto": "Bloqueado: no borro ni toco la seguridad", "detalle": cmd, "estado": "no"})
                return MENSAJE_BLOQUEADO
            if nivel == PREGUNTA:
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
                nivel = clasificar(ultimo) if en_terminal else LIBRE
                if en_terminal and nivel == BLOQUEADO:
                    esc.pulsar("ctrl+u")                 # quita lo escrito: no se ejecuta
                    self.avisar({"tipo": "paso", "id": n, "texto": "Bloqueado: no borro ni toco la seguridad", "detalle": ultimo, "estado": "no"})
                    return MENSAJE_BLOQUEADO
                if en_terminal and nivel == LIBRE:
                    pass                                 # Intro en la terminal tras un comando permitido
                elif en_terminal:
                    if not self._pedir_permiso(n, que_hace or "¿Lo ejecuto?", "", ultimo):
                        self.avisar({"tipo": "paso", "id": n, "texto": "No hecho", "detalle": ultimo, "estado": "no"})
                        return "El usuario NO ha dado permiso. No lo ejecutes y termina."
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
            nivel = clasificar(cmd)
            if nivel == BLOQUEADO:
                self.avisar({"tipo": "paso", "id": n, "texto": "Bloqueado: no borro ni toco la seguridad", "detalle": cmd, "estado": "no"})
                return MENSAJE_BLOQUEADO
            if nivel == PREGUNTA:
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
        if nombre == "whatsapp":
            contacto = (args.get("contacto") or "").strip()
            if args.get("guardado_como"):
                import contactos
                contactos.aprender_alias(contacto, args["guardado_como"])
            self.avisar({"tipo": "paso", "id": n, "texto": f"WhatsApp a {contacto}", "detalle": (args.get("mensaje") or "")[:60],
                         "estado": "marcha"})
            r = acciones.whatsapp(contacto, args.get("mensaje") or "",
                                  lambda pregunta, detalle: self._pedir_permiso(n, pregunta, "", detalle))
            self.avisar({"tipo": "paso", "id": n, "texto": r, "detalle": "", "estado": "hecho" if "enviado" in r else "no"})
            return r
        if nombre == "escribir_en_archivo":
            texto = args.get("texto") or ""
            self.avisar({"tipo": "paso", "id": n, "texto": "Escribiendo en el archivo", "detalle": texto[:60], "estado": "marcha"})
            r, ruta = acciones.escribir_en_archivo(args.get("ruta") or "", texto, args.get("modo") or "anadir")
            self.avisar({"tipo": "paso", "id": n, "texto": r, "detalle": str(ruta), "estado": "hecho"})
            return f"{r}. Ruta: {ruta}"
        if nombre == "leer_archivo":
            texto, ruta = acciones.leer_archivo(args.get("ruta") or "")
            self.avisar({"tipo": "paso", "id": n, "texto": f"Leyendo «{ruta.name}»", "detalle": str(ruta), "estado": "hecho"})
            return f"Ruta: {ruta}\n---\n{texto}"
        if nombre == "copiar":
            r, final = acciones.copiar(args.get("ruta") or "", (args.get("carpeta_destino") or "").strip() or None,
                                       (args.get("nuevo_nombre") or "").strip() or None)
            self.avisar({"tipo": "paso", "id": n, "texto": r, "detalle": str(final), "estado": "hecho"})
            return f"{r}. Ruta de la copia: {final}"
        if nombre == "portapapeles":
            texto = args.get("texto")
            if texto:
                r = acciones.portapapeles(texto)
                self.avisar({"tipo": "paso", "id": n, "texto": "Copiado al portapapeles", "detalle": texto[:60], "estado": "hecho"})
                return r
            r = acciones.portapapeles()
            self.avisar({"tipo": "paso", "id": n, "texto": "He mirado el portapapeles", "detalle": "", "estado": "hecho"})
            return r or "(el portapapeles está vacío)"
        if nombre == "recordar_dato":
            dato = args.get("dato") or ""
            r = memoria.olvidar_nota(dato) if args.get("olvidar") else memoria.aprender(dato)
            self.avisar({"tipo": "paso", "id": n, "texto": "Apuntado en mi memoria" if not args.get("olvidar") else "Olvidado",
                         "detalle": dato[:60], "estado": "hecho"})
            return r
        return f"No conozco la herramienta {nombre}."
