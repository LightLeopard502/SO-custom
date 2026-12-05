import QtQuick
import QtQuick.Window

// X11: ventana transparente sin bordes encima de todo (burbuja.py la pone del tamaño de la pantalla)
Window {
    color: "transparent"
    title: "Traducir"
    visible: true
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
    Burbuja { anchors.fill: parent; focus: true }
}
