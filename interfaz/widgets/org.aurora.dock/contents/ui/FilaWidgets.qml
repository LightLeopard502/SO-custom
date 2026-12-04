import QtQuick

// Fila de widgets del dock (maquetas 2 y 7): el primer botón vuelve a las apps; mantener pulsado
// un widget = modo edición (tiemblan, insignia roja para quitar, «Añadir» y «Listo»).
// Arrastrar en modo edición = cambiar de orden. Solo QtQuick.
Item {
    id: f
    property var lista: []
    property var datos: ({})
    property bool oscuro: false
    property bool editando: false
    readonly property real hueco: 8
    readonly property real relleno: 10
    signal accion(string wid, string que, string valor)
    signal abrir(string wid, var item)
    signal quitar(string wid)
    signal mover(int desde, int hasta)
    signal anadir(var item)
    signal editar(bool si)

    implicitWidth: fila.width + relleno * 2
    implicitHeight: 96

    readonly property color tx2: oscuro ? Qt.rgba(235 / 255, 233 / 255, 1, 0.58) : "#6B6A80"

    function tarjeta(wid) {
        for (var i = 0; i < rep.count; ++i) { var it = rep.itemAt(i); if (it && it.wid === wid) return it.tarjeta }
        return null
    }

    Row {
        id: fila
        x: f.relleno; anchors.verticalCenter: parent.verticalCenter
        spacing: f.hueco
        Tarjeta { wid: "volver"; datos: f.datos; oscuro: f.oscuro
            opacity: f.editando ? 0.4 : 1; enabled: !f.editando
            onAccion: (q, v) => f.accion("volver", q, v) }
        Repeater {
            id: rep
            model: f.lista
            delegate: Item {
                id: hueco
                required property string modelData
                required property int index
                readonly property string wid: modelData
                readonly property alias tarjeta: tj
                width: tj.width; height: tj.height
                Tarjeta {
                    id: tj
                    wid: hueco.modelData
                    datos: f.datos; oscuro: f.oscuro
                    vista: f.editando
                    // tiembla en modo edición (cada uno a su ritmo, como los iconos del móvil)
                    property real giro: 0
                    rotation: giro
                    SequentialAnimation on giro {
                        running: f.editando; loops: Animation.Infinite
                        NumberAnimation { to: (hueco.index % 2 ? -1 : 1) * 1.1; duration: 120 + (hueco.index % 3) * 15; easing.type: Easing.InOutSine }
                        NumberAnimation { to: (hueco.index % 2 ? 1 : -1) * 1.1; duration: 240 + (hueco.index % 3) * 30; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0; duration: 120 + (hueco.index % 3) * 15; easing.type: Easing.InOutSine }
                        onStopped: tj.giro = 0
                    }
                    z: arr.drag.active ? 10 : 0
                    scale: arr.drag.active ? 1.04 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    onAccion: (q, v) => f.accion(hueco.wid, q, v)
                    onAbrir: f.abrir(hueco.wid, tj)
                    onMantener: f.editar(true)
                    // insignia roja para quitar (salen todas a la vez, maqueta 7)
                    Rectangle {
                        x: -8; y: -8; width: 21; height: 21; radius: 10.5; z: 5
                        color: "#FF453A"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
                        scale: f.editando ? 1 : 0
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                        Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: "white" }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; enabled: f.editando
                            cursorShape: Qt.PointingHandCursor; onClicked: f.quitar(hueco.wid) }
                    }
                }
                // arrastrar para cambiar de orden (solo en modo edición)
                MouseArea {
                    id: arr
                    anchors.fill: parent
                    enabled: f.editando
                    cursorShape: f.editando ? Qt.OpenHandCursor : Qt.ArrowCursor
                    drag.target: tj; drag.axis: Drag.XAxis
                    onPositionChanged: {
                        if (!drag.active) return
                        var centro = hueco.x + tj.x + tj.width / 2
                        for (var i = 0; i < rep.count; ++i) {
                            var o = rep.itemAt(i)
                            if (i !== hueco.index && centro > o.x && centro < o.x + o.width) {
                                f.mover(hueco.index, i); break
                            }
                        }
                    }
                    onReleased: tj.x = 0
                }
            }
        }
        // casilla «Añadir» (abre el panel de widgets)
        Rectangle {
            id: anadir
            visible: f.editando || f.lista.length === 0
            width: 76; height: 76; radius: 16; color: "transparent"
            border.width: 1.5; border.color: f.oscuro ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.30)
            Column { anchors.centerIn: parent; spacing: 4
                Glifo { anchors.horizontalCenter: parent.horizontalCenter; width: 20; height: 20; grosor: 1.8; nombre: "mas"; color: f.tx2 }
                Text { text: "Añadir"; color: f.tx2; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: f.anadir(anadir) }
        }
    }

    // encima del dock en modo edición: pista y «Listo»
    Rectangle {
        visible: opacity > 0
        opacity: f.editando ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        // pegado al borde izquierdo del dock, como en la maqueta 7
        x: f.relleno; y: -44; height: 26; radius: 13; width: pista.implicitWidth + 24
        color: f.oscuro ? Qt.rgba(0.13, 0.12, 0.22, 0.85) : Qt.rgba(1, 1, 1, 0.78)
        border.width: 1; border.color: f.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.9)
        Text { id: pista; anchors.centerIn: parent; textFormat: Text.StyledText
            text: "Arrastra para ordenar · pulsa <b><font color='#FF453A'>−</font></b> para quitar"
            color: f.oscuro ? "#F3F2FB" : "#16152B"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
    }
    Rectangle {
        visible: opacity > 0
        opacity: f.editando ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        x: f.width - width; y: -46; width: 84; height: 30; radius: 15
        color: f.oscuro ? "#9A7BFF" : "#7B4DFF"
        Text { anchors.centerIn: parent; text: "Listo"; color: "white"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: f.editar(false) }
    }
}
