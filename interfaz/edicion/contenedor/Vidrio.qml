import QtQuick
import QtQuick.Effects
import QtQuick.Window
import QtCore

// Cristal de Aurora para el modo edición del escritorio (pastilla de arriba, panel de widgets,
// tarjetas de ajustes). Igual que el de los widgets: el fondo de pantalla de ahora
// (~/.cache/aurora/fondo.jpg, lo mantiene aurora-fondo), desenfocado y recortado con la forma,
// con un velo claro u oscuro encima y un filo de luz. Sin gráfica (máquina virtual sin 3D) se
// queda en un velo casi opaco, que también se lee bien.
Item {
    id: v
    property bool oscuro: false
    property real radio: 24
    property bool denso: true              // más tapado: aquí se lee texto
    property bool sombra: true
    readonly property url fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo.jpg"
    readonly property bool conEfectos: GraphicsInfo.api !== GraphicsInfo.Software

    property point origen: Qt.point(0, 0)
    function recolocar() {
        if (!v.Window.window) return
        const g = v.mapToGlobal(0, 0)
        const p = Qt.point(Screen.virtualX - g.x, Screen.virtualY - g.y)
        if (p.x !== origen.x || p.y !== origen.y) origen = p
    }
    onVisibleChanged: if (visible) Qt.callLater(recolocar)
    onWidthChanged: Qt.callLater(recolocar)
    onHeightChanged: Qt.callLater(recolocar)
    Component.onCompleted: Qt.callLater(recolocar)
    Timer { interval: 500; repeat: true; running: v.visible; onTriggered: v.recolocar() }

    // sombra suave
    Rectangle {
        visible: v.sombra
        x: 2; y: 8; width: v.width - 4; height: v.height - 4
        radius: v.radio; antialiasing: true
        color: Qt.rgba(0, 0, 0, v.oscuro ? 0.30 : 0.10)
        layer.enabled: v.conEfectos && v.sombra
        layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 24 }
    }
    Item {
        id: mascara
        visible: false; layer.enabled: true
        width: v.width; height: v.height
        Rectangle { anchors.fill: parent; radius: v.radio; color: "black"; antialiasing: true }
    }
    Item {
        id: vidrio
        anchors.fill: parent
        visible: v.conEfectos && imgFondo.status === Image.Ready
        clip: true
        layer.enabled: visible
        layer.effect: MultiEffect { maskEnabled: true; maskSource: mascara; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
        Image {
            id: imgFondo
            source: v.fondo
            cache: false; asynchronous: true
            sourceSize.width: 1280
            fillMode: Image.PreserveAspectCrop
            // un margen por fuera de la pantalla: el desenfoque no deja ver el borde de la imagen
            width: Screen.width + 128; height: Screen.height + 128
            x: v.origen.x - 64; y: v.origen.y - 64
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 48; saturation: 0.5; brightness: 0.02 }
        }
    }
    // velo y borde de luz
    Rectangle {
        anchors.fill: parent
        radius: v.radio; antialiasing: true
        color: vidrio.visible
               ? (v.oscuro ? Qt.rgba(0.09, 0.08, 0.17, v.denso ? 0.64 : 0.48) : Qt.rgba(1, 1, 1, v.denso ? 0.56 : 0.30))
               : (v.oscuro ? Qt.rgba(0.12, 0.11, 0.20, 0.96) : Qt.rgba(0.96, 0.96, 0.99, 0.97))
        border.width: 1
        border.color: v.oscuro ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.75)
    }
    Rectangle {
        x: v.radio * 0.6; y: 1; width: v.width - v.radio * 1.2; height: 1
        gradient: Gradient { orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
            GradientStop { position: 0.2; color: Qt.rgba(1, 1, 1, v.oscuro ? 0.30 : 0.85) }
            GradientStop { position: 0.8; color: Qt.rgba(1, 1, 1, v.oscuro ? 0.30 : 0.85) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } }
    }
}
