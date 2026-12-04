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
    // cristal líquido (4-dic): mientras cruza, la bola crece y se vuelve una lupa de cristal
    // transparente (se ve el color de debajo); al llegar se asienta en blanco.
    property real pos: local ? 1 : 0
    Behavior on pos { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
    property real vidrio: 0
    property bool listo: false
    Component.onCompleted: listo = true
    onLocalChanged: if (listo) animVidrio.restart()
    SequentialAnimation { id: animVidrio
        NumberAnimation { target: sw; property: "vidrio"; to: 1; duration: 130; easing.type: Easing.OutQuad }
        PauseAnimation { duration: 60 }
        NumberAnimation { target: sw; property: "vidrio"; to: 0; duration: 220; easing.type: Easing.InOutQuad }
    }
    Forma { anchors.fill: parent
        relleno: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0.08, 0.08, 0.16, 0.15) }
    Rectangle {    // el color avanza con la bola (bajo el cristal se ve a medio llenar)
        height: parent.height; radius: height / 2; antialiasing: true
        width: sw.height + (sw.width - sw.height) * sw.pos
        color: "#8B5CFF"; opacity: Math.min(1, sw.pos * 4)
    }
    BolaCristal {
        lado: sw.height - 4; vidrio: sw.vidrio
        cx: 2 + (sw.height - 4) / 2 + (sw.width - sw.height) * sw.pos
        cy: sw.height / 2
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
        onClicked: { sw.local = !sw.local; sw.cambiar(sw.local) } }
}
