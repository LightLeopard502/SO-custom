import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Ventana de la isla en Wayland: capa «top» (encima de la barra y las ventanas,
// pero debajo de juegos y vídeos a pantalla completa), pegada arriba y centrada.
Window {
    width: 560; height: 200
    color: "transparent"
    title: "Isla de Aurora"
    LayerShell.Window.scope: "aurora-isla"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    Isla { anchors.fill: parent }
}
