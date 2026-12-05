import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import QtQuick.Dialogs
import Aurora

// Contraseñas de Aurora: bloqueo (huella / PIN / maestra) y ventana principal con grupos,
// lista, detalle, editor y generador. Todo lo cifrado lo hace contrasenas.py.
Window {
    id: v
    readonly property bool abierta: g.estado === "abierta"
    width: abierta ? 1140 : 560
    height: abierta ? 716 : 520
    minimumWidth: abierta ? 900 : 480
    minimumHeight: abierta ? 560 : 460
    visible: true
    title: "Contraseñas"
    Binding { target: Estilo; property: "oscuro"; value: g.oscuro }
    color: fondo

    // colores (los mismos que el resto de ventanas de Aurora)
    readonly property bool o: g.oscuro
    readonly property color fondo: o ? "#1c1a2c" : "#f7f7fb"
    readonly property color lateral: o ? "#222034" : "#ededf4"
    readonly property color tx: o ? "#f3f2fb" : "#16152b"
    readonly property color tx2: o ? Qt.rgba(0.92, 0.91, 1, 0.58) : "#6b6a80"
    readonly property color ac: o ? "#9a7bff" : "#7b4dff"
    readonly property color raya: o ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0.086, 0.082, 0.17, 0.12)
    readonly property color pista: o ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0.086, 0.082, 0.17, 0.07)
    readonly property color campo: o ? "#2a2840" : "#ffffff"
    readonly property color selFila: o ? Qt.rgba(0.6, 0.48, 1, 0.20) : Qt.rgba(0.48, 0.3, 1, 0.11)
    readonly property color verde: "#30b15a"

    // cerrar = esconder (sigue abierta en segundo plano para el PIN y para Chrome)
    onClosing: (cerrar) => { cerrar.accepted = false; v.hide(); g.pararHuella() }
    Connections {
        target: g
        function onMostrar() { v.show(); v.raise(); v.requestActivate(); g.empezarHuella() }
        function onAviso(t) { tostada.decir(t) }
    }
    onActiveChanged: if (active) g.actividad()
    Component.onCompleted: g.empezarHuella()

    // ================================================================ piezas
    component Ico: Shape {
        id: ico
        property string que
        property color tinta: v.tx
        property real lado: 17
        property real grosor: 1.6
        width: lado; height: lado
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: ico.tinta; fillColor: "transparent"
            strokeWidth: ico.grosor; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(ico.lado / 20, ico.lado / 20)
            PathSvg { path: ({
                "lupa": "M14.5 9 A5.5 5.5 0 1 1 3.5 9 A5.5 5.5 0 1 1 14.5 9 Z M13 13 L17 17",
                "llave": "M10 13.5 A3.5 3.5 0 1 1 3 13.5 A3.5 3.5 0 1 1 10 13.5 Z M9 11 L16.5 3.5 M14 6 L16 8 M12 8 L13.5 9.5",
                "estrella": "M10 3 L12.1 7.4 L16.9 8 L13.4 11.3 L14.3 16 L10 13.8 L5.7 16 L6.6 11.3 L3.1 8 L7.9 7.4 Z",
                "mundo": "M17.5 10 A7.5 7.5 0 1 1 2.5 10 A7.5 7.5 0 1 1 17.5 10 Z M2.5 10 H17.5 M10 2.5 C12.2 4.9 12.2 15.1 10 17.5 M10 2.5 C7.8 4.9 7.8 15.1 10 17.5",
                "user": "M13.3 7 A3.3 3.3 0 1 1 6.7 7 A3.3 3.3 0 1 1 13.3 7 Z M3.5 17 A6.5 6.5 0 0 1 16.5 17",
                "correo": "M4.7 4.5 H15.3 A2.2 2.2 0 0 1 17.5 6.7 V13.3 A2.2 2.2 0 0 1 15.3 15.5 H4.7 A2.2 2.2 0 0 1 2.5 13.3 V6.7 A2.2 2.2 0 0 1 4.7 4.5 Z M3 5.5 L10 11 L17 5.5",
                "servidor": "M4.8 3.5 H15.2 A1.8 1.8 0 0 1 17 5.3 V7.2 A1.8 1.8 0 0 1 15.2 9 H4.8 A1.8 1.8 0 0 1 3 7.2 V5.3 A1.8 1.8 0 0 1 4.8 3.5 Z M4.8 11 H15.2 A1.8 1.8 0 0 1 17 12.8 V14.7 A1.8 1.8 0 0 1 15.2 16.5 H4.8 A1.8 1.8 0 0 1 3 14.7 V12.8 A1.8 1.8 0 0 1 4.8 11 Z M6.3 6.2 V6.3 M6.3 13.7 V13.8",
                "wifi": "M2.5 7.5 A11 11 0 0 1 17.5 7.5 M5 10.3 A7.2 7.2 0 0 1 15 10.3 M7.6 13 A3.4 3.4 0 0 1 12.4 13 M10 15.6 V15.7",
                "banco": "M3 8 L10 3.5 L17 8 M4.5 8 V15 M8 8 V15 M12 8 V15 M15.5 8 V15 M3 16.5 H17",
                "nota": "M5 3 H12 L15 6 V17 H5 Z M8 9 H12 M8 12 H12",
                "carpeta": "M2.5 6 A1.5 1.5 0 0 1 4 4.5 H7.5 L9.3 6.5 H16 A1.5 1.5 0 0 1 17.5 8 V14.5 A1.5 1.5 0 0 1 16 16 H4 A1.5 1.5 0 0 1 2.5 14.5 Z",
                "escudo": "M10 2.5 L16 4.8 V9.5 C16 13.5 13.4 16.3 10 17.5 C6.6 16.3 4 13.5 4 9.5 V4.8 Z M7.3 10 L9.3 12 L12.9 8.2",
                "dado": "M6.5 3 H13.5 A3.5 3.5 0 0 1 17 6.5 V13.5 A3.5 3.5 0 0 1 13.5 17 H6.5 A3.5 3.5 0 0 1 3 13.5 V6.5 A3.5 3.5 0 0 1 6.5 3 Z M7 7 V7.1 M13 13 V13.1 M10 10 V10.1 M13 7 V7.1 M7 13 V13.1",
                "mas": "M10 4 V16 M4 10 H16",
                "lapiz": "M4 16 L5 12 L13.5 3.5 A1.8 1.8 0 0 1 16 6 L7.5 14.5 Z M12 5 L15 8",
                "papelera": "M3.5 5.5 H16.5 M8 5.5 V3.5 H12 V5.5 M5 5.5 L5.8 16.5 A1.5 1.5 0 0 0 7.3 17.9 H12.7 A1.5 1.5 0 0 0 14.2 16.5 L15 5.5",
                "candado": "M6.2 9 H13.8 A2.2 2.2 0 0 1 16 11.2 V15.3 A2.2 2.2 0 0 1 13.8 17.5 H6.2 A2.2 2.2 0 0 1 4 15.3 V11.2 A2.2 2.2 0 0 1 6.2 9 Z M6.8 9 V6.5 A3.2 3.2 0 0 1 13.2 6.5 V9",
                "copiar": "M9.2 7 H14.8 A2.2 2.2 0 0 1 17 9.2 V14.8 A2.2 2.2 0 0 1 14.8 17 H9.2 A2.2 2.2 0 0 1 7 14.8 V9.2 A2.2 2.2 0 0 1 9.2 7 Z M13 7 V5 A2 2 0 0 0 11 3 H5 A2 2 0 0 0 3 5 V11 A2 2 0 0 0 5 13 H7",
                "ojo": "M2 10 C2 10 5 4.5 10 4.5 C15 4.5 18 10 18 10 C18 10 15 15.5 10 15.5 C5 15.5 2 10 2 10 Z M12.5 10 A2.5 2.5 0 1 1 7.5 10 A2.5 2.5 0 1 1 12.5 10 Z",
                "recarga": "M16 10 A6 6 0 1 1 14.2 5.7 M16 3.5 V6.7 H12.8",
                "cerrar": "M5 5 L15 15 M15 5 L5 15",
                "importar": "M10 3 V12.5 M6 8.5 L10 12.5 L14 8.5 M4 15.5 H16",
                "huella": "M5.8 15.4 C5 13.7 4.7 12 4.7 10.3 A5.3 5.3 0 0 1 14.3 7.3 M7.8 16.7 C7.2 15 6.8 12.8 6.8 10.5 A3.2 3.2 0 0 1 13.2 10.5 C13.2 11.3 13.3 12.2 13.4 12.8 M10 10.8 C10 13.3 10.4 15.3 11.3 17.2 M15.6 15.2 C16.2 14.1 16.5 13.1 16.9 12 M3.2 7.9 A7.5 7.5 0 0 1 16.3 4.2",
                "pin": "M3.5 6.5 H16.5 A1.5 1.5 0 0 1 18 8 V12 A1.5 1.5 0 0 1 16.5 13.5 H3.5 A1.5 1.5 0 0 1 2 12 V8 A1.5 1.5 0 0 1 3.5 6.5 Z M6 10 V10.1 M10 10 V10.1 M14 10 V10.1"
            })[ico.que] || "" }
        }
    }
    component IconoApp: Item {
        property real lado: 66
        width: lado; height: lado
        Image { anchors.fill: parent; source: dirApp + "aurora-contrasenas.svg"; sourceSize: Qt.size(lado * 2, lado * 2); smooth: true }
    }
    component Texto: Text { color: v.tx; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium; elide: Text.ElideRight }
    component Boton: Rectangle {
        id: b
        property string texto
        property string icono
        property bool principal: false
        property bool peligro: false
        signal pulsado()
        height: 30; radius: 15
        width: fila.implicitWidth + 28
        color: principal ? v.ac : peligro ? "#ff453a" : (sobre.hovered ? Qt.darker(v.pista, 1.6) : v.pista)
        opacity: enabled ? 1 : 0.5
        scale: toque.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: Estilo.rapida } }
        Row { id: fila; anchors.centerIn: parent; spacing: 6
            Ico { visible: b.icono !== ""; que: b.icono; lado: 14; grosor: 1.7; tinta: b.principal || b.peligro ? "white" : v.tx
                anchors.verticalCenter: parent.verticalCenter }
            Text { text: b.texto; color: b.principal || b.peligro ? "white" : v.tx; font.family: "Inter"; font.pixelSize: 13
                font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
        HoverHandler { id: sobre; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: toque; onTapped: b.pulsado() }
    }
    component BotonIco: Rectangle {
        id: bi
        property string icono
        signal pulsado()
        width: 32; height: 32; radius: 8
        color: sobreI.hovered ? v.pista : "transparent"
        Ico { anchors.centerIn: parent; que: bi.icono }
        HoverHandler { id: sobreI; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: bi.pulsado() }
    }
    component Campo: Rectangle {
        id: c
        property alias text: entrada.text
        property alias entrada: entrada
        property string pista: ""
        property bool secreto: false
        property bool mono: false
        signal enter()
        height: 34; radius: 9; color: v.campo
        border.width: entrada.activeFocus ? 2 : 1
        border.color: entrada.activeFocus ? v.ac : v.raya
        TextInput {
            id: entrada
            anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 11
            verticalAlignment: TextInput.AlignVCenter; clip: true
            color: v.tx; selectionColor: v.ac; selectedTextColor: "white"
            font.family: c.mono ? "JetBrains Mono" : "Inter"; font.pixelSize: 13
            echoMode: c.secreto ? TextInput.Password : TextInput.Normal
            passwordCharacter: "•"
            onAccepted: c.enter()
            onTextEdited: g.actividad()
        }
        Text { anchors.left: parent.left; anchors.leftMargin: 11 + entrada.leftPadding; anchors.verticalCenter: parent.verticalCenter
            visible: !entrada.text && !entrada.activeFocus; text: c.pista; color: v.tx2; font.family: "Inter"; font.pixelSize: 13 }
    }
    component Barras: Row {
        property int n: 0
        property color tinta: v.verde
        spacing: 4
        Repeater { model: 4
            Rectangle { width: (parent.width - 12) / 4; height: 4; radius: 2
                color: index < parent.n ? parent.tinta : v.pista
                Behavior on color { ColorAnimation { duration: Estilo.normal } } } }
    }
    component Interruptor: Row {
        id: it
        property bool activo: true
        property string texto
        spacing: 10
        Rectangle { width: 34; height: 20; radius: 10; color: it.activo ? v.ac : v.pista; anchors.verticalCenter: parent.verticalCenter
            Behavior on color { ColorAnimation { duration: Estilo.normal } }
            Rectangle { width: 16; height: 16; radius: 8; y: 2; x: it.activo ? 16 : 2; color: "white"
                Behavior on x { NumberAnimation { duration: Estilo.normal; easing.type: Easing.OutCubic } } } }
        Texto { text: it.texto; anchors.verticalCenter: parent.verticalCenter }
        TapHandler { onTapped: it.activo = !it.activo }
    }

    // ================================================================ bloqueada / nueva
    Item {
        anchors.fill: parent
        visible: !v.abierta
        property string modo: g.estado === "pin" ? "pin" : g.estado      // «maestra» si eliges usarla
        id: bloqueo
        Connections { target: g; function onCambio() { if (g.estado === "pin" || g.estado === "abierta") bloqueo.modo = g.estado } }

        Column {
            anchors.centerIn: parent
            width: 340
            spacing: 0
            IconoApp { anchors.horizontalCenter: parent.horizontalCenter }
            Item { width: 1; height: 14 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Contraseñas"; color: v.tx
                font.family: "Sora"; font.pixelSize: 21; font.weight: Font.DemiBold }
            Item { width: 1; height: 4 }
            Texto { anchors.horizontalCenter: parent.horizontalCenter; color: v.tx2; font.pixelSize: 12
                text: bloqueo.modo === "nueva" ? "Crea tu caja de contraseñas: cifrada y solo en este PC"
                    : "Bloqueado · se bloquea solo a los 10 min sin usarlo" }

            // ---- PIN y huella
            Column {
                visible: bloqueo.modo === "pin"
                width: parent.width; spacing: 0
                Item { width: 1; height: 26 }
                Item {
                    visible: g.hayHuella
                    width: 96; height: 96; anchors.horizontalCenter: parent.horizontalCenter
                    Rectangle { anchors.fill: parent; radius: 48; color: v.o ? Qt.rgba(0.6, 0.48, 1, 0.14) : Qt.rgba(0.48, 0.3, 1, 0.09) }
                    Rectangle { anchors.centerIn: parent; width: 114; height: 114; radius: 57; color: "transparent"
                        border.width: 2; border.color: v.ac; opacity: 0.35
                        SequentialAnimation on scale { loops: Animation.Infinite; running: bloqueo.visible && g.hayHuella
                            NumberAnimation { from: 0.92; to: 1.04; duration: 1100; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 1.04; to: 0.92; duration: 1100; easing.type: Easing.InOutSine } } }
                    Ico { anchors.centerIn: parent; que: "huella"; lado: 46; tinta: v.ac }
                }
                Item { visible: g.hayHuella; width: 1; height: 16 }
                Texto { visible: g.hayHuella; anchors.horizontalCenter: parent.horizontalCenter; text: "Pon el dedo en el lector"
                    font.pixelSize: 14; font.weight: Font.DemiBold }
                Item { width: 1; height: 18 }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 12
                    Rectangle { visible: g.hayHuella; width: 92; height: 1; color: v.raya; anchors.verticalCenter: parent.verticalCenter }
                    Texto { text: g.hayHuella ? "o escribe tu PIN" : "Escribe tu PIN"; color: v.tx2; font.pixelSize: 12 }
                    Rectangle { visible: g.hayHuella; width: 92; height: 1; color: v.raya; anchors.verticalCenter: parent.verticalCenter }
                }
                Item { width: 1; height: 14 }
                Row {
                    id: puntos
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 14
                    Repeater { model: 6
                        Rectangle { width: 13; height: 13; radius: 6.5
                            color: index < pinOculto.text.length ? v.tx : "transparent"
                            border.width: index < pinOculto.text.length ? 0 : 1.6; border.color: v.tx2 } }
                    SequentialAnimation { id: sacudir
                        NumberAnimation { target: puntos; property: "anchors.horizontalCenterOffset"; to: -10; duration: 50 }
                        NumberAnimation { target: puntos; property: "anchors.horizontalCenterOffset"; to: 10; duration: 80 }
                        NumberAnimation { target: puntos; property: "anchors.horizontalCenterOffset"; to: -6; duration: 70 }
                        NumberAnimation { target: puntos; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 } }
                }
                TextInput {
                    id: pinOculto
                    width: 1; height: 1; opacity: 0
                    focus: bloqueo.visible && bloqueo.modo === "pin"
                    maximumLength: 6; inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,6}/ }
                    onTextChanged: if (text.length === 6) { g.abrirPin(text); text = "" }
                }
                Connections { target: g; function onCambio() { if (g.error && bloqueo.modo === "pin") sacudir.start() } }
                TapHandler { onTapped: pinOculto.forceActiveFocus() }
            }

            // ---- contraseña maestra (y crear la caja)
            Column {
                visible: bloqueo.modo === "maestra" || bloqueo.modo === "nueva"
                width: parent.width; spacing: 10
                Item { width: 1; height: 18 }
                Campo { id: maestra; width: parent.width; height: 40; secreto: true
                    pista: bloqueo.modo === "nueva" ? "Contraseña maestra (8 o más)" : "Contraseña maestra"
                    entrada.focus: bloqueo.visible && bloqueo.modo !== "pin"
                    onEnter: bloqueo.modo === "nueva" ? repetir.entrada.forceActiveFocus() : g.abrirMaestra(maestra.text) }
                Barras { visible: bloqueo.modo === "nueva"; width: parent.width
                    property var f: g.fuerzaDe(maestra.text)
                    n: maestra.text ? f.barras : 0; tinta: f.color || v.verde }
                Campo { id: repetir; visible: bloqueo.modo === "nueva"; width: parent.width; height: 40; secreto: true
                    pista: "Repítela"; onEnter: pinNuevo.entrada.forceActiveFocus() }
                Campo { id: pinNuevo; visible: bloqueo.modo === "nueva"; width: parent.width; height: 40; secreto: true; mono: true
                    pista: "PIN de 6 cifras para abrirla rápido (opcional)"
                    entrada.maximumLength: 6
                    entrada.validator: RegularExpressionValidator { regularExpression: /[0-9]{0,6}/ }
                    onEnter: crearBoton.pulsado() }
                Texto { visible: bloqueo.modo === "nueva"; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3
                    color: v.tx2; font.pixelSize: 11
                    text: "Apúntala en papel y guárdala bien: si la olvidas, nadie (ni Aurora) puede abrir tus contraseñas." }
                Boton {
                    id: crearBoton
                    anchors.horizontalCenter: parent.horizontalCenter; principal: true
                    texto: g.ocupado ? "Un momento…" : bloqueo.modo === "nueva" ? "Crear" : "Abrir"
                    enabled: !g.ocupado
                    onPulsado: {
                        if (bloqueo.modo !== "nueva") return g.abrirMaestra(maestra.text)
                        if (maestra.text !== repetir.text) return tostada.decir("Las dos contraseñas no son iguales")
                        if (pinNuevo.text && pinNuevo.text.length !== 6) return tostada.decir("El PIN tiene que tener 6 cifras")
                        g.crear(maestra.text, pinNuevo.text)
                    }
                }
            }
            Item { width: 1; height: 14 }
            Texto { anchors.horizontalCenter: parent.horizontalCenter; visible: g.error !== ""; text: g.error
                color: "#ff453a"; font.pixelSize: 12 }
            Item { width: 1; height: 8 }
            Texto { anchors.horizontalCenter: parent.horizontalCenter
                visible: bloqueo.modo === "pin" || (bloqueo.modo === "maestra" && g.hayPin && g.estado === "pin")
                text: bloqueo.modo === "pin" ? "Usar la contraseña maestra" : "Usar el PIN"
                color: v.ac; font.weight: Font.DemiBold; font.pixelSize: 12
                TapHandler { onTapped: { bloqueo.modo = bloqueo.modo === "pin" ? "maestra" : "pin"; if (bloqueo.modo === "pin") pinOculto.forceActiveFocus(); else maestra.entrada.forceActiveFocus() } }
                HoverHandler { cursorShape: Qt.PointingHandCursor } }
        }
        Connections { target: g; function onCambio() { if (g.estado !== "abierta") { maestra.text = ""; repetir.text = ""; pinNuevo.text = "" } } }
    }

    // ================================================================ abierta
    Item {
        id: principal
        anchors.fill: parent
        visible: v.abierta
        // cualquier clic o tecla cuenta como «usarla» (el bloqueo de 10 min vuelve a empezar)
        TapHandler { onTapped: g.actividad(); gesturePolicy: TapHandler.DragThreshold }

        // ---------------- lateral
        Rectangle {
            id: lado
            width: 236; height: parent.height; color: v.lateral
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: v.raya }
            Column {
                anchors.fill: parent; anchors.margins: 10; anchors.topMargin: 14; spacing: 0
                Campo { id: buscar; width: parent.width; height: 32; pista: "Buscar"
                    entrada.leftPadding: 22
                    entrada.onTextChanged: g.buscar(entrada.text)
                    Ico { que: "lupa"; lado: 14; tinta: v.tx2; anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter } }
                Texto { text: "Grupos"; color: v.tx2; font.pixelSize: 12; font.weight: Font.DemiBold
                    leftPadding: 10; topPadding: 18; bottomPadding: 6 }
                Repeater {
                    model: g.grupos
                    Rectangle {
                        readonly property bool sel: g.grupoActual === modelData.nombre
                        width: parent.width; height: 32; radius: 8
                        color: sel ? v.ac : (sobreG.hovered ? v.pista : "transparent")
                        Row { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                            Ico { que: modelData.icono; lado: 16; tinta: sel ? "white" : v.tx; anchors.verticalCenter: parent.verticalCenter }
                            Texto { text: modelData.nombre; color: sel ? "white" : v.tx; font.pixelSize: 14 } }
                        Texto { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            text: modelData.n; color: sel ? "white" : v.tx; opacity: sel ? 0.85 : 0.5; font.pixelSize: 12 }
                        HoverHandler { id: sobreG; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: g.grupo(modelData.nombre) }
                    }
                }
                Rectangle { width: parent.width - 12; x: 6; height: 1; color: v.raya; anchors.horizontalCenter: undefined }
                Item { width: 1; height: 10 }
                Rectangle {
                    width: parent.width; height: 32; radius: 8
                    color: g.grupoActual === "Revisión" ? v.ac : (sobreR.hovered ? v.pista : "transparent")
                    Row { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                        Ico { que: "escudo"; lado: 16; tinta: g.grupoActual === "Revisión" ? "white" : v.verde; anchors.verticalCenter: parent.verticalCenter }
                        Texto { text: "Revisión de seguridad"; color: g.grupoActual === "Revisión" ? "white" : v.tx; font.pixelSize: 14 } }
                    HoverHandler { id: sobreR; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: g.grupo("Revisión") }
                }
                Texto {
                    leftPadding: 36; topPadding: 3; font.pixelSize: 11
                    readonly property int r: g.revision.repetidas || 0
                    readonly property int d: g.revision.debiles || 0
                    color: r + d ? "#e08a00" : v.verde
                    text: r + d === 0 ? "Todo bien" : [r ? r + (r === 1 ? " repetida" : " repetidas") : "",
                                                        d ? d + (d === 1 ? " débil" : " débiles") : ""].filter(x => x).join(" · ")
                }
                Item { width: 1; height: 4 }
                Repeater {
                    model: [["dado", "Generador"], ["importar", "Importar de Chrome"], ["pin", g.hayPin ? "Cambiar PIN" : "Crear PIN"]]
                    Rectangle {
                        width: parent.width; height: 32; radius: 8; color: sobreX.hovered ? v.pista : "transparent"
                        Row { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                            Ico { que: modelData[0]; lado: 16; anchors.verticalCenter: parent.verticalCenter }
                            Texto { text: modelData[1]; font.pixelSize: 14 } }
                        HoverHandler { id: sobreX; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: index === 0 ? generador.abrir(null) : index === 1 ? importar.open() : pinDialogo.abrir() }
                    }
                }
            }
            Texto { anchors.bottom: parent.bottom; anchors.bottomMargin: 12; anchors.left: parent.left; anchors.leftMargin: 20
                width: parent.width - 30; font.pixelSize: 10; color: v.tx2; wrapMode: Text.Wrap; maximumLineCount: 2
                text: "Cifrado y solo en este PC" }
        }

        // ---------------- lista + detalle
        Item {
            anchors.left: lado.right; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
            // barra de arriba
            Item {
                id: barra
                width: parent.width; height: 52
                Text { anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: g.grupoActual === "Revisión" ? "Revisión de seguridad" : g.grupoActual; color: v.tx
                    font.family: "Sora"; font.pixelSize: 16; font.weight: Font.DemiBold }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    BotonIco { icono: "mas"; onPulsado: editor.abrir("") }
                    BotonIco { icono: "lapiz"; visible: !!g.sel.uuid; onPulsado: editor.abrir(g.sel.uuid) }
                    BotonIco { icono: "papelera"; visible: !!g.sel.uuid; onPulsado: confirmar.abrir() }
                    Rectangle { width: 1; height: 20; color: v.raya; anchors.verticalCenter: parent.verticalCenter }
                    BotonIco { icono: "dado"; onPulsado: generador.abrir(null) }
                    BotonIco { icono: "candado"; onPulsado: g.bloquear() }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: v.raya }
            }
            // cabecera de columnas
            Row {
                id: cabecera
                anchors.top: barra.bottom; x: 22; height: 32; spacing: 0
                property real ancho: parent.width - 44
                Item { width: 28; height: 1 }
                Repeater { model: [["Título", 0.30], ["Usuario", 0.30], ["Web", 0.26], ["Cambiada", 0.14]]
                    Texto { width: (cabecera.ancho - 28) * modelData[1]; text: modelData[0]; color: v.tx2; font.pixelSize: 12
                        font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
            }
            ListView {
                id: lista
                anchors.top: cabecera.bottom; anchors.bottom: detalle.top; width: parent.width
                clip: true; model: g.lista; boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    width: lista.width - 16; x: 8; height: 38; radius: 8
                    color: modelData.uuid === g.sel.uuid ? v.selFila : (sobreF.hovered ? v.pista : "transparent")
                    Row {
                        x: 14; height: parent.height; spacing: 0
                        Item { width: 28; height: parent.height
                            Rectangle { width: 22; height: 22; radius: 6; color: modelData.color; anchors.verticalCenter: parent.verticalCenter
                                Text { anchors.centerIn: parent; text: modelData.letra; color: "white"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Bold } } }
                        Texto { width: (cabecera.ancho - 28) * 0.30; text: modelData.titulo; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                        Texto { width: (cabecera.ancho - 28) * 0.30; text: modelData.usuario; anchors.verticalCenter: parent.verticalCenter }
                        Texto { width: (cabecera.ancho - 28) * 0.26; text: modelData.web; color: v.tx2; anchors.verticalCenter: parent.verticalCenter }
                        Texto { width: (cabecera.ancho - 28) * 0.14; text: modelData.fecha; color: v.tx2; anchors.verticalCenter: parent.verticalCenter }
                    }
                    HoverHandler { id: sobreF }
                    TapHandler { onTapped: g.elegir(modelData.uuid); onDoubleTapped: editor.abrir(modelData.uuid) }
                }
                Texto { anchors.centerIn: parent; visible: lista.count === 0; color: v.tx2
                    text: buscar.text ? "No hay nada con «" + buscar.text + "»"
                        : g.grupoActual === "Revisión" ? "Ninguna contraseña repetida ni débil" : "Aún no hay contraseñas aquí. Pulsa + para añadir una." }
            }

            // ---------------- detalle
            Rectangle {
                id: detalle
                anchors.bottom: parent.bottom; width: parent.width
                height: g.sel.uuid ? 208 : 0; visible: height > 0
                color: v.o ? Qt.rgba(1, 1, 1, 0.02) : Qt.rgba(0.086, 0.082, 0.17, 0.015)
                Rectangle { width: parent.width; height: 1; color: v.raya }
                property bool ver: false
                property string claro: ""
                Connections { target: g; function onDetalle() { detalle.ver = false; detalle.claro = "" } }
                Item {
                    anchors.fill: parent; anchors.margins: 22; anchors.topMargin: 16
                    Row {
                        id: cab; spacing: 12; width: parent.width
                        Rectangle { width: 34; height: 34; radius: 9; color: g.sel.color || v.ac
                            Text { anchors.centerIn: parent; text: g.sel.letra || ""; color: "white"; font.family: "Inter"; font.pixelSize: 15; font.weight: Font.Bold } }
                        Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 34 - 12 - acciones.width - 12
                            Text { width: parent.width; text: g.sel.titulo || ""; color: v.tx; elide: Text.ElideRight
                                font.family: "Sora"; font.pixelSize: 15; font.weight: Font.DemiBold }
                            Texto { width: parent.width; text: g.sel.webCorta || g.sel.grupo || ""; color: v.tx2; font.pixelSize: 12 } }
                        Row { id: acciones; spacing: 8; anchors.verticalCenter: parent.verticalCenter
                            BotonIco { icono: "estrella"; onPulsado: g.favorita(g.sel.uuid)
                                Ico { anchors.centerIn: parent; que: "estrella"; visible: !!g.sel.favorita; tinta: "#f5b400"; grosor: 2.4 } }
                            Boton { texto: "Copiar usuario"; icono: "user"; onPulsado: g.copiar(g.sel.uuid, "usuario") }
                            Boton { texto: "Copiar contraseña"; icono: "copiar"; principal: true; onPulsado: g.copiar(g.sel.uuid, "contrasena") } }
                    }
                    Grid {
                        anchors.top: cab.bottom; anchors.topMargin: 14; width: parent.width
                        columns: 2; columnSpacing: 28; rowSpacing: 12
                        readonly property real col: (width - 28) / 2
                        Column { width: parent.col; spacing: 5
                            Texto { text: "Usuario"; color: v.tx2; font.pixelSize: 12 }
                            Rectangle { width: parent.width; height: 34; radius: 9; color: v.campo; border.color: v.raya
                                Texto { anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 11; verticalAlignment: Text.AlignVCenter
                                    text: g.sel.usuario || "—" } } }
                        Column { width: parent.col; spacing: 5
                            Row { width: parent.width
                                Texto { text: "Contraseña"; color: v.tx2; font.pixelSize: 12; width: parent.width - nivel.width }
                                Texto { id: nivel; text: g.sel.fuerza ? g.sel.fuerza.nivel : ""; color: g.sel.fuerza ? g.sel.fuerza.color : v.verde
                                    font.pixelSize: 12; font.weight: Font.DemiBold } }
                            Rectangle { width: parent.width; height: 34; radius: 9; color: v.campo; border.color: v.raya
                                Text { anchors.left: parent.left; anchors.leftMargin: 11; anchors.right: ojo.left; anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; color: v.tx
                                    font.family: detalle.ver ? "JetBrains Mono" : "Inter"; font.pixelSize: 13
                                    font.letterSpacing: detalle.ver ? 0 : 2
                                    text: detalle.ver ? detalle.claro : "•".repeat(Math.min(18, Math.max(8, g.sel.largo || 0))) }
                                Ico { id: ojo; que: "ojo"; lado: 16; tinta: v.tx2; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                    TapHandler { onTapped: { detalle.ver = !detalle.ver; detalle.claro = detalle.ver ? g.contrasena(g.sel.uuid) : "" } }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor } } }
                            Barras { width: parent.width; n: g.sel.fuerza ? g.sel.fuerza.barras : 0; tinta: g.sel.fuerza ? g.sel.fuerza.color : v.verde } }
                        Column { width: parent.col; spacing: 5
                            Texto { text: g.sel.tieneOtp ? "Código de 2 pasos" : "Web"; color: v.tx2; font.pixelSize: 12 }
                            Rectangle { id: cajaOtp; width: parent.width; height: 34; radius: 9; color: v.campo; border.color: v.raya
                                property var c: ({})
                                Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: v.abierta && !!g.sel.tieneOtp && v.visible
                                    onTriggered: parent.c = g.codigo(g.sel.uuid) }
                                Text { visible: !!g.sel.tieneOtp; anchors.left: parent.left; anchors.leftMargin: 11; anchors.verticalCenter: parent.verticalCenter
                                    text: cajaOtp.c.codigo || ""; color: v.tx; font.family: "JetBrains Mono"; font.pixelSize: 13; font.weight: Font.DemiBold; font.letterSpacing: 2 }
                                Texto { visible: !g.sel.tieneOtp; anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 11
                                    verticalAlignment: Text.AlignVCenter; text: g.sel.web || "—"; color: g.sel.web ? v.ac : v.tx2
                                    TapHandler { enabled: !!g.sel.web; onTapped: Qt.openUrlExternally(g.sel.web.indexOf("://") > 0 ? g.sel.web : "https://" + g.sel.web) }
                                    HoverHandler { cursorShape: g.sel.web ? Qt.PointingHandCursor : Qt.ArrowCursor } }
                                Row { visible: !!g.sel.tieneOtp; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                    Shape { width: 18; height: 18; rotation: -90; preferredRendererType: Shape.CurveRenderer
                                        ShapePath { strokeColor: v.pista; strokeWidth: 2.4; fillColor: "transparent"
                                            PathAngleArc { centerX: 9; centerY: 9; radiusX: 7; radiusY: 7; startAngle: 0; sweepAngle: 360 } }
                                        ShapePath { strokeColor: v.ac; strokeWidth: 2.4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                            PathAngleArc { centerX: 9; centerY: 9; radiusX: 7; radiusY: 7; startAngle: 0
                                                sweepAngle: 360 * ((cajaOtp.c.resta || 0) / (cajaOtp.c.periodo || 30)) } } }
                                    Ico { que: "copiar"; lado: 15; tinta: v.tx2
                                        TapHandler { onTapped: g.copiar(g.sel.uuid, "codigo") }
                                        HoverHandler { cursorShape: Qt.PointingHandCursor } } } } }
                        Column { width: parent.col; spacing: 5
                            Texto { text: "Notas"; color: v.tx2; font.pixelSize: 12 }
                            Rectangle { width: parent.width; height: 34; radius: 9; color: v.campo; border.color: v.raya
                                Texto { anchors.fill: parent; anchors.leftMargin: 11; anchors.rightMargin: 11; verticalAlignment: Text.AlignVCenter
                                    text: g.sel.notas || "—"; color: g.sel.notas ? v.tx : v.tx2 } } }
                    }
                }
            }
        }
    }

    // ================================================================ ventanitas
    // velo detrás de cualquier ventanita
    Rectangle {
        id: velo
        anchors.fill: parent; z: 5
        visible: editor.visible || generador.visible || confirmar.visible || pinDialogo.visible
        color: Qt.rgba(0.04, 0.04, 0.12, v.o ? 0.45 : 0.22)
        TapHandler { onTapped: {} }
    }
    component Dialogo: Rectangle {
        z: 6; visible: false
        anchors.centerIn: parent
        radius: 14; color: v.fondo
        border.color: v.raya
    }

    // ---------------- editor de una entrada
    Dialogo {
        id: editor
        objectName: "editor"
        width: 520; height: col.implicitHeight + 44
        property var d: ({})
        function abrir(uuid) {
            d = g.paraEditar(uuid)
            titulo.text = d.titulo; usuario.text = d.usuario; clave.text = d.contrasena; web.text = d.web
            notas.text = d.notas; otp.text = d.otp; grupoE.elegido = d.grupo
            visible = true; titulo.entrada.forceActiveFocus()
        }
        Column {
            id: col
            x: 24; y: 22; width: parent.width - 48; spacing: 10
            Row { width: parent.width
                Text { width: parent.width - 20; text: editor.d.uuid ? "Editar" : "Nueva contraseña"; color: v.tx
                    font.family: "Sora"; font.pixelSize: 18; font.weight: Font.DemiBold }
                Ico { que: "cerrar"; lado: 15; tinta: v.tx2; TapHandler { onTapped: editor.visible = false } } }
            Item { width: 1; height: 2 }
            Campo { id: titulo; width: parent.width; pista: "Nombre (p. ej. Canva)" }
            Campo { id: usuario; width: parent.width; pista: "Usuario o correo" }
            Row { width: parent.width; spacing: 8
                Campo { id: clave; width: parent.width - 40; pista: "Contraseña"; mono: true }
                BotonIco { icono: "dado"; anchors.verticalCenter: parent.verticalCenter; onPulsado: generador.abrir(clave) } }
            Barras { width: parent.width; property var f: g.fuerzaDe(clave.text); n: clave.text ? f.barras : 0; tinta: f.color || v.verde }
            Campo { id: web; width: parent.width; pista: "Web (p. ej. canva.com)" }
            Flow {
                id: grupoE; width: parent.width; spacing: 6
                property string elegido: "Webs"
                Repeater { model: ["Webs", "Clientes", "Correo", "Servidores", "Wi-Fi", "Bancos", "Notas seguras"]
                    Rectangle { height: 26; radius: 13; width: tg.implicitWidth + 22
                        color: grupoE.elegido === modelData ? v.ac : v.pista
                        Text { id: tg; anchors.centerIn: parent; text: modelData; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: grupoE.elegido === modelData ? "white" : v.tx }
                        TapHandler { onTapped: grupoE.elegido = modelData } } } }
            Campo { id: otp; width: parent.width; pista: "Clave de 2 pasos (opcional, la que da la web al activar 2FA)"; mono: true }
            Campo { id: notas; width: parent.width; pista: "Notas" }
            Row { anchors.right: parent.right; spacing: 10; topPadding: 6
                Boton { texto: "Cancelar"; onPulsado: editor.visible = false }
                Boton { texto: "Guardar"; principal: true
                    onPulsado: if (g.guardarEntrada({ uuid: editor.d.uuid || "", titulo: titulo.text, usuario: usuario.text,
                                                       contrasena: clave.text, web: web.text, grupo: grupoE.elegido,
                                                       notas: notas.text, otp: otp.text })) editor.visible = false } }
        }
    }

    // ---------------- generador
    Dialogo {
        id: generador
        objectName: "generador"
        width: 500; height: colG.implicitHeight + 44
        property var destino: null
        property bool frase: false
        property var r: ({})
        function abrir(campo) { destino = campo; visible = true; nueva() }
        function nueva() {
            r = g.generar({ frase: frase, palabras: Math.round(desl.valor), largo: Math.round(desl.valor), mayus: iMay.activo,
                            minus: iMin.activo, numeros: iNum.activo, simbolos: iSim.activo, parecidas: iPar.activo, leible: iLei.activo })
        }
        Column {
            id: colG
            x: 26; y: 22; width: parent.width - 52; spacing: 0
            Row { width: parent.width
                Text { width: parent.width - 20; text: "Generar contraseña"; color: v.tx; font.family: "Sora"; font.pixelSize: 18; font.weight: Font.DemiBold }
                Ico { que: "cerrar"; lado: 15; tinta: v.tx2; TapHandler { onTapped: generador.visible = false } } }
            Item { width: 1; height: 16 }
            Rectangle {
                width: parent.width; height: 34; radius: 10; color: v.pista
                Rectangle { width: parent.width / 2 - 3; height: 28; y: 3; x: generador.frase ? parent.width / 2 : 3; radius: 8
                    color: v.campo; Behavior on x { NumberAnimation { duration: Estilo.normal; easing.type: Easing.OutCubic } } }
                Row { anchors.fill: parent
                    Repeater { model: ["Contraseña", "Frase de palabras"]
                        Item { width: parent.width / 2; height: parent.height
                            Text { anchors.centerIn: parent; text: modelData; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold
                                color: (index === 1) === generador.frase ? v.tx : v.tx2 }
                            TapHandler { onTapped: { generador.frase = index === 1; desl.valor = generador.frase ? 6 : 20; generador.nueva() } } } } }
            }
            Item { width: 1; height: 16 }
            Rectangle {
                width: parent.width; height: 52; radius: 9; color: v.campo; border.color: v.raya
                Text { anchors.left: parent.left; anchors.leftMargin: 12; anchors.right: botonesG.left; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; textFormat: Text.StyledText
                    color: v.tx; font.family: "JetBrains Mono"; font.pixelSize: 16; font.weight: Font.DemiBold
                    text: (generador.r.texto || "").split("").map(function (ch) {
                              var e = ch === "&" ? "&amp;" : ch === "<" ? "&lt;" : ch === ">" ? "&gt;" : ch
                              if (/[0-9]/.test(ch)) return "<font color='" + v.ac + "'>" + e + "</font>"
                              if (/[^a-zA-Z0-9]/.test(ch) && !generador.frase) return "<font color='#e0457b'>" + e + "</font>"
                              return e }).join("") }
                Row { id: botonesG; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                    Ico { que: "recarga"; tinta: v.tx2; TapHandler { onTapped: generador.nueva() } HoverHandler { cursorShape: Qt.PointingHandCursor } }
                    Ico { que: "copiar"; tinta: v.tx2; TapHandler { onTapped: g.copiarTexto(generador.r.texto) } HoverHandler { cursorShape: Qt.PointingHandCursor } } }
            }
            Item { width: 1; height: 9 }
            Barras { width: parent.width; n: generador.r.fuerza ? generador.r.fuerza.barras : 0
                tinta: generador.r.fuerza ? generador.r.fuerza.color : v.verde }
            Item { width: 1; height: 6 }
            Row { width: parent.width
                Texto { text: generador.r.fuerza ? generador.r.fuerza.nivel : ""; color: generador.r.fuerza ? generador.r.fuerza.color : v.verde
                    font.pixelSize: 12; font.weight: Font.DemiBold; width: 90 }
                Texto { width: parent.width - 90; horizontalAlignment: Text.AlignRight; color: v.tx2; font.pixelSize: 12
                    text: generador.r.fuerza ? generador.r.fuerza.texto : "" } }
            Item { width: 1; height: 20 }
            Row { width: parent.width
                Texto { text: generador.frase ? "Palabras" : "Longitud"; font.weight: Font.DemiBold; width: parent.width - 30 }
                Texto { text: Math.round(desl.valor); font.family: "JetBrains Mono"; width: 30; horizontalAlignment: Text.AlignRight } }
            Item { width: 1; height: 6 }
            Item {
                id: desl
                width: parent.width; height: 22
                property real valor: 20
                readonly property real min: generador.frase ? 4 : 8
                readonly property real max: generador.frase ? 10 : 48
                readonly property real p: (valor - min) / (max - min)
                Rectangle { y: 9; width: parent.width; height: 4; radius: 2; color: v.pista }
                Rectangle { y: 9; width: parent.width * desl.p; height: 4; radius: 2; color: v.ac }
                Rectangle { x: parent.width * desl.p - 11; width: 22; height: 22; radius: 11; color: "white"
                    border.color: Qt.rgba(0, 0, 0, 0.12) }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -6
                    function poner(x) { var n = Math.round(desl.min + Math.max(0, Math.min(1, x / desl.width)) * (desl.max - desl.min)); if (n !== desl.valor) { desl.valor = n; generador.nueva() } }
                    onPressed: (m) => poner(m.x - 6)
                    onPositionChanged: (m) => poner(m.x - 6)
                }
            }
            Item { width: 1; height: 18 }
            Grid {
                visible: !generador.frase
                columns: 2; columnSpacing: 18; rowSpacing: 10; width: parent.width
                Interruptor { id: iMay; texto: "Mayúsculas  A-Z"; width: (parent.width - 18) / 2; onActivoChanged: generador.nueva() }
                Interruptor { id: iMin; texto: "Minúsculas  a-z"; width: (parent.width - 18) / 2; onActivoChanged: generador.nueva() }
                Interruptor { id: iNum; texto: "Números  0-9"; width: (parent.width - 18) / 2; onActivoChanged: generador.nueva() }
                Interruptor { id: iSim; texto: "Símbolos  # % !"; width: (parent.width - 18) / 2; onActivoChanged: generador.nueva() }
                Interruptor { id: iPar; texto: "Evitar parecidas  l 1 O 0"; width: (parent.width - 18) / 2; onActivoChanged: generador.nueva() }
                Interruptor { id: iLei; activo: false; texto: "Que se lea en voz alta"; width: (parent.width - 18) / 2; onActivoChanged: generador.nueva() }
            }
            Texto { visible: generador.frase; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; color: v.tx2; font.pixelSize: 12
                text: "Palabras al azar, fáciles de recordar y de escribir. Cuantas más palabras, más segura." }
            Item { width: 1; height: 22 }
            Row { anchors.right: parent.right; spacing: 10
                Boton { texto: "Cancelar"; onPulsado: generador.visible = false }
                Boton { texto: generador.destino ? "Usar esta" : "Copiar"; principal: true
                    onPulsado: { if (generador.destino) generador.destino.text = generador.r.texto; else g.copiarTexto(generador.r.texto); generador.visible = false } } }
        }
    }

    // ---------------- borrar
    Dialogo {
        id: confirmar
        objectName: "confirmar"
        width: 400; height: 156
        function abrir() { visible = true }
        Column { x: 24; y: 22; width: parent.width - 48; spacing: 8
            Text { text: "¿Borrar «" + (g.sel.titulo || "") + "»?"; width: parent.width; elide: Text.ElideRight; color: v.tx
                font.family: "Sora"; font.pixelSize: 16; font.weight: Font.DemiBold }
            Texto { text: "Va a la papelera de Contraseñas (se puede recuperar con KeePassXC)."; color: v.tx2; font.pixelSize: 12
                width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2 }
            Item { width: 1; height: 8 }
            Row { anchors.right: parent.right; spacing: 10
                Boton { texto: "Cancelar"; onPulsado: confirmar.visible = false }
                Boton { texto: "Borrar"; peligro: true; onPulsado: { g.borrar(g.sel.uuid); confirmar.visible = false } } } }
    }

    // ---------------- PIN
    Dialogo {
        id: pinDialogo
        objectName: "pinDialogo"
        width: 400; height: 196
        function abrir() { pinCampo.text = ""; visible = true; pinCampo.entrada.forceActiveFocus() }
        Column { x: 24; y: 22; width: parent.width - 48; spacing: 10
            Text { text: g.hayPin ? "Cambiar PIN" : "Crear PIN"; color: v.tx; font.family: "Sora"; font.pixelSize: 16; font.weight: Font.DemiBold }
            Texto { text: "6 cifras para abrir Contraseñas rápido. Al encender el PC seguirá pidiendo la maestra."
                color: v.tx2; font.pixelSize: 12; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2 }
            Campo { id: pinCampo; width: parent.width; secreto: true; mono: true; pista: "Nuevo PIN (vacío = sin PIN)"
                entrada.maximumLength: 6; entrada.validator: RegularExpressionValidator { regularExpression: /[0-9]{0,6}/ } }
            Row { anchors.right: parent.right; spacing: 10
                Boton { texto: "Cancelar"; onPulsado: pinDialogo.visible = false }
                Boton { texto: "Guardar"; principal: true
                    onPulsado: { if (g.cambiarPin(pinCampo.text)) { pinDialogo.visible = false; tostada.decir(pinCampo.text ? "PIN guardado" : "PIN quitado") }
                                 else tostada.decir("El PIN tiene que tener 6 cifras") } } } }
    }

    FileDialog {
        id: importar
        title: "Elige el archivo de contraseñas que exportaste de Chrome (.csv)"
        nameFilters: ["Contraseñas de Chrome (*.csv)"]
        onAccepted: g.importarChrome(selectedFile.toString())
    }

    // ---------------- avisos cortos abajo
    Rectangle {
        id: tostada
        z: 10; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - (opacity > 0 ? 64 : 40)
        height: 34; radius: 17; width: tt.implicitWidth + 36; opacity: 0
        color: v.o ? "#f3f2fb" : "#1d1b2e"
        Behavior on opacity { NumberAnimation { duration: Estilo.lenta } }
        Behavior on y { NumberAnimation { duration: Estilo.lenta; easing.type: Easing.OutCubic } }
        Text { id: tt; anchors.centerIn: parent; color: v.o ? "#16152b" : "white"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
        function decir(t) { tt.text = t; opacity = 1; quitar.restart() }
        Timer { id: quitar; interval: 2600; onTriggered: tostada.opacity = 0 }
    }
}
