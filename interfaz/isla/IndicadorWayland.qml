import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Ventana del indicador en Wayland: capa «overlay», arriba a la derecha, justo debajo de la barra.
// Solo existe mientras se ve, y solo la tarjeta recibe el ratón, así no tapa nada.
Window {
    width: 270; height: 64 + 28
    color: "transparent"
    title: "Indicador de Aurora"
    visible: indicador.ventana
    LayerShell.Window.scope: "aurora-indicador"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    // pegada al borde de arriba de la pantalla (como la isla); la tarjeta se dibuja 28 px más abajo,
    // justo debajo de la barra. Solo la tarjeta recibe el ratón (máscara en indicador.py).
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    TarjetaIndicador { anchors.fill: parent; arriba: 28 }
}
