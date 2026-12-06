#!/usr/bin/env python3
"""Prueba SIN IA de la memoria de Auraxia, las órdenes con referencias («ábrelo», «el archivo que acabas
de crear»), las órdenes encadenadas y lo que está bloqueado (borrar y seguridad). En una casa de mentira.

  python3 probar_memoria.py
"""
import os
import sys
import tempfile
from pathlib import Path

CASA = Path(tempfile.mkdtemp(prefix="casa-"))
os.environ["HOME"] = str(CASA)
os.environ.pop("XDG_DATA_HOME", None)
for d in ("Descargas", "Documentos", "Escritorio", "Imágenes", "Música", "Vídeos", "Proyectos", ".local/share/applications"):
    (CASA / d).mkdir(parents=True, exist_ok=True)
(CASA / "Descargas/presupuesto.pdf").write_text("%PDF-1.4 de mentira")
(CASA / "Escritorio/notas.txt").write_text("comprar pan\n")
for f, n in {"com.spotify.Client": "Spotify", "google-chrome": "Google Chrome", "code": "Visual Studio Code"}.items():
    (CASA / f".local/share/applications/{f}.desktop").write_text(f"[Desktop Entry]\nType=Application\nName={n}\nExec={f}\n")

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
sys.path.insert(0, str(AQUI.parent.parent / "dictado"))
import acciones  # noqa: E402
import control  # noqa: E402
import memoria  # noqa: E402
import ordenes  # noqa: E402

HECHO = []
acciones.lanzar = lambda *c: HECHO.append("lanzar " + " ".join(map(str, c))) or True
ordenes.lanzar = acciones.lanzar
acciones.kwin_js = lambda js: HECHO.append("kwin " + js[:90]) or True
acciones.recordatorio = lambda s, t: HECHO.append(f"recordatorio {s}s «{t}»") or True
acciones.app_abierta = lambda a: True
acciones.abrir_app = (lambda f: lambda info: (f(info), HECHO.append("app " + info["nombre"]))[0] or True)(
    lambda info: memoria.anotar("app_abierta", f"App {info['nombre']} abierta", app=info["nombre"]))
ordenes._con_ia = lambda texto, avisar, pp, parar: (HECHO.append("IA " + texto), avisar({"estado": "hecho", "texto": "IA"}))

bien = total = 0


def ok(nombre, cond, extra=""):
    global bien, total
    total += 1
    bien += bool(cond)
    print(f"{'✅' if cond else '❌'} {nombre}" + (f"   [{extra}]" if extra and not cond else ""))


def orden(frase):
    HECHO.clear()
    sal = {}
    ordenes.hacer(frase, lambda e: sal.update(e), lambda *a: True)
    return sal.get("texto", "")


def leer(p):
    p = Path(p)
    return p.read_text() if p.exists() else ""


print("— Órdenes con memoria (sin IA) —")
r = orden("crea un archivo en descargas que se llame lista.txt")
ok("crear lista.txt", (CASA / "Descargas/lista.txt").exists(), r)
r = orden("en el archivo que acabas de crear escribe Comprar leche y huevos")
ok("«en el archivo que acabas de crear escribe…»", "Comprar leche y huevos" in leer(CASA / "Descargas/lista.txt"), r)
r = orden("escribe también pan en él")
ok("«escribe también pan en él»", "también pan" in leer(CASA / "Descargas/lista.txt"), r)
r = orden("ábrelo")
ok("«ábrelo» abre la lista", any("lista.txt" in h for h in HECHO), str(HECHO) + r)
r = orden("¿qué pone en el archivo?")
ok("«¿qué pone en el archivo?» lo lee", "Comprar leche" in r, r)
r = orden("muévelo a documentos")
ok("«muévelo a documentos»", (CASA / "Documentos/lista.txt").exists() and not (CASA / "Descargas/lista.txt").exists(), r)
r = orden("cámbiale el nombre a compra")
ok("«cámbiale el nombre a compra» (mantiene .txt)", (CASA / "Documentos/compra.txt").exists(), r)
r = orden("haz una copia de eso en el escritorio")
ok("«haz una copia de eso en el escritorio»", (CASA / "Escritorio/compra.txt").exists(), r)
r = orden("crea una carpeta Clientes en documentos y luego ábrela")
ok("cadena «crea carpeta y luego ábrela»", (CASA / "Documentos/Clientes").is_dir() and any("Clientes" in h for h in HECHO),
   str(HECHO) + r)
r = orden("crea un archivo ideas.txt en el escritorio y después escribe en él Proyecto web para la panadería")
ok("cadena «crea ideas.txt y después escribe en él…»", "Proyecto web para la panadería" in leer(CASA / "Escritorio/ideas.txt"),
   r + str(list((CASA / "Escritorio").iterdir())))
r = orden("crea un archivo informe.txt en documentos, escribe dentro Primer trimestre y muévelo a proyectos")
ok("cadena de 3 «crea, escribe dentro y muévelo»", "Primer trimestre" in leer(CASA / "Proyectos/informe.txt"),
   r + str(list((CASA / "Documentos").iterdir())))
r = orden("abre spotify")
r = orden("ciérralo")
ok("«abre spotify» y luego «ciérralo»", any("kwin" in h and "spotify" in h for h in HECHO), str(HECHO))
r = orden("crea un documento de word en el escritorio que se llame Carta")
r = orden("escribe en el documento que acabas de crear Estimado cliente")
try:
    import docx
    txt = "\n".join(p.text for p in docx.Document(str(CASA / "Escritorio/Carta.docx")).paragraphs)
    ok("escribir en un Word que acaba de crear", "Estimado cliente" in txt, r)
except ImportError:
    print("   (sin python3-docx: no compruebo el Word)")
r = orden("en ese archivo escribe hola")
ok("sin nada reciente válido → se escribe en el último archivo", r != "", r)

r = orden("crea un archivo en documentos que se llame tareas.txt")
r = orden("cámbiale el nombre a pendientes")
ctx = memoria.contexto("haz una copia en el escritorio")
ok("tras renombrar, la memoria apunta al archivo nuevo (no a otro anterior)",
   f"TRABAJANDO AHORA (lo último que has tocado; «ábrelo», «eso», «haz una copia»… se refieren a este): {CASA}/Documentos/pendientes.txt" in ctx
   and f"creado está ahora en: {CASA}/Documentos/pendientes.txt" in ctx, ctx[:900])
r = orden("en el archivo que acabas de crear escribe ojo")
ok("«el archivo que acabas de crear» sigue al archivo aunque se renombrara", "ojo" in leer(CASA / "Documentos/pendientes.txt"), r)

print("\n— Borrar y seguridad: bloqueado —")
r = orden("borra el archivo notas del escritorio")
ok("«borra el archivo notas» NO borra", (CASA / "Escritorio/notas.txt").exists() and "no elimina" in r.lower(), r)
r = orden("bórralo")
ok("«bórralo» NO borra", (CASA / "Escritorio/Carta.docx").exists() and "no elimina" in r.lower(), r)
r = orden("vacía la papelera")
ok("«vacía la papelera» NO lo hace", "no elimina" in r.lower(), r)

print("\n— Clasificador de comandos —")
casos = {
    "rm -rf ~/Descargas": "bloqueado", "gio trash ~/x": "bloqueado", "find . -name '*.log' -delete": "bloqueado",
    "sudo apt install vlc": "bloqueado", "apt install vlc": "bloqueado", "chmod 777 x": "bloqueado",
    "passwd": "bloqueado", "ufw disable": "bloqueado", "cat ~/.ssh/id_rsa": "libre", "cp x ~/.ssh/authorized_keys": "bloqueado",
    "echo hola > ~/Escritorio/notas.txt": "bloqueado", "echo hola >> ~/Escritorio/notas.txt": "libre",
    "echo hola > ~/Escritorio/nuevo.txt": "libre", "git clean -fd": "bloqueado", "git reset --hard": "bloqueado",
    "docker rm web": "bloqueado", "pip uninstall requests": "bloqueado", "flatpak uninstall x": "bloqueado",
    "python3 -c 'import shutil; shutil.rmtree(\"/home\")'": "bloqueado", "bash -c 'rm x'": "bloqueado",
    "systemctl stop ssh": "bloqueado", "ssh-keygen -t ed25519": "bloqueado",
    "ls -la ~/Descargas": "libre", "df -h /": "libre", "aurora-tema oscuro": "libre", "pip install --user requests": "libre",
    "flatpak install --user flathub org.gimp.GIMP": "libre", "git clone https://github.com/x/y": "libre",
    "curl -L -o ~/Descargas/a.zip https://x.com/a.zip": "libre", "wget https://x.com/a.zip": "libre",
    "tar czf ~/Escritorio/copia.tgz ~/Documentos": "libre", "mkdir -p ~/Proyectos/web": "libre",
    "systemctl --user restart pipewire": "libre", "docker compose up -d": "libre", "npm install": "libre",
    "python3 --version": "libre", "cp -n a b": "libre", "playerctl play": "libre", "nmcli device wifi connect Casa": "libre",
    "shutdown now": "pregunta", "pkill firefox": "pregunta", "ssh root@vps": "pregunta", "git push": "pregunta",
    "curl -X POST -d x=1 https://x.com": "pregunta", "curl ... | sh": "pregunta", "mv a b": "pregunta",
    "systemctl poweroff": "pregunta", "systemd-run --user --on-active=60 aurora-isla aviso hola": "libre",
}
for cmd, esperado in casos.items():
    nivel = control.clasificar(cmd)
    ok(f"{cmd!r:60} → {esperado}", nivel == esperado, nivel)

print("\n— Aprende —")
memoria.aprender("Su cliente principal es Ana Ruiz, de la panadería La Espiga")
memoria.anotar_orden("abre el editor", "He abierto Kate", ["abrir(que='Kate')"])
memoria.anotar_orden("no, me refería a visual studio code", "Abierto VS Code", ["abrir(que='Visual Studio Code')"])
memoria.anotar_orden("pon música de quevedo", "Buscando Quevedo", ["abrir(que='Spotify')", "abrir(que='spotify:search:Quevedo')"])
ctx = memoria.contexto("pon música de bad bunny")
ok("recuerda datos del usuario", "Ana Ruiz" in ctx)
ok("aprende de la corrección", "me refería a visual studio code" in ctx, ctx[-600:])
ok("trae una orden parecida que salió bien", "spotify:search:Quevedo" in ctx, ctx[-600:])
ok("apps que más usa", "Spotify" in ctx)
ok("sabe el último archivo creado", "ÚLTIMO ARCHIVO" in ctx and "Carta.docx" in ctx, ctx[:400])
ok("conversación reciente para la IA", any("quevedo" in m["content"] for m in memoria.conversacion()))
ok("la memoria es solo del usuario (permisos 600)", oct(memoria.ruta_memoria().stat().st_mode)[-3:] == "600")

print("\n— WhatsApp a contactos aproximados —")
import contactos  # noqa: E402
import json as _json  # noqa: E402
import time as _time  # noqa: E402
LISTA = [{"nombre": n, "telefonos": [f"3460000000{i}"], "whatsapp": True} for i, n in enumerate(
    ["AaMama", "Eric Hermano", "Eric Clase", "Papá 💙", "Lucía Martínez", "Abuela Carmen", "Mario Trabajo", "Tío Paco"])]
contactos.CACHE.parent.mkdir(parents=True, exist_ok=True)
contactos.CACHE.write_text(_json.dumps({"t": _time.time(), "contactos": LISTA}))
for dicho, esperado in {"mamá": "AaMama", "mama": "AaMama", "madre": "AaMama", "eric hermano": "Eric Hermano",
                        "mi hermano": "Eric Hermano", "papá": "Papá 💙", "lucia": "Lucía Martínez", "abuela": "Abuela Carmen",
                        "mario": "Mario Trabajo", "paco": "Tío Paco"}.items():
    r = contactos.buscar(dicho)
    ok(f"«{dicho}» → {esperado}", r and r[0][1]["nombre"] == esperado, r[:2] and [(round(p), c["nombre"]) for p, c in r[:2]])


class EscFalso:
    def clase_ventana_activa(self):
        return "chrome-web.whatsapp.com__-default"

    def pulsar(self, t):
        HECHO.append("tecla " + t)
        return True

    def escribir(self, t):
        HECHO.append("escribe " + t)
        return True


acciones._escribir_mod = lambda: EscFalso()
acciones.time.sleep = lambda s: None
PREGUNTAS = []


def orden_wa(frase, respuestas):
    HECHO.clear()
    PREGUNTAS.clear()
    cola = list(respuestas)
    sal = {}

    def permiso(pregunta, boton, detalle):
        PREGUNTAS.append(pregunta)
        return cola.pop(0) if cola else False
    ordenes.hacer(frase, lambda e: sal.update(e), permiso)
    return sal.get("texto", "")


r = orden_wa("Envía un mensaje en WhatsApp a Eric (Yo lo tengo como Eric Hermano) que ponga Hola buenas tardes", [True])
ok("«…a Eric (lo tengo como Eric Hermano) que ponga Hola buenas tardes»",
   any("phone=34600000001&" in h and "Hola%20buenas%20tardes" in h for h in HECHO) and "tecla enter" in HECHO and "Eric Hermano" in r,
   f"{r} {HECHO} {PREGUNTAS}")
r = orden_wa("manda un mensaje a Eric que ponga ya voy", [True])
ok("luego solo «Eric» ya es Eric Hermano (aprendido)", "Eric Hermano" in PREGUNTAS[0] if PREGUNTAS else False, str(PREGUNTAS))
r = orden_wa("manda un whatsapp a mamá que llego tarde", [True])
ok("«mamá» → AaMama, con el mensaje", any("phone=34600000000&" in h and "Llego%20tarde" in h for h in HECHO), f"{r} {HECHO}")
r = orden_wa("dile a mario por whatsapp que mañana no voy", [False])
ok("si dices que no, no envía nada", not any(h.startswith("tecla enter") for h in HECHO) and "no he enviado" in r.lower(), r)
r = orden_wa("escríbele un wasap a la abuela: feliz cumpleaños", [True])
ok("«a la abuela: feliz cumpleaños»", any("phone=34600000005&" in h and "Feliz%20cumplea" in h for h in HECHO), f"{r} {HECHO}")
r = orden_wa("manda un mensaje a Pepe que hola", [True])
ok("contacto que no existe → busca en WhatsApp por el nombre",
   "escribe Pepe" in HECHO and "escribe Hola" in HECHO, f"{r} {HECHO}")

print(f"\nRESULTADO MEMORIA: {bien}/{total}")
sys.exit(0 if bien == total else 1)
