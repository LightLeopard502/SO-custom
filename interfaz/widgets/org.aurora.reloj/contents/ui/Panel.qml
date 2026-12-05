import QtQuick

// Calendario de Aurora (al pulsar la fecha de la barra, maqueta 5). Solo QtQuick: se puede
// probar fuera de Plasma. Los eventos salen de tu Google Calendar («aurora-isla eventos AAAA-MM»).
Item {
    id: panel
    property var datos: ({})            // {hay, dias: {"2026-12-05": [eventos]}}
    property bool oscuro: false
    property color acento: "#7B4DFF"
    property date hoy: new Date()
    property int desfase: 0             // meses respecto al actual
    property string elegido: ""         // día elegido (AAAA-MM-DD); vacío = hoy
    signal accion(string que, var valor)
    signal cambiarMes(string mes)

    readonly property color cTexto: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color cSuave: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.64) : "#5F5E78"
    readonly property color cTenue: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.40) : Qt.rgba(0.086, 0.082, 0.17, 0.42)
    readonly property color cCaja: oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.48)
    readonly property color cCaja2: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.70)
    readonly property color cRaya: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0.086, 0.082, 0.17, 0.10)

    readonly property int ancho: 344
    implicitWidth: ancho + 28
    implicitHeight: columna.implicitHeight + 28

    readonly property var meses: ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto",
                                  "Septiembre", "Octubre", "Noviembre", "Diciembre"]
    readonly property var diasSemana: ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"]
    readonly property date mes: new Date(hoy.getFullYear(), hoy.getMonth() + desfase, 1)
    function clave(d) { return d.getFullYear() + "-" + ("0" + (d.getMonth() + 1)).slice(-2) + "-" + ("0" + d.getDate()).slice(-2) }
    readonly property string claveHoy: clave(hoy)
    readonly property string diaVisto: elegido || claveHoy
    onDesfaseChanged: cambiarMes(mes.getFullYear() + "-" + ("0" + (mes.getMonth() + 1)).slice(-2))

    // 6 semanas, empezando en lunes
    readonly property var celdas: {
        var primero = new Date(mes.getFullYear(), mes.getMonth(), 1)
        var hueco = (primero.getDay() + 6) % 7
        var res = []
        var semanas = Math.ceil((hueco + new Date(mes.getFullYear(), mes.getMonth() + 1, 0).getDate()) / 7)
        for (var i = 0; i < semanas * 7; i++) {
            var d = new Date(mes.getFullYear(), mes.getMonth(), 1 - hueco + i)
            res.push({ dia: d.getDate(), clave: clave(d), fuera: d.getMonth() !== mes.getMonth(), finde: i % 7 >= 5 })
        }
        return res
    }
    readonly property var eventosDia: (datos.dias && datos.dias[diaVisto]) || []
    readonly property string tituloDia: {
        var p = diaVisto.split("-")
        var d = new Date(+p[0], +p[1] - 1, +p[2])
        var nombre = diasSemana[d.getDay()] + " " + d.getDate()
        if (diaVisto === claveHoy) return "Hoy, " + nombre
        var man = new Date(hoy.getFullYear(), hoy.getMonth(), hoy.getDate() + 1)
        if (diaVisto === clave(man)) return "Mañana, " + nombre
        return nombre.charAt(0).toUpperCase() + nombre.slice(1) + " de " + meses[d.getMonth()].toLowerCase()
    }

    component Redondo: Rectangle {
        id: r
        property string icono
        property bool lleno: false
        signal pulsado()
        width: 26; height: 26; radius: 13
        color: lleno ? panel.acento : (zr.containsMouse ? panel.cCaja2 : panel.cCaja)
        Glifo { anchors.centerIn: parent; que: r.icono; lado: 14; tinta: r.lleno ? "white" : panel.cTexto; grosor: 2 }
        MouseArea { id: zr; anchors.fill: parent; hoverEnabled: true; onClicked: r.pulsado() }
    }

    Column {
        id: columna
        x: 14; y: 14; width: panel.ancho
        spacing: 0

        Item {
            width: parent.width; height: 30
            Row {
                anchors.verticalCenter: parent.verticalCenter; spacing: 7
                Text { text: panel.meses[panel.mes.getMonth()]; color: panel.cTexto
                       font.family: "Sora"; font.pixelSize: 19; font.weight: Font.DemiBold }
                Text { text: panel.mes.getFullYear(); color: panel.cTenue
                       font.family: "Sora"; font.pixelSize: 19; font.weight: Font.Medium }
            }
            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Rectangle {
                    visible: panel.desfase !== 0 || panel.elegido !== ""
                    width: hoyT.implicitWidth + 22; height: 26; radius: 13; color: zh.containsMouse ? panel.cCaja2 : panel.cCaja
                    Text { id: hoyT; anchors.centerIn: parent; text: "Hoy"; color: panel.cTexto
                           font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    MouseArea { id: zh; anchors.fill: parent; hoverEnabled: true; onClicked: { panel.desfase = 0; panel.elegido = "" } }
                }
                Redondo { icono: "izq"; onPulsado: panel.desfase-- }
                Redondo { icono: "der"; onPulsado: panel.desfase++ }
            }
        }
        Item { width: 1; height: 12 }

        // la cuadrícula del mes
        Grid {
            columns: 7
            width: parent.width
            Repeater {
                model: ["L", "M", "X", "J", "V", "S", "D"]
                Text { width: panel.ancho / 7; horizontalAlignment: Text.AlignHCenter; bottomPadding: 6
                       text: modelData; color: panel.cTenue; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
            }
            Repeater {
                model: panel.celdas
                delegate: Item {
                    id: c
                    required property var modelData
                    readonly property bool esHoy: modelData.clave === panel.claveHoy
                    readonly property bool visto: modelData.clave === panel.diaVisto && !esHoy
                    readonly property bool conEventos: !!(panel.datos.dias && panel.datos.dias[modelData.clave])
                    width: panel.ancho / 7; height: 40
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 3
                        width: 32; height: 32; radius: 16
                        color: c.esHoy ? panel.acento : (c.visto ? panel.cCaja2 : (zc.containsMouse ? panel.cCaja : "transparent"))
                        border.width: c.visto ? 1.5 : 0; border.color: panel.acento
                        Text { anchors.centerIn: parent; text: c.modelData.dia
                               color: c.esHoy ? "white" : (c.modelData.fuera || c.modelData.finde ? panel.cTenue : panel.cTexto)
                               font.family: "Inter"; font.pixelSize: 14; font.weight: c.esHoy ? Font.Bold : Font.Medium
                               font.features: { "tnum": 1 } }
                    }
                    Rectangle { visible: c.conEventos && !c.esHoy; anchors.horizontalCenter: parent.horizontalCenter; y: 36
                                width: 4; height: 4; radius: 2; color: panel.acento }
                    MouseArea { id: zc; anchors.fill: parent; hoverEnabled: true
                                onClicked: panel.elegido = c.modelData.clave === panel.claveHoy ? "" : c.modelData.clave }
                }
            }
        }

        // eventos del día
        Item {
            width: parent.width; height: 40
            Text { x: 2; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; text: panel.tituloDia; color: panel.cTexto
                   font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
            Redondo { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                      icono: "mas"; lleno: true; width: 24; height: 24; radius: 12
                      onPulsado: panel.accion("nuevo", panel.diaVisto) }
        }
        Repeater {
            model: panel.eventosDia
            delegate: Item {
                id: ev
                required property var modelData
                width: panel.ancho; height: 50
                opacity: modelData.pasado ? 0.5 : 1
                Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: panel.cRaya }
                Rectangle { x: 2; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 32; radius: 2; color: ev.modelData.color }
                Column {
                    x: 17; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80; spacing: 2
                    Text { width: parent.width; elide: Text.ElideRight; text: ev.modelData.titulo; color: panel.cTexto
                           font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Text { width: parent.width; elide: Text.ElideRight; visible: text !== ""
                           text: ev.modelData.lugar || (ev.modelData.enlace ? "Videollamada" : "")
                           color: panel.cTenue; font.family: "Inter"; font.pixelSize: 12 }
                }
                Text { anchors.right: parent.right; anchors.rightMargin: 2; anchors.verticalCenter: parent.verticalCenter
                       text: ev.modelData.hora; color: panel.cSuave; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                       font.features: { "tnum": 1 } }
                MouseArea { anchors.fill: parent; enabled: !!ev.modelData.enlace; cursorShape: Qt.PointingHandCursor
                            onClicked: panel.accion("abrir", ev.modelData.enlace) }
            }
        }
        Item {
            visible: panel.eventosDia.length === 0
            width: parent.width; height: 40
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: panel.cRaya }
            Text { x: 2; anchors.verticalCenter: parent.verticalCenter
                   text: panel.datos.hay === false ? "Conecta tu Google Calendar para ver tus eventos" : "Nada apuntado"
                   color: panel.datos.hay === false ? panel.acento : panel.cTenue
                   font.family: "Inter"; font.pixelSize: 13; font.weight: panel.datos.hay === false ? Font.DemiBold : Font.Medium
                   MouseArea { anchors.fill: parent; enabled: panel.datos.hay === false; cursorShape: Qt.PointingHandCursor
                               onClicked: panel.accion("conectar", "") } }
        }
    }
}
