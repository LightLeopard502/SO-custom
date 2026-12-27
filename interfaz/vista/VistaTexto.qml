import QtQuick
import Aurora

// Código (con números de línea) y texto normal
Item {
    id: v
    property var d: ({})
    readonly property bool codigo: d.tipo === "codigo"
    readonly property string letra: codigo ? "JetBrains Mono" : Estilo.letra
    Flickable {
        id: hoja
        anchors.fill: parent
        contentWidth: v.codigo ? Math.max(width, cuerpo.x + cuerpo.implicitWidth + 24) : width
        contentHeight: cuerpo.y + cuerpo.implicitHeight + 24
        boundsBehavior: Flickable.StopAtBounds
        Text {
            id: numeros
            visible: v.codigo
            x: 18; y: 20
            textFormat: Text.RichText
            text: v.d.numeros || ""
            color: Estilo.oscuro ? "#5A586F" : "#B1AEC4"
            font: cuerpo.font
        }
        TextEdit {
            id: cuerpo
            x: v.codigo ? numeros.x + numeros.implicitWidth + 18 : 40; y: v.codigo ? 20 : 34
            width: v.codigo ? implicitWidth : hoja.width - 80
            readOnly: true; selectByMouse: false
            textFormat: v.codigo ? TextEdit.RichText : TextEdit.PlainText
            wrapMode: v.codigo ? TextEdit.NoWrap : TextEdit.Wrap
            text: v.d.x || ""
            color: Estilo.texto
            font.family: v.letra; font.pixelSize: v.codigo ? 13 : 15
        }
    }
    Barrita { hoja: hoja }
    Text {
        visible: v.d.cortado === true
        anchors { right: parent.right; bottom: parent.bottom; margins: 14 }
        text: "Solo el principio del archivo"
        color: Estilo.suave; font.family: Estilo.letra; font.pixelSize: 12
    }
}
