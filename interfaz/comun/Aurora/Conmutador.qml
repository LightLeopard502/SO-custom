import QtQuick

// Interruptor alargado (sí / no) para las opciones de las ventanas de ajustes.
Item {
    id: sw
    property bool activo: false
    signal cambiar(bool v)
    width: 42; height: 25
    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: sw.activo ? Estilo.acento : Estilo.apagado
        border.color: sw.activo ? "transparent" : Estilo.borde
        Behavior on color { ColorAnimation { duration: Estilo.normal } }
    }
    Rectangle {
        width: sw.height - 4; height: width; radius: width / 2
        y: 2; x: sw.activo ? sw.width - width - 2 : 2
        color: "white"
        border.color: Qt.rgba(0, 0, 0, 0.06)
        Behavior on x { NumberAnimation { duration: Estilo.normal; easing.type: Estilo.curva } }
        Rectangle {   // sombra suave
            z: -1; anchors.centerIn: parent; anchors.verticalCenterOffset: 1
            width: parent.width + 1; height: width; radius: width / 2
            color: Qt.rgba(0, 0, 0, 0.12)
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.cambiar(!sw.activo) }
}
