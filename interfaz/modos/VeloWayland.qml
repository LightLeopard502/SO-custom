import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Wayland: capa «bottom» (encima del escritorio y sus widgets, debajo de las ventanas y del dock)
Window {
    id: w
    required property int indice
    readonly property var pantalla: Qt.application.screens[indice]
    required property bool principal
    screen: Qt.application.screens[indice]
    width: pantalla.width; height: pantalla.height
    color: "transparent"
    title: "Aurora: modo"
    LayerShell.Window.scope: "aurora-modo"
    LayerShell.Window.layer: LayerShell.Window.LayerBottom
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                               | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    Velo { anchors.fill: parent; principal: w.principal }
    Component.onCompleted: visible = true
}
