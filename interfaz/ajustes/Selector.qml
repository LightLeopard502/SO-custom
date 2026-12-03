import QtQuick
import QtQuick.Controls
import Aurora

// Desplegable: enseña lo elegido y, al pulsar, la lista de opciones ({clave, texto}).
Rectangle {
    id: s
    property var opciones: []
    property string actual
    signal elegir(string clave)
    readonly property string textoActual: {
        for (var i = 0; i < opciones.length; i++) if (String(opciones[i].clave) === String(actual)) return opciones[i].texto
        return actual || "Elegir…"
    }
    implicitWidth: Math.min(320, et.implicitWidth + 40)
    width: implicitWidth
    height: 30; radius: 8
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    color: zona.containsMouse ? (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0.08, 0.08, 0.16, 0.10))
                              : (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0.08, 0.08, 0.16, 0.06))
    Behavior on color { ColorAnimation { duration: Estilo.rapida } }
    Texto { id: et; x: 12; width: parent.width - 36; anchors.verticalCenter: parent.verticalCenter
        text: s.textoActual; font.pixelSize: 13 }
    Icono { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
        nombre: "abajo"; lado: 12; color: Estilo.texto; opacity: 0.6 }
    MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: lista.open() }
    Popup {
        id: lista
        y: s.height + 4
        x: s.width - width
        width: Math.max(s.width, 220)
        padding: 6
        height: Math.min(360, vista.contentHeight + 12)
        background: Rectangle {
            radius: 12
            color: Estilo.oscuro ? "#2A2944" : "#FFFFFF"
            border.color: Estilo.borde
        }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 } }
        ListView {
            id: vista
            anchors.fill: parent; clip: true
            model: s.opciones
            delegate: Rectangle {
                required property var modelData
                width: vista.width; height: 34; radius: 7
                color: zonaOp.containsMouse ? Estilo.acento : "transparent"
                Icono { x: 8; anchors.verticalCenter: parent.verticalCenter; nombre: "ok"; lado: 13
                    visible: String(modelData.clave) === String(s.actual)
                    color: zonaOp.containsMouse ? "white" : Estilo.acento }
                Texto { x: 30; width: parent.width - 38; anchors.verticalCenter: parent.verticalCenter
                    text: modelData.texto; font.pixelSize: 13
                    color: zonaOp.containsMouse ? "white" : Estilo.texto }
                MouseArea { id: zonaOp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { lista.close(); s.elegir(String(modelData.clave)) } }
            }
        }
    }
}
