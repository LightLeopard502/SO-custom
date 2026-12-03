import QtQuick
import QtQuick.Effects
import QtQuick.Window
import QtCore
import org.kde.kirigami as Kirigami

// Cristal esmerilado de los widgets del escritorio (mismo archivo en todos los widgets de Aurora).
// KWin no desenfoca lo que hay detrás de un widget del escritorio, así que el «cristal» se hace aquí:
// el fondo de pantalla de ahora (~/.cache/aurora/fondo.jpg, lo mantiene aurora-fondo), desenfocado,
// recortado con la forma del widget y con un velo claro u oscuro encima.
// Sin gráfica (máquina virtual sin 3D) no se dibuja y el widget usa el fondo normal del tema.
Item {
    id: c
    default property alias contenido: interior.data
    readonly property url fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo.jpg"
    readonly property bool activo: GraphicsInfo.api !== GraphicsInfo.Software && imgFondo.status === Image.Ready
    readonly property real relleno: 14       // igual que el margen del fondo del tema: el widget no cambia de tamaño
    readonly property real radio: 22
    readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5

    // posición en la pantalla (cambia al mover el widget en «Editar widgets»)
    property point origen: Qt.point(0, 0)
    function recolocar() {
        if (!c.Window.window) return
        const g = c.mapToGlobal(0, 0)
        const p = Qt.point(Screen.virtualX - g.x, Screen.virtualY - g.y)
        if (p.x !== origen.x || p.y !== origen.y) origen = p
    }
    onWidthChanged: recolocar()
    onHeightChanged: recolocar()
    Component.onCompleted: recolocar()
    Timer { interval: 1500; repeat: true; running: c.visible; onTriggered: c.recolocar() }

    // sombra suave
    Rectangle {
        visible: c.activo
        x: 3; y: 5; width: c.width - 6; height: c.height
        radius: c.radio; color: Qt.rgba(0, 0, 0, c.oscuro ? 0.28 : 0.10)
    }
    Item {
        id: vidrio
        visible: c.activo
        anchors.fill: parent
        clip: true
        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true; maskSource: mascara
            maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
        }
        Image {
            id: imgFondo
            source: c.fondo
            cache: false; asynchronous: true
            sourceSize.width: 1280
            fillMode: Image.PreserveAspectCrop
            width: Screen.width; height: Screen.height
            x: c.origen.x; y: c.origen.y
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64; saturation: 0.35 }
        }
        // el fondo cambia poco a poco durante el día (aurora-fondo, cada 10 min)
        Timer {
            interval: 600000; repeat: true; running: true
            onTriggered: { imgFondo.source = ""; imgFondo.source = c.fondo }
        }
    }
    Item {
        id: mascara
        visible: false; layer.enabled: true
        width: c.width; height: c.height
        Rectangle { anchors.fill: parent; radius: c.radio; color: "black" }
    }
    // velo y borde fino de luz
    Rectangle {
        visible: c.activo
        anchors.fill: parent
        radius: c.radio
        color: c.oscuro ? Qt.rgba(0.11, 0.10, 0.19, 0.46) : Qt.rgba(1, 1, 1, 0.50)
        border.width: 1
        border.color: c.oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.75)
    }
    Item {
        id: interior
        anchors.fill: parent
        anchors.margins: c.activo ? c.relleno : 0
    }
}
