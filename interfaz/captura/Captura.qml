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
    readonly property bool hayTarjeta: captura.estado !== "eligiendo"

    function hacer(que) {
        captura.accion(que, sx * escala, sy * escala, sw * escala, sh * escala)
    }

    Keys.onEscapePressed: captura.cerrar()
    Keys.onReturnPressed: if (elegida && !hayTarjeta) hacer("copiar-imagen")

    Image { id: fondo; anchors.fill: parent; source: captura.imagen; smooth: true; cache: false }

    // velo oscuro alrededor de la zona elegida
    readonly property color velo: Qt.rgba(0, 0, 0, 0.45)
    Rectangle { color: raiz.velo; x: 0; y: 0; width: parent.width; height: raiz.sw > 0 ? raiz.sy : parent.height }
    Rectangle { visible: raiz.sw > 0; color: raiz.velo; x: 0; y: raiz.sy + raiz.sh; width: parent.width; height: parent.height - y }
    Rectangle { visible: raiz.sw > 0; color: raiz.velo; x: 0; y: raiz.sy; width: raiz.sx; height: raiz.sh }
    Rectangle { visible: raiz.sw > 0; color: raiz.velo; x: raiz.sx + raiz.sw; y: raiz.sy; width: parent.width - x; height: raiz.sh }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.CrossCursor
        enabled: !raiz.hayTarjeta
        onPressed: (m) => { raiz.elegida = false; raiz.arrastrando = true; raiz.x0 = raiz.x1 = m.x; raiz.y0 = raiz.y1 = m.y }
        onPositionChanged: (m) => { if (raiz.arrastrando) { raiz.x1 = m.x; raiz.y1 = m.y } }
        onReleased: {
            raiz.arrastrando = false
            if (raiz.sw < 6 || raiz.sh < 6) { raiz.x1 = raiz.x0; raiz.y1 = raiz.y0; return }
            raiz.elegida = true
        }
    }

    // marco de la zona
    Rectangle {
        visible: raiz.sw > 0
        x: raiz.sx - 1; y: raiz.sy - 1; width: raiz.sw + 2; height: raiz.sh + 2
        color: "transparent"; border.color: "#A58BFF"; border.width: 2; radius: 3
        Repeater {
            model: [[0, 0], [1, 0], [0, 1], [1, 1]]
            Rectangle { width: 11; height: 11; radius: 5.5; color: "white"; border.color: "#A58BFF"; border.width: 2
                x: modelData[0] * parent.width - 5.5; y: modelData[1] * parent.height - 5.5 }
        }
    }
    Rectangle {
        visible: raiz.sw > 0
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
            text: "Arrastra para elegir una zona  ·  Esc para salir" }
    }

    // iconos de línea (mismo trazo que el resto de Aurora)
    component Icono: Shape {
        property string d
        property color tinta: Estilo.texto
        width: 18; height: 18
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: tinta; strokeWidth: 1.9; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(0.75, 0.75)
            PathSvg { path: d }
        }
    }

    // ---------------------------------------------------------- barra de acciones
    Cristal {
        id: barra
        popup: true
        visible: raiz.elegida && !raiz.hayTarjeta && !raiz.arrastrando
        radius: 16
        width: filaAcc.implicitWidth + 12; height: 50
        x: Math.max(8, Math.min(raiz.width - width - 8, raiz.sx + raiz.sw / 2 - width / 2))
        y: (raiz.sy + raiz.sh + 14 + height < raiz.height - 8) ? raiz.sy + raiz.sh + 14
           : (raiz.sy - height - 14 > 8 ? raiz.sy - height - 14 : raiz.sy + raiz.sh - height - 12)
        opacity: visible ? 1 : 0
        scale: visible ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: Estilo.normal } }
        Behavior on scale { NumberAnimation { duration: Estilo.lenta; easing.type: Estilo.curva } }
        Row {
            id: filaAcc
            anchors.centerIn: parent; spacing: 2
            Repeater {
                model: [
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
