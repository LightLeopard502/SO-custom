import QtQuick
import QtQuick.Window
import Aurora

// Carpetas y archivos que no se pueden enseñar por dentro
Item {
    id: v
    property var d: ({})
    Row {
        anchors.verticalCenter: parent.verticalCenter
        x: 34; spacing: 26
        Image {
            width: 116; height: 116; sourceSize: Qt.size(Math.round(116 * Screen.devicePixelRatio), Math.round(116 * Screen.devicePixelRatio))
            source: "image://icono/" + (v.d.icono || "unknown")
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: v.width - 34 * 2 - 116 - 26; spacing: 8
            Text {
                width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                text: v.d.nombre || ""; textFormat: Text.PlainText
                color: Estilo.texto; font.family: Estilo.letraTitulo; font.pixelSize: 18; font.weight: Font.DemiBold
            }
            Text {
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                text: v.d.detalle || ""; textFormat: Text.PlainText
                color: Estilo.suave; font.family: Estilo.letra; font.pixelSize: 14
            }
        }
    }
}
