import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Ventana de la isla en Wayland: capa «overlay», la única que queda por encima de la
// barra de Plasma (en la capa «top» la barra la tapaba). Pegada arriba y centrada.
Window {
    width: 560; height: 200
    color: "transparent"
    title: "Isla de Aurora"
    LayerShell.Window.scope: "aurora-isla"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    Isla { anchors.fill: parent }
}
