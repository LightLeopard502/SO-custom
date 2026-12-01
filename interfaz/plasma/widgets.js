// =============================================================================
//  Widgets de Aurora en el escritorio (se ejecuta dentro de Plasma, después de
//  disposicion.js, cuando los widgets antiguos ya se han quitado del todo).
//  Cada widget se puede mover, cambiar de tamaño o quitar:
//  clic derecho en el escritorio > «Entrar en el modo de edición».
// =============================================================================
var pantalla = screenGeometry(0);
var principal = desktopForScreen(0) || desktops()[0];
if (principal) {
    var hayNotas = false;
    var previos = principal.widgets();
    for (var p = 0; p < previos.length; p++) {
        if (previos[p].type == "org.kde.plasma.notes") hayNotas = true;
    }
    // Colocación como en la maqueta: columna a la izquierda y dos columnas a la derecha.
    var g = gridUnit;
    var hueco = Math.round(g * 3.5);   // Plasma añade el marco por fuera: hueco amplio para que no se pisen
    var arriba = Math.round(g * 2.6);                 // debajo de la barra superior
    var abajo = pantalla.height - Math.round(g * 6);  // encima del dock
    var borde = Math.round(g * 1.5);

    function poner(tipo, x, y, anchoG, altoG) {
        var w = Math.round(g * anchoG), h = Math.round(g * altoG);
        if (y + h > abajo) return -1;                 // no cabe: no se pone
        try { principal.addWidget(tipo, x, y, w, h); } catch (e) {}
        return y + h + hueco;
    }

    // Izquierda: Auraxia, Calendario + Red, Tu equipo
    var x = borde, y = arriba;
    y = poner("org.aurora.ia", x, y, 19, 13);
    if (y > 0) {
        var y2 = poner("org.aurora.calendario", x, y, 10, 9.6);
        poner("org.aurora.red", x + Math.round(g * 10) + hueco, y, 8, 9.6);
        if (y2 > 0) poner("org.aurora.equipo", x, y2, 19, 6.5);
    }

    // Derecha (de fuera hacia dentro): Portapapeles, Foco, Notas  |  Servidores, Proyectos
    var anchoCol = 18;
    var xB = pantalla.width - borde - Math.round(g * anchoCol);
    var xA = xB - hueco - Math.round(g * anchoCol);
    var izquierdaFin = borde + Math.round(g * 19) + hueco * 2;
    y = arriba;
    y = poner("org.aurora.portapapeles", xB, y, anchoCol, 10.5);
    if (y > 0) y = poner("org.aurora.foco", xB, y, 9, 9);
    if (y > 0 && !hayNotas) poner("org.kde.plasma.notes", xB, y, anchoCol, 8);
    if (xA > izquierdaFin) {                          // solo si la pantalla es ancha
        y = arriba;
        y = poner("org.aurora.servidores", xA, y, anchoCol, 9);
        if (y > 0) poner("org.aurora.proyectos", xA, y, anchoCol, 9.5);
    }
}
