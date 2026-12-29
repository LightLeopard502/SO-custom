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
| **Movimiento** | Todo se mueve igual, como con un muelle suave: las ventanas salen de su icono del dock, se maximizan y se colocan sin saltos aunque cambies de idea a mitad; **Aplicaciones** reparte los iconos desde su botón. Si quitas las animaciones en Ajustes, no se mueve nada. |
| **Vistas previas en el dock** | Para el ratón medio segundo en una app abierta y salen sus ventanas en una tarjeta de cristal; al pasar a otra app la tarjeta viaja con el ratón. Clic: trae esa ventana; ×: la cierra. Al arrastrar un icono, los demás se apartan. |
| **Auraxia** | La IA del sistema. Modo **Local** (Ollama, gratis y privado) o **Nube** (Claude, más potente, necesita tu clave de la API). Botones rápidos: explicar lo copiado, comando de Linux, escribir un correo, idea de automatización. |
| **Widgets** | **IA local** (si Ollama está activo, modelo cargado y memoria de la gráfica), **Servidores** (tus VPS: encendido, ping y si responde la web de n8n), **Proyectos recientes** (tus carpetas con Git: rama, cambios y abrir en VS Code con un clic) y **notas**. |
| **Programas de Windows** | Doble clic en un `.exe` o `.msi` y se abre con Wine. Si falla, te explica que pruebes con Bottles. |
| **Google Chrome** | Instalado de serie y como navegador predeterminado (Firefox se queda como alternativa). |
| **Fuentes** | Inter para todo el sistema y JetBrains Mono para código y terminal. |

## Atajos de teclado

`Super` es la tecla de Windows.

| Atajo | Qué hace | Viene de |
|---|---|---|
| `Super + Espacio` | **Buscador** (apps, archivos, acciones, portapapeles) | Mac (Spotlight) |
| `Super + A` | Abre / esconde **Auraxia** | — |
| `Super + E` | Explorador de archivos | Windows |
| `Super + V` | Historial del portapapeles | Windows |
| `Super + ← / →` | Ventana a media pantalla | Windows |
| `Super + ↑ / ↓` | Maximizar / restaurar | Windows |
| Arrastrar ventana al borde | Media pantalla o maximizar; al lado pregunta qué ventana poner | Windows |
| Arrastrar ventana a la isla | Colocarla: entera, mitades, dos tercios, tercios o cuartos | — |
| `Alt + Tab` | Cambiar de ventana (tira de cristal con miniaturas) | Windows y Mac |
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
| Configurar la isla dinámica | `aurora-isla ajustes` (o búscalo como «Isla»): casillas para encender o apagar cada cosa, tu ciudad y otras ciudades. Por dentro guarda `~/.config/aurora/isla.conf`. |
| Avisos de Google Calendar en la isla | `aurora-isla calendario`: asistente de 3 pasos para pegar la «dirección secreta en formato iCal» de tu calendario. Sin eso, esta función queda apagada. |
| Enseñar una tarea mía en la isla | `aurora-isla progreso "Copiando backups" [porcentaje]` y al acabar `aurora-isla progreso fin "Backups listos"`. |
| Abrir WhatsApp al encender | `aurora-isla ajustes` → «Abrir WhatsApp al encender el PC». |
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
├── bin/            ← comandos: auraxia, aurora-tema, aurora-exe, aurora-estado, aurora-isla, aurora-whatsapp, aurora-movil, aurora-dropbox
├── movil/          ← «Mi móvil»: asistente y apertura de la pantalla del móvil (Python + QML, usa scrcpy)
├── isla/           ← la isla dinámica (Python + QML): isla.py, vigilantes.py (qué vigila), ajustes.py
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

## Novedades (3-dic, tarde): funciones nuevas

- **Dictado por voz (Super+D):** hablas y el texto se escribe donde esté el cursor, en cualquier app
  (también en la terminal). Termina solo cuando te callas 2 segundos, o pulsando Super+D otra vez.
  Usa Whisper (`large-v3-turbo`) en la RTX, sin internet; sin gráfica usa `small` en el procesador.
  La isla enseña «Escuchando…» con la onda real del micro y luego «Escrito · N palabras».
  Probar el micro: `aurora-dictado probar`. Ajustes: `~/.config/aurora/dictado.conf`.
  «Mostrar el escritorio» pasa a Super+Ctrl+D. Si algún atajo se pierde, `aurora-atajos` los vuelve a poner (`aurora-atajos ver` enseña cómo están).
- **Órdenes por voz para Auraxia (Super+Mayús+D):** dices lo que quieres y Auraxia lo hace: «abre Spotify»,
  «siguiente canción», «pausa», «sube el volumen», «volumen al 40», «brillo al 70», «modo oscuro», «abre YouTube»,
  «busca recetas de pasta», «escribe hola qué tal», «bloquea el PC»... Con el dictado normal (Super+D) las
  órdenes cortas y claras también se hacen («Abre Spotify», «Siguiente canción»; frase de 7 palabras como mucho,
  que empieza por un verbo de orden y, si es abrir una app, que esa app exista); lo demás se escribe. También vale
  empezar con «Auraxia, ...». Para desactivarlo: ORDENES_AUTO=0 en ~/.config/aurora/dictado.conf. Las órdenes de siempre se hacen al momento con reglas (`interfaz/dictado/ordenes.py`);
  el resto lo hace la IA local con el control del PC. Apagar, reiniciar, cerrar sesión, borrar o enviar se
  preguntan SIEMPRE en la isla (di «sí» o pulsa el botón; sin respuesta en 20 s no se hace).
  Probar sin ejecutar nada: `python3 /usr/local/share/aurora/dictado/ordenes.py "abre spotify"`.
- **Captura inteligente (Super+Shift+S):** la pantalla se congela, eliges una zona y: Copiar texto
  (OCR con tesseract, sin internet) · Traducir · Preguntar a Auraxia (la IA mira la imagen) ·
  Copiar imagen · Guardar (Imágenes/Capturas). La captura normal de Spectacle sigue en Super+Mayús+Impr.
- **Auraxia controla el PC:** interruptor «Control del PC» en Auraxia. Abre apps, cambia ajustes,
  busca archivos, pone recordatorios, mira la pantalla, escribe y pulsa teclas. Lo que borra, mueve,
  instala, usa sudo, apaga o envía algo fuera **siempre pregunta antes** enseñando el comando
  (ver `necesita_permiso` en `auraxia/control.py`). Lo borrado va a la papelera. La isla enseña
  «Auraxia está usando el PC · Parar».
- **IA local:** el modelo por defecto pasa a `qwen3.5:9b` (6,6 GB, cabe en los 8 GB de la RTX 4060,
  entiende imágenes y usa herramientas). En una máquina virtual se baja `qwen3.5:4b`.
- **Teclado virtual:** servicio `aurora-ydotoold` (solo tu usuario) + `aurora-escribir` (pega con
  Ctrl+V, o Ctrl+Mayús+V en terminales, y deja el portapapeles como estaba).
- **Que no se congele:** `aurora-rendimiento` añade earlyoom (cierra primero Chrome, Ollama, Node...
  cuando la RAM se acaba; nunca el escritorio).
- **Modo juego:** al abrir Steam (icono → `aurora-juego`) se activan GameMode y MangoHud (escondido;
  Mayús derecha + F12 enseña FPS, temperaturas y uso). La isla avisa.
- **OBS Studio** (Flathub) con el perfil «Aurora»: 1080p60, NVENC, .mp4 en Vídeos (`aurora-obs preparar`).

## Novedades (3-dic): pulido final

- **Fondo dinámico**: un paisaje propio de Aurora (cumbre nevada y lago) en 8 momentos del día
  (madrugada, amanecer, mañana, mediodía, tarde, atardecer, anochecer y noche con aurora boreal).
  Cada 10 minutos `aurora-fondo` mezcla un poco la versión actual con la siguiente, así que la luz
  cambia poco a poco, sin saltos. Las horas siguen la salida y la puesta de sol de cada mes.
  Se elige en **Aspecto de Aurora → Fondo de pantalla** (Dinámico / Clásico) o con
  `aurora-fondo dinamico | clasico | estado`. Las imágenes salen de
  `interfaz/herramientas/generar-fondo-dinamico.py` (todo procedural, sin fotos de nadie).
- **Indicador de volumen y brillo**: una tarjeta de cristal pequeña arriba a la derecha, debajo de la
  barra, con un deslizador fino. Sale al cambiar el volumen o el brillo (teclas, rueda, otra app) y se
  va sola; el volumen se puede mover con el ratón. El indicador de Plasma (abajo en el centro) se apaga.
  Lo lleva la isla (`interfaz/isla/indicador.py`); se quita en `aurora-isla ajustes` → Volumen.
- **Pantalla de bloqueo**: reloj de Aurora (fecha arriba y hora grande con la letra Sora) y el mismo
  fondo que el escritorio. `aurora-bloqueo sincronizar | quitar | probar`. Se rehace sola después de
  cada actualización de Kubuntu; si Plasma cambiara su pantalla de bloqueo, se deja la de Plasma.
- **Editar widgets** (clic derecho en el escritorio): pastilla de cristal arriba (Añadir widgets,
  Fondo, Aspecto, Listo), sin marco azul ni escritorio encogido; los widgets tiemblan con una insignia
  roja para quitarlos y, al pasar el ratón, salen Pequeño / Mediano / Grande y sus ajustes. Panel de
  widgets propio con buscador, categorías y vistas previas, y hueco «Suelta aquí» al arrastrar. Al
  tocar el dock o la barra de arriba salen sus ajustes en una tarjeta. Archivos en `interfaz/edicion`;
  lo pone `aurora-bloqueo sincronizar` en la misma copia que el reloj (cada parte por su cuenta).
- **Cristal y controles coherentes**: un estilo común (`interfaz/comun/Aurora`: colores, cristal,
  radios, interruptores, deslizadores, botones y animaciones) que usan Aspecto, el indicador y el
  lanzador; el centro de control, Auraxia y los widgets usan los mismos valores.
- **Animaciones**: abrir y cerrar ventanas con zoom suave, minimizar con la lámpara mágica y fondo
  oscurecido cuando una ventana pide contraseña. Las de Aurora usan las mismas duraciones y curvas.
- **Lanzador de apps**: «Todas» enseña una fila de frecuentes y debajo todas las apps por orden
  alfabético en una cuadrícula llena (sin huecos); las categorías se ven con los filtros de arriba.
- **Máquinas virtuales**: en una máquina virtual (o sin aceleración 3D) se quitan el desenfoque y
  las animaciones largas, y el lanzador, Aspecto y la pantalla de apagar usan una versión sin
  efectos especiales que se ve bien igual (antes alguna parte podía salir en blanco).
- Letra **Sora** incluida (títulos y reloj), ventana renombrada a **Aspecto de Aurora**.

## Novedades (2-dic, noche 2): dock con lupa y Centro de control

- **Dock nuevo** (widget `org.aurora.dock`): lupa al pasar el ratón (el icono crece ~1,9 veces y los vecinos en curva suave), nombre en una etiqueta de cristal, rebote al abrir una app, punto bajo las abiertas, arrastrar para reordenar y clic derecho (nueva ventana, mantener/quitar del Dock, salir). Tiempos medidos fotograma a fotograma en un vídeo del Mac: la lupa entra en ~80 ms y sale en ~110 ms (curva ease-in-out); la etiqueta sale al instante y se va con un fundido de ~100 ms.
  Si algo fallara: `aurora-dock clasico` vuelve al dock de Plasma (y `aurora-dock lupa` al nuevo).
- **Centro de control** arriba a la derecha (dos interruptores): red, Bluetooth, música, No molestar, modo claro/oscuro, captura, brillo, sonido y atajos. «Editar controles…» para quitar o poner cada uno.
- Iconos pequeños más nítidos en la isla, el buscador y el Centro de control (antes se dibujaban grandes y se encogían sin suavizar).
- Isla: la vista grande de la música, con todo alineado y centrado.

## Novedades (2-dic, noche): estilos de iconos y cristal unificado

- **Ventana «Aspecto»** (en Aplicaciones > Sistema, o escribe «asp» en el buscador): modo claro/oscuro/automático con sus horas, estilo y color de los iconos, y dock. Todo sin terminal.
- **Estilos de iconos** como en el Mac: `aurora-iconos normal`, `aurora-iconos tintado [color]` (violeta, azul, cian, verde, rosa, naranja, rojo, grafito o #RRGGBB) y `aurora-iconos cristal`. Cada uno tiene versión clara y oscura y sigue al modo del sistema.
- **Cristal unificado**: ventanas emergentes de la barra (radio 18), widgets (radio 22) y bocadillos con las mismas esquinas, borde y transparencia.

## Novedades (2-dic): iconos nítidos, buscador nuevo y arreglos

- **Iconos en SVG** (vectoriales, nítidos a cualquier tamaño), con placa clara (tema «Aurora») y oscura («AuroraOscuro»); cambian solos con el modo. Se generan con `interfaz/herramientas/generar-iconos.py`.
- **Modo oscuro arreglado**: ahora solo hay un reloj (el de Plasma, con las horas de `~/.config/aurora/tema.conf`). Antes había dos y se pisaban.
- **Auraxia** es una ventana normal (se mueve, se redimensiona y recuerda su tamaño). `Super + A` la abre.
- **Dock dinámico**: se aparta cuando una ventana lo tapa. Cambiar: `aurora-dock inteligente | ocultar | fijo`.
- **Isla**: clic derecho = menú con acciones según lo que muestre (música, descargas…) más silencio, No molestar, tema, captura y esconder 10 min.
- **Aplicaciones** ordenadas por categorías (Frecuentes, IA, Internet, Social, Productividad…), con filtros arriba.
- **Buscador** (`Super + Espacio`) con 4 pestañas: Apps, Archivos, Acciones (atajos de letras, p. ej. `tr hola` traduce) y Portapapeles (8 horas, salta lo que parezca contraseña). Cambiar de pestaña: `Ctrl + 1…4` o `Tab`. Acciones propias en `~/.config/aurora/acciones.conf`.

## Novedades (1-dic, noche 2): Mi móvil y Dropbox

- **Mi móvil** (en el dock, después de WhatsApp): la pantalla de tu móvil Android en una ventana, con sus apps, manejándolo con el ratón (clic = tocar, rueda = deslizar, clic derecho = atrás) y el teclado, y con el sonido del móvil por el PC. Usa **scrcpy** con H.265 a 60 imágenes por segundo.
  - **Sin cable** (recomendado): la primera vez, un asistente te guía para activar la «Depuración inalámbrica» y emparejar escaneando un código QR. Después, al pulsar «Mi móvil» el PC encuentra el móvil solo en tu red. El PC puede ir por cable al router; el móvil, por el Wi-Fi de ese router.
  - **Con cable USB**: la máxima calidad y respuesta, y carga el móvil. Clic derecho en el icono → «Conectar con cable USB».
  - Ajustes en `~/.config/aurora/movil.conf`: `CALIDAD=alta|normal`, `SONIDO=1|0`, `APAGAR_PANTALLA=1` (la pantalla del móvil se apaga mientras lo ves en el PC).
  - Límites: Android apaga la depuración inalámbrica al reiniciar el móvil o cambiar de Wi-Fi (se enciende con un toque si añades su botón al panel rápido; no hace falta volver a emparejar). Por Wi-Fi hay algo de retraso (más o menos una décima de segundo en 5 GHz): perfecto para apps, no para juegos rápidos. No funciona si el móvil está en la red de invitados o el router aísla a los clientes.
- **KDE Connect** (icono del móvil arriba a la derecha): avisos del móvil, enviar archivos y portapapeles compartido. En el móvil instala la app «KDE Connect». Los **WhatsApp del móvil** llegan a la isla aunque la app de WhatsApp del PC esté cerrada, con un botón «Ver en el móvil».
- **Dropbox** (app oficial, en Aplicaciones): la primera vez se descarga de dropbox.com y te pide entrar en tu cuenta; después se abre solo al encender, con su icono en la barra. Tu carpeta queda en `~/Dropbox`.

## Novedades (1-dic, noche): apagado, ratón, WhatsApp e isla con 10 funciones nuevas

- **Pantalla de apagar / reiniciar / cerrar sesión** propia: fondo difuminado, tarjeta de cristal con tu foto y botones redondos; cuenta atrás con aro.
- **Cursor del ratón «Aurora»** estilo Mac (flecha negra con borde blanco), nítido en 2K/4K y también en la pantalla de inicio de sesión.
- **WhatsApp de serie** en el dock (después del navegador). Es WhatsApp Web como app propia (ventana sin pestañas, con su propio perfil de Chrome). Si ya está abierto, el icono trae la misma ventana.
- **Isla dinámica**, todo se puede apagar en `aurora-isla ajustes`:
  1. **Foco**: cuenta atrás en la isla mientras el widget Foco está en marcha.
  2. **Tu VPS / n8n**: preparado; se activa solo cuando añadas tu VPS en el widget Servidores (avisa si se cae o vuelve).
  3. **Auraxia**: se ve la respuesta mientras se escribe y, al acabar, un botón **Copiar**.
  4. **Tareas largas**: `git push/pull/clone`, `apt`, `flatpak`, `pip`, `npm`, `docker build/pull`, `ollama pull` y el instalador de Aurora, con el tiempo que llevan y «terminado» al acabar. Más las descargas del navegador.
  5. **Google Calendar**: 5 minutos antes de cada evento, con botón **Unirse** (Meet, Zoom, Teams).
  6. **Puntitos de privacidad**: naranja = micro, verde = cámara, rojo = grabando la pantalla.
  7. **Batería** baja / cargando (portátiles) y **auriculares Bluetooth** al conectarse, con su batería si la dan.
  8. **Capturas de pantalla** con Abrir / Copiar / Mostrar, y «Copiado: …» al copiar algo.
  9. **GPU**: trabajos largos en la gráfica NVIDIA (Ollama, PyTorch) con su uso en %.
  10. **Tiempo y hora de otras ciudades** al pasar el ratón por la isla.
- **WhatsApp en la isla**: mensajes nuevos (nombre y texto, botón Abrir) y **llamada en curso** (tiempo y, al tocar, vuelves a la llamada).

Límites (honestos):
- WhatsApp no tiene app oficial para Linux: es WhatsApp Web. Sus avisos solo llegan **con la app abierta** (puede estar minimizada; por eso existe la opción de abrirla al encender). Las llamadas dependen de que WhatsApp Web las permita en tu cuenta; la isla detecta la llamada porque la app usa el micrófono.
- Google Calendar se lee con la dirección secreta iCal: los cambios tardan hasta 10 minutos en llegar.
- El tiempo usa wttr.in (gratis, sin cuenta). La GPU solo con gráfica NVIDIA.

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

## Ajustes de Aurora (3-dic)

`aurora-ajustes [página]` abre una sola ventana con barra lateral por grupos (Wi-Fi, Bluetooth, Red,
Servidores, Notificaciones, Sonido, Pantalla, Aspecto, Fondo, Dock y barra, Isla, Auraxia, Teclado,
Ratón, Mi móvil, Impresoras, Energía, Privacidad, Usuarios, Fecha y hora, Actualizaciones, General).
Código en `interfaz/ajustes/` (`sistema.py` lee y cambia el sistema; cada página en `paginas/`).
Lo técnico sigue en «Más opciones del sistema» (los ajustes de KDE, ocultos del lanzador).
Capturas de prueba sin tocar el sistema: `AURORA_AJUSTES_DEMO=1 AURORA_AJUSTES_CAPTURA=f.png`.

## Vidrio (29-dic)

El dock, sus vistas previas, los widgets, los paneles de la barra, los avisos y los bocadillos son piezas de
vidrio: el centro sigue esmerilado y el canto dobla lo que hay detrás y recoge la luz. La isla no cambia.
Son dos piezas con el mismo cálculo:

- **Dock y widgets** (`interfaz/vidrio/VidrioLiquido.qml` + `vidrio.frag`): un shader de Qt sobre el fondo de
  pantalla que prepara `aurora-fondo` (`fondo-cristal.png` desenfocado y `fondo-vidrio.jpg` casi nítido).
  Cada widget lleva su copia; tras cambiar el original: `interfaz/herramientas/generar-vidrio.sh`.
- **Paneles, avisos y bocadillos** (`interfaz/vidrio/kwin`): el desenfoque de KWin 6.6 con un paso final propio.
  Solo pone el canto a las zonas con forma de rectángulo redondeado; la barra, las terminales y lo demás
  quedan como con el desenfoque normal. En el tema de Plasma el velo es más fino en el canto
  (`herramientas/generar-cristal.py`).

KWin solo carga efectos compilados para su misma versión: `aurora-vidrio` lo compila en el equipo y lo rehace
cuando Kubuntu actualiza KWin. Si no puede, al entrar en la sesión se pone el desenfoque normal.
`aurora-vidrio estado` dice cuál está en uso y `aurora-vidrio normal` / `activar` cambian de uno a otro.
En una máquina virtual no se instala. Las ventanitas de la barra ahora flotan un poco separadas de ella
(`floatingApplets`).

## Vista rápida, escribir con Auraxia, cristal y ventana en uso (27-dic)

- **Vista rápida (espacio en el explorador):** `interfaz/vista` enseña el archivo elegido sin abrir su
  app: PDF, fotos, vídeo, audio, Markdown, código, carpetas y documentos. Las flechas pasan al siguiente,
  espacio o Escape cierran. Dolphin no deja poner atajos a sus menús, así que la tecla la recoge el estilo
  «aurora» (`estilo/vista.cpp`, biblioteca aparte que solo carga el explorador) y avisa por D-Bus a
  `org.aurora.Vista`. Sin esa biblioteca, espacio hace lo de siempre. Probar: `aurora-vista archivo.pdf`.
- **Escribir con Auraxia (Super+Mayús+E):** `interfaz/redactar`. Con un texto seleccionado en cualquier app,
  corregirlo, cambiarle el tono, acortarlo, traducirlo o pedir otra cosa; sin nada seleccionado, escribe
  desde cero. El resultado se pone en su sitio y se puede volver al texto de antes.
- **Regulador del cristal (Aspecto → Cristal y Ajustes → Aspecto):** `aurora-cristal 0..100`. En 50 se usan
  los temas del sistema; en otro nivel se hace una copia en la carpeta del usuario con otra opacidad (la
  rehace el instalador con `aurora-cristal repetir`). El dock y los widgets leen el nivel de `aurora-estado`
  (`Nivel.qml`, el mismo archivo en todos). Los menús de una app ya abierta cambian al volver a abrirla.
- **Ventana en uso:** más sombra (bordes de `herramientas/generar-ventanas.py`) y toda su luz; las demás se
  apagan un poco (`enUso` en el efecto `aurora_ventanas`), salvo las que están siempre encima, a pantalla
  completa o detrás de su propio diálogo.

## Automatizaciones, grabar la pantalla, permisos, esquinas y barra (27-dic)

- **Automatizaciones con tus palabras** (`aurora-automatizaciones`, carpeta `interfaz/automatizaciones`):
  escribes o dictas la frase y salen los pasos, que se tocan para cambiarlos. `recetas.py` la entiende con la
  IA del PC (Ollama, con la respuesta obligada a un esquema) y, sin ella, con reglas; `hacer.py` va dentro de
  la isla y vigila carpetas, horas, USB y el encendido. Solo mueve o copia archivos (sin borrar ni pisar
  nada), avisa, abre cosas y pone un modo, el tema o el volumen. «Probar» no toca los archivos.
  Se guardan en `~/.config/aurora/automatizaciones.json`.
- **Grabar la pantalla (Super+Mayús+S → Vídeo):** `captura/grabadora.py`. La imagen de la zona la da KWin
  por PipeWire (`captura/emisor.c` → `aurora-emisor`; el permiso está en su `.desktop`) y GStreamer hace el
  MP4 con el sonido del PC y el micro. Usa la gráfica (NVENC o VA-API, 60 imágenes) o el procesador (30). La
  isla lleva el tiempo y el botón de parar; el mismo atajo también para. Va a `Vídeos/Grabaciones`.
- **Permisos por app (Ajustes → Privacidad):** `interfaz/permisos`. La isla mira `pw-dump`, apunta qué app usa
  el micro, la cámara o la pantalla y se lo corta a las que no tienen permiso: el micro se silencia y la
  pantalla se desconecta, en cualquier app. La cámara que una app abre por su cuenta y los documentos solo se
  pueden quitar a las Flatpak (`flatpak override --user`); en las demás la isla avisa. Con el ratón en el
  icono de la isla sale quién es, con «Cortar».
- **Todas las ventanas (Super+Mayús+W) y esquinas (Ajustes → Ventanas):** efecto de KWin `aurora_todas`. De
  serie solo hace algo la esquina de arriba a la derecha.
- **Iconos de la barra (Ajustes → Dock y barra):** `aurora-barra` los enciende, apaga y ordena.
- **Barras laterales con color:** iconos `aurora-lugar-*` y `aurora-lugares`, que respeta los que elijas tú.
- **Al desbloquear:** el fondo se acerca y se enfoca (`bloqueo/parche.py` y el efecto `aurora_ventanas`).
