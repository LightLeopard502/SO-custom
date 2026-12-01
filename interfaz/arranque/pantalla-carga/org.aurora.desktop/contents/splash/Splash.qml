// Pantalla de carga de Aurora: logo, saludo y barra fina sobre la aurora desenfocada.
// El instalador cambia __NOMBRE__, __CLARO__ y __OSCURO__.
import QtQuick

Rectangle {
    id: raiz
    color: "#05050d"
    property int stage

    readonly property int hora: new Date().getHours()
    readonly property bool oscuro: hora < __CLARO__ || hora >= __OSCURO__
    readonly property color tinta: oscuro ? Qt.rgba(0.94, 0.93, 1, 0.88) : Qt.rgba(0.08, 0.07, 0.17, 0.8)

    onStageChanged: {
        if (stage >= 1) contenido.opacity = 1
        barra.ancho = Math.min(1, stage / 6)
    }

    Image {
        anchors.fill: parent
        source: raiz.oscuro ? "images/fondo-oscuro.jpg" : "images/fondo-claro.jpg"
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle { anchors.fill: parent; color: raiz.oscuro ? Qt.rgba(0.01, 0.01, 0.04, 0.5) : Qt.rgba(1, 1, 1, 0.2) }

    Item {
        id: contenido
        anchors.fill: parent
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }

        Column {
            anchors.centerIn: parent
            spacing: 0
            Image {
                id: logo
                anchors.horizontalCenter: parent.horizontalCenter
                source: "images/logo.svg"
                width: 118; height: 118
                sourceSize.width: 236; sourceSize.height: 236
                // respira suavemente
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.75; duration: 1300; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 1300; easing.type: Easing.InOutSine }
                }
            }
            Item { width: 1; height: 30 }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Hola, __NOMBRE__"
                color: raiz.tinta
                font.family: "Inter"; font.pixelSize: 19; font.weight: Font.Medium
            }
            Item { width: 1; height: 34 }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 220; height: 4; radius: 2
                color: raiz.oscuro ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0.08, 0.07, 0.17, 0.12)
                Rectangle {
                    id: barra
                    property real ancho: 0
                    height: parent.height; radius: 2
                    width: Math.max(4, parent.width * ancho)
                    color: raiz.oscuro ? "white" : "#17162c"
                    Behavior on width { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
