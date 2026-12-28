import QtQuick
import QtQuick.Effects
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell 1.0 as LayerShell
import org.kde.taskmanager as TaskManager
import org.kde.pipewire as PipeWire

// Vistas previas del dock: al parar el ratón en una app abierta sale una tarjeta de cristal con sus
// ventanas. Al pasar a otra app la tarjeta no se cierra: viaja hasta su icono y cambia de tamaño y de
// contenido. Un clic trae esa ventana; la × la cierra.
// La ventana ocupa el ancho del dock y no se mueve; lo que viaja es la tarjeta de dentro (así va fluida).
Window {
    id: p
    property bool oscuro: false
    property url fondo: ""
    property var modelo                         // TasksModel
    property Item dock: null
    property Component icono: null
    property int margenIzq: 0                    // dónde está el dock en la pantalla
    property int margenAbajo: 0
    property string nombrePantalla: ""
    signal elegida(var indice)
    signal cerrada(var indice)

    readonly property bool animado: Kirigami.Units.longDuration > 1
    readonly property int alto: 180
    readonly property int altoMini: 132
    readonly property int margen: 12
    readonly property int aire: 26              // sitio para la sombra
    readonly property color cTexto: oscuro ? "#F2F2FA" : "#16152B"
    property bool dentro: false                 // a la vista
    readonly property bool encima: sobre.hovered
    property int app: -1                        // qué icono enseña
    property real centro: width / 2             // dónde está ese icono

    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    title: "Vistas previas"
    visible: false
    width: dock ? Math.max(1, Math.round(dock.width)) : 1
    height: alto + aire * 2
    LayerShell.Window.scope: "aurora-previas"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false
    LayerShell.Window.margins.left: margenIzq
    LayerShell.Window.margins.bottom: margenAbajo
    screen: Qt.application.screens.find((s) => s.name === nombrePantalla) || Qt.application.screens[0]

    // ventanas de la app: [{ wid, titulo, minimizada, forma, fuente, indice }]
    function medir(lista) {
        const hueco = 12, sitio = width - aire * 2 - margen * 2 - hueco * (lista.length - 1)
        let total = 0
        for (const v of lista) { v.ancho = Math.round(Math.max(92, Math.min(236, altoMini * v.forma))); total += v.ancho }
        const k = Math.min(1, sitio / total)
        let x = margen
        for (const v of lista) { v.ancho = Math.floor(v.ancho * k); v.x = x; x += v.ancho + hueco }
        return x - hueco + margen
    }
    function ensenar(i, lista, centroIcono) {
        if (!lista.length) { quitar(); return }
        const ancho = medir(lista), estaba = dentro
        const hacia = centroIcono >= centro ? 1 : -1
        const misma = estaba && i === app
        apagar.stop()
        app = i
        centro = centroIcono
        const x = Math.max(aire, Math.min(width - aire - ancho, centroIcono - ancho / 2))
        // el contenido nuevo entra por el lado hacia el que viaja; el de antes se va por el otro
        const nueva = pagA.activa ? pagB : pagA, vieja = pagA.activa ? pagA : pagB
        if (misma) { vieja.lista = lista }
        else {
            if (estaba) vieja.salir(-26 * hacia); else { vieja.activa = false; vieja.lista = [] }
            nueva.lista = lista
            nueva.entrar(estaba ? 22 * hacia : 0)
        }
        if (estaba && animado) { mx.to = x; mx.restart(); mw.to = ancho; mw.restart() }
        else { mx.stop(); mw.stop(); tarjeta.x = x; tarjeta.width = ancho }
        if (!estaba) {
            visible = true
            dentro = true
        }
    }
    function quitar() {
        if (!dentro) return
        dentro = false
        app = -1
        apagar.restart()
    }
    // la ventana se suelta (y deja de pedir imágenes) cuando ha terminado de irse
    Timer { id: apagar; interval: p.animado ? 130 : 10; onTriggered: { p.visible = false; pagA.vaciar(); pagB.vaciar() } }

    MouseArea { anchors.fill: parent; onPressed: p.quitar() }     // fuera de la tarjeta

    Item {
        id: tarjeta
        y: p.aire
        width: 200; height: p.alto
        opacity: p.dentro ? 1 : 0
        scale: p.dentro ? 1 : apagar.running ? 0.97 : 0.94
        transformOrigin: Item.Bottom
        Behavior on opacity { enabled: p.animado; NumberAnimation { duration: p.dentro ? 100 : 120; easing.type: Easing.OutQuad } }
        Behavior on scale { enabled: p.animado; SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.0005 } }
        SpringAnimation { id: mx; target: tarjeta; property: "x"; spring: 3.6; damping: 0.41; epsilon: 0.1 }
        SpringAnimation { id: mw; target: tarjeta; property: "width"; spring: 3.6; damping: 0.41; epsilon: 0.1 }
        HoverHandler { id: sobre }

        RectangularShadow {
            anchors.fill: parent; radius: 20; blur: 20; offset.y: 6        // cabe en «aire»: no se corta
            color: Qt.rgba(0.03, 0.04, 0.13, p.oscuro ? 0.42 : 0.26)
        }
        Item {
            id: dentroT
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: forma; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
            FondoCristal {
                id: imgFondo
                source: p.fondo
                visible: lista
                width: Screen.width; height: Screen.height
                x: -p.margenIzq - tarjeta.x
                y: p.height + p.margenAbajo - Screen.height - tarjeta.y
            }
            Rectangle {
                anchors.fill: parent
                color: imgFondo.visible ? (p.oscuro ? Qt.rgba(0.09, 0.08, 0.16, 0.42) : Qt.rgba(1, 1, 1, 0.36))
                                        : (p.oscuro ? Qt.rgba(0.13, 0.12, 0.21, 0.96) : Qt.rgba(0.96, 0.96, 0.99, 0.97))
            }
            Hoja { id: pagA }
            Hoja { id: pagB }
        }
        Item {
            id: forma
            anchors.fill: parent; visible: false; layer.enabled: true
            Rectangle { anchors.fill: parent; radius: 20; antialiasing: true }
        }
        Rectangle {
            anchors.fill: parent; radius: 20; color: "transparent"; antialiasing: true
            border.width: 1; border.color: p.oscuro ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.80)
        }
    }

    // las ventanas de una app
    component Hoja: Item {
        id: hoja
        property var lista: []
        property bool activa: false
        property real corre: 0
        width: parent.width; height: parent.height
        opacity: 0
        visible: opacity > 0
        transform: Translate { x: hoja.corre }
        function entrar(desde) {
            irse.stop(); activa = true
            if (!p.animado || desde === 0) { llegar.stop(); opacity = 1; corre = 0; return }
            opacity = 0; corre = desde
            llegar.restart()
        }
        function salir(hacia) {
            llegar.stop(); activa = false
            if (!p.animado) { opacity = 0; lista = []; return }
            seVa.to = hacia
            irse.restart()
        }
        function vaciar() { irse.stop(); llegar.stop(); activa = false; opacity = 0; lista = [] }
        ParallelAnimation {
            id: llegar
            SequentialAnimation {
                PauseAnimation { duration: 50 }
                NumberAnimation { target: hoja; property: "opacity"; to: 1; duration: 160; easing.type: Easing.OutQuad }
            }
            SpringAnimation { target: hoja; property: "corre"; to: 0; spring: 3.6; damping: 0.41; epsilon: 0.1 }
        }
        SequentialAnimation {
            id: irse
            ParallelAnimation {
                NumberAnimation { target: hoja; property: "opacity"; to: 0; duration: 140; easing.type: Easing.OutQuad }
                NumberAnimation { id: seVa; target: hoja; property: "corre"; duration: 200; easing.type: Easing.OutCubic }
            }
            ScriptAction { script: hoja.lista = [] }
        }
        Repeater {
            model: hoja.lista
            delegate: Item {
                id: una
                required property var modelData
                x: modelData.x; y: p.margen
                width: modelData.ancho; height: p.alto - p.margen
                Item {
                    id: mini
                    width: parent.width; height: p.altoMini
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: recorte; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                    Rectangle { anchors.fill: parent; color: p.oscuro ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.34) }
                    // minimizada, o mientras llega la imagen (o si la gráfica no la da): el icono de la app
                    Loader {
                        anchors.centerIn: parent
                        width: 56; height: 56
                        property var fuente: una.modelData.fuente
                        sourceComponent: p.icono
                        opacity: imagen.lista ? 0 : 1
                    }
                    TaskManager.ScreencastingRequest {
                        id: pedido
                        uuid: una.modelData.minimizada ? "" : una.modelData.wid
                    }
                    // llena la miniatura (si la ventana es más ancha o más alta, se ve la parte de arriba). Se pinta
                    // a su tamaño y se reduce con mipmaps: el texto pequeño no se rompe
                    Item {
                        readonly property real k: Math.max(parent.width / width, parent.height / height)
                        width: imagen.lista && imagen.streamSize.width > 0 ? imagen.streamSize.width : 400
                        height: imagen.lista && imagen.streamSize.height > 0 ? imagen.streamSize.height : 250
                        x: (parent.width - width * k) / 2
                        scale: k; transformOrigin: Item.TopLeft
                        opacity: imagen.lista ? 1 : 0
                        Behavior on opacity { enabled: p.animado; NumberAnimation { duration: 90 } }
                        layer.enabled: imagen.lista; layer.smooth: true; layer.mipmap: true
                        PipeWire.PipeWireSourceItem {
                            id: imagen
                            readonly property bool lista: nodeId > 0 && ready
                            anchors.fill: parent
                            // la imagen llega por memoria normal: con NVIDIA, compartir la de la gráfica da
                            // previas en negro (error 513100 de KDE)
                            allowDmaBuf: false
                            nodeId: pedido.nodeId
                        }
                    }
                    Rectangle { anchors.fill: parent; color: "white"; opacity: pulsa.pressed ? 0 : raton.hovered ? 0.10 : 0
                        Behavior on opacity { NumberAnimation { duration: 90 } } }
                }
                Item {
                    id: recorte
                    anchors.fill: mini; visible: false; layer.enabled: true
                    Rectangle { anchors.fill: parent; radius: 10; antialiasing: true }
                }
                Rectangle { anchors.fill: mini; radius: 10; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.14) }
                Text {
                    x: 2; y: p.altoMini + 9
                    width: parent.width - 4
                    text: una.modelData.titulo; textFormat: Text.PlainText; elide: Text.ElideRight
                    color: p.cTexto
                    font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
                }
                HoverHandler { id: raton }
                TapHandler { id: pulsa; gesturePolicy: TapHandler.WithinBounds
                    onTapped: { const i = una.modelData.indice; p.quitar(); p.elegida(i) } }
                // cerrar esa ventana
                Rectangle {
                    x: mini.width - 26; y: 6
                    width: 20; height: 20; radius: 10; antialiasing: true
                    color: equis.containsMouse ? Qt.rgba(0, 0, 0, 0.78) : Qt.rgba(0, 0, 0, 0.55)
                    opacity: raton.hovered ? 1 : 0
                    scale: equis.pressed ? 0.88 : 1
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                    Repeater {
                        model: [45, -45]
                        Rectangle { required property int modelData; anchors.centerIn: parent; width: 9; height: 1.6; radius: 0.8; rotation: modelData; color: "white"; antialiasing: true }
                    }
                    MouseArea { id: equis; anchors.fill: parent; hoverEnabled: true; onClicked: p.cerrada(una.modelData.indice) }
                }
            }
        }
    }
}
