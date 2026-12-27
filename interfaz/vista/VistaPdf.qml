import QtQuick
import QtQuick.Effects
import QtQuick.Window
import Aurora

// PDF (y documentos de Office pasados a PDF): páginas una debajo de otra, dibujadas al tamaño exacto
Rectangle {
    id: v
    property var d: ({})
    color: Estilo.oscuro ? "#2B2A3D" : "#E4E1EF"
    ListView {
        id: hojas
        anchors.fill: parent
        topMargin: 24; bottomMargin: 24; spacing: 18
        model: v.d.paginas || 0
        cacheBuffer: height
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            required property int index
            width: hojas.width; height: pagina.height
            RectangularShadow {
                anchors.fill: pagina; blur: 18; offset.y: 4; color: Qt.rgba(0.03, 0.04, 0.13, 0.24)
                visible: GraphicsInfo.api !== GraphicsInfo.Software
            }
            Rectangle {
                id: pagina
                anchors.horizontalCenter: parent.horizontalCenter
                width: v.width - 48; height: Math.round(width * v.d.alto / v.d.ancho)
                color: "white"
                Image {
                    anchors.fill: parent
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: Math.round(parent.width * Screen.devicePixelRatio)
                    source: "image://pagina/" + (index + 1) + "/" + encodeURIComponent(v.d.ruta_pdf || v.d.ruta)
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
            }
        }
    }
    Barrita { hoja: hojas }
    // «3 de 12» mientras se pasa de página
    Rectangle {
        visible: (v.d.paginas || 0) > 1
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 }
        width: cuenta.implicitWidth + 24; height: 28; radius: 14
        color: Qt.rgba(0.08, 0.08, 0.14, 0.78)
        opacity: ver.running || hojas.moving ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 260 } }
        Timer { id: ver; interval: 1600; running: true }
        Connections { target: hojas; function onContentYChanged() { ver.restart() } }
        Text {
            id: cuenta
            anchors.centerIn: parent
            readonly property int n: Math.max(0, hojas.indexAt(10, hojas.contentY + hojas.height / 2))
            text: (n + 1) + " de " + v.d.paginas
            color: "white"; font.family: Estilo.letra; font.pixelSize: 13; font.weight: Font.Medium
        }
    }
}
