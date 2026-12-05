import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Wayland: capa «overlay» en la parte de abajo de la pantalla (encima de vídeos y del dock).
// Es transparente y solo la barra recibe el ratón (máscara en subtitulos.py).
Window {
    color: "transparent"
    title: "Subtítulos"
    visible: true
    width: Screen.width
    height: Math.round(Screen.height * 0.7)
    LayerShell.Window.scope: "aurora-subtitulos"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    Subtitulos { anchors.fill: parent }
}
