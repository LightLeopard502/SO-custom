import QtQuick
import Aurora

// Botón de los Ajustes: gris suave, o del color de acento si es «principal».
Rectangle {
    id: b
    property string texto
    property string icono
    property bool principal: false
    property bool ocupado: false
    signal pulsado()
    implicitWidth: fila.implicitWidth + 30
    width: implicitWidth
    height: 30; radius: height / 2     // en pastilla, como los botones de los avisos de cristal
    implicitHeight: 30
    anchors.verticalCenter: parent && parent.height > 0 ? parent.verticalCenter : undefined
    color: principal ? (zona.pressed ? Qt.darker(Estilo.acento, 1.15) : Estilo.acento)
                     : (zona.containsMouse ? (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0.08, 0.08, 0.16, 0.11))
                                           : (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0.08, 0.08, 0.16, 0.06)))
    Behavior on color { ColorAnimation { duration: Estilo.rapida } }
    opacity: ocupado ? 0.6 : 1
    Row {
        id: fila; anchors.centerIn: parent; spacing: 7
        Icono { visible: b.icono !== ""; nombre: b.icono; lado: 14; anchors.verticalCenter: parent.verticalCenter
            color: b.principal ? "white" : Estilo.texto }
        Texto { text: b.ocupado ? "Un momento…" : b.texto; font.pixelSize: 13; font.weight: Font.Medium
            color: b.principal ? "white" : Estilo.texto; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        enabled: !b.ocupado; onClicked: b.pulsado() }
}
