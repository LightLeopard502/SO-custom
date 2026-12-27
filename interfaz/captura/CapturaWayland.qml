import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Wayland: capa «overlay» que tapa toda la pantalla (también la barra y el dock)
Window {
    id: ventana
    color: "transparent"      // grabando, solo se ve el marco
    title: "Captura"
    visible: true
    LayerShell.Window.scope: "aurora-captura"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: captura.estado === "grabando" ? LayerShell.Window.KeyboardInteractivityNone
                                                                                : LayerShell.Window.KeyboardInteractivityExclusive
    // el ratón pasa a través: se graba usando la pantalla como siempre
    flags: captura.estado === "grabando" ? Qt.FramelessWindowHint | Qt.WindowTransparentForInput : Qt.FramelessWindowHint
    Captura { anchors.fill: parent; ventana: ventana; focus: true }
}
