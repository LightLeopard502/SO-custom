import QtQuick

// Interruptor alargado (sí / no) para las opciones de las ventanas de ajustes.
Item {
    id: sw
    property bool activo: false
    signal cambiar(bool v)
    // cristal líquido (4-dic): mientras cruza, la bola se vuelve una lupa de cristal y al llegar se asienta
    property real vidrio: 0
    property real pos: activo ? 1 : 0
    Behavior on pos { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
    property bool listo: false
    Component.onCompleted: listo = true
    onActivoChanged: if (listo) animVidrio.restart()
    SequentialAnimation { id: animVidrio
        NumberAnimation { target: sw; property: "vidrio"; to: 1; duration: 130; easing.type: Easing.OutQuad }
        PauseAnimation { duration: 60 }
        NumberAnimation { target: sw; property: "vidrio"; to: 0; duration: 220; easing.type: Easing.InOutQuad }
    }
    width: 42; height: 25
    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: Estilo.apagado
        border.color: sw.pos > 0.99 ? "transparent" : Estilo.borde
    }
    Rectangle {    // el color avanza con la bola (bajo el cristal se ve a medio llenar)
        height: parent.height; radius: height / 2
        width: sw.height + (sw.width - sw.height) * sw.pos
        color: Estilo.acento; opacity: Math.min(1, sw.pos * 4)
    }
    BolaCristal {
        lado: sw.height - 4; vidrio: sw.vidrio
        cx: 2 + (sw.height - 4) / 2 + (sw.width - sw.height) * sw.pos
        cy: sw.height / 2
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.cambiar(!sw.activo) }
}
