import QtQuick

// Botón de Aurora: «principal» = relleno del color de acento; si no, de cristal.
Rectangle {
    id: b
    property string texto
    property bool principal: false
    signal pulsado()
    implicitWidth: etiqueta.implicitWidth + 28; implicitHeight: 32
    radius: height / 2
    color: principal ? Estilo.acento : (zona.containsMouse ? Estilo.hover : Estilo.cristal)
    border.color: principal ? "transparent" : Estilo.borde
    Behavior on color { ColorAnimation { duration: Estilo.rapida } }
    scale: zona.pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: Estilo.rapida; easing.type: Estilo.curva } }
    Text {
        id: etiqueta; anchors.centerIn: parent; text: b.texto
        color: b.principal ? "white" : Estilo.texto
        font.family: Estilo.letra; font.pixelSize: Estilo.tamTexto; font.weight: Font.DemiBold
    }
    MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
}
