import QtQuick
import QtQuick.Window

Window {
    id: ventana
    property real px: -1
    property real py: -1
    color: "transparent"
    title: "Escribir con Auraxia"
    visible: true
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
           | (redactar.estado === "pensando" || redactar.estado === "hecho" ? Qt.WindowDoesNotAcceptFocus : 0)
    Redactar { anchors.fill: parent; focus: true; px: ventana.px; py: ventana.py }
}
