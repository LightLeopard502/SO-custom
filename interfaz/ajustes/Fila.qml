import QtQuick
import QtQuick.Layouts
import Aurora

// Fila de una tarjeta: [icono] Título / subtítulo ........ [lo de la derecha]
// Todo centrado en vertical. Si «pulsable», se ilumina al pasar el ratón.
Item {
    id: f
    property string titulo
    property string subtitulo
    property string icono            // icono suelto (del color del texto)
    property string iconoCuadro      // icono en cuadradito de color
    property color colorCuadro: "#2E8BFF"
    property bool negrita: false
    property bool pulsable: false
    property bool flecha: false      // «›» a la derecha (abre algo)
    property real sangria: 0         // hueco a la izquierda (para alinear con el ✓ de la red actual)
    default property alias derecha: zonaDer.data
    property alias izquierda: zonaIzq.data
    signal pulsado()
    width: parent ? parent.width : 400
    implicitHeight: Math.max(48, fila.implicitHeight + 20)
    height: implicitHeight

    Rectangle {    // separador (no en la primera fila)
        visible: !f.Positioner.isFirstItem
        x: 16; width: parent.width - 32; height: 1; y: 0
        color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.08, 0.08, 0.16, 0.08)
    }
    Rectangle {    // iluminado
        anchors.fill: parent; anchors.margins: 4; radius: 8
        color: Estilo.hover
        visible: f.pulsable && zona.containsMouse
    }
    MouseArea {
        id: zona; anchors.fill: parent
        enabled: f.pulsable; hoverEnabled: f.pulsable
        cursorShape: f.pulsable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: f.pulsado()
    }
    RowLayout {
        id: fila
        anchors.left: parent.left; anchors.right: parent.right
        anchors.leftMargin: 16; anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12
        Item { visible: f.sangria > 0; Layout.preferredWidth: f.sangria - 12; Layout.preferredHeight: 1
            Row { id: zonaIzq; anchors.centerIn: parent } }
        IconoCuadro {
            visible: f.iconoCuadro !== ""; nombre: f.iconoCuadro; color: f.colorCuadro; lado: 26
            Layout.alignment: Qt.AlignVCenter
        }
        Icono {
            visible: f.icono !== ""; nombre: f.icono; color: Estilo.texto; lado: 18; opacity: 0.8
            Layout.alignment: Qt.AlignVCenter
        }
        ColumnLayout {
            spacing: 2
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            Texto {
                Layout.fillWidth: true
                text: f.titulo; font.weight: f.negrita ? Font.DemiBold : Font.Normal
            }
            Texto {
                Layout.fillWidth: true
                visible: f.subtitulo !== ""; text: f.subtitulo
                font.pixelSize: 12; color: Estilo.suave
            }
        }
        Row {
            id: zonaDer
            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
            spacing: 10
            height: 32
            // todo lo de la derecha, centrado en vertical
            onChildrenChanged: { for (var i = 0; i < children.length; i++) children[i].anchors.verticalCenter = zonaDer.verticalCenter }
        }
        Icono {
            visible: f.flecha; nombre: "derecha"; color: Estilo.suave; lado: 14
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
