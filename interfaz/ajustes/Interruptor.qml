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
    // la bola se estira mientras cruza y se encoge al llegar (vídeo de referencia «Switch»)
    property real pos: local ? 1 : 0
    Behavior on pos { NumberAnimation { duration: 260; easing.type: Easing.InOutQuad } }
    property real estira: 0
    property bool listo: false
    Component.onCompleted: listo = true
    onLocalChanged: if (listo) animEstira.restart()
    SequentialAnimation { id: animEstira
        NumberAnimation { target: sw; property: "estira"; to: 1; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: sw; property: "estira"; to: 0; duration: 190; easing.type: Easing.InOutQuad }
    }
    Forma { anchors.fill: parent
        relleno: sw.local ? "#8B5CFF" : (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0.08, 0.08, 0.16, 0.15))
        Behavior on relleno { ColorAnimation { duration: Estilo.normal } } }
    Forma {
        width: 20 * (1 + 0.42 * sw.estira); height: 20; y: 2
        x: Math.min(2 + (sw.width - 24) * sw.pos, sw.width - 2 - width)
        relleno: "white"
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
        onClicked: { sw.local = !sw.local; sw.cambiar(sw.local) } }
}
