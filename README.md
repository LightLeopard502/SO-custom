# SO-custom

Un sistema operativo personalizado basado en **Kubuntu (Linux)**: aspecto inspirado en Mac, funciones prácticas de Windows y equipado para trabajar con **IA**, programación y automatizaciones.

Está optimizado sobre todo para este PC:

| Pieza | Modelo |
|---|---|
| Memoria RAM | 16 GB |
| Tarjeta gráfica | NVIDIA RTX 4060 (8 GB de VRAM) |

> **Estado actual (versión 0.1):** es un **script de instalación** que se ejecuta sobre un Kubuntu recién instalado y lo deja preparado. Más adelante se convertirá en una **ISO** (un instalador propio).
> La **parte visual «Aurora»** ya está incluida (versión 1): barra superior y dock estilo Mac, ventanas con botones de colores, modo claro/oscuro automático, la IA **Auraxia**, widgets útiles y abrir `.exe` con doble clic. Necesita **Kubuntu 26.04 LTS** (KDE Plasma 6).

---

## ¿Qué instala?

El script está dividido en **módulos** (partes independientes). Se ejecutan en este orden:

| Módulo | Qué hace |
|---|---|
| `sistema` | Actualiza Kubuntu, activa los repositorios extra y el soporte de 32 bits, e instala utilidades básicas (`htop`, `nvtop` para ver la gráfica, etc.). |
| `nvidia` | Instala el **driver propietario de NVIDIA** recomendado para tu RTX 4060. Ofrece también el **CUDA Toolkit** (opcional: PyTorch y Ollama ya traen su propio CUDA). En una máquina virtual se salta solo. |
| `desarrollo` | **Git**, **Python 3** (con `venv` y `pipx`), **Node.js 24 LTS** y **Visual Studio Code**. |
| `docker` | **Docker** y **Docker Compose** desde el repositorio oficial, y te permite usarlo sin `sudo`. |
| `ia` | **Ollama** (modelos de IA tipo ChatGPT en tu PC) y **PyTorch con CUDA** en `~/ia/pytorch`. Pregunta si quieres descargar un modelo (por defecto `qwen3.5:9b`, 6,6 GB, cabe entero en 8 GB de VRAM, entiende imágenes y sabe usar herramientas). Si quieres, también la app **Imágenes**: crea fotos, logos y fondos en tu propio PC (gráfica NVIDIA, unos 12 GB de descarga) y vídeos cortos sin sonido (unos 13 GB más). |
| `apps` | **Flatpak + Flathub** (integrado en Discover), **Google Chrome** (predeterminado) y **Firefox**, **LibreOffice** en español, **VLC**, **Spotify** (en el dock), **Dropbox** (app oficial) y **Steam**. **WhatsApp** va con la interfaz (como app de WhatsApp Web, en el dock). |
| `claude` | **Claude Desktop** (app oficial, en **beta** para Linux: chat, Claude Code y Cowork) y **Claude Code** (Claude en la terminal). Ambos desde el repositorio oficial de Anthropic. |
| `movil` | **Mi móvil**: la pantalla de tu móvil Android en una ventana del PC, con sus apps, manejándolo con el ratón y el teclado y con su sonido (scrcpy). **Sin cable** por tu red (emparejas una vez con un código QR) o **con cable USB**. Y **KDE Connect**: avisos del móvil, archivos y portapapeles. |
| `windows` | **Wine** (abrir `.exe`), **Winetricks**, **Bottles** (gestor fácil de programas de Windows) y **ProtonUp-Qt** (versiones mejoradas de Proton para juegos). |
| `vps` | **SSH**, `rsync`, `sshfs`, una **llave SSH** y, si quieres, el acceso directo `ssh vps` y un contexto de Docker para manejar tu VPS desde el PC. |
| `rendimiento` | **Fluidez**: memoria comprimida (zram), arranque más rápido, menos procesos en segundo plano, procesador en modo rendimiento y juegos con menos latencia. Se quita con `aurora-rendimiento quitar`. |
| `interfaz` | **Aspecto Aurora**: fondo de aurora boreal (día/noche), colores claro/oscuro que cambian solos según la hora, ventanas con los 3 botones de colores a la izquierda, barra superior con el menú de la app activa, **dock** flotante con iconos propios, **Auraxia** (IA del sistema, `Super+Espacio`), **lanzador de apps a pantalla completa** (tecla `Super`), iconos propios en todo el sistema, temas «Aurora claro/oscuro» en Preferencias, tarjetas de cristal, widgets (Auraxia, Calendario, Tu equipo, Red, Servidores, Proyectos, Portapapeles, Foco, notas; se mueven y quitan con clic derecho), atajos de Windows y Mac y **`.exe` con doble clic**. Guarda copia de tu escritorio para poder volver atrás. Ver [docs/INTERFAZ.md](docs/INTERFAZ.md). |

**n8n no se instala en el PC.** Irá en un VPS (un servidor en Internet) para que tus automatizaciones estén siempre encendidas. El módulo `vps` prepara tu PC para gestionarlo.

---

## Cómo usarlo

> ⚠️ **La primera vez, pruébalo en una máquina virtual**, no en tu PC de verdad. Tienes la guía paso a paso en **[docs/PROBAR-EN-VM.md](docs/PROBAR-EN-VM.md)**.

En un Kubuntu recién instalado, abre **Konsole** (la terminal) y escribe:

```bash
sudo apt install -y git
git clone https://github.com/LightLeopard502/SO-custom.git
cd SO-custom
./instalar.sh --simular
```

`--simular` **no instala nada**: solo te enseña lo que haría. Si todo se ve bien:

```bash
./instalar.sh
```

El script te irá preguntando antes de cada cambio grande. Pulsar **Intro** elige la respuesta recomendada (la que está en mayúscula: `[S/n]` = sí, `[s/N]` = no).

Al terminar, **reinicia** el PC y comprueba que todo funciona:

```bash
./comprobar.sh
```

### Todas las opciones

| Comando | Para qué sirve |
|---|---|
| `./instalar.sh` | Instala todo, preguntando antes de lo importante. |
| `./instalar.sh --simular` | Enseña qué haría, sin tocar nada. |
| `./instalar.sh --lista` | Muestra los módulos disponibles. |
| `./instalar.sh --solo docker` | Instala solo un módulo. Varios: `--solo ia,apps`. |
| `./instalar.sh --si` | Responde "sí" a todo automáticamente (las descargas opcionales grandes siguen en "no"). |
| `./comprobar.sh` | Revisa qué está instalado y funcionando. No cambia nada. |

### ¿Y si lo ejecuto dos veces?

No pasa nada. El script **comprueba antes de hacer** cada cosa: lo que ya está instalado se salta (verás `✔ ... ya estaba instalado`). Si algo falla a medias (por ejemplo, se corta Internet), simplemente vuelve a ejecutarlo.

### ¿Dónde veo qué ha pasado?

Cada ejecución guarda un registro completo en `~/.local/state/so-custom/`. Si algo falla, el propio script te dice qué archivo mirar. Puedes pasarle ese archivo a Claude para que te ayude.

---

## Después de instalar

- **Claude:** ábrelo desde el menú (Claude Desktop) o escribe `claude` en una terminal (Claude Code). La versión de Linux es beta: aún no tiene "uso del ordenador" ni dictado por voz.
- **IA local:** escribe `ollama run qwen3.5:9b` para hablar con el modelo (si no lo descargaste, se descarga la primera vez).
- **PyTorch:** `source ~/ia/pytorch/bin/activate` y luego `python`.
- **Programas de Windows:** abre **Bottles** desde el menú, o haz doble clic en un `.exe` para abrirlo con Wine.
- **Juegos de Windows en Steam:** Steam > Ajustes > Compatibilidad > activar *Steam Play*.
- **Tu VPS:** cuando lo tengas, ejecuta `./instalar.sh --solo vps` y responde "sí" a configurar los datos. Después:
  - `ssh-copy-id vps` (una vez, para entrar sin contraseña)
  - `ssh vps` para entrar
  - `docker --context vps ps` para ver los contenedores del VPS (por ejemplo, n8n)

---

## Estructura del proyecto

```
SO-custom/
├── instalar.sh          ← el script principal (el que ejecutas)
├── comprobar.sh         ← revisa que todo funciona
├── lib/
│   └── comun.sh         ← funciones de ayuda (mensajes, preguntas, instalar sin repetir...)
├── modulos/             ← una parte del sistema por archivo, en orden
│   ├── 00-sistema.sh
│   ├── 10-nvidia.sh
│   ├── 20-desarrollo.sh
│   ├── 30-docker.sh
│   ├── 40-ia.sh
│   ├── 50-apps.sh
│   ├── 55-claude.sh
│   ├── 60-windows.sh
│   ├── 70-vps.sh
│   └── 90-interfaz.sh   ← la parte visual (Aurora)
├── interfaz/            ← todo lo de Aurora: Auraxia, iconos, fondo, colores, ventanas, widgets...
└── docs/
    ├── PROBAR-EN-VM.md  ← cómo probarlo de forma segura
    └── INTERFAZ.md      ← qué trae Aurora, atajos y cómo cambiar cosas
```

Para añadir algo nuevo en el futuro basta con crear otro archivo en `modulos/` (por ejemplo `80-loquesea.sh`) con una función `modulo_loquesea`.

## Próximos pasos

1. Probar la interfaz Aurora en VirtualBox y pulir lo que no convenza.
2. Probarlo en el PC real (RTX 4060).
3. Convertirlo en una ISO instalable.

## Licencia

Copyright © 2026 Jose Miguel (LightLeopard502).

El código de este proyecto (scripts, interfaz Aurora y Auraxia) se publica con la [licencia GPL-3.0](LICENSE). Cualquiera puede usarlo, estudiarlo y modificarlo, pero si reparte una versión (modificada o no) tiene que publicar también su código con la misma licencia y mantener el aviso de autoría. Nadie puede convertirlo en un programa cerrado.

Los programas y recursos de terceros que el instalador descarga o usa (Kubuntu, KDE Plasma, controladores de NVIDIA, Ollama y sus modelos, Wine, las fuentes Sora, Inter y JetBrains Mono, Spotify, Chrome, etc.) **no** están cubiertos por esta licencia: cada uno mantiene la suya.

Los nombres y logotipos «Aurora» y «Auraxia» no se ceden con esta licencia.
