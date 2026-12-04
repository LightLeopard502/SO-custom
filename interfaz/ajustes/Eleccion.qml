import QtQuick
import Aurora

// Tarjetas grandes para elegir una opción (Claro / Oscuro / Automático, perfiles de energía...).
Item {
    id: e
    implicitHeight: 96; height: 96
    readonly property int indice: {
        for (var i = 0; i < opciones.length; i++) if (String(opciones[i].clave) === String(actual)) return i
        return -1
    }
    property var opciones: []        // [{clave, texto, icono, nota}]
    property string actual
    signal elegir(string clave)
    property real spacing: 12
    readonly property real anchoOp: (width - spacing * (opciones.length - 1)) / Math.max(1, opciones.length)
    Row {
        id: fila
        width: e.width; spacing: e.spacing
        Repeater {
            id: repE
            model: e.opciones
            Rectangle {
                id: op
                required property var modelData
                readonly property bool elegida: String(modelData.clave) === String(e.actual)
                width: e.anchoOp; height: 96; radius: 12
                color: Estilo.oscuro ? Qt.rgba(1, 1, 1, zonaE.containsMouse ? 0.08 : 0.045) : (zonaE.containsMouse ? "#FAFAFF" : "#FFFFFF")
                border.width: 1
                border.color: (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.08, 0.08, 0.16, 0.08))
                Column {
                    anchors.centerIn: parent; spacing: 8
                    Icono { anchors.horizontalCenter: parent.horizontalCenter; nombre: op.modelData.icono || ""
                        lado: 26; color: op.elegida ? "#8B5CFF" : Estilo.texto }
                    Texto { anchors.horizontalCenter: parent.horizontalCenter; text: op.modelData.texto
                        font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter }
                    Texto { anchors.horizontalCenter: parent.horizontalCenter; visible: !!op.modelData.nota
                        text: op.modelData.nota || ""; font.pixelSize: 12; color: Estilo.suave }
                }
                MouseArea { id: zonaE; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: e.elegir(String(op.modelData.clave)) }
            }
        }
    }
    // la elegida la marca un aro de color que viaja como una gota de cristal
    GotaSelector {
        id: gotaE
        readonly property Item meta: repE.count, repE.itemAt(Math.max(0, e.indice))
        visible: e.indice >= 0
        y: 0; alto: 96; radio: 12
        ox: meta ? meta.x : 0; ow: meta ? meta.width : 0
        relleno: Qt.rgba(0.545, 0.36, 1, 0.05); aro: "#8B5CFF"
    }
}
