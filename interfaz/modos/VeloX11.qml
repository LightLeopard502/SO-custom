import QtQuick
import QtQuick.Window

// X11: ventana sin marco «siempre debajo» (encima del escritorio, debajo de las ventanas)
Window {
    id: w
    required property int indice
    readonly property var pantalla: Qt.application.screens[indice]
    required property bool principal
    screen: Qt.application.screens[indice]
    x: pantalla.virtualX; y: pantalla.virtualY
    width: pantalla.width; height: pantalla.height
    color: "transparent"
    title: "Aurora: modo"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnBottomHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
           | (modoAurora.modo === "cine" ? Qt.WindowTransparentForInput : 0)
    Velo { anchors.fill: parent; principal: w.principal }
    Component.onCompleted: visible = true
}
