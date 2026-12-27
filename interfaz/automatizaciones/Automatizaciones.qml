import QtQuick
import QtQuick.Window
import QtQuick.Controls
import Aurora
import "../ajustes"
import "."

// Automatizaciones: a la izquierda las que hay; a la derecha lo que has dicho y los pasos que salen de ahí.
Window {
    id: ventana
    width: 940; height: 620; minimumWidth: 780; minimumHeight: 520
    visible: true
    title: "Automatizaciones"
    Binding { target: Estilo; property: "oscuro"; value: au.oscuro }
    color: Estilo.oscuro ? "#16152A" : "#F7F7FC"
    Behavior on color { ColorAnimation { duration: 300 } }
    readonly property color linea: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.08, 0.08, 0.16, 0.09)
    readonly property var ejemplos: ["Cuando llegue una factura a Descargas, guárdala en Facturas con la fecha y avísame.",
                                     "Copia Proyectos cada viernes a las 19:00 y avísame.",
                                     "De lunes a viernes a las 9:00 pon el modo concentración."]
    function empezar() { au.nueva(); frase.poner("", false); frase.forceActiveFocus() }
    Component.onCompleted: frase.forceActiveFocus()
    Connections {
        target: au
        function onEscribir(t) { frase.poner(t, true) }
        function onDelante() { ventana.raise(); ventana.requestActivate() }
    }

    // ============================================================ las que hay
    Rectangle {
        id: lateral
        width: 268; height: parent.height
        color: Estilo.oscuro ? "#1E1D34" : "#ECECF5"
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: ventana.linea }
        Text { x: 20; y: 22; text: "Automatizaciones"; color: Estilo.texto; font.family: "Sora"; font.pixelSize: 19; font.weight: Font.DemiBold; font.letterSpacing: -0.4 }
        Rectangle {
            x: parent.width - 46; y: 19; width: 30; height: 30; radius: 15
            color: zonaMas.containsMouse ? Estilo.apagado : Estilo.hover
            scale: zonaMas.pressed ? 0.92 : 1
            Behavior on color { ColorAnimation { duration: Estilo.rapida } }
            Behavior on scale { NumberAnimation { duration: Estilo.rapida; easing.type: Estilo.curva } }
            Icono { anchors.centerIn: parent; nombre: "anadir"; lado: 15; color: Estilo.texto }
            MouseArea { id: zonaMas; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ventana.empezar() }
        }
        ListModel { id: modelo }
        function repasar() {     // cambia solo lo que cambia: así las filas se deslizan y no se rehacen
            const l = au.lista
            for (let i = modelo.count - 1; i >= 0; i--)
                if (!l.some((a) => a.id === modelo.get(i).ident)) modelo.remove(i)
            for (let i = 0; i < l.length; i++) {
                const d = { ident: l[i].id, nombre: l[i].nombre, icono: l[i].icono, encendida: l[i].encendida }
                if (i < modelo.count && modelo.get(i).ident === d.ident) modelo.set(i, d)
                else modelo.insert(i, d)
            }
        }
        Connections { target: au; function onCambio() { lateral.repasar() } }
        Component.onCompleted: repasar()
        ListView {
            id: vista
            x: 12; width: parent.width - 24; anchors.top: parent.top; anchors.topMargin: 66; anchors.bottom: parent.bottom
            model: modelo; spacing: 4; clip: true; boundsBehavior: Flickable.StopAtBounds
            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
                SpringAnimation { property: "x"; from: -18; to: 0; spring: 3.6; damping: 0.41; epsilon: 0.2 }
            }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 140 } }
            displaced: Transition { SpringAnimation { property: "y"; spring: 3.6; damping: 0.41; epsilon: 0.2 } }
            delegate: Rectangle {
                id: f
                required property string ident
                required property string nombre
                required property string icono
                required property bool encendida
                readonly property bool elegida: au.id === ident
                width: vista.width; height: 46; radius: 11
                color: elegida ? (Estilo.oscuro ? Qt.rgba(0.545, 0.36, 1, 0.26) : Qt.rgba(0.486, 0.302, 1, 0.2)) : zonaF.containsMouse ? Estilo.hover : "transparent"
                Behavior on color { ColorAnimation { duration: Estilo.rapida } }
                Icono { id: icF; x: 13; anchors.verticalCenter: parent.verticalCenter; nombre: f.icono; lado: 17; color: f.elegida ? Estilo.texto : Estilo.suave; opacity: f.encendida ? 1 : 0.6 }
                Texto { x: 42; width: parent.width - x - (f.encendida ? 12 : 72); anchors.verticalCenter: parent.verticalCenter; text: f.nombre; font.pixelSize: 13; font.weight: Font.Medium; opacity: f.encendida ? 1 : 0.6 }
                Texto { visible: !f.encendida; anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter; text: "Apagada"; font.pixelSize: 12; color: Estilo.suave }
                MouseArea { id: zonaF; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { au.elegir(f.ident); frase.poner(au.frase, false); ventana.abierto = -1 } }
            }
        }
        Texto { visible: modelo.count === 0; x: 20; y: 72; width: parent.width - 40; wrapMode: Text.WordWrap; elide: Text.ElideNone; lineHeight: 1.25
            text: "Aquí aparecerán las tuyas."; font.pixelSize: 13; color: Estilo.suave }
    }

    // ============================================================ lo que has dicho y sus pasos
    property int abierto: -1         // el paso que se está cambiando
    Flickable {
        id: hoja
        anchors.left: lateral.right; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: pie.top
        contentHeight: contenido.height; clip: true; boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        MouseArea { anchors.fill: parent; onClicked: { ventana.abierto = -1; frase.forceActiveFocus() } }
        Item {
            id: contenido
            width: hoja.width; height: Math.max(hoja.height, columna.y + columna.height + 20)
            Frase {
                id: frase
                x: 40; y: 34; width: parent.width - 80
                pensando: au.estado === "pensando"
                onDicha: (t) => { ventana.abierto = -1; au.entender(t) }
            }
            // sin nada escrito: unas cuantas formas de decirlo
            Column {
                x: 40; y: frase.y + 104; width: parent.width - 80; spacing: 8
                visible: opacity > 0; opacity: au.estado === "nueva" && frase.texto === "" ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Estilo.normal } }
                Texto { text: "Por ejemplo"; font.pixelSize: 13; font.weight: Font.DemiBold; color: Estilo.suave; bottomPadding: 2 }
                Repeater {
                    model: ventana.ejemplos
                    Rectangle {
                        required property string modelData
                        width: parent.width; height: 48; radius: 14
                        color: zonaE.containsMouse ? Estilo.hover : Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.045) : "white"
                        border.color: ventana.linea
                        Behavior on color { ColorAnimation { duration: Estilo.rapida } }
                        Texto { x: 17; width: parent.width - 34; anchors.verticalCenter: parent.verticalCenter; text: modelData; font.pixelSize: 13 }
                        MouseArea { id: zonaE; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: frase.poner(modelData, true) }
                    }
                }
            }
            // no se ha entendido
            Texto {
                x: 40; y: frase.y + frase.height + 18; width: parent.width - 80; wrapMode: Text.WordWrap; elide: Text.ElideNone; lineHeight: 1.25
                visible: au.estado === "error"; text: au.error; color: Estilo.oscuro ? "#FFB340" : "#B86400"
            }
            Column {
                id: columna
                x: 40; y: Math.max(frase.y + frase.height + 30, 176 - 34); width: parent.width - 80
                spacing: 14
                Repeater {
                    // se cuentan los pasos y cada uno mira el suyo: al cambiar un dato no se rehacen
                    model: au.estado === "lista" ? au.pasos.length : 0
                    Paso {
                        required property int index
                        cual: index
                        readonly property var suyo: au.pasos[index]
                        onSuyoChanged: if (suyo) datos = suyo
                        ultimo: index === au.pasos.length - 1
                        sobra: index > 0 && au.pasos.length > 2
                        abierto: ventana.abierto === index
                        onTocado: ventana.abierto = abierto ? -1 : index
                        onCambiado: (clave, valor) => au.retocar(index, clave, valor)
                        onQuitado: { ventana.abierto = -1; au.quitar(index) }
                    }
                }
            }
        }
    }

    // ============================================================ probar y encender
    Item {
        id: pie
        anchors.left: lateral.right; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.leftMargin: 40; anchors.rightMargin: 40
        height: 84
        opacity: au.estado === "lista" ? 1 : 0; visible: opacity > 0
        Behavior on opacity { SequentialAnimation { PauseAnimation { duration: au.estado === "lista" ? 420 : 0 } NumberAnimation { duration: 220 } } }
        Row {
            id: botones
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 10
            BotonAu { visible: au.guardada; texto: "Borrar"; onPulsado: { au.borrar(); frase.poner("", false); frase.forceActiveFocus() } }
            BotonAu { texto: "Probar"; activo: !au.probando && au.sePuede; onPulsado: au.probar() }
            BotonAu {
                texto: au.encendida ? "Encendida" : "Encender"; lleno: true; encendido: au.encendida
                activo: au.encendida || au.sePuede; onPulsado: au.encender()
            }
        }
        Texto { anchors.left: parent.left; anchors.right: botones.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
            wrapMode: Text.WordWrap; maximumLineCount: 2; font.pixelSize: 13; color: Estilo.suave
            text: au.historia || "Si quieres cambiar algo, dilo o toca un paso." }
    }

    component BotonAu: Rectangle {
        id: b
        property string texto
        property bool lleno: false
        property bool encendido: false
        property bool activo: true
        signal pulsado()
        width: tb.implicitWidth + 40; height: 36; radius: 18
        color: encendido ? "#7C4DFF" : lleno ? (Estilo.oscuro ? "white" : "#16152B") : zonaB.containsMouse ? Estilo.apagado : (Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.08, 0.07, 0.2, 0.06))
        opacity: activo ? 1 : 0.45
        scale: zonaB.pressed ? 0.94 : 1
        Behavior on width { SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.2 } }
        Behavior on color { ColorAnimation { duration: Estilo.normal } }
        Behavior on scale { SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.002 } }
        Texto { id: tb; anchors.centerIn: parent; text: b.texto; font.weight: Font.DemiBold
            color: b.encendido ? "white" : b.lleno ? (Estilo.oscuro ? "#16152B" : "white") : Estilo.texto }
        MouseArea { id: zonaB; anchors.fill: parent; hoverEnabled: true; enabled: b.activo; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
    }
}
