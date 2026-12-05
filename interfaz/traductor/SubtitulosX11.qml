import QtQuick
import QtQuick.Window

// X11: ventana transparente sin bordes, siempre encima (subtitulos.py la pone abajo)
Window {
    color: "transparent"
    title: "Subtítulos"
    visible: true
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    Subtitulos { anchors.fill: parent }
}
