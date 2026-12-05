import QtQuick
import QtQuick.Effects

// «Mi móvil» en la barra (maqueta 3): sustituye a la ventanita de KDE Connect. Solo QtQuick: se
// puede probar fuera de Plasma. Datos de «aurora-control movil».
Item {
    id: panel
    property var datos: ({})
    property bool oscuro: false
    property color acento: "#7B4DFF"
    property bool copiadoAhora: false
    signal accion(string que, var valor)

    readonly property color cTexto: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color cSuave: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.64) : "#5F5E78"
    readonly property color cTenue: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.42) : Qt.rgba(0.086, 0.082, 0.17, 0.45)
    readonly property color cCaja: oscuro ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.48)
    readonly property color cCaja2: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.70)
    readonly property color cRaya: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0.086, 0.082, 0.17, 0.10)

    readonly property int ancho: 344
    implicitWidth: ancho + 28
    implicitHeight: columna.implicitHeight + 28
    readonly property bool hay: !!datos.hay
    readonly property bool conectado: !!datos.conectado
    readonly property var avisos: datos.avisos || []

    function nombreCorto(n) { return (n || "Tu móvil").replace(/^Samsung\s+/i, "") }

    component Accion: Rectangle {
        id: ac
        property string icono
        property string texto
        property bool apagado: false
        signal pulsado()
        width: (panel.ancho - 24) / 4; height: 76; radius: 14
        color: za.pressed ? panel.cCaja2 : (za.containsMouse ? panel.cCaja2 : panel.cCaja)
        opacity: apagado ? 0.45 : 1
        Column {
            anchors.centerIn: parent; spacing: 7
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 34; height: 34; radius: 17
                        color: za.containsMouse && !ac.apagado ? panel.acento : panel.cCaja2
                        Behavior on color { ColorAnimation { duration: 140 } }
                Glifo { anchors.centerIn: parent; que: ac.icono; lado: 17; tinta: za.containsMouse && !ac.apagado ? "white" : panel.cTexto } }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ac.texto; color: panel.cTexto
                   font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
        }
        MouseArea { id: za; anchors.fill: parent; hoverEnabled: true; enabled: !ac.apagado; onClicked: ac.pulsado() }
    }

    component IconoAviso: Item {
        property string app
        property string icono
        width: 28; height: 28
        readonly property string propio: /tel[eé]fono|phone|llamada/i.test(app) ? "telefono" : (/mensajes|messages|sms/i.test(app) ? "mensajes" : "")
        readonly property bool whatsapp: /whatsapp/i.test(app)
        Image { visible: parent.whatsapp; anchors.fill: parent; source: parent.whatsapp ? "image://icon/aurora-whatsapp" : ""
                sourceSize: Qt.size(56, 56); smooth: true }
        Forma {
            visible: !parent.whatsapp && (parent.propio !== "" || !parent.icono)
            anchors.fill: parent; radio: 8
            colores: parent.propio === "telefono" ? ["#46d97f", "#1fae55"] : parent.propio === "mensajes" ? ["#5ac8fa", "#2f7cf6"] : ["#a78bfa", "#6d28d9"]
            Glifo { anchors.centerIn: parent; que: parent.parent.propio || "aviso"; lado: 16; tinta: "white"; grosor: 2 }
        }
        Image { id: im; visible: false; anchors.fill: parent; source: parent.propio === "" && parent.icono ? "file://" + parent.icono : ""
                sourceSize: Qt.size(56, 56); smooth: true; mipmap: true }
        Rectangle { id: masc; anchors.fill: parent; radius: 8; visible: false; layer.enabled: true }
        MultiEffect { visible: !parent.whatsapp && parent.propio === "" && !!parent.icono; anchors.fill: parent; source: im
                      maskEnabled: true; maskSource: masc; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
    }

    Column {
        id: columna
        x: 14; y: 14; width: panel.ancho
        spacing: 0

        // el móvil, su nombre, conexión y batería
        Row {
            width: parent.width; spacing: 14
            Item {
                width: 54; height: 86
                Forma { anchors.fill: parent; radio: 9; colores: ["#3a3550", "#14121f"] }
                Forma { x: 3; y: 3; width: 48; height: 80; radio: 7
                        colores: panel.conectado ? ["#7b4dff", "#2f7cf6", "#22c7a9"] : ["#55536a", "#3a3850"] }
                Rectangle { x: 25; y: 7; width: 4; height: 4; radius: 2; color: "#0b0a12" }
                Text { anchors.centerIn: parent; text: Qt.formatTime(new Date(), "HH:mm"); color: "white"
                       font.family: "Sora"; font.pixelSize: 13; font.weight: Font.DemiBold }
            }
            Column {
                width: parent.width - 68; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                Text { width: parent.width; text: panel.hay ? panel.nombreCorto(panel.datos.nombre) : "Mi móvil"; color: panel.cTexto
                       elide: Text.ElideRight; font.family: "Sora"; font.pixelSize: 18; font.weight: Font.DemiBold }
                Row {
                    spacing: 6
                    Rectangle { width: 7; height: 7; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                color: panel.conectado ? "#30c85a" : panel.cTenue }
                    Text { color: panel.cSuave; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
                           text: !panel.hay ? (panel.datos.motivo === "sin-kdeconnect" ? "Falta KDE Connect" : "Aún sin emparejar")
                                 : panel.conectado ? "Conectado" : "No está a tu alcance" }
                }
                Row {
                    visible: panel.conectado && panel.datos.bateria >= 0
                    width: parent.width; spacing: 8; topPadding: 4
                    Rectangle {
                        width: parent.width - 52; height: 7; radius: 4; color: panel.cCaja2
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { height: parent.height; radius: 4; width: parent.width * Math.max(0, panel.datos.bateria) / 100
                                    gradient: Gradient { orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: panel.datos.bateria <= 15 ? "#ff453a" : "#30c85a" }
                                        GradientStop { position: 1; color: panel.datos.bateria <= 15 ? "#ff7a6e" : "#5be08a" } } }
                    }
                    Text { text: panel.datos.bateria + " %" + (panel.datos.cargando ? " ⚡" : ""); color: panel.cTexto
                           font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
        Item { width: 1; height: 16 }

        // 4 botones
        Row {
            width: parent.width; spacing: 8
            Accion { icono: "sonar"; texto: "Hacer sonar"; apagado: !panel.conectado; onPulsado: panel.accion("sonar", "") }
            Accion { icono: "enviar"; texto: "Enviar"; apagado: !panel.conectado; onPulsado: panel.accion("enviar", "") }
            Accion { icono: "pegar"; texto: "Pegar móvil"; onPulsado: panel.accion("pegar", "") }
            Accion { icono: "pantalla"; texto: "Ver pantalla"; onPulsado: panel.accion("pantalla", "") }
        }

        // avisos del móvil
        Item {
            visible: panel.conectado
            width: parent.width; height: 40
            Text { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; text: "Del móvil"; color: panel.cTexto
                   font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
            Text { visible: panel.avisos.length > 0; anchors.right: parent.right; anchors.rightMargin: 4
                   anchors.bottom: parent.bottom; anchors.bottomMargin: 8; text: "Borrar todo"; color: panel.acento
                   font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                   MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: panel.accion("borrar-todo", "") } }
        }
        Text { visible: panel.conectado && panel.avisos.length === 0; leftPadding: 4; bottomPadding: 6
               text: "Nada nuevo en el móvil"; color: panel.cTenue; font.family: "Inter"; font.pixelSize: 13 }
        Repeater {
            model: panel.avisos.slice(0, 6)
            delegate: Item {
                id: fila
                required property var modelData
                width: panel.ancho; height: 50
                Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: panel.cRaya }
                IconoAviso { id: ia; x: 4; anchors.verticalCenter: parent.verticalCenter; app: fila.modelData.app; icono: fila.modelData.icono || "" }
                Column {
                    anchors.left: ia.right; anchors.leftMargin: 10; anchors.right: quitar.left; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter; spacing: 1
                    Text { width: parent.width; elide: Text.ElideRight; color: panel.cTexto
                           text: fila.modelData.titulo + (fila.modelData.texto ? ": " + fila.modelData.texto : "")
                           font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Text { text: fila.modelData.app; color: panel.cTenue; font.family: "Inter"; font.pixelSize: 12 }
                }
                Rectangle {
                    id: quitar
                    visible: fila.modelData.quitable !== false
                    anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                    width: 22; height: 22; radius: 11; color: panel.cCaja2
                    Glifo { anchors.centerIn: parent; que: "x"; lado: 11; grosor: 2; tinta: panel.cSuave }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: panel.accion("borrar", fila.modelData.id) }
                }
            }
        }

        Item { width: 1; height: 12 }
        Rectangle {
            width: parent.width; height: 36; radius: 12
            color: zb.containsMouse ? panel.cCaja2 : panel.cCaja
            Text { anchors.centerIn: parent; text: panel.hay ? "Abrir Mi móvil" : "Emparejar mi móvil"; color: panel.cTexto
                   font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
            MouseArea { id: zb; anchors.fill: parent; hoverEnabled: true; onClicked: panel.accion(panel.hay ? "pantalla" : "emparejar", "") }
        }
    }
}
