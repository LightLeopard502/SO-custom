import QtQuick
import Aurora
import "../ajustes"

// Un paso: qué hace, y al tocarlo se abre para cambiar sus datos.
Item {
    id: p
    property int cual: 0
    property var datos: ({})
    property bool ultimo: false
    property bool sobra: false       // se puede quitar
    property bool abierto: false
    signal tocado()
    signal cambiado(string clave, string valor)
    signal quitado()
    readonly property var campos: datos.campos || []
    readonly property bool seAbre: campos.length > 0 || sobra
    width: parent ? parent.width : 500
    height: 68 + (abierto ? filas.implicitHeight + 14 : 0)
    Behavior on height { SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.2 } }

    // entran una detrás de otra
    opacity: 0; scale: 0.96
    transform: Translate { id: baja; y: 26 }
    Component.onCompleted: entra.start()
    SequentialAnimation {
        id: entra
        PauseAnimation { duration: p.cual * 150 }
        ParallelAnimation {
            NumberAnimation { target: p; property: "opacity"; to: 1; duration: 180 }
            SpringAnimation { target: p; property: "scale"; to: 1; spring: 3.6; damping: 0.41; epsilon: 0.002 }
            SpringAnimation { target: baja; property: "y"; to: 0; spring: 3.6; damping: 0.41; epsilon: 0.2 }
        }
    }

    Rectangle { visible: !p.ultimo; x: 33; y: parent.height; width: 2; height: 14; color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0.08, 0.08, 0.16, 0.12) }
    Rectangle {
        anchors.fill: parent; radius: 16; clip: true
        color: Estilo.oscuro ? (zona.containsMouse && !p.abierto ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.05)) : "white"
        border.color: zona.containsMouse || p.abierto ? (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0.08, 0.08, 0.16, 0.16))
                                                      : (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.08, 0.08, 0.16, 0.08))
        Behavior on border.color { ColorAnimation { duration: Estilo.normal } }
        MouseArea { id: zona; width: parent.width; height: 68; hoverEnabled: p.seAbre; enabled: p.seAbre; cursorShape: p.seAbre ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: p.tocado() }
        IconoCuadro { x: 17; y: 17; lado: 34; nombre: p.datos.icono || ""; color: p.datos.color || "#7C4DFF" }
        Column {
            x: 66; width: parent.width - x - 50; spacing: 3
            y: 34 - height / 2
            Texto { width: parent.width; text: p.datos.titulo || ""; font.pixelSize: 14; font.weight: Font.DemiBold }
            Texto {
                width: parent.width; visible: text !== ""; font.pixelSize: 13
                text: p.datos.prueba || p.datos.texto || ""
                color: p.datos.mal || (p.datos.prueba && !p.datos.bien) ? (Estilo.oscuro ? "#FFB340" : "#B86400") : Estilo.suave
            }
        }
        // probado
        Item {
            anchors.right: parent.right; anchors.rightMargin: 17; y: 23; width: 22; height: 22
            scale: p.datos.prueba && p.datos.bien ? 1 : 0; visible: scale > 0.01
            Behavior on scale { SpringAnimation { spring: 5.4; damping: 0.3; epsilon: 0.005 } }
            Rectangle { anchors.fill: parent; radius: 11; color: "#34C759" }
            Icono { anchors.centerIn: parent; nombre: "ok"; lado: 13; color: "white" }
        }
        Column {
            id: filas
            x: 66; y: 66; width: parent.width - x - 17; spacing: 8
            opacity: p.abierto ? 1 : 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Estilo.normal } }
            Repeater {
                model: p.campos.length
                Row {
                    id: fila
                    required property int index
                    readonly property var c: p.campos[index] || ({})
                    width: filas.width; spacing: 10
                    Texto { width: 88; height: 32; text: fila.c.titulo || ""; font.pixelSize: 13; color: Estilo.suave }
                    Campo {
                        id: caja
                        width: parent.width - 98
                        texto: fila.c.valor || ""
                        function mandar() { if (texto !== fila.c.valor) p.cambiado(fila.c.clave, texto); texto = Qt.binding(() => fila.c.valor || "") }
                        onAceptar: { mandar(); p.tocado() }
                        entrada.onActiveFocusChanged: if (!entrada.activeFocus) mandar()
                    }
                }
            }
            Texto { visible: p.sobra; text: "Quitar este paso"; font.pixelSize: 13; font.weight: Font.Medium; color: Estilo.rojo; height: 24
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: p.quitado() } }
        }
    }
}
