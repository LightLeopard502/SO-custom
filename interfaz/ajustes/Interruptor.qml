import QtQuick
import Aurora

// Interruptor sí/no (vectorial). Cambia al momento y avisa con «cambiar».
Item {
    id: sw
    property bool activo: false
    signal cambiar(bool v)
    width: 40; height: 24
    anchors.verticalCenter: parent && parent.height > 0 ? parent.verticalCenter : undefined
    property bool local: activo
    onActivoChanged: local = activo
    Forma { anchors.fill: parent
        relleno: sw.local ? "#8B5CFF" : (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0.08, 0.08, 0.16, 0.15))
        Behavior on relleno { ColorAnimation { duration: Estilo.normal } } }
    Forma {
        width: 20; height: 20; y: 2; x: sw.local ? sw.width - 22 : 2
        relleno: "white"
        Behavior on x { NumberAnimation { duration: Estilo.normal; easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
        onClicked: { sw.local = !sw.local; sw.cambiar(sw.local) } }
}
