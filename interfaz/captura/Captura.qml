import QtQuick
import QtQuick.Shapes
import QtQuick.Controls.Basic
import Aurora

// Captura inteligente: la pantalla congelada, eliges una zona y una barra de cristal te deja
// copiar el texto, traducirlo, preguntarle a Auraxia, copiar la imagen o guardarla.
Item {
    id: raiz
    property var ventana
    focus: true
    Binding { target: Estilo; property: "oscuro"; value: captura.oscuro }
    readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software

    // selección (en coordenadas de la ventana)
    property real x0: 0; property real y0: 0; property real x1: 0; property real y1: 0
    property bool arrastrando: false
    property bool elegida: false
    readonly property real sx: Math.min(x0, x1)
    readonly property real sy: Math.min(y0, y1)
    readonly property real sw: Math.abs(x1 - x0)
    readonly property real sh: Math.abs(y1 - y0)
    // la foto está en píxeles reales de la pantalla; la ventana, en píxeles lógicos
    readonly property real escala: fondo.sourceSize.width > 0 ? fondo.sourceSize.width / width : 1
    readonly property bool grabando: captura.estado === "grabando"
    readonly property bool hayTarjeta: captura.estado !== "eligiendo" && !grabando
    property bool video: captura.empiezaEnVideo
    readonly property bool entera: sw >= width - 2 && sh >= height - 2

    function hacer(que) {
        captura.accion(que, sx * escala, sy * escala, sw * escala, sh * escala)
    }

    Keys.onEscapePressed: captura.cerrar()
    Keys.onReturnPressed: if (elegida && !hayTarjeta && !grabando) { if (video) grabar(); else hacer("copiar-imagen") }

    // al empezar a grabar se quita el velo, se va la foto (debajo está la pantalla de verdad, igual que
    // en la foto) y se queda solo el marco, en rojo y por fuera de la zona
    function grabar() { captura.grabar(sx, sy, sw, sh, ventana.screen.virtualX, ventana.screen.virtualY, escala) }
    Image { id: fondo; anchors.fill: parent; source: captura.imagen; smooth: true; cache: false; visible: !raiz.grabando || oscurece > 0.01
        property real oscurece: raiz.grabando ? 0 : 1
        Behavior on oscurece { NumberAnimation { duration: 170; easing.type: Easing.OutQuad } } }

    // velo oscuro alrededor de la zona elegida
    readonly property color velo: Qt.rgba(0, 0, 0, 0.45 * fondo.oscurece)
    Rectangle { color: raiz.velo; x: 0; y: 0; width: parent.width; height: raiz.sw > 0 ? raiz.sy : parent.height }
    Rectangle { visible: raiz.sw > 0; color: raiz.velo; x: 0; y: raiz.sy + raiz.sh; width: parent.width; height: parent.height - y }
    Rectangle { visible: raiz.sw > 0; color: raiz.velo; x: 0; y: raiz.sy; width: raiz.sx; height: raiz.sh }
    Rectangle { visible: raiz.sw > 0; color: raiz.velo; x: raiz.sx + raiz.sw; y: raiz.sy; width: parent.width - x; height: raiz.sh }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.CrossCursor
        enabled: !raiz.hayTarjeta && !raiz.grabando
        onPressed: (m) => { raiz.elegida = false; raiz.arrastrando = true; raiz.x0 = raiz.x1 = m.x; raiz.y0 = raiz.y1 = m.y }
        onPositionChanged: (m) => { if (raiz.arrastrando) { raiz.x1 = m.x; raiz.y1 = m.y } }
        onReleased: {
            raiz.arrastrando = false
            if (raiz.sw < 6 || raiz.sh < 6) {      // un clic sin arrastrar: toda la pantalla
                raiz.x0 = 0; raiz.y0 = 0; raiz.x1 = raiz.width; raiz.y1 = raiz.height
            }
            raiz.elegida = true
        }
    }

    // marco de la zona
    Rectangle {
        id: marco
        visible: raiz.sw > 0 && !(raiz.entera && raiz.grabando)
        // grabando va entero por fuera de la zona, para no salir en el vídeo
        readonly property real fuera: raiz.grabando ? 4 : 1
        x: raiz.sx - fuera; y: raiz.sy - fuera; width: raiz.sw + 2 * fuera; height: raiz.sh + 2 * fuera
        color: "transparent"; border.color: raiz.grabando ? "#FF453A" : raiz.video ? "white" : "#A58BFF"
        border.width: raiz.grabando ? 2.5 : 2; radius: raiz.grabando ? 5 : 3
        Behavior on border.color { ColorAnimation { duration: Estilo.normal } }
        opacity: captura.guardando ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Repeater {
            model: [[0, 0], [1, 0], [0, 1], [1, 1]]
            Rectangle { visible: !raiz.video; width: 11; height: 11; radius: 5.5; color: "white"; border.color: "#A58BFF"; border.width: 2
                x: modelData[0] * parent.width - 5.5; y: modelData[1] * parent.height - 5.5 }
        }
    }
    Rectangle {
        visible: raiz.sw > 0 && !raiz.grabando && !raiz.entera
        x: raiz.sx; y: Math.max(4, raiz.sy - 28)
        width: medida.implicitWidth + 14; height: 22; radius: 6; color: Qt.rgba(0, 0, 0, 0.7)
        Text { id: medida; anchors.centerIn: parent; color: "white"; font.family: "Inter"; font.pixelSize: 12
            text: Math.round(raiz.sw * raiz.escala) + " × " + Math.round(raiz.sh * raiz.escala) }
    }

    // pista de arriba antes de elegir
    Cristal {
        popup: true
        visible: raiz.sw === 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: 70; width: pista.implicitWidth + 36; height: 40; radius: 20
        Text { id: pista; anchors.centerIn: parent; color: Estilo.texto; font.family: Estilo.letra; font.pixelSize: 14
            text: "Arrastra para elegir una zona  ·  Clic para toda la pantalla  ·  Esc para salir" }
    }

    // iconos de línea (mismo trazo que el resto de Aurora)
    component Icono: Shape {
        property string d
        property color tinta: Estilo.texto
        width: 20; height: 20
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: tinta; strokeWidth: 1.9; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(0.625, 0.625)
            PathSvg { path: d }
        }
    }

    // ---------------------------------------------------------- barra de acciones
    Cristal {
        id: barra
        popup: true
        visible: raiz.elegida && !raiz.hayTarjeta && !raiz.arrastrando && !raiz.grabando
        radius: 16
        width: filaAcc.implicitWidth + 12; height: 54
        Behavior on width { enabled: barra.opacity > 0.9; SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.2 } }
        x: Math.max(8, Math.min(raiz.width - width - 8, raiz.sx + raiz.sw / 2 - width / 2))
        y: (raiz.sy + raiz.sh + 14 + height < raiz.height - 8) ? raiz.sy + raiz.sh + 14
           : (raiz.sy - height - 14 > 8 ? raiz.sy - height - 14 : Math.min(raiz.sy + raiz.sh - height - 12, raiz.height - height - 104))   // sin tapar el dock
        opacity: visible ? 1 : 0
        scale: visible ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: Estilo.normal } }
        Behavior on scale { NumberAnimation { duration: Estilo.lenta; easing.type: Estilo.curva } }
        Row {
            id: filaAcc
            x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            // Foto o vídeo
            Rectangle {
                id: selector
                width: 146; height: 40; radius: 13; anchors.verticalCenter: parent.verticalCenter
                color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.08, 0.07, 0.2, 0.06)
                Rectangle {
                    x: 3 + (raiz.video ? 70 : 0); y: 3; width: 70; height: 34; radius: 10
                    color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.18) : "white"
                    Behavior on x { SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.1 } }
                }
                Repeater {
                    model: ["Foto", "Vídeo"]
                    Text { required property string modelData; required property int index
                        x: 3 + 70 * index; width: 70; height: 40; text: modelData; color: Estilo.texto
                        font.family: Estilo.letra; font.pixelSize: 14; font.weight: Font.Medium
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: raiz.video = index === 1 } }
                }
            }
            Item { width: 6; height: 1 }
            // vídeo: qué sonido se graba
            component Sonido: Rectangle {
                id: so
                property string texto
                property string d
                property bool activo
                signal pulsado()
                visible: raiz.video
                width: filaSo.implicitWidth + 26; height: 40; radius: 13; anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                color: activo ? Qt.rgba(0.486, 0.302, 1, 0.2) : zonaS.containsMouse ? Estilo.hover : "transparent"
                Behavior on color { ColorAnimation { duration: Estilo.rapida } }
                Row { id: filaSo; anchors.centerIn: parent; spacing: 8
                    Icono { d: so.d; tinta: tS.color; anchors.verticalCenter: parent.verticalCenter }
                    Text { id: tS; text: so.texto; color: so.activo ? (Estilo.oscuro ? "#C3ADFF" : "#6233E8") : Estilo.texto; font.family: Estilo.letra
                        font.pixelSize: 14; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter } }
                MouseArea { id: zonaS; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: so.pulsado() }
            }
            Sonido { texto: "Sonido del PC"; activo: captura.sonidoPc; onPulsado: captura.ponerSonido("pc", !activo)
                d: "M5 12.500 H10 L16 7 V25 L10 19.500 H5 Z M20.500 12 A5.600 5.600 0 0 1 20.500 20 M24.500 8.500 A10.500 10.500 0 0 1 24.500 23.500" }
            Sonido { texto: "Micro"; activo: captura.sonidoMicro; onPulsado: captura.ponerSonido("micro", !activo)
                d: "M12 8 A4 4 0 0 1 20 8 V14.500 A4 4 0 0 1 12 14.500 Z M7.300 15 A8.700 8.700 0 0 0 24.700 15 M16 23.700 V28" }
            Item { visible: raiz.video; width: 6; height: 1 }
            Rectangle {
                visible: raiz.video
                width: tG.implicitWidth + 40; height: 40; radius: 20; anchors.verticalCenter: parent.verticalCenter
                color: Estilo.oscuro ? "white" : "#16152B"
                scale: zonaG.pressed ? 0.95 : 1
                Behavior on scale { SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.002 } }
                Text { id: tG; anchors.centerIn: parent; text: "Grabar"; color: Estilo.oscuro ? "#16152B" : "white"
                    font.family: Estilo.letra; font.pixelSize: 14; font.weight: Font.DemiBold }
                MouseArea { id: zonaG; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: raiz.grabar() }
            }
            Repeater {
                model: raiz.video ? [] : [
                    { id: "copiar-texto", t: "Copiar texto", d: "M5 9 V5 H27 V9 M12 27 H20 M16 5 V27" },
                    { id: "traducir", t: "Traducir", d: "M4 7 H18 M11 4 V7 M7 7 C8 12 12 16 16 18 M15 7 C14 12 10 16 5 19 M17 28 L23 14 L29 28 M19 24 H27" },
                    { id: "preguntar", t: "Preguntar a Auraxia", d: "" },
                    { id: "copiar-imagen", t: "Copiar imagen", d: "M11 11 H28 V28 H11 Z M21 11 V6 H4 V21 H11" },
                    { id: "guardar", t: "Guardar", d: "M16 4 V20 M9 13 L16 20 L23 13 M6 28 H26" }
                ]
                Rectangle {
                    required property var modelData
                    width: filaBoton.implicitWidth + 26; height: 38; radius: 11
                    color: zonaB.pressed ? Qt.rgba(0.65, 0.55, 1, 0.35)
                         : (zonaB.containsMouse || modelData.id === "preguntar") ? Qt.rgba(0.65, 0.55, 1, zonaB.containsMouse ? 0.28 : 0.18) : "transparent"
                    Behavior on color { ColorAnimation { duration: Estilo.rapida } }
                    Row {
                        id: filaBoton; anchors.centerIn: parent; spacing: 8
                        Icono { visible: modelData.d !== ""; d: modelData.d; anchors.verticalCenter: parent.verticalCenter }
                        Image { visible: modelData.d === ""; source: "mariposa.svg"; width: 20; height: 20
                            sourceSize: Qt.size(80, 80); anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.t; color: Estilo.texto; font.family: Estilo.letra; font.pixelSize: 14
                            font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: zonaB; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: raiz.hacer(modelData.id) }
                }
            }
            Text { text: "Esc"; color: Estilo.suave; font.family: Estilo.letra; font.pixelSize: 13
                width: 44; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    // ---------------------------------------------------------- tarjeta con la respuesta
    Cristal {
        id: tarjeta
        popup: true
        visible: raiz.hayTarjeta
        width: Math.min(560, raiz.width - 32)
        height: Math.min(cuerpo.implicitHeight + 40, raiz.height - 60)
        // a la derecha de la zona si cabe; si no, a la izquierda; si no, debajo
        x: (raiz.sx + raiz.sw + 24 + width < raiz.width - 12) ? raiz.sx + raiz.sw + 24
           : (raiz.sx - width - 24 > 12 ? raiz.sx - width - 24 : Math.max(12, Math.min(raiz.width - width - 12, raiz.sx)))
        y: Math.max(40, Math.min(raiz.height - height - 20, raiz.sy + raiz.sh / 2 - height / 2))
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Estilo.lenta } }
        Behavior on height { NumberAnimation { duration: Estilo.normal; easing.type: Estilo.curva } }

        Column {
            id: cuerpo
            x: 22; y: 20; width: parent.width - 44; spacing: 12
            Row {
                spacing: 10
                Image { source: "mariposa.svg"; width: 24; height: 24; sourceSize: Qt.size(96, 96); anchors.verticalCenter: parent.verticalCenter }
                Text { text: captura.titulo; color: Estilo.texto; font.family: Estilo.letraTitulo; font.pixelSize: 17
                    font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
            }
            Flickable {
                width: parent.width
                height: Math.min(texto.implicitHeight, raiz.height - 260)
                contentHeight: texto.implicitHeight; clip: true
                boundsBehavior: Flickable.StopAtBounds
                Text {
                    id: texto
                    width: parent.width
                    text: captura.respuesta || "Pensando…"
                    textFormat: captura.respuesta ? Text.MarkdownText : Text.PlainText
                    wrapMode: Text.Wrap
                    color: captura.respuesta ? Estilo.texto : Estilo.suave
                    font.family: Estilo.letra; font.pixelSize: 15; lineHeight: 1.15
                    onLinkActivated: (l) => Qt.openUrlExternally(l)
                    SequentialAnimation on opacity { running: !captura.respuesta && captura.estado === "pensando"; loops: Animation.Infinite
                        NumberAnimation { to: 0.4; duration: 650 } NumberAnimation { to: 1; duration: 650 } }
                }
            }
            Flow {
                width: parent.width; spacing: 8
                visible: captura.estado === "respuesta"
                Boton { texto: "Ejecutarlo en la terminal"; principal: true; visible: captura.comando !== ""
                    onPulsado: captura.ejecutarComando() }
                Boton { texto: "Copiar"; principal: captura.comando === ""; onPulsado: captura.copiarRespuesta() }
                Boton { texto: "Seguir preguntando"; visible: captura.titulo === "Auraxia" && !mas.visible
                    onPulsado: { mas.visible = true; mas.forceActiveFocus() } }
                Boton { texto: "Cerrar"; onPulsado: captura.cerrar() }
            }
            TextField {
                id: mas
                visible: false
                width: parent.width; height: 40
                placeholderText: "Pregunta otra cosa sobre esta zona…"
                color: Estilo.texto; placeholderTextColor: Estilo.suave
                font.family: Estilo.letra; font.pixelSize: 14
                leftPadding: 14
                background: Rectangle { radius: 20; color: Estilo.cristal; border.color: mas.activeFocus ? Estilo.acento : Estilo.borde }
                onAccepted: { captura.preguntarMas(text); text = "" }
                Keys.onEscapePressed: captura.cerrar()
            }
        }
    }
}
