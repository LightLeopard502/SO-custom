import QtQuick
import QtQuick.Window

// Ventana de los avisos en X11 (sesión antigua): sin bordes y siempre encima, arriba a la derecha.
Window {
    width: 392; height: 760
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
    title: "Avisos de Aurora"
    visible: false
    Avisos { anchors.fill: parent; arriba: 0 }
}
