import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Ventana de la isla en Wayland: capa «overlay» (por encima de las ventanas) y
// «exclusionZone: 0», que hace que se coloque justo debajo de la barra de arriba,
// flotando y centrada, sin taparla ni quedar tapada por ella.
Window {
    width: 560; height: 200
    color: "transparent"
    title: "Isla de Aurora"
    LayerShell.Window.scope: "aurora-isla"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.exclusionZone: 0
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    Isla { anchors.fill: parent }
}
