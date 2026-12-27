import QtQuick
import QtQuick.Window

// X11: ventana sin bordes a pantalla completa, siempre encima
Window {
    id: ventana
    color: "black"
    title: "Captura"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    visibility: Window.FullScreen
    visible: captura.estado !== "grabando"      // sin capas de Wayland no se puede dejar pasar el ratón
    Component.onCompleted: requestActivate()
    Captura { anchors.fill: parent; ventana: ventana; focus: true }
}
