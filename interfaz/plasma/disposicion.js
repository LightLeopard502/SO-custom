// =============================================================================
//  Disposición del escritorio de Aurora (se ejecuta dentro de Plasma)
//  - Barra superior estilo Mac: menú de apps, menú de la app activa, iconos y hora
//  - Dock flotante abajo, centrado, solo iconos
//  - Fondo aurora y widgets útiles a la derecha
//  El instalador sustituye __LANZADORES__, __FONDO__ y __WIDGETS__ antes de ejecutarlo.
// =============================================================================

// 1) Quitar las barras que haya (se guardó copia antes)
var actuales = panels();
for (var i = 0; i < actuales.length; i++) {
    actuales[i].remove();
}

// 2) Barra superior
var barra = new Panel;
barra.location = "top";
barra.height = 2 * Math.ceil(gridUnit * 1.6 / 2);
barra.floating = false;
barra.hiding = "none";
try { barra.opacity = "translucent"; } catch (e) {}
try { barra.lengthMode = "fill"; } catch (e) {}

var menu = barra.addWidget("org.kde.plasma.kickoff");
menu.currentConfigGroup = ["General"];
menu.writeConfig("icon", "aurora-logo");
menu.writeConfig("favoritesDisplay", 0);
menu.writeConfig("applicationsDisplay", 0);

barra.addWidget("org.kde.plasma.appmenu");
barra.addWidget("org.kde.plasma.panelspacer");

var ia = barra.addWidget("org.kde.plasma.icon");
ia.currentConfigGroup = ["General"];
ia.writeConfig("url", "file:///usr/local/share/applications/auraxia.desktop");

var bandeja = barra.addWidget("org.kde.plasma.systemtray");

var reloj = barra.addWidget("org.kde.plasma.digitalclock");
reloj.currentConfigGroup = ["Appearance"];
reloj.writeConfig("showDate", true);
reloj.writeConfig("dateDisplayFormat", "BesideTime");
reloj.writeConfig("dateFormat", "custom");
reloj.writeConfig("customDateFormat", "ddd d MMM");
reloj.writeConfig("showSeconds", "Never");
reloj.writeConfig("use24hFormat", 2);

// 3) Dock
var dock = new Panel;
dock.location = "bottom";
dock.height = 2 * Math.ceil(gridUnit * 4.2 / 2);   // iconos de 48 px, como en Mac
dock.floating = true;
dock.hiding = "none";
dock.alignment = "center";
try { dock.opacity = "translucent"; } catch (e) {}   // cristal con desenfoque, como en Mac
try { dock.lengthMode = "fit"; } catch (e) {}

var tareas = dock.addWidget("org.kde.plasma.icontasks");
tareas.currentConfigGroup = ["General"];
tareas.writeConfig("launchers", __LANZADORES__);
tareas.writeConfig("showOnlyCurrentDesktop", false);
tareas.writeConfig("showOnlyCurrentActivity", true);
tareas.writeConfig("groupingStrategy", 1);
tareas.writeConfig("middleClickAction", "NewInstance");
tareas.writeConfig("iconSpacing", 1);
tareas.writeConfig("maxStripes", 1);
tareas.writeConfig("indicateAudioStreams", true);

// 4) Escritorio: fondo + widgets a la derecha
var escritorios = desktops();
for (var j = 0; j < escritorios.length; j++) {
    var d = escritorios[j];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "__FONDO__");
    d.writeConfig("FillMode", 2);
}

var pantalla = screenGeometry(0);
var principal = desktopForScreen(0) || escritorios[0];
if (principal && __WIDGETS__) {
    // Quitar los widgets de Aurora que ya hubiera (para no duplicarlos al reinstalar)
    // (las notas no se tocan, para no perder lo que hayas escrito)
    var nuestros = ["org.aurora.ia", "org.aurora.servidores", "org.aurora.proyectos", "org.kde.plasma.timer"];
    var hayNotas = false;
    var previos = principal.widgets();
    for (var p = 0; p < previos.length; p++) {
        if (nuestros.indexOf(previos[p].type) >= 0) previos[p].remove();
        else if (previos[p].type == "org.kde.plasma.notes") hayNotas = true;
    }
    var ancho = Math.round(gridUnit * 18);
    var x = pantalla.width - ancho - Math.round(gridUnit * 2.5);
    var y = Math.round(gridUnit * 3);
    var lista = [
        ["org.aurora.ia", 10],
        ["org.aurora.servidores", 10],
        ["org.aurora.proyectos", 12],
        ["org.kde.plasma.notes", 9]
    ];
    for (var k = 0; k < lista.length; k++) {
        var alto = Math.round(gridUnit * lista[k][1]);
        if (y + alto > pantalla.height - gridUnit * 5) break;
        if (lista[k][0] == "org.kde.plasma.notes" && hayNotas) break;
        try {
            principal.addWidget(lista[k][0], x, y, ancho, alto);
        } catch (e) {}
        y += alto + Math.round(gridUnit * 0.8);
    }
}
