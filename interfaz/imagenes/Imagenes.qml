import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import QtQuick.Effects
import QtQuick.Dialogs
import Aurora

// Imágenes de Aurora: a la izquierda lo que quieres, a la derecha lo que ha salido y las recientes.
Window {
    id: v
    width: 1120; height: 740
    minimumWidth: 860; minimumHeight: 620
    visible: true
    title: "Imágenes"
    color: o ? "#1c1a2c" : "#f7f7fb"
    Binding { target: Estilo; property: "oscuro"; value: g.oscuro }

    readonly property bool o: g.oscuro
    readonly property color lateral: o ? "#222034" : "#ededf4"
    readonly property color tx: o ? "#f3f2fb" : "#16152b"
    readonly property color tx2: o ? Qt.rgba(0.92, 0.91, 1, 0.58) : "#6b6a80"
    readonly property color ac: o ? "#8b6cff" : "#7b4dff"
    readonly property color pista: o ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0.086, 0.082, 0.17, 0.07)
    readonly property color pistaS: o ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0.086, 0.082, 0.17, 0.12)
    readonly property color campo: o ? "#2a2840" : "#ffffff"

    property string formato: "cuadrada"
    property string estilo: "foto"
    property int cuantas: 1
    property string actual: ""                 // la imagen que se ve en grande
    property var ficha: ({})
    readonly property bool creando: g.estado === "creando"
    readonly property bool actualVideo: g.esVideo(actual)
    // vídeos: de qué imagen parten, cuánto duran y con qué calidad
    property bool video: false
    property string desde: ""
    property int segundos: 3
    property string calidad: "rapida"
    readonly property bool puedeVideo: g.instalado && g.conVideo
    readonly property string ultimaImagen: { for (const r of g.lista) if (!g.esVideo(r)) return r; return "" }
    function animar(ruta) { desde = ruta; video = true; caja.forceActiveFocus() }
    onVideoChanged: { if (video && !desde) desde = actual && !actualVideo ? actual : ultimaImagen
        const t = caja.text; caja.text = otroTexto; otroTexto = t }
    property string otroTexto: ""              // cada modo guarda lo que ibas escribiendo

    onActualChanged: ficha = actual ? g.ficha(actual) : ({})
    Component.onCompleted: { ponerAlDia(); if (!actual && g.lista.length) actual = g.lista[0]; caja.forceActiveFocus() }
    // las recientes en un modelo propio: así solo se mueve lo que cambia y la tira no salta al principio
    ListModel { id: recientes }
    function puesto(ruta) { for (let i = 0; i < recientes.count; i++) if (recientes.get(i).ruta === ruta) return i; return -1 }
    function ponerAlDia() {
        for (let i = recientes.count - 1; i >= 0; i--) if (g.lista.indexOf(recientes.get(i).ruta) < 0) recientes.remove(i)
        for (let i = 0; i < g.lista.length; i++) {
            if (i < recientes.count && recientes.get(i).ruta === g.lista[i]) continue
            const k = puesto(g.lista[i])
            if (k < 0) recientes.insert(i, { ruta: g.lista[i] }); else recientes.move(k, i, 1)
        }
    }
    function crear() {
        if (!caja.text.trim()) return
        if (video) { if (puedeVideo) g.crearVideo(caja.text, desde, segundos, calidad, formato) }
        else if (g.instalado) g.crear(caja.text, formato, estilo, cuantas)
    }

    Connections {
        target: g
        function onMostrar(ruta) { if (ruta) v.actual = ruta }
        function onMejorada(t) { caja.text = t; caja.cursorPosition = t.length }
        function onAviso(t) { tostada.decir(t) }
        function onEliminada(ruta) { tostada.decir(g.esVideo(ruta) ? "Vídeo en la papelera" : "Imagen en la papelera", true) }
        function onCambioLista() {
            // si la que se veía en grande ya no está, pasa a la que ocupa su sitio
            const sitio = v.puesto(v.actual)
            v.ponerAlDia()
            if (v.desde && !g.existe(v.desde)) v.desde = ""
            if (g.lista.indexOf(v.actual) < 0 && (v.actual || !v.creando))
                v.actual = g.lista.length ? g.lista[Math.max(0, Math.min(sitio, g.lista.length - 1))] : ""
        }
    }
    Shortcut { sequences: ["Ctrl+Return", "Ctrl+Enter"]; onActivated: v.crear() }
    Shortcut { sequence: "Escape"; enabled: v.creando; onActivated: g.cancelar() }

    // ================================================================ piezas
    component Ico: Shape {
        id: ico
        property string que
        property color tinta: v.tx
        property real lado: 15
        width: lado; height: lado
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: ico.tinta; fillColor: "transparent"; strokeWidth: 1.7
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(ico.lado / 20, ico.lado / 20)
            PathSvg { path: ({
                "micro": "M10 2.5 A2.6 2.6 0 0 1 12.6 5.1 V9.4 A2.6 2.6 0 0 1 7.4 9.4 V5.1 A2.6 2.6 0 0 1 10 2.5 Z M4.4 9.4 A5.6 5.6 0 0 0 15.6 9.4 M10 15 V17.6",
                "chispa": "M10 2.5 C10.8 7.4 12.6 9.2 17.5 10 C12.6 10.8 10.8 12.6 10 17.5 C9.2 12.6 7.4 10.8 2.5 10 C7.4 9.2 9.2 7.4 10 2.5 Z",
                "animar": "M4.5 5 H11 A2 2 0 0 1 13 7 V13 A2 2 0 0 1 11 15 H4.5 A2 2 0 0 1 2.5 13 V7 A2 2 0 0 1 4.5 5 Z M13 9 L17.5 6.5 V13.5 L13 11",
                "papelera": "M3.5 5.5 H16.5 M7.6 5.5 V4 A1.3 1.3 0 0 1 8.9 2.7 H11.1 A1.3 1.3 0 0 1 12.4 4 V5.5 M5 5.5 L5.7 15.4 A2 2 0 0 0 7.7 17.3 H12.3 A2 2 0 0 0 14.3 15.4 L15 5.5 M8.4 9 V13.6 M11.6 9 V13.6",
                "guardar": "M10 3 V12.5 M6 8.5 L10 12.5 L14 8.5 M4 16.5 H16",
                "copiar": "M9.2 7 H14.8 A2.2 2.2 0 0 1 17 9.2 V14.8 A2.2 2.2 0 0 1 14.8 17 H9.2 A2.2 2.2 0 0 1 7 14.8 V9.2 A2.2 2.2 0 0 1 9.2 7 Z M13 7 V5 A2 2 0 0 0 11 3 H5 A2 2 0 0 0 3 5 V11 A2 2 0 0 0 5 13 H7",
                "fondo": "M4 3.5 H16 A1.8 1.8 0 0 1 17.8 5.3 V12.2 A1.8 1.8 0 0 1 16 14 H4 A1.8 1.8 0 0 1 2.2 12.2 V5.3 A1.8 1.8 0 0 1 4 3.5 Z M7 17 H13 M10 14 V17",
                "otra": "M16 10 A6 6 0 1 1 14.2 5.7 M16 3.5 V6.7 H12.8",
                "carpeta": "M2.5 6 A1.5 1.5 0 0 1 4 4.5 H7.5 L9.3 6.5 H16 A1.5 1.5 0 0 1 17.5 8 V14.5 A1.5 1.5 0 0 1 16 16 H4 A1.5 1.5 0 0 1 2.5 14.5 Z",
                "cuadrada": "M5.5 4 H14.5 A1.5 1.5 0 0 1 16 5.5 V14.5 A1.5 1.5 0 0 1 14.5 16 H5.5 A1.5 1.5 0 0 1 4 14.5 V5.5 A1.5 1.5 0 0 1 5.5 4 Z",
                "horizontal": "M3.5 6 H16.5 A1.5 1.5 0 0 1 18 7.5 V12.5 A1.5 1.5 0 0 1 16.5 14 H3.5 A1.5 1.5 0 0 1 2 12.5 V7.5 A1.5 1.5 0 0 1 3.5 6 Z",
                "vertical": "M7.5 2 H12.5 A1.5 1.5 0 0 1 14 3.5 V16.5 A1.5 1.5 0 0 1 12.5 18 H7.5 A1.5 1.5 0 0 1 6 16.5 V3.5 A1.5 1.5 0 0 1 7.5 2 Z",
                "imagen": "M5.5 3 H14.5 A2.5 2.5 0 0 1 17 5.5 V14.5 A2.5 2.5 0 0 1 14.5 17 H5.5 A2.5 2.5 0 0 1 3 14.5 V5.5 A2.5 2.5 0 0 1 5.5 3 Z M3.5 15 L7.6 10.3 L10.5 13.4 L12.4 11.4 L16.5 15.2 M12.8 7 V7.1"
            })[ico.que] || "" }
        }
    }
    component Texto: Text { color: v.tx; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
    component Etiqueta: Texto { color: v.tx2; font.pixelSize: 12; font.weight: Font.DemiBold }
    component Chip: Rectangle {
        id: ch
        property string texto
        property string icono
        property bool elegido: false
        property bool soloIcono: false          // con la ventana estrecha
        signal pulsado()
        height: 30; radius: 15; width: filaCh.implicitWidth + 24
        color: elegido ? v.ac : sobreCh.hovered ? v.pistaS : v.pista
        Behavior on color { ColorAnimation { duration: Estilo.normal } }
        scale: tocaCh.pressed ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: Estilo.rapida; easing.type: Estilo.curva } }
        Accessible.role: Accessible.Button; Accessible.name: texto
        Row { id: filaCh; anchors.centerIn: parent; spacing: 6
            Ico { visible: ch.icono !== ""; que: ch.icono; lado: 14; tinta: ch.elegido ? "white" : v.tx; anchors.verticalCenter: parent.verticalCenter }
            Texto { text: ch.texto; visible: !ch.soloIcono; color: ch.elegido ? "white" : v.tx; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
        HoverHandler { id: sobreCh; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: tocaCh; onTapped: ch.pulsado() }
    }
    // imagen con esquinas redondeadas y suavizadas
    component Foto: Item {
        id: ft
        property alias source: im.source
        property alias estado: im.status
        property real radio: 14
        property real borroso: 0
        property int altoMax: 0                 // miniaturas: no cargar la foto entera
        property int modo: Image.PreserveAspectFit
        property real anchoOriginal: im.implicitWidth
        property real altoOriginal: im.implicitHeight
        Image { id: im; anchors.fill: parent; fillMode: ft.modo; asynchronous: !String(source).startsWith("data:"); sourceSize.height: ft.altoMax
            smooth: true; mipmap: true; visible: false }
        Rectangle { id: masc; anchors.fill: parent; radius: ft.radio; visible: false; layer.enabled: true; layer.smooth: true; antialiasing: true }
        MultiEffect { anchors.fill: parent; source: im; maskEnabled: true; maskSource: masc; maskThresholdMin: 0.5; maskSpreadAtMin: 1
            autoPaddingEnabled: false; blurEnabled: ft.borroso > 0; blurMax: 40; blur: ft.borroso }
    }

    // ================================================================ izquierda: qué quieres
    Rectangle {
        id: lado
        z: 2                                   // las miniaturas pasan por debajo al desplazarse
        width: 330; height: parent.height; color: v.lateral
        Column {
            x: 22; y: 22; width: parent.width - 44; spacing: 8
            // imagen o vídeo
            Rectangle {
                width: parent.width; height: 38; radius: 12; color: v.pista
                Rectangle { width: parent.width / 2 - 3; height: 32; radius: 9.5; y: 3; x: v.video ? parent.width / 2 : 3
                    color: v.o ? Qt.rgba(1, 1, 1, 0.16) : "white"
                    Behavior on x { NumberAnimation { duration: Estilo.normal; easing.type: Estilo.curva } } }
                Row { anchors.fill: parent
                    Repeater { model: ["Imagen", "Vídeo"]
                        Item { id: modo; required property string modelData; required property int index
                            readonly property bool sel: v.video === (index === 1)
                            width: parent.width / 2; height: parent.height
                            Accessible.role: Accessible.RadioButton; Accessible.name: modelData; Accessible.checked: sel
                            Texto { anchors.centerIn: parent; text: modo.modelData; font.weight: Font.DemiBold; color: modo.sel ? v.tx : v.tx2 }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler { enabled: !v.creando && g.estado === "quieta"; onTapped: v.video = modo.index === 1 } } } }
            }
            Item { width: 1; height: 2 }
            Etiqueta { text: "Empieza desde"; visible: v.video }
            Rectangle {
                visible: v.video; width: parent.width; height: 66; radius: 14; color: v.pista
                Foto { x: 8; y: 7; width: 92; height: 52; radio: 9; altoMax: 160; modo: Image.PreserveAspectCrop; source: v.desde ? g.url(v.desde) : ""; visible: v.desde !== "" }
                Rectangle { x: 8; y: 7; width: 92; height: 52; radius: 9; color: v.pista; visible: v.desde === ""
                    Ico { anchors.centerIn: parent; que: "chispa"; lado: 18; tinta: v.tx2 } }
                Texto { x: 112; width: parent.width - 124; y: v.desde ? 14 : 13; elide: Text.ElideRight; font.weight: Font.DemiBold
                    text: !v.desde ? "Una idea" : v.desde === v.ultimaImagen ? "Última imagen" : (g.ficha(v.desde).pedido || "Tu imagen") }
                Row { x: 112; y: 35; spacing: 12
                    Texto { text: "Cambiar"; color: v.ac; font.pixelSize: 12; font.weight: Font.DemiBold
                        Accessible.role: Accessible.Button; Accessible.name: "Elegir otra imagen"
                        HoverHandler { cursorShape: Qt.PointingHandCursor } TapHandler { onTapped: elegir.open() } }
                    Texto { text: "Sin imagen"; visible: v.desde !== ""; color: v.ac; font.pixelSize: 12; font.weight: Font.DemiBold
                        Accessible.role: Accessible.Button; Accessible.name: "Empezar sin imagen"
                        HoverHandler { cursorShape: Qt.PointingHandCursor } TapHandler { onTapped: v.desde = "" } } }
            }
            Item { width: 1; height: 2; visible: v.video }
            Etiqueta { text: v.video ? "Qué pasa en el vídeo" : "Describe lo que quieres" }
            Rectangle {
                width: parent.width; height: Math.max(v.video ? 112 : 118, Math.min(v.video ? 150 : 200, v.height - 556)); radius: 14; color: v.campo
                border.width: caja.activeFocus ? 1.5 : 1; border.color: caja.activeFocus ? v.ac : v.pistaS
                Behavior on border.color { ColorAnimation { duration: Estilo.normal } }
                Flickable {
                    id: rodar
                    anchors.fill: parent; anchors.margins: 13; anchors.bottomMargin: 42
                    contentHeight: caja.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                    TextEdit {
                        id: caja
                        width: rodar.width; height: Math.max(implicitHeight, rodar.height)
                        wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
                        color: v.tx; selectionColor: v.ac; selectedTextColor: "white"
                        font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Medium
                        readOnly: g.estado === "mejorando"; opacity: readOnly ? 0.5 : 1
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        onCursorRectangleChanged: {
                            if (cursorRectangle.y < rodar.contentY) rodar.contentY = cursorRectangle.y
                            else if (cursorRectangle.y + cursorRectangle.height > rodar.contentY + rodar.height)
                                rodar.contentY = cursorRectangle.y + cursorRectangle.height - rodar.height
                        }
                    }
                    Texto { visible: !caja.text; width: rodar.width; wrapMode: Text.WordWrap; color: v.tx2; font.pixelSize: 14
                        text: v.video ? "El agua se mueve despacio y las nubes pasan sobre la montaña" : "Una cafetería acogedora en una calle de Valencia al atardecer" }
                }
                Row {
                    id: botMej
                    x: 13; anchors.bottom: parent.bottom; anchors.bottomMargin: 13; spacing: 6
                    opacity: caja.text.trim() && g.estado === "quieta" ? 1 : 0.45
                    Ico { que: "chispa"; lado: 14; tinta: v.ac; anchors.verticalCenter: parent.verticalCenter }
                    Texto { text: g.estado === "mejorando" ? "Mejorando…" : "Mejorar con Auraxia"; color: v.ac; font.weight: Font.DemiBold; font.pixelSize: 12 }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: v.video ? g.mejorarVideo(caja.text, v.desde, "") : g.mejorar(caja.text, v.estilo) }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 8
                    width: 30; height: 30; radius: 15; color: sobreMic.hovered ? v.pistaS : v.pista
                    Accessible.role: Accessible.Button; Accessible.name: "Dictar"
                    Ico { anchors.centerIn: parent; que: "micro" }
                    HoverHandler { id: sobreMic; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { caja.forceActiveFocus(); g.dictar() } }
                }
            }
            Item { width: 1; height: 4 }
            Etiqueta { text: "Formato"; visible: !v.video || !v.desde }
            Flow { width: parent.width; spacing: 6; visible: !v.video || !v.desde
                Repeater { model: [["cuadrada", "Cuadrada"], ["horizontal", "Horizontal"], ["vertical", "Vertical"], ["fondo", "Fondo de pantalla"]]
                    Chip { required property var modelData; texto: modelData[1]; icono: modelData[0]; elegido: v.formato === modelData[0]; visible: !v.video || modelData[0] !== "fondo"
                        onPulsado: v.formato = modelData[0] } } }
            Item { width: 1; height: 4; visible: !v.video }
            Etiqueta { text: "Estilo"; visible: !v.video }
            Flow { width: parent.width; spacing: 6; visible: !v.video
                Repeater { model: [["foto", "Foto"], ["ilustracion", "Ilustración"], ["3d", "3D"], ["anime", "Anime"], ["logo", "Logo"], ["acuarela", "Acuarela"], ["libre", "Libre"]]
                    Chip { required property var modelData; texto: modelData[1]; elegido: v.estilo === modelData[0]
                        onPulsado: v.estilo = modelData[0] } } }
            Item { width: 1; height: 4; visible: !v.video || !v.desde }
            Etiqueta { text: "Cuántas"; visible: !v.video }
            Row { spacing: 6; visible: !v.video
                Repeater { model: [1, 2, 4]
                    Chip { required property int modelData; texto: modelData; width: 38; elegido: v.cuantas === modelData; onPulsado: v.cuantas = modelData } } }
            Row { visible: v.video; spacing: 26
                Column { spacing: 8
                    Etiqueta { text: "Duración" }
                    Row { spacing: 6
                        Repeater { model: [3, 5]
                            Chip { required property int modelData; texto: modelData + " s"; elegido: v.segundos === modelData; onPulsado: v.segundos = modelData } } } }
                Column { spacing: 8
                    Etiqueta { text: "Calidad" }
                    Row { spacing: 6
                        Repeater { model: [["rapida", "Rápida"], ["alta", "Alta"]]
                            Chip { required property var modelData; texto: modelData[1]; elegido: v.calidad === modelData[0]; onPulsado: v.calidad = modelData[0] } } } } }
            Texto { visible: v.video && v.calidad === "alta"; text: "La calidad alta tarda bastante más"; color: v.tx2; font.pixelSize: 12 }
        }
        Forma {
            id: botCrear
            x: 22; width: parent.width - 44; height: 46; anchors.bottom: pie.top; anchors.bottomMargin: 14; radio: 14
            readonly property bool puede: v.creando || ((v.video ? v.puedeVideo : g.instalado) && g.estado === "quieta" && caja.text.trim() !== "")
            horizontal: true
            colores: v.creando ? [] : ["#2fc4f0", "#8B5CFF", "#d83cf2"]
            relleno: v.pistaS
            opacity: puede ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: Estilo.normal } }
            scale: tocaCrear.pressed && puede ? 0.98 : 1
            Behavior on scale { NumberAnimation { duration: Estilo.rapida; easing.type: Estilo.curva } }
            Accessible.role: Accessible.Button; Accessible.name: v.creando ? "Cancelar" : v.video ? "Crear vídeo" : "Crear imagen"
            Texto { anchors.centerIn: parent; font.pixelSize: 15; font.weight: Font.DemiBold; color: v.creando ? v.tx : "white"
                text: v.creando ? "Cancelar" : v.video ? "Crear vídeo" : v.cuantas > 1 ? "Crear " + v.cuantas + " imágenes" : "Crear imagen" }
            HoverHandler { cursorShape: botCrear.puede ? Qt.PointingHandCursor : Qt.ArrowCursor }
            TapHandler { id: tocaCrear; onTapped: v.creando ? g.cancelar() : v.crear() }
        }
        Etiqueta {
            id: pie
            x: 22; width: parent.width - 44; anchors.bottom: parent.bottom; anchors.bottomMargin: 18; font.weight: Font.Medium; elide: Text.ElideRight
            property string ultimo: { g.lista; g.estado; return g.ultimoTiempo(v.video) }
            text: "En tu PC, sin internet" + (ultimo ? " · " + ultimo : "")
        }
    }

    // ================================================================ derecha: lo que ha salido
    Item {
        id: der
        anchors.left: lado.right; anchors.right: parent.right; height: parent.height

        // error o falta instalar
        Rectangle {
            id: cartel
            readonly property string mensaje: !g.instalado ? "Falta instalar el generador. En una terminal:\ncd ~/SO-custom && ./instalar.sh --solo ia"
                : v.video && !g.conVideo ? "Falta instalar los vídeos. En una terminal:\ncd ~/SO-custom && ./instalar.sh --solo ia" : g.error
            visible: mensaje !== ""
            x: 26; y: visible ? 20 : 0; width: parent.width - 52; height: visible ? textoCartel.implicitHeight + 22 : 0; radius: 12
            color: v.o ? "#3b2c1c" : "#fff1dc"
            TextEdit { id: textoCartel; x: 14; y: 11; width: parent.width - 28; wrapMode: TextEdit.Wrap; readOnly: true; selectByMouse: true
                text: cartel.mensaje; color: v.tx; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
        }

        Item {
            id: lienzo
            anchors.top: cartel.visible ? cartel.bottom : parent.top; anchors.bottom: abajo.top
            anchors.left: parent.left; anchors.right: parent.right
            anchors.margins: 26; anchors.topMargin: cartel.visible ? 16 : 24; anchors.bottomMargin: 14

            // la imagen terminada
            Foto {
                id: grande
                readonly property real prop: anchoOriginal > 0 && altoOriginal > 0 ? anchoOriginal / altoOriginal : 1
                width: Math.min(parent.width, parent.height * prop); height: width / prop
                anchors.centerIn: parent
                source: v.actual ? g.miniatura(v.actual) : ""
                opacity: v.creando || estado !== Image.Ready ? 0 : 1
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Estilo.lenta } }
            }
            // si es un vídeo, se reproduce encima de su primer fotograma y se repite
            Item {
                id: cine
                anchors.fill: grande; visible: v.actualVideo && !v.creando
                // aparte: solo se carga el reproductor cuando hay un vídeo que ver
                Loader { anchors.fill: parent; active: cine.visible; source: "Video.qml"
                    onLoaded: item.url = Qt.binding(() => g.url(v.actual)) }
            }
            // mientras se crea: el hueco con su proporción y la vista previa que se va aclarando
            Item {
                readonly property real prop: ({ "cuadrada": 1, "horizontal": 1344 / 768, "vertical": 768 / 1344 })[g.formato] || Screen.width / Screen.height
                width: Math.min(parent.width, parent.height * prop); height: width / prop
                anchors.centerIn: parent
                opacity: v.creando ? 1 : 0; visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Estilo.lenta } }
                Rectangle { anchors.fill: parent; radius: 14; color: v.pista }
                Foto { anchors.fill: parent; source: g.vista; visible: g.vista !== ""; modo: Image.PreserveAspectCrop
                    borroso: Math.max(0.15, 0.9 - g.porcentaje / 110) }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                    width: Math.min(290, parent.width - 24); height: 62; radius: 16; color: v.o ? Qt.rgba(0.1, 0.09, 0.17, 0.86) : Qt.rgba(1, 1, 1, 0.9)
                    Texto { x: 14; y: 11; text: g.titulo; font.weight: Font.DemiBold }
                    Texto { anchors.right: parent.right; anchors.rightMargin: 14; y: 11; text: g.detalle; color: v.tx2; font.features: { "tnum": 1 }
                        width: Math.min(implicitWidth, 150); elide: Text.ElideRight }
                    BarraViva { x: 14; y: 38; width: parent.width - 28; height: 8; valor: g.porcentaje > 0 ? g.porcentaje / 100 : -1 }
                }
            }
            // todavía no hay ninguna
            Column {
                anchors.centerIn: parent; spacing: 10; visible: !v.actual && !v.creando
                Image { source: dirApp + "aurora-imagenes.svg"; sourceSize: Qt.size(192, 192); width: 96; height: 96; anchors.horizontalCenter: parent.horizontalCenter }
                Texto { text: "Tu primera imagen saldrá aquí"; font.pixelSize: 16; font.weight: Font.DemiBold; anchors.horizontalCenter: parent.horizontalCenter }
                Texto { text: "Escribe a la izquierda qué quieres ver y pulsa «Crear imagen»."; color: v.tx2; anchors.horizontalCenter: parent.horizontalCenter }
            }
        }

        Column {
            id: abajo
            anchors.bottom: parent.bottom; anchors.bottomMargin: 20; x: 26; width: parent.width - 52; spacing: 12
            Texto {
                visible: v.actual !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; color: v.tx2; font.pixelSize: 12
                opacity: v.creando ? 0 : 1
                text: [v.ficha.pedido, v.ficha.medidas].filter(x => x).join(" · ")
            }
            Row {
                id: botones
                readonly property bool estrecho: abajo.width < 710
                readonly property bool muyEstrecho: abajo.width < 580
                visible: v.actual !== ""; anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                opacity: v.creando ? 0.35 : 1; enabled: !v.creando
                Chip { texto: "Guardar copia"; soloIcono: botones.muyEstrecho; icono: "guardar"; onPulsado: dialogo.open() }
                Chip { texto: "Animar"; icono: "animar"; visible: !v.actualVideo && v.puedeVideo; onPulsado: v.animar(v.actual) }
                Chip { texto: "Copiar"; soloIcono: botones.estrecho; icono: "copiar"; onPulsado: g.copiar(v.actual) }
                Chip { texto: "Poner de fondo"; icono: "fondo"; visible: !v.actualVideo; onPulsado: g.fondo(v.actual) }
                Chip { texto: "Otra versión"; icono: "otra"; visible: !!v.ficha.pedido && g.instalado
                    onPulsado: { v.formato = v.ficha.formato || v.formato; g.otra(v.actual) } }
                Chip { texto: "Carpeta"; soloIcono: botones.estrecho; icono: "carpeta"; onPulsado: g.carpeta(v.actual) }
            }
            Etiqueta { text: "Recientes"; visible: g.lista.length > 0 }
            ListView {
                id: tira
                width: parent.width; height: 78; visible: g.lista.length > 0
                orientation: ListView.Horizontal; spacing: 10; model: recientes; clip: false; boundsBehavior: Flickable.StopAtBounds
                activeFocusOnTab: true
                Keys.onDeletePressed: if (v.actual && !v.creando) g.eliminar(v.actual)
                remove: Transition { NumberAnimation { properties: "opacity,scale"; to: 0; duration: Estilo.normal; easing.type: Estilo.curva } }
                displaced: Transition { NumberAnimation { property: "x"; duration: Estilo.lenta; easing.type: Estilo.curva }
                    NumberAnimation { properties: "opacity,scale"; to: 1; duration: Estilo.normal } }
                add: Transition { NumberAnimation { properties: "opacity,scale"; from: 0; to: 1; duration: Estilo.lenta; easing.type: Estilo.curva } }
                delegate: Item {
                    id: mini
                    required property string ruta
                    width: 78; height: 78
                    readonly property bool sel: ruta === v.actual && !v.creando
                    readonly property bool conMenu: menu.abierto && menu.ruta === ruta
                    Rectangle { anchors.fill: parent; anchors.margins: -3.5; radius: 14; color: "transparent"; border.width: 2; border.color: v.ac; opacity: mini.sel ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Estilo.normal } } }
                    Rectangle { anchors.fill: parent; radius: 11; color: v.pista }
                    Foto { anchors.fill: parent; radio: 11; altoMax: 200; modo: Image.PreserveAspectCrop; source: g.miniatura(mini.ruta) }
                    Rectangle { visible: g.esVideo(mini.ruta); anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 5
                        width: durV.implicitWidth + 10; height: 17; radius: 6; color: Qt.rgba(0, 0, 0, 0.55)
                        Texto { id: durV; anchors.centerIn: parent; color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold
                            text: visible ? "0:0" + (g.ficha(mini.ruta).duracion || 3) : "" } }
                    HoverHandler { id: sobreMini; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { v.actual = mini.ruta; tira.forceActiveFocus() } }
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: menu.abrir(mini.ruta, mini) }
                    // papelera al pasar el ratón
                    Rectangle {
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 5
                        width: 24; height: 24; radius: 12
                        color: zonaPap.containsMouse ? Estilo.rojo : Qt.rgba(0.07, 0.06, 0.13, 0.66)
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
                        opacity: sobreMini.hovered || mini.conMenu ? 1 : 0; visible: opacity > 0
                        scale: zonaPap.pressed ? 0.9 : 1
                        Behavior on opacity { NumberAnimation { duration: Estilo.rapida } }
                        Behavior on color { ColorAnimation { duration: Estilo.rapida } }
                        Behavior on scale { NumberAnimation { duration: Estilo.rapida; easing.type: Estilo.curva } }
                        Accessible.role: Accessible.Button; Accessible.name: "Eliminar"
                        Ico { anchors.centerIn: parent; que: "papelera"; lado: 13; tinta: "white" }
                        MouseArea { id: zonaPap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: g.eliminar(mini.ruta) }
                    }
                }
                WheelHandler { onWheel: (e) => tira.contentX = Math.max(0, Math.min(Math.max(0, tira.contentWidth - tira.width), tira.contentX - (e.angleDelta.y || e.angleDelta.x))) }
            }
        }
    }

    FileDialog {
        id: dialogo
        title: "Guardar copia"; fileMode: FileDialog.SaveFile; defaultSuffix: v.actualVideo ? "mp4" : "png"
        nameFilters: v.actualVideo ? ["MP4 (*.mp4)"] : ["PNG (*.png)", "JPG (*.jpg)", "WebP (*.webp)"]
        onAccepted: g.guardar(v.actual, selectedFile)
    }

    FileDialog {
        id: elegir
        title: "Elegir la imagen de la que parte el vídeo"
        nameFilters: ["Imágenes (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: v.desde = g.ruta(selectedFile)
    }

    // ================================================================ clic derecho en una reciente
    MouseArea { anchors.fill: parent; z: 7; visible: menu.abierto; acceptedButtons: Qt.AllButtons; onPressed: menu.abierto = false; onWheel: menu.abierto = false }
    Shortcut { sequence: "Escape"; enabled: menu.abierto && !v.creando; onActivated: menu.abierto = false }
    Item {
        id: menu
        property string ruta
        property bool abierto: false
        readonly property bool video: g.esVideo(ruta)
        function abrir(r, mini) {
            ruta = r
            const p = mini.mapToItem(v.contentItem, 0, 0)
            x = Math.max(lado.width + 8, Math.min(p.x, v.width - width - 12)); y = p.y - height - 10
            abierto = true
        }
        z: 8; width: 216; height: opciones.height + 12
        opacity: abierto ? 1 : 0; visible: opacity > 0; scale: abierto ? 1 : 0.96; transformOrigin: Item.BottomLeft
        Behavior on opacity { NumberAnimation { duration: Estilo.rapida } }
        Behavior on scale { NumberAnimation { duration: Estilo.normal; easing.type: Estilo.curva } }
        Rectangle { id: fondoMenu; anchors.fill: parent; radius: 14; color: v.o ? "#2d2a44" : "#ffffff"; visible: false }
        MultiEffect { anchors.fill: parent; source: fondoMenu; shadowEnabled: true; shadowColor: Estilo.sombra; shadowBlur: 1; blurMax: 32; shadowVerticalOffset: 8 }
        Rectangle { anchors.fill: parent; radius: 14; color: "transparent"; border.width: 1; border.color: Estilo.borde }
        component Opcion: Rectangle {
            id: op
            property string texto
            property string icono
            property bool peligro: false
            signal pulsado()
            width: parent.width; height: 32; radius: 9
            color: !zonaOp.containsMouse ? "transparent" : peligro ? Estilo.rojo : v.pista
            readonly property color tinta: !peligro ? v.tx : zonaOp.containsMouse ? "white" : v.o ? "#ff6b62" : "#d92d20"
            Accessible.role: Accessible.MenuItem; Accessible.name: texto
            Ico { x: 10; anchors.verticalCenter: parent.verticalCenter; que: op.icono; tinta: op.tinta }
            Texto { x: 35; anchors.verticalCenter: parent.verticalCenter; text: op.texto; color: op.tinta }
            MouseArea { id: zonaOp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { menu.abierto = false; op.pulsado() } }
        }
        Column {
            id: opciones
            x: 6; y: 6; width: parent.width - 12
            Opcion { texto: "Animar"; icono: "animar"; visible: !menu.video && v.puedeVideo && !v.creando; onPulsado: v.animar(menu.ruta) }
            Opcion { texto: "Copiar"; icono: "copiar"; onPulsado: g.copiar(menu.ruta) }
            Opcion { texto: "Mostrar en la carpeta"; icono: "carpeta"; onPulsado: g.carpeta(menu.ruta) }
            Item { width: parent.width; height: 11; Rectangle { x: 10; width: parent.width - 20; y: 5; height: 1; color: v.pistaS } }
            Opcion { texto: "Eliminar"; icono: "papelera"; peligro: true; onPulsado: g.eliminar(menu.ruta) }
        }
    }

    Rectangle {
        id: tostada
        property bool deshacer: false          // tras eliminar: se queda más rato y deja volver atrás
        function decir(t, conDeshacer) { txTost.text = t; deshacer = !!conDeshacer; opacity = 1; quitar.interval = deshacer ? 7000 : 1900; quitar.restart() }
        anchors.horizontalCenter: der.horizontalCenter; y: 18; z: 9
        width: filaTost.implicitWidth + 30; height: 34; radius: 17; color: v.o ? "#3a3753" : "#26243a"
        opacity: 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Estilo.normal } }
        Row { id: filaTost; anchors.centerIn: parent; spacing: 14
            Texto { id: txTost; color: "white"; font.weight: Font.DemiBold }
            Texto { visible: tostada.deshacer; text: "Deshacer"; color: "#b9a6ff"; font.weight: Font.DemiBold
                Accessible.role: Accessible.Button; Accessible.name: text
                MouseArea { anchors.fill: parent; anchors.margins: -9; cursorShape: Qt.PointingHandCursor
                    onClicked: { tostada.opacity = 0; g.deshacerEliminar() } } } }
        Timer { id: quitar; onTriggered: tostada.opacity = 0 }
    }
}
