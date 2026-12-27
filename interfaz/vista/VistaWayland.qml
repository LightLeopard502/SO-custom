import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Wayland: capa encima de todo, sin quitarle el teclado al explorador
Window {
    id: ventana
    color: "transparent"
    title: "Vista rápida"
    visible: false
    LayerShell.Window.scope: "aurora-vista"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    Vista { anchors.fill: parent; ventana: ventana }
}
