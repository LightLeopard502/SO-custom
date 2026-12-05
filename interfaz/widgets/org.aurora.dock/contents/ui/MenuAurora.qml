import QtQuick

// Menú de Aurora (logo y nombre de la app de la barra, maquetas 6 y 7): compacto, con iconos
// de línea y atajos a la derecha. Mide exactamente lo que ocupan sus opciones (antes Plasma
// estiraba la ventanita y dejaba huecos enormes entre ellas). Solo QtQuick.
//   opciones: [[texto, id, icono, atajo], "-", ...]   (atajo opcional; «›» = submenú)
Item {
    id: menu
    property var opciones: []
    property bool oscuro: false
    property color acento: "#7B4DFF"
    property Component cabecera: null
    signal elegido(string id)

    readonly property color cTexto: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color cTenue: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.42) : Qt.rgba(0.086, 0.082, 0.17, 0.42)
    readonly property color cRaya: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0.086, 0.082, 0.17, 0.10)
    property int ancho: 276
    implicitWidth: ancho + 12
    implicitHeight: columna.implicitHeight + 12

    Column {
        id: columna
        x: 6; y: 6; width: menu.ancho
        Loader { width: parent.width; active: menu.cabecera !== null; sourceComponent: menu.cabecera; visible: active }
        Repeater {
            model: menu.opciones
            delegate: Item {
                id: op
                required property var modelData
                readonly property bool raya: modelData === "-"
                width: menu.ancho
                height: raya ? 13 : 30
                Rectangle { visible: op.raya; anchors.centerIn: parent; width: parent.width - 8; height: 1; color: menu.cRaya }
                Rectangle {
                    visible: !op.raya
                    anchors.fill: parent; radius: 7
                    color: zona.containsMouse ? menu.acento : "transparent"
                }
                GlifoMenu {
                    visible: !op.raya && !!op.modelData[2]
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    que: op.raya ? "" : (op.modelData[2] || ""); lado: 16
                    tinta: zona.containsMouse ? "white" : menu.cTexto
                }
                Text {
                    visible: !op.raya
                    x: 37; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 37 - atajo.implicitWidth - 18
                    text: op.raya ? "" : op.modelData[0]; elide: Text.ElideRight
                    color: zona.containsMouse ? "white" : menu.cTexto
                    font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Medium
                }
                Text {
                    id: atajo
                    visible: !op.raya && !!op.modelData[3]
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                    text: op.raya ? "" : (op.modelData[3] || "")
                    color: zona.containsMouse ? Qt.rgba(1, 1, 1, 0.78) : menu.cTenue
                    font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium
                }
                MouseArea { id: zona; anchors.fill: parent; enabled: !op.raya; hoverEnabled: true
                            onClicked: menu.elegido(op.modelData[1]) }
            }
        }
    }
}
