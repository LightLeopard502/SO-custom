import QtQuick
import Aurora

// Tarjetas grandes para elegir una opción (Claro / Oscuro / Automático, perfiles de energía...).
Row {
    id: e
    property var opciones: []        // [{clave, texto, icono, nota}]
    property string actual
    signal elegir(string clave)
    spacing: 12
    readonly property real anchoOp: (width - spacing * (opciones.length - 1)) / Math.max(1, opciones.length)
    Repeater {
        model: e.opciones
        Rectangle {
            id: op
            required property var modelData
            readonly property bool elegida: String(modelData.clave) === String(e.actual)
            width: e.anchoOp; height: 96; radius: 12
            color: Estilo.oscuro ? Qt.rgba(1, 1, 1, zonaE.containsMouse ? 0.08 : 0.045) : (zonaE.containsMouse ? "#FAFAFF" : "#FFFFFF")
            border.width: elegida ? 2 : 1
            border.color: elegida ? "#8B5CFF" : (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.08, 0.08, 0.16, 0.08))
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
