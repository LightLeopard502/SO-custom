import QtQuick
import QtQuick.Window

// X11: ventana sin bordes a pantalla completa, siempre encima
Window {
    id: ventana
    color: "black"
    title: "Captura"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    visibility: Window.FullScreen
    visible: true
    Component.onCompleted: requestActivate()
    Captura { anchors.fill: parent; ventana: ventana; focus: true }
}
