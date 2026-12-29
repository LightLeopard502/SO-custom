// =============================================================================
//  Disposición del escritorio de Aurora (se ejecuta dentro de Plasma)
//  - Barra superior estilo Mac: menú de apps, menú de la app activa, iconos y hora
//  - Dock flotante abajo, centrado, solo iconos
//  - Fondo aurora y widgets útiles a la derecha
//  El instalador sustituye __LANZADORES__, __FINALES__, __FONDO__, __DOCK__, __ESTILODOCK__ y __WIDGETS__ antes de ejecutarlo.
// =============================================================================

// 1) Quitar las barras que haya (se guardó copia antes)
var actuales = panels();
for (var i = 0; i < actuales.length; i++) {
    actuales[i].remove();
}

// 2) Barra superior, como la barra de menús del Mac:
//    logo · App activa (negrita) · Archivo Edición Ver... ·········· iconos finos · lupa · Auraxia · fecha y hora
var barra = new Panel;
barra.location = "top";
barra.height = 2 * Math.ceil(gridUnit * 1.75 / 2);   // fina, como la del Mac (28 px)
barra.floating = false;
barra.hiding = "none";
// las ventanitas (Centro de control, calendario...) no van pegadas a la barra: flotan con sus cuatro
// esquinas y así llevan el canto de vidrio. Plasma lo lee al arrancar, y después de esto se reinicia.
var vistas = ConfigFile("plasmashellrc");
vistas.group = "PlasmaViews";
var vistaBarra = ConfigFile(vistas, "Panel " + barra.id);
vistaBarra.writeEntry("floatingApplets", 1);
try { barra.opacity = "translucent"; } catch (e) {}   // franja esmerilada (se ve el fondo detrás)
try { barra.lengthMode = "fill"; } catch (e) {}

// Logo de Aurora: menú como el del Mac (acerca de, preferencias, suspender, reiniciar, apagar...)
barra.addWidget("org.aurora.menu");
// Nombre de la app que usas, en negrita (como «Finder»)
barra.addWidget("org.aurora.appactiva");
// Sus menús: Archivo, Edición, Ver...
barra.addWidget("org.kde.plasma.appmenu");
// Marca invisible: avisa a la isla de dónde acaba el menú para que no lo tape
barra.addWidget("org.aurora.finmenu");
barra.addWidget("org.kde.plasma.panelspacer");

// Modo de Aurora en marcha (cuenta atrás del examen, avisos que esperan): sin modo no ocupa nada
barra.addWidget("org.aurora.modo");

// Avisos (la campana), Energía y Mi móvil: los de Aurora, con su cristal. Sustituyen a los de
// Plasma y KDE Connect, que se veían genéricos. Los avisos los recibe la isla (avisos.py): la
// campana de Plasma NO puede estar en la barra o se quedaría ella con el servicio de avisos.
barra.addWidget("org.aurora.avisos");
barra.addWidget("org.aurora.energia");
barra.addWidget("org.aurora.mimovil");

// Iconos de estado de otras apps (Dropbox, Steam...): monocromos y siempre a la vista
var bandeja = barra.addWidget("org.kde.plasma.systemtray");
bandeja.currentConfigGroup = ["General"];
// (Red, Bluetooth, sonido y portapapeles ya están en el Centro de control y en el buscador: fuera de
//  la barra. Las teclas de volumen siguen funcionando: en Plasma 6 las lleva un servicio aparte.)
var utiles = [];
var deAurora = ["org.kde.plasma.notifications", "org.kde.plasma.battery", "org.kde.kdeconnect"];
// «conocidos»: así Plasma no vuelve a añadir los que hemos quitado (tiempo, teclado, cámara...)
var conocidos = deAurora.concat(["org.kde.plasma.volume", "org.kde.plasma.clipboard", "org.kde.plasma.bluetooth",
    "org.kde.plasma.networkmanagement", "org.kde.plasma.keyboardlayout", "org.kde.plasma.manage-inputmethod",
    "org.kde.plasma.weather", "org.kde.plasma.devicenotifier", "org.kde.plasma.keyboardindicator",
    "org.kde.plasma.cameraindicator", "org.kde.plasma.mediacontroller", "org.kde.kscreen",
    "org.kde.plasma.printmanager", "org.kde.plasma.vault", "org.kde.plasma.brightness",
    "org.kde.plasma.nightcolorcontrol", "org.kde.plasma.nightlight", "org.kde.plasma.diskquota"]);
bandeja.writeConfig("extraItems", utiles);
bandeja.writeConfig("knownItems", conocidos);
// Todo a la vista salvo el icono de Claude (manda su propio dibujo blanco y no sigue el estilo de
// línea; Claude sigue en el dock). Lo de Aurora se fuerza siempre visible.
bandeja.writeConfig("showAllItems", false);
bandeja.writeConfig("shownItems", utiles);
bandeja.writeConfig("hiddenItems", ["Claude_status_icon_1", "Claude_status_icon_2", "Claude"]);
bandeja.writeConfig("iconSpacing", 1);
bandeja.writeConfig("scaleIconsToFit", false);

// rayita fina entre los iconos de estado y los botones de Aurora (como en la maqueta)
barra.addWidget("org.aurora.separador");

// Lupa (buscar apps y archivos) y Auraxia, como la lupa y Siri del Mac
var lupa = barra.addWidget("org.aurora.boton");
lupa.currentConfigGroup = ["General"];
lupa.writeConfig("icono", "search");
lupa.writeConfig("orden", "aurora-apps buscar");
lupa.writeConfig("texto", "Buscar (Super+Espacio)");

var ia = barra.addWidget("org.aurora.boton");
ia.currentConfigGroup = ["General"];
ia.writeConfig("icono", "aurora-auraxia-symbolic");
ia.writeConfig("orden", "auraxia");
ia.writeConfig("texto", "Auraxia");

// Centro de control (como el del Mac): sonido, brillo, red, Bluetooth, No molestar, música...
barra.addWidget("org.aurora.control");

// Fecha y hora («sáb 5 dic  16:40»); al pulsarla, el calendario con tus eventos de Google Calendar
barra.addWidget("org.aurora.reloj");

// 3) Dock, como el del Mac: cristal redondeado, lupa al pasar el ratón, nombre en una etiqueta de
//    cristal, rebote al abrir, un punto bajo las apps abiertas y una rayita antes de Descargas y Papelera.
//    «__ESTILODOCK__» = aurora (el dock propio, org.aurora.dock) o clasico (el de Plasma, sin lupa).
var estiloDock = "__ESTILODOCK__";
var dock = new Panel;
dock.location = "bottom";
dock.alignment = "center";
// Dock dinámico: se esconde cuando una ventana lo tapa y vuelve al acercar el ratón abajo.
// Se cambia con «aurora-dock inteligente | ocultar | fijo».
dock.hiding = "__DOCK__";
try { dock.lengthMode = "fit"; } catch (e) {}
var finales = [__FINALES__];

if (estiloDock == "aurora") {
    // alto de sobra para que los iconos crezcan con la lupa sin cortarse (el fondo de la barra es
    // transparente: el cristal lo pinta el propio dock)
    dock.height = 2 * Math.ceil(gridUnit * 11 / 2);
    dock.floating = false;
    var nuestro = dock.addWidget("org.aurora.dock");
    nuestro.currentConfigGroup = ["General"];
    nuestro.writeConfig("launchers", __LANZADORES__);
    nuestro.writeConfig("finales", finales.length > 0);
} else {
    dock.height = 2 * Math.ceil(gridUnit * 3.9 / 2);   // iconos de unos 48 px
    dock.floating = true;
    try { dock.opacity = "translucent"; } catch (e) {}   // cristal con desenfoque, como en Mac
    var tareas = dock.addWidget("org.kde.plasma.icontasks");
    tareas.currentConfigGroup = ["General"];
    tareas.writeConfig("launchers", __LANZADORES__);
    tareas.writeConfig("showOnlyCurrentDesktop", false);
    tareas.writeConfig("showOnlyCurrentActivity", true);
    tareas.writeConfig("groupingStrategy", 1);
    tareas.writeConfig("middleClickAction", "NewInstance");
    tareas.writeConfig("iconSpacing", 0);
    tareas.writeConfig("maxStripes", 1);
    tareas.writeConfig("indicateAudioStreams", true);
    if (finales.length) {
        dock.addWidget("org.aurora.separador");
        for (var f = 0; f < finales.length; f++) {
            var acceso = dock.addWidget("org.kde.plasma.icon");
            acceso.currentConfigGroup = ["General"];
            acceso.writeConfig("url", finales[f]);
        }
    }
}

// 4) Escritorio: fondo + widgets a la derecha
var escritorios = desktops();
for (var j = 0; j < escritorios.length; j++) {
    var d = escritorios[j];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "__FONDO__");
    d.writeConfig("FillMode", 2);
}

var principal = desktopForScreen(0) || escritorios[0];
if (principal && __WIDGETS__) {
    // Quitar los widgets de Aurora que ya hubiera (para no duplicarlos al reinstalar)
    // (las notas no se tocan, para no perder lo que hayas escrito)
    var nuestros = ["org.aurora.ia", "org.aurora.servidores", "org.aurora.proyectos", "org.aurora.calendario",
                    "org.aurora.equipo", "org.aurora.foco", "org.aurora.red", "org.aurora.portapapeles",
                    "org.kde.plasma.timer"];
    var hayNotas = false;
    var previos = principal.widgets();
    for (var p = 0; p < previos.length; p++) {
        if (nuestros.indexOf(previos[p].type) >= 0) previos[p].remove();
        else if (previos[p].type == "org.kde.plasma.notes") hayNotas = true;
    }
}
