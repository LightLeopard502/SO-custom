import QtQuick
import QtQuick.Window

Window {
    id: ventana
    color: "transparent"
    title: "Vista rápida"
    visible: false
    width: Screen.width; height: Screen.height
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.Tool
    Vista { anchors.fill: parent; ventana: ventana }
}
