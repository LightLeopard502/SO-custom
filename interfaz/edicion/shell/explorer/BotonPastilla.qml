import QtQuick

// Botón en pastilla de Aurora: icono de línea + texto. «principal» = violeta (Listo).
Item {
    id: b
    property string texto
    property string glifo: ""
    property bool oscuro: false
    property bool principal: false
    property bool marcado: false
    property real alto: 32
    signal pulsado()
    readonly property color tx: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color ac: oscuro ? "#9A7BFF" : "#7B4DFF"
    implicitWidth: fila.implicitWidth + (principal ? 40 : 28)
    implicitHeight: alto
    width: implicitWidth; height: implicitHeight

    Rectangle {
        anchors.fill: parent
        radius: height / 2; antialiasing: true
        color: b.principal ? (raton.pressed ? Qt.darker(b.ac, 1.12) : b.ac)
             : (raton.pressed ? (b.oscuro ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.14))
             : (b.marcado || raton.containsMouse ? (b.oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.08))
             : "transparent"))
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    Row {
        id: fila
        anchors.centerIn: parent
        spacing: 7
        Glifo {
            visible: b.glifo !== ""
            nombre: b.glifo; width: 16; height: 16; grosor: 1.6
            color: b.principal ? "white" : b.tx
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: b.texto
            color: b.principal ? "white" : b.tx
            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
            renderType: Text.QtRendering
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    MouseArea {
        id: raton
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: b.pulsado()
    }
}
