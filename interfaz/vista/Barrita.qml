import QtQuick
import Aurora

// Barra de desplazamiento fina: aparece al mover y se puede arrastrar
Rectangle {
    id: b
    required property Flickable hoja
    readonly property real parte: hoja.height / Math.max(1, hoja.contentHeight)
    readonly property real recorrido: hoja.height - height - 8
    parent: hoja.parent
    x: hoja.x + hoja.width - width - 4
    y: hoja.y + 4 + recorrido * Math.max(0, Math.min(1, (hoja.contentY - hoja.originY) / Math.max(1, hoja.contentHeight - hoja.height)))
    width: zona.containsMouse || zona.drag.active ? 8 : 5; height: Math.max(36, (hoja.height - 8) * parte); radius: width / 2
    visible: parte < 0.995
    color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.36) : Qt.rgba(0, 0, 0, 0.30)
    opacity: hoja.moving || hoja.flicking || zona.containsMouse || zona.pressed || recien.running ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 260 } }
    Behavior on width { NumberAnimation { duration: 110 } }
    Timer { id: recien; interval: 900; running: true }
    Connections { target: b.hoja; function onContentYChanged() { recien.restart() } }
    MouseArea {
        id: zona
        property real de: 0
        anchors { fill: parent; margins: -5 }
        hoverEnabled: true; preventStealing: true
        onPressed: (m) => de = m.y
        onPositionChanged: (m) => {
            if (!pressed) return
            const t = Math.max(0, Math.min(1, (b.y + m.y - de - b.hoja.y - 4) / Math.max(1, b.recorrido)))
            b.hoja.contentY = b.hoja.originY + t * (b.hoja.contentHeight - b.hoja.height)
        }
    }
}
