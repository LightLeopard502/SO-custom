import QtQuick
import QtQuick.Effects
import Aurora

// La barra: opciones y un campo para pedirlo con tus palabras; después, qué hacer con el resultado.
// Cambia de tamaño con el muelle de Aurora entre un paso y otro.
Item {
    id: raiz
    property real px: -1
    property real py: -1
    readonly property bool o: redactar.oscuro
    readonly property string estado: redactar.estado
    readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software
    readonly property color tx: Estilo.texto
    readonly property color suave: o ? Qt.rgba(0.92, 0.91, 1, 0.62) : Qt.rgba(0.09, 0.08, 0.17, 0.58)
    readonly property color encima: o ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0.08, 0.07, 0.2, 0.07)
    readonly property bool elegir: estado === "pedir" || estado === "error"
    readonly property bool colocada: px >= 0 && width > 0
    property bool saliendo: false
    Binding { target: Estilo; property: "oscuro"; value: raiz.o }

    function salir() { if (saliendo) return; saliendo = true; redactar.cerrar() }
    Keys.onEscapePressed: salir()

    TapHandler {
        enabled: raiz.elegir || raiz.estado === "largo"
        onTapped: (p) => { if (!barra.contains(barra.mapFromItem(raiz, p.position))) raiz.salir() }
    }
    onEstadoChanged: {
        if (estado === "pensando" || estado === "hecho") zona.restart()
        if (estado === "hecho") solo.restart()
    }
    Timer { id: zona; interval: 0; onTriggered: redactar.soloAqui(barra.x, barra.y, raiz.w, raiz.h) }
    // si no tocas nada, se da por bueno
    Timer { id: solo; interval: 12000; running: false; onTriggered: if (raiz.estado === "hecho") raiz.salir() }
    HoverHandler { parent: barra; onHoveredChanged: if (raiz.estado === "hecho") hovered ? solo.stop() : solo.restart() }

    // --- medidas de cada paso
    readonly property real w: elegir ? (redactar.hayTexto ? opciones.implicitWidth + 14 : 440)
                            : estado === "hecho" ? resultado.implicitWidth + 14
                            : aviso.implicitWidth + 62
    readonly property real h: elegir ? (redactar.hayTexto ? 93 : 52) + (estado === "error" ? 28 : 0) : 48

    RectangularShadow {
        anchors.fill: barra; visible: !raiz.sinGrafica
        radius: 18; blur: 44; offset.y: 14
        color: Qt.rgba(0.03, 0.04, 0.13, raiz.o ? 0.5 : 0.24)
        opacity: barra.opacity; scale: barra.scale; transformOrigin: barra.transformOrigin
    }
    Rectangle {
        id: barra
        width: raiz.w; height: raiz.h; radius: 18
        Behavior on width { enabled: raiz.colocada; SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.25 } }
        Behavior on height { enabled: raiz.colocada; SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.25 } }
        readonly property bool arriba: raiz.py + 34 + 93 > raiz.height - 90
        x: Math.round(Math.max(12, Math.min(raiz.width - 520, raiz.px - 60)))
        y: Math.round(Math.max(40, arriba ? raiz.py - 93 - 28 : raiz.py + 34))
        color: raiz.o ? Qt.rgba(0.11, 0.1, 0.18, 0.93) : Qt.rgba(0.985, 0.985, 1, 0.94)
        border.color: raiz.o ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.8)
        clip: true
        opacity: raiz.colocada && !raiz.saliendo ? 1 : 0
        scale: raiz.colocada ? (raiz.saliendo ? 0.97 : 1) : 0.94
        transformOrigin: arriba ? Item.BottomLeft : Item.TopLeft
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.001 } }

        // 1. qué hago con el texto
        Item {
            anchors.fill: parent
            visible: opacity > 0; opacity: raiz.elegir ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 130 } }
            Row {
                id: opciones
                x: 7; y: 7; spacing: 2; visible: redactar.hayTexto
                Repeater {
                    model: redactar.acciones
                    delegate: Opcion { required property var modelData; texto: modelData.n; onPulsado: redactar.hacer(modelData.id, "") }
                }
            }
            Rectangle {
                x: 7; y: redactar.hayTexto ? 48 : 7
                width: parent.width - 14; height: 38; radius: 11
                color: raiz.o ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0.08, 0.07, 0.2, 0.055)
                TextInput {
                    id: campo
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    verticalAlignment: TextInput.AlignVCenter
                    focus: true; clip: true; selectByMouse: true
                    color: raiz.tx; selectionColor: Estilo.acento; font.family: Estilo.letra; font.pixelSize: 14
                    onAccepted: redactar.hacer("libre", text)
                    Component.onCompleted: forceActiveFocus()
                    Text {
                        anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !campo.text
                        text: redactar.hayTexto ? "O dile cómo lo quieres…" : "¿Qué escribo? Por ejemplo: un correo para cambiar la cita"
                        color: raiz.suave; font: campo.font
                    }
                }
            }
            Text {
                visible: raiz.estado === "error"
                x: 21; anchors.bottom: parent.bottom; anchors.bottomMargin: 11
                text: redactar.aviso; color: Estilo.rojo; font.family: Estilo.letra; font.pixelSize: 13
            }
        }

        // 2. pensando
        Row {
            x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 11
            visible: opacity > 0; opacity: raiz.estado === "pensando" || raiz.estado === "largo" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 130 } }
            AnilloPuntos { visible: raiz.estado === "pensando"; lado: 16; tinta: Estilo.acento; activo: visible; anchors.verticalCenter: parent.verticalCenter }
            Text {
                id: aviso
                text: raiz.estado === "largo" ? "Es demasiado largo: selecciona un trozo más corto" : redactar.aviso
                color: raiz.tx; font.family: Estilo.letra; font.pixelSize: 14; font.weight: Font.Medium
            }
        }

        // 3. hecho: ya está cambiado en tu app
        Row {
            id: resultado
            x: 7; y: 7; spacing: 4
            visible: opacity > 0; opacity: raiz.estado === "hecho" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Opcion { texto: "Dejarlo así"; principal: true; onPulsado: raiz.salir() }
            Opcion { texto: redactar.hayTexto ? "Volver al mío" : "Quitarlo"; onPulsado: { raiz.saliendo = true; redactar.volver() } }
            Opcion { texto: "Otra versión"; visible: redactar.puedeRepetir; onPulsado: redactar.otra() }
        }
    }

    component Opcion: Rectangle {
        id: b
        property string texto
        property bool principal: false
        signal pulsado()
        width: letra.implicitWidth + 28; height: 34; radius: 11
        color: principal ? (raiz.o ? "white" : "#16152B") : zonaB.containsMouse ? raiz.encima : "transparent"
        Behavior on color { ColorAnimation { duration: Estilo.rapida } }
        scale: zonaB.pressed ? 0.96 : 1
        Behavior on scale { SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.002 } }
        Text {
            id: letra
            anchors.centerIn: parent; text: b.texto
            color: b.principal ? (raiz.o ? "#16152B" : "white") : raiz.tx
            font.family: Estilo.letra; font.pixelSize: 14; font.weight: Font.Medium
        }
        MouseArea { id: zonaB; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
    }
}
