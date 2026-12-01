import QtQuick
import QtQuick.Window

// Lanzador en X11: ventana sin bordes a pantalla completa, por encima de todo
Window {
    id: ventana
    color: "transparent"
    title: "Aplicaciones"
    visible: false
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    x: Screen.virtualX; y: Screen.virtualY
    width: Screen.width; height: Screen.height
    property bool pantallaCompleta: true
    onActiveChanged: if (!active) lanzador.alternarSiVisible()
    Apps { anchors.fill: parent; ventana: ventana }
}
