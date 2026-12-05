import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Wayland: capa transparente sobre toda la pantalla (la burbuja sale junto al ratón)
Window {
    color: "transparent"
    title: "Traducir"
    visible: true
    LayerShell.Window.scope: "aurora-traducir"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
    Burbuja { anchors.fill: parent; focus: true }
}
