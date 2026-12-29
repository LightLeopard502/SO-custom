import QtQuick
import QtQuick.Effects
import QtQuick.Window
import QtQuick.Layouts

// Ventanita de cristal que sale del dock al pulsar un widget (maqueta 3). Cristal esmerilado
// «de verdad»: el fondo de pantalla de ahora ya desenfocado, recortado con la forma de la ventana
// (KWin no desenfoca detrás de estas ventanas sin fondo). Con piquito hacia el widget.
// Medido en el vídeo: sale de golpe al 98 % y se asienta desde abajo en 0,12 s.
Item {
    id: v
    default property alias contenido: interior.data
    property bool oscuro: false
    property url fondo: ""
    property real picoX: width / 2            // dónde está el widget (para el piquito)
    property bool conPico: true
    property real radio: 24
    readonly property real alturaPico: conPico ? 8 : 0
    readonly property bool conEfectos: GraphicsInfo.api !== GraphicsInfo.Software
    property real anchoContenido: 300
    property real altoContenido: 200
    implicitWidth: anchoContenido + 12
    implicitHeight: altoContenido + alturaPico + 12      // 6 px de margen para la sombra
    // La ventana de Plasma (PlasmaCore.Dialog) fija a mano el tamaño de esto en cuanto se abre por
    // primera vez, y desde entonces deja de seguir a implicitWidth/Height: la segunda ventanita que se
    // abría salía con el tamaño de la primera (cortada, o pequeña y flotando lejos del dock).
    // Con mínimo = máximo = el tamaño de ahora, Plasma ajusta la ventana a cada contenido.
    Layout.minimumWidth: implicitWidth
    Layout.maximumWidth: implicitWidth
    Layout.preferredWidth: implicitWidth
    Layout.minimumHeight: implicitHeight
    Layout.maximumHeight: implicitHeight
    Layout.preferredHeight: implicitHeight
    function ajustar() { width = implicitWidth; height = implicitHeight }
    onImplicitWidthChanged: ajustar()
    onImplicitHeightChanged: ajustar()

    // animación de entrada (la llama main.qml al abrir)
    function aparecer() { cuerpo.scale = 0.98; entrada.restart() }
    NumberAnimation { id: entrada; target: cuerpo; property: "scale"; from: 0.98; to: 1; duration: 120
        easing.type: Easing.BezierSpline; easing.bezierCurve: [0.15, 0.5, 0.6, 1, 1, 1] }

    property point origen: Qt.point(0, 0)
    function recolocar() {
        if (!v.Window.window) return
        const g = cuerpo.mapToGlobal(0, 0)
        origen = Qt.point(Screen.virtualX - g.x, Screen.virtualY - g.y)
    }
    onVisibleChanged: if (visible) Qt.callLater(recolocar)
    Timer { interval: 400; repeat: true; running: v.visible; onTriggered: v.recolocar() }

    Item {
        id: cuerpo
        x: 6; y: 6
        width: v.anchoContenido; height: v.altoContenido + v.alturaPico
        transformOrigin: Item.Bottom

        // sombra
        Rectangle { x: 3; y: 6; width: parent.width - 6; height: v.altoContenido - 4; radius: v.radio
            color: Qt.rgba(0, 0, 0, v.oscuro ? 0.30 : 0.12) }

        Nivel { id: nivel }
        readonly property real pico: Math.max(v.radio, Math.min(width - v.radio, v.picoX - 6))
        HoverHandler { id: encima }
        VidrioLiquido {
            id: vidrio
            anchors.fill: parent
            fondo: v.fondo; oscuro: v.oscuro; radio: v.radio; altoCaja: v.altoContenido
            pico: v.conPico ? cuerpo.pico : -1
            origen: Qt.point(-v.origen.x, -v.origen.y)
            // algo más tapado que el dock: aquí se lee texto
            velo: v.oscuro ? Qt.rgba(0.10, 0.09, 0.17, nivel.opacidad(0.58, 0.30, 0.96)) : Qt.rgba(0.96, 0.955, 0.99, nivel.opacidad(0.58, 0.30, 0.96))
                raton: encima.point.position
            luz: encima.hovered ? 0.7 : 0
            Behavior on luz { NumberAnimation { duration: 180; easing.type: Easing.InOutQuad } }
        }
        // sin gráfica 3D: tarjeta lisa con su piquito
        Item {
            anchors.fill: parent; visible: !vidrio.visible
            readonly property color tono: v.oscuro ? Qt.rgba(0.13, 0.12, 0.21, 1) : Qt.rgba(0.96, 0.96, 0.99, 1)
            Rectangle { visible: v.conPico; width: 15; height: 15; rotation: 45; color: parent.tono; x: cuerpo.pico - 7.5; y: v.altoContenido - 9 }
            Rectangle { width: parent.width; height: v.altoContenido; radius: v.radio; color: parent.tono
                border.width: 1; border.color: v.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.75) }
        }
        Item {
            id: interior
            width: parent.width; height: v.altoContenido
        }
    }
}
