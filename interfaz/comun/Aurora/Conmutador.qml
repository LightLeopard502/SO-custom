import QtQuick

// Interruptor alargado (sí / no) para las opciones de las ventanas de ajustes.
Item {
    id: sw
    property bool activo: false
    signal cambiar(bool v)
    // la bola se estira mientras cruza y se encoge al llegar (vídeo de referencia «Switch»)
    property real estira: 0
    property real pos: activo ? 1 : 0
    Behavior on pos { NumberAnimation { duration: 260; easing.type: Easing.InOutQuad } }
    property bool listo: false
    Component.onCompleted: listo = true
    onActivoChanged: if (listo) animEstira.restart()
    SequentialAnimation { id: animEstira
        NumberAnimation { target: sw; property: "estira"; to: 1; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: sw; property: "estira"; to: 0; duration: 190; easing.type: Easing.InOutQuad }
    }
    width: 42; height: 25
    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: sw.activo ? Estilo.acento : Estilo.apagado
        border.color: sw.activo ? "transparent" : Estilo.borde
        Behavior on color { ColorAnimation { duration: Estilo.normal } }
    }
    Rectangle {
        width: (sw.height - 4) * (1 + 0.42 * sw.estira); height: sw.height - 4; radius: height / 2
        y: 2; x: Math.min(2 + (sw.width - sw.height) * sw.pos, sw.width - 2 - width)
        color: "white"
        border.color: Qt.rgba(0, 0, 0, 0.06)
        Rectangle {   // sombra suave
            z: -1; anchors.centerIn: parent; anchors.verticalCenterOffset: 1
            width: parent.width + 1; height: parent.height + 1; radius: height / 2
            color: Qt.rgba(0, 0, 0, 0.12)
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.cambiar(!sw.activo) }
}
