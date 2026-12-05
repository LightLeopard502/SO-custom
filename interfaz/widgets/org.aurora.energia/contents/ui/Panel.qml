import QtQuick

// Panel de Energía de Aurora (el cohete de la barra, maqueta 4). Solo QtQuick: se puede probar
// fuera de Plasma. Los datos salen de «aurora-control energia».
Item {
    id: panel
    property var datos: ({})
    property bool oscuro: false
    property color acento: "#7B4DFF"
    signal accion(string que, var valor)

    readonly property color cTexto: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color cSuave: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.64) : "#5F5E78"
    readonly property color cTenue: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.42) : Qt.rgba(0.086, 0.082, 0.17, 0.45)
    readonly property color cCaja: oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.48)
    readonly property color cCaja2: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.70)
    readonly property color cRaya: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0.086, 0.082, 0.17, 0.10)
    readonly property color cMarcado: Qt.rgba(acento.r, acento.g, acento.b, oscuro ? 0.20 : 0.13)

    readonly property int ancho: 344
    implicitWidth: ancho + 28
    implicitHeight: columna.implicitHeight + 28

    readonly property string perfil: datos.perfil || "equilibrado"
    readonly property var modos: [
        ["ahorro", "Ahorro", "Menos ruido y consumo"],
        ["equilibrado", "Equilibrado", "Lo normal"],
        ["rendimiento", "Rendimiento", "Todo a tope para juegos y IA"]
    ]
    readonly property var explicaciones: ({
        "ahorro": "El procesador va más tranquilo: menos ruido, menos calor y menos consumo.",
        "equilibrado": "Aurora sube la potencia cuando hace falta y la baja cuando no.",
        "rendimiento": "El procesador y la gráfica van al máximo. Se pone solo al abrir un juego."
    })

    Column {
        id: columna
        x: 14; y: 14; width: panel.ancho
        spacing: 10

        Item {
            width: parent.width; height: 30
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Energía"; color: panel.cTexto
                   font.family: "Sora"; font.pixelSize: 19; font.weight: Font.DemiBold }
            // batería (solo en portátiles)
            Row {
                visible: !!(panel.datos.bateria && panel.datos.bateria.hay)
                anchors.right: ajustes.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                Glifo { que: "bateria"; lado: 18; tinta: panel.cSuave; anchors.verticalCenter: parent.verticalCenter }
                Text { text: panel.datos.bateria ? (panel.datos.bateria.nivel + " %" + (panel.datos.bateria.cargando ? " · cargando" : "")) : ""
                       color: panel.cSuave; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold
                       anchors.verticalCenter: parent.verticalCenter }
            }
            Rectangle {
                id: ajustes
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: 26; height: 26; radius: 13; color: za.containsMouse ? panel.cCaja2 : panel.cCaja
                Glifo { anchors.centerIn: parent; que: "ajuste"; lado: 15; tinta: panel.cTexto }
                MouseArea { id: za; anchors.fill: parent; hoverEnabled: true; onClicked: panel.accion("ajustes", "") }
            }
        }

        // los tres modos
        Row {
            visible: panel.datos.hayPerfiles !== false
            width: parent.width; spacing: 8
            Repeater {
                model: panel.modos
                delegate: Rectangle {
                    id: m
                    required property var modelData
                    readonly property bool marcado: panel.perfil === modelData[0]
                    readonly property bool hay: (panel.datos.perfiles || ["ahorro", "equilibrado", "rendimiento"]).indexOf(modelData[0]) >= 0
                    width: (panel.ancho - 16) / 3; height: 112; radius: 14
                    color: marcado ? panel.cMarcado : (zm.containsMouse ? panel.cCaja2 : panel.cCaja)
                    border.width: marcado ? 1.5 : 0; border.color: panel.acento
                    opacity: hay ? 1 : 0.4
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: parent.width - 12; spacing: 6
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 38; height: 38; radius: 19; color: m.marcado ? panel.acento : panel.cCaja2
                            Behavior on color { ColorAnimation { duration: 160 } }
                            Glifo { anchors.centerIn: parent; que: m.modelData[0]; lado: 20; tinta: m.marcado ? "white" : panel.cTexto }
                        }
                        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: m.modelData[1]; color: panel.cTexto
                               font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: m.modelData[2]; color: panel.cTenue
                               wrapMode: Text.Wrap; maximumLineCount: 2; font.family: "Inter"; font.pixelSize: 11; lineHeight: 1.05 }
                    }
                    MouseArea { id: zm; anchors.fill: parent; hoverEnabled: true; enabled: m.hay
                                onClicked: panel.accion("perfil", m.modelData[0]) }
                }
            }
        }

        // qué hace el modo elegido
        Rectangle {
            width: parent.width; height: expl.implicitHeight + 22; radius: 14; color: panel.cCaja
            Glifo { id: ii; x: 13; anchors.verticalCenter: parent.verticalCenter; que: "info"; lado: 17; tinta: panel.acento }
            Text { id: expl; anchors.left: ii.right; anchors.leftMargin: 10; anchors.right: parent.right; anchors.rightMargin: 13
                   anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.Wrap; color: panel.cSuave
                   text: panel.datos.hayPerfiles === false ? "Este equipo no permite cambiar el modo de energía."
                                                           : panel.explicaciones[panel.perfil] || ""
                   font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium; lineHeight: 1.1 }
        }

        // no apagar la pantalla
        Rectangle {
            width: parent.width; height: 58; radius: 14; color: panel.cCaja
            Forma { id: sol; x: 12; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radio: 14
                    colores: ["#ffb340", "#ff8a00"]
                    Glifo { anchors.centerIn: parent; que: "sol"; lado: 17; tinta: "white"; grosor: 1.9 } }
            Column {
                anchors.left: sol.right; anchors.leftMargin: 11; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 110; spacing: 1
                Text { text: "No apagar la pantalla"; color: panel.cTexto; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { width: parent.width; text: "Ni suspender, hasta que lo quites"; color: panel.cTenue; elide: Text.ElideRight
                       font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter
                width: 38; height: 22; radius: 11
                color: panel.datos.despierto ? panel.acento : panel.cCaja2
                border.color: panel.datos.despierto ? "transparent" : panel.cRaya
                Behavior on color { ColorAnimation { duration: 180 } }
                Rectangle { width: 18; height: 18; radius: 9; color: "white"; y: 2
                            x: panel.datos.despierto ? 18 : 2; Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: panel.accion("despierto", panel.datos.despierto ? "off" : "on") }
            }
        }

        Text { leftPadding: 4; text: "Ajustes de energía…"; color: panel.acento
               font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
               MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.accion("ajustes", "") } }
    }
}
