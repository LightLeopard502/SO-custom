import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

// El sitio de un icono en la barra de arriba. Ajustes › Dock y barra lo enciende, lo apaga y lo cambia
// de orden: al encenderlo se hace hueco y crece, al apagarlo se encoge y los demás cierran el hueco, y
// al cambiar de orden se desliza hasta el nuevo. Mismo archivo en todos los iconos de la barra.
Item {
    id: s
    property Item icono              // el PlasmoidItem
    property real ancho: Plasmoid.configuration.fuera ? 0 : 1      // 1 con su hueco entero, 0 sin hueco
    property real salto: 0           // lo que le falta para llegar a su sitio nuevo
    Behavior on ancho { SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.004 } }

    Binding { target: Plasmoid; property: "status"
        value: Plasmoid.configuration.fuera && s.ancho < 0.02 ? PlasmaCore.Types.HiddenStatus : PlasmaCore.Types.ActiveStatus }

    // un cambio de orden mueve el hueco de golpe: el icono sale de donde se veía y va hasta él
    readonly property real x0: icono && icono.parent ? icono.parent.x : 0
    property real antes: 0
    property bool listo: false
    onX0Changed: {
        const d = antes - x0
        antes = x0
        if (listo && Math.abs(d) > 14 && ancho > 0.98) { viaje.stop(); salto += d; viaje.start() }
    }
    SpringAnimation { id: viaje; target: s; property: "salto"; to: 0; spring: 3.6; damping: 0.41; epsilon: 0.2 }
    Timer { interval: 4000; running: true; onTriggered: s.listo = true }     // al arrancar la barra, quieto
}
