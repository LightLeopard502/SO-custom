import QtQuick
import Aurora

// Botones juntos para elegir una opción corta (Baja / Normal / Alta). La elegida, como una pastilla.
Rectangle {
    id: s
    property var opciones: []        // [{clave, texto}]
    property string actual
    signal elegir(string clave)
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: fila.width + 4; height: 30; radius: 9
    color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.08, 0.08, 0.16, 0.06)
    Rectangle {    // la pastilla de la opción elegida se desliza
        id: pastilla
        readonly property Item el: rep.count && indice >= 0 ? rep.itemAt(indice) : null
        readonly property int indice: {
            for (var i = 0; i < s.opciones.length; i++) if (String(s.opciones[i].clave) === String(s.actual)) return i
            return -1
        }
        visible: !!el
        x: el ? el.x + 2 : 2; y: 2; width: el ? el.width : 0; height: s.height - 4; radius: 7
        color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.18) : "#FFFFFF"
        border.color: Estilo.borde
        Behavior on x { NumberAnimation { duration: Estilo.lenta; easing.type: Estilo.curva } }
        Behavior on width { NumberAnimation { duration: Estilo.lenta; easing.type: Estilo.curva } }
    }
    Row {
        id: fila; x: 2; y: 2
        Repeater {
            id: rep
            model: s.opciones
            Item {
                required property var modelData
                width: tx.implicitWidth + 26; height: s.height - 4
                Texto { id: tx; anchors.centerIn: parent; text: parent.modelData.texto; font.pixelSize: 13
                    font.weight: String(parent.modelData.clave) === String(s.actual) ? Font.DemiBold : Font.Normal }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: s.elegir(parent.modelData.clave) }
            }
        }
    }
}
