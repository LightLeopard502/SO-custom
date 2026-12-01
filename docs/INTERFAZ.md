# Interfaz «Aurora»

La cara visual de SO-custom: lo mejor de Mac (barra superior, dock, ventanas limpias) y lo mejor de Windows (atajos, colocar ventanas, abrir `.exe`), con la IA **Auraxia** integrada.

Se instala con el módulo `interfaz` (forma parte de `./instalar.sh`, o solo ella con `./instalar.sh --solo interfaz`). Necesita **Kubuntu 26.04 LTS** (KDE Plasma 6).

![Escritorio en modo oscuro, con Auraxia](capturas/1-escritorio-oscuro.png)

![Escritorio en modo claro](capturas/2-escritorio-claro.png)

![Isla dinámica con la música abierta](capturas/4-isla-dinamica.png)

![Inicio de sesión](capturas/5-inicio-sesion.png)

> Capturas reales de Kubuntu 26.04 en un entorno de pruebas (en inglés porque ese entorno no tenía el idioma español; en tu PC saldrá en español). Algunas apps del dock eran de prueba.

---

## Qué trae

| Parte | Qué es |
|---|---|
| **Encendido, inicio de sesión y carga** | Nada de Kubuntu: al encender, el logo de Aurora con una barra de colores; al iniciar sesión, reloj grande, tu inicial (o tu foto) y la contraseña en una pastilla de cristal, en claro u oscuro según la hora; al entrar, «Hola, (tu nombre)» con una barra. La pantalla de bloqueo usa el fondo de Aurora con el reloj de Plasma. |
| **Fondo aurora** | Aurora boreal sobre montañas. Tiene versión de día (clara) y de noche (oscura) y cambia sola con el tema. |
| **Modo claro / oscuro automático** | Claro de 8:00 a 20:00 y oscuro el resto. Cambia colores, ventanas y fondo a la vez. |
| **Ventanas estilo Mac** | Botones rojo/amarillo/verde a la izquierda (al pasar el ratón se ve ✕ − +), sombra suave y **las 4 esquinas redondeadas en todas las ventanas** (también Chrome, VS Code o Claude), con la forma suave de Apple. |
| **Isla dinámica** | Pastilla negra en el centro de la barra de arriba que crece con animación cuando pasa algo: **música** de cualquier app (Spotify, Chrome, VLC…) con portada y, al pasar el ratón, controles y barra de progreso; **volumen**; **descargas** en curso y «Descarga completa» (clic para abrir); **Auraxia** pensando y su respuesta (clic para abrirla); y tus **servidores** si se caen o vuelven. Los avisos normales de las apps siguen saliendo en la esquina. |
| **Barra superior** | Logo (abre el menú de apps), **menú de la app activa** (Archivo, Editar…), Auraxia, iconos del sistema y la fecha y hora. |
| **Dock** | Flotante, centrado, **translúcido con efecto cristal** (como en Mac), iconos grandes (propios, diseñados para Aurora) y **sin recuadros**: como en Mac, las apps abiertas solo llevan un puntito debajo (más marcado en la que estás usando). Archivos, Auraxia, Claude, Google Chrome, terminal, VS Code, LibreOffice, Spotify, Steam, Ajustes y, tras una rayita fina (como en Mac), Descargas y Papelera. Solo aparecen las apps que tengas instaladas. |
| **Auraxia** | La IA del sistema. Modo **Local** (Ollama, gratis y privado) o **Nube** (Claude, más potente, necesita tu clave de la API). Botones rápidos: explicar lo copiado, comando de Linux, escribir un correo, idea de automatización. |
| **Widgets** | **IA local** (si Ollama está activo, modelo cargado y memoria de la gráfica), **Servidores** (tus VPS: encendido, ping y si responde la web de n8n), **Proyectos recientes** (tus carpetas con Git: rama, cambios y abrir en VS Code con un clic) y **notas**. |
| **Programas de Windows** | Doble clic en un `.exe` o `.msi` y se abre con Wine. Si falla, te explica que pruebes con Bottles. |
| **Google Chrome** | Instalado de serie y como navegador predeterminado (Firefox se queda como alternativa). |
| **Fuentes** | Inter para todo el sistema y JetBrains Mono para código y terminal. |

## Atajos de teclado

`Super` es la tecla de Windows.

| Atajo | Qué hace | Viene de |
|---|---|---|
| `Super + Espacio` | Abre / esconde **Auraxia** | Mac (Spotlight) |
| `Alt + Espacio` | Buscador (apps, archivos, cálculos…) | Mac |
| `Super + E` | Explorador de archivos | Windows |
| `Super + V` | Historial del portapapeles | Windows |
| `Super + ← / →` | Ventana a media pantalla | Windows |
| `Super + ↑ / ↓` | Maximizar / restaurar | Windows |
| Arrastrar ventana al borde | Media pantalla o maximizar | Windows |
| `Alt + Tab` | Cambiar de ventana (con miniaturas) | Windows y Mac |
| `Super + W` | Ver todas las ventanas | Mac (Mission Control) |
| `Ctrl + Shift + Esc` | Monitor del sistema (administrador de tareas) | Windows |
| `Super + Shift + S` | Captura de una zona de la pantalla | Windows |
| `Super + L` | Bloquear | Windows |
| `Ctrl + T` (en Archivos) | Nueva pestaña | Windows y Mac |

## Cambiar cosas

| Quiero… | Cómo |
|---|---|
| Tema claro u oscuro fijo | `aurora-tema claro` o `aurora-tema oscuro`. Volver al automático: `aurora-tema auto`. También está en el menú: **"Cambiar modo claro/oscuro"** (clic derecho para más opciones). |
| Cambiar las horas del modo automático | Edita `~/.config/aurora/tema.conf` (`CLARO_DESDE=8`, `OSCURO_DESDE=20`). |
| Añadir mi VPS al widget | Botón **Añadir mi VPS** del widget, o edita `~/.config/aurora/servidores.conf`. Una línea por servidor: `nombre  ip  https://web-a-comprobar`. |
| Que mis proyectos salgan en el widget | Guárdalos en la carpeta `~/Proyectos` (con Git). |
| Usar Auraxia en modo Nube | En Auraxia, botón ⚙ → pega tu clave de la API de Anthropic. Se guarda solo en tu PC. |
| Cambiar el modelo local de Auraxia | Auraxia → ⚙ → "Modelo local". Antes descárgalo: `ollama pull <modelo>`. |
| Quitar o añadir apps del dock | Clic derecho en un icono → "Desanclar", o arrastra una app del menú al dock. |
| Configurar la isla dinámica | Edita `~/.config/aurora/isla.conf` (1 = sí, 0 = no: música, volumen, descargas, servidores, Auraxia y si se ve en reposo) y ejecuta `aurora-isla reiniciar`. |
| Mandar un aviso a la isla (desde un script o por SSH) | `aurora-isla aviso "Título" "Texto"` |
| Personalizar el dock | Clic derecho en el dock → **Mostrar opciones del panel**: tamaño, esconderse solo, flotante, opacidad. |
| Volver al escritorio de antes | `~/.local/share/aurora/copias/<fecha>/restaurar.sh` y cierra sesión. |

## Limitaciones conocidas (versión 1)

- **El dock no tiene efecto lupa** (los iconos no crecen al pasar el ratón). Plasma 6 no lo permite todavía sin programas externos que lo hacen ir menos fluido; se priorizó la fluidez.
- **Esquinas redondeadas**: usan el efecto «Rounded Corners» de KWin, que se instala desde el repositorio de su autor. Si algún día no está disponible para tu versión de Kubuntu, el instalador lo avisa y las ventanas de KDE quedan con solo la parte de arriba redondeada.
- **Pantalla de encendido en máquinas virtuales**: VirtualBox a veces no tiene modo gráfico tan pronto y enseña la versión de texto («Aurora» con puntos de colores). En el PC real sale la gráfica.
- **El menú de la barra superior no funciona con todas las apps.** Va con las apps de KDE y LibreOffice; Firefox, VS Code, Claude y otras apps "web" siguen mostrando su menú dentro de la ventana.
- **Vista previa con la barra espaciadora** (Quick Look de Mac): todavía no. En Archivos, `F11` abre el panel de información con vista previa.
- **En una máquina virtual va más lento** porque no tiene la gráfica. En el PC real con la RTX 4060 va fluido.
- **No todos los `.exe` funcionan**: Wine abre la mayoría de programas e instaladores, pero no los que tienen antitrampas o dependen de partes muy concretas de Windows.

## Dónde está cada cosa (para tocar el código)

```
interfaz/
├── auraxia/        ← la app de Auraxia (Python + Qt) y el logo de la mariposa
├── bin/            ← comandos: auraxia, aurora-tema, aurora-exe, aurora-estado, aurora-isla
├── isla/           ← la isla dinámica (Python + QML)
├── arranque/       ← encendido (Plymouth), inicio de sesión (SDDM) y pantalla de carga
├── colores/        ← esquemas de color AuroraClaro y AuroraOscuro
├── ventanas/       ← bordes de ventana estilo Mac (generados con herramientas/generar-ventanas.py)
├── iconos/Aurora/  ← iconos propios del dock (el resto viene de Papirus)
├── fondos/Aurora/  ← el fondo en versión día y noche
├── widgets/        ← widgets de escritorio (Servidores, Proyectos, IA local)
├── plasma/         ← disposición: barra superior, dock y widgets
├── plasma-tema/    ← tema «Aurora» del dock (generado con herramientas/generar-dock.py)
├── aplicaciones/   ← lanzadores (.desktop)
└── systemd/        ← temporizador del modo claro/oscuro automático
```

## Novedades (1-dic, tarde): barras como las del Mac

- **Barra de arriba** fina (28 px) y esmerilada, sin bordes: logo de Aurora monocromo (su menú), **nombre de la app activa en negrita** (al pulsarlo: ocultar, maximizar, cerrar, forzar salida), sus menús (Archivo, Edición…), y a la derecha solo iconos finos del color del texto (notificaciones, portapapeles, wifi, sonido, batería), **lupa** (buscar), **Auraxia** (mariposa monocroma) y la fecha. Sin la flechita de iconos ocultos.
- **Dock** como el del Mac: cristal muy redondeado, iconos más grandes y juntos, un **punto** bajo las apps abiertas y una **rayita** antes de Descargas y Papelera.
- **Widgets**: se colocan solo la primera vez; si quitas o mueves alguno, ya no vuelven al reiniciar ni al reinstalar. Para recolocarlos todos: `AURORA_WIDGETS=1 ./instalar.sh --solo interfaz`.

## Novedades (1-dic): más cerca de la maqueta v5

- **Lanzador de aplicaciones** a pantalla completa (estilo Launchpad): tecla `Super` o el icono de cuadritos del dock. Abajo a la derecha tiene Bloquear, Cerrar sesión, Suspender, Reiniciar y Apagar.
- **Menú del logo** (arriba a la izquierda, como el menú del Mac): Acerca de este equipo, Preferencias, Aplicaciones, Suspender, Reiniciar, Apagar, Bloquear y Cerrar sesión. Escribe para buscar y pulsa Enter. Comando: `aurora-apps`.
- **Iconos propios en todo el sistema**: las apps principales usan los iconos de Aurora; el resto (y los de Preferencias) van sobre una placa redondeada para que todo se vea igual.
- **Preferencias del sistema > Ajustes rápidos**: los temas se llaman «Aurora claro», «Aurora oscuro» y «Automático».
- **Tarjetas de cristal**: ventanas emergentes de la barra, bocadillos y widgets con esquinas redondeadas y fondo translúcido. Los menús de clic derecho también son translúcidos.
- **Menú del escritorio más simple**: sin opciones técnicas (se deja «Entrar en el modo de edición»).
- **Widgets nuevos**: Auraxia (con sugerencias de un clic), Calendario, Tu equipo (CPU, RAM y gráfica), Red, Portapapeles (con Resumir/Traducir/Explicar), Foco (temporizador de 25 min), Servidores y Proyectos.
  - **Quitar un widget**: clic derecho encima > «Quitar».
  - **Moverlo o cambiar su tamaño**: clic derecho en el escritorio > «Entrar en el modo de edición», arrastra y pulsa «Hecho».
  - **Añadir widgets**: en el modo de edición, «Añadir widgets».
- **Isla flotante**: flota debajo de la barra con sombra suave. En reposo es una cápsula pequeña con la mariposa de Auraxia (al pasar el ratón ofrece «Pregúntale a Auraxia»); crece con muelle cuando pasa algo. Para esconderla en reposo: `MOSTRAR_SIEMPRE=0` en `~/.config/aurora/isla.conf`.
- **Letras nítidas** en monitores 2K/4K (suavizado y subpíxel).
- **Rendimiento** (módulo `rendimiento`): memoria comprimida (zram), arranque más rápido, menos procesos y juegos con menos latencia. Se quita con `aurora-rendimiento quitar`.
