import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window
import Aurora

// El panel de la vista rápida: sale del icono, enseña el archivo y, al pasar a otro, cambia de
// tamaño con el muelle de Aurora mientras un contenido se funde con el siguiente.
Item {
    id: raiz
    property var ventana
    readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software
    readonly property bool animado: vista.animado
    readonly property color cFondo: vista.oscuro ? "#1C1B2C" : "#FFFFFF"
    readonly property color cCabecera: vista.oscuro ? "#262538" : "#EEECF7"
    readonly property int cabecera: 46

    Binding { target: Estilo; property: "oscuro"; value: vista.oscuro }

    // --- estado
    property bool abierta: false
    property var datos: ({})
    property bool enA: true                 // cuál de los dos contenidos está delante
    property point salida: Qt.point(width / 2, height / 2)

    // --- tamaño que pide cada archivo (sin la cabecera)
    readonly property real maxW: Math.round(width * 0.82)
    readonly property real maxH: Math.round(height * 0.86) - cabecera
    property size medida: Qt.size(640, 420)
    function encajar(w, h, minW, minH) {
        const e = Math.min(1, maxW / w, maxH / h)
        return Qt.size(Math.round(Math.max(minW, w * e)), Math.round(Math.max(minH, h * e)))
    }
    function medir(d) {
        switch (d.tipo) {
        case "pdf": {
            // una página entera a lo alto; las apaisadas, a lo ancho
            const marco = 48, e = Math.min((maxH - marco) / d.alto, (maxW - marco) / d.ancho, 1.7)
            return Qt.size(Math.round(Math.max(420, d.ancho * e + marco)),
                           Math.round(Math.max(260, d.alto * e + marco)))
        }
        case "imagen": {
            const px = Screen.devicePixelRatio
            if (d.vector) {
                const e = Math.min(maxW / d.ancho, maxH / d.alto) * 0.7
                return Qt.size(Math.round(Math.max(420, d.ancho * e)), Math.round(Math.max(260, d.alto * e)))
            }
            return encajar(d.ancho / px, d.alto / px, 420, 260)
        }
        case "video": return encajar(1120, 630, 420, 260)
        case "audio": return Qt.size(440, 190)
        case "markdown": return Qt.size(Math.min(740, maxW), Math.min(maxH, 640))
        case "prosa": return Qt.size(Math.min(720, maxW), Math.min(maxH, Math.max(240, d.lineas * 24 + 72)))
        case "codigo": return Qt.size(Math.min(maxW, Math.max(560, Math.min(980, d.largo * 8 + 110))),
                                      Math.min(maxH, Math.max(200, d.lineas * 21.6 + 44)))
        }
        return Qt.size(440, 236)
    }

    function mostrar(d, primera) {
        const m = medir(d)
        if (primera) {
            const o = vista.origen
            salida = o.x === undefined ? Qt.point(width / 2, height / 2)
                                       : Qt.point(o.x - Screen.virtualX, o.y - Screen.virtualY)
            enA = true
            capaB.sourceComponent = undefined
            panel.conMuelle = false
        }
        datos = d
        medida = m
        const c = primera ? capaA : (enA ? capaB : capaA)
        c.poner(d)
        if (!primera) enA = !enA
        panel.conMuelle = raiz.animado
        if (abierta) actualizarZona.restart()
    }
    Connections {
        target: vista
        function onAbrir(datos) {
            fin.stop()
            ventana.visible = true
            raiz.pendiente = datos
            primera.fotogramas = 0; primera.enabled = true; porSiAcaso.restart()
        }
        function onPasar(datos) {
            if (raiz.pendiente) { raiz.pendiente = datos; return }
            raiz.mostrar(datos, false)
        }
        function onCerrar() {
            raiz.pendiente = null
            primera.enabled = false; porSiAcaso.stop()
            const o = vista.origen
            if (o.x !== undefined) raiz.salida = Qt.point(o.x - Screen.virtualX, o.y - Screen.virtualY)
            raiz.abierta = false
            fin.restart()
        }
    }
    // el movimiento empieza cuando la pantalla ya enseña la ventana (si no, se pierde el principio)
    property var pendiente: null
    function salir() {
        primera.enabled = false; porSiAcaso.stop()
        if (!pendiente) return
        const d = pendiente
        pendiente = null
        mostrar(d, true)
        abierta = true
        actualizarZona.restart()
    }
    Connections {
        id: primera
        property int fotogramas: 0
        target: raiz.ventana
        enabled: false
        function onFrameSwapped() { if (++fotogramas >= 2) raiz.salir(); else raiz.ventana.update() }
    }
    Timer { id: porSiAcaso; interval: 300; onTriggered: raiz.salir() }
    Timer {
        id: fin; interval: raiz.animado ? 260 : 10
        onTriggered: { ventana.visible = false; capaA.sourceComponent = undefined; capaB.sourceComponent = undefined }
    }
    // dónde hace caso al ratón: solo el panel
    Timer {
        id: actualizarZona; interval: 0
        onTriggered: vista.zona(raiz.ventana, (raiz.width - raiz.medida.width) / 2, (raiz.height - raiz.medida.height - raiz.cabecera) / 2,
                                raiz.medida.width, raiz.medida.height + raiz.cabecera)
    }

    // --- el panel
    RectangularShadow {
        anchors.fill: panel
        visible: !raiz.sinGrafica
        radius: 16; blur: 80; spread: 0; offset.y: 26
        color: Qt.rgba(0.03, 0.04, 0.13, vista.oscuro ? 0.62 : 0.42)
        opacity: panel.opacity; scale: panel.scale; transform: viaje
    }
    Translate {
        id: viaje
        x: (raiz.salida.x - raiz.width / 2) * (1 - panel.a)
        y: (raiz.salida.y - raiz.height / 2) * (1 - panel.a)
    }
    Item {
        id: panel
        property bool conMuelle: false
        property real a: raiz.abierta ? 1 : 0
        Behavior on a {
            enabled: raiz.animado
            SpringAnimation { spring: raiz.abierta ? 3.6 : 5.4; damping: raiz.abierta ? 0.41 : 0.6; epsilon: 0.001 }
        }
        anchors.centerIn: parent
        width: raiz.medida.width; height: raiz.medida.height + raiz.cabecera
        Behavior on width { enabled: panel.conMuelle; SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.25 } }
        Behavior on height { enabled: panel.conMuelle; SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.25 } }
        scale: 0.12 + 0.88 * a
        transform: viaje
        opacity: raiz.abierta ? 1 : 0
        Behavior on opacity {
            enabled: raiz.animado
            SequentialAnimation {
                PauseAnimation { duration: raiz.abierta ? 0 : 110 }
                NumberAnimation { duration: raiz.abierta ? 100 : 130; easing.type: Easing.OutCubic }
            }
        }

        Item {
            id: hoja
            anchors.fill: parent
            layer.enabled: !raiz.sinGrafica
            layer.smooth: true
            layer.effect: MultiEffect {
                maskEnabled: true; maskSource: mascara
                maskThresholdMin: 0.5; maskSpreadAtMin: 1
            }
            Rectangle { anchors.fill: parent; color: raiz.cFondo }

            Item {
                y: raiz.cabecera; width: parent.width; height: parent.height - y
                clip: true
                Capa { id: capaA; delante: raiz.enA }
                Capa { id: capaB; delante: !raiz.enA }
            }

            Rectangle {
                width: parent.width; height: raiz.cabecera; color: raiz.cCabecera
                Redondo {
                    id: cerrarBoton
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    onPulsado: vista.quitar()
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    // centrado en el panel, salvo que el nombre sea tan largo que choque con los botones
                    readonly property real libre: abrirBoton.x - 12 - (cerrarBoton.x + cerrarBoton.width + 12)
                    readonly property real centrado: (parent.width - width) / 2
                    width: Math.min(implicitWidth, libre)
                    x: Math.max(cerrarBoton.x + cerrarBoton.width + 12, Math.min(centrado, abrirBoton.x - 12 - width))
                    text: (raiz.datos.nombre || "") + (raiz.datos.cuenta ? "  ·  " + raiz.datos.cuenta : "")
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    color: Estilo.texto; font.family: Estilo.letra; font.pixelSize: 14; font.weight: Font.DemiBold
                }
                Rectangle {
                    id: abrirBoton
                    visible: raiz.datos.tipo !== undefined
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.width - width - 10
                    width: rotulo.implicitWidth + 26; height: 28; radius: 14
                    color: vista.oscuro ? Qt.rgba(1, 1, 1, zonaAbrir.containsMouse ? 0.17 : 0.10)
                                        : Qt.rgba(0.08, 0.07, 0.2, zonaAbrir.containsMouse ? 0.12 : 0.07)
                    Behavior on color { ColorAnimation { duration: Estilo.normal } }
                    scale: zonaAbrir.pressed ? 0.96 : 1
                    Behavior on scale { SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.002 } }
                    Text {
                        id: rotulo
                        anchors.centerIn: parent
                        text: raiz.datos.app ? "Abrir con " + raiz.datos.app : "Abrir"
                        textFormat: Text.PlainText
                        color: Estilo.texto; font.family: Estilo.letra; font.pixelSize: 13; font.weight: Font.Medium
                    }
                    MouseArea { id: zonaAbrir; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: vista.abrirConApp() }
                }
            }
        }
        Item {
            id: mascara
            anchors.fill: parent; visible: false; layer.enabled: !raiz.sinGrafica
            Rectangle { anchors.fill: parent; radius: 16; antialiasing: true }
        }
        Rectangle {     // canto fino
            anchors.fill: parent; radius: 16; color: "transparent"
            border.color: vista.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)
        }
    }

    component Redondo: Rectangle {
        id: red
        signal pulsado()
        width: 28; height: 28; radius: 14
        color: zonaRed.containsMouse ? (vista.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0.08, 0.07, 0.2, 0.09)) : "transparent"
        Behavior on color { ColorAnimation { duration: Estilo.normal } }
        Shape {
            anchors.centerIn: parent; width: 10; height: 10
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Estilo.texto; strokeWidth: 1.7; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathSvg { path: "M0.5 0.5 L9.5 9.5 M9.5 0.5 L0.5 9.5" }
            }
        }
        MouseArea { id: zonaRed; anchors.fill: parent; hoverEnabled: true; onClicked: red.pulsado() }
    }

    // Uno de los dos contenidos que se turnan
    component Capa: Loader {
        id: capa
        property bool delante: false
        property var d: ({})
        // cada uno conserva SU tamaño mientras el panel cambia: así no se estira al fundirse
        property size tam: Qt.size(100, 100)
        function poner(datos) {
            sourceComponent = undefined
            d = datos
            tam = Qt.binding(() => capa.delante ? raiz.medida : capa.tamViejo)
            tamViejo = raiz.medida
            sourceComponent = ({ "pdf": cPdf, "imagen": cImagen, "video": cMedia, "audio": cMedia,
                                 "markdown": cMarkdown, "codigo": cTexto, "prosa": cTexto })[datos.tipo] || cFicha
        }
        property size tamViejo: Qt.size(100, 100)
        onDelanteChanged: if (!delante && raiz.animado) vaciar.restart(); else if (!delante) sourceComponent = undefined; else vaciar.stop()
        Timer { id: vaciar; interval: 240; onTriggered: if (!capa.delante) capa.sourceComponent = undefined }
        width: tam.width; height: tam.height
        anchors.centerIn: parent
        opacity: delante ? 1 : 0
        z: delante ? 1 : 0
        Behavior on opacity { enabled: raiz.animado; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Component { id: cPdf; VistaPdf { d: capa.d } }
        Component { id: cImagen; VistaImagen { d: capa.d } }
        Component {
            id: cMedia
            VistaMedia {
                d: capa.d; delante: capa.delante && raiz.abierta
                onProporcion: (w, h) => { if (capa.delante) { raiz.medida = raiz.encajar(Math.max(w, 960), Math.max(w, 960) * h / w, 420, 260); actualizarZona.restart() } }
            }
        }
        Component { id: cMarkdown; VistaMarkdown { d: capa.d } }
        Component { id: cTexto; VistaTexto { d: capa.d } }
        Component { id: cFicha; VistaFicha { d: capa.d } }
    }
}
