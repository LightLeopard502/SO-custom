import QtQuick
import QtQuick.Effects
import QtQuick.Window
import QtCore

// Cristal de Aurora para el modo edición del escritorio (pastilla de arriba, panel de widgets,
// tarjetas de ajustes). Igual que el de los widgets: el fondo de pantalla de ahora
// ya desenfocado (~/.cache/aurora/fondo-cristal.png, lo prepara aurora-fondo), recortado con la forma,
// con un velo claro u oscuro encima y un filo de luz. Sin gráfica (máquina virtual sin 3D) se
// queda en un velo casi opaco, que también se lee bien.
Item {
    id: v
    property bool oscuro: false
    property real radio: 24
    property bool denso: true              // más tapado: aquí se lee texto
    property bool sombra: true
    readonly property url fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo-cristal.png"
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
    VidrioLiquido {
        id: vidrio
        anchors.fill: parent
        fondo: v.fondo; oscuro: v.oscuro; radio: v.radio
        origen: Qt.point(-v.origen.x, -v.origen.y)
        velo: v.oscuro ? Qt.rgba(0.10, 0.09, 0.17, v.denso ? 0.60 : 0.44) : Qt.rgba(0.96, 0.955, 0.99, v.denso ? 0.58 : 0.34)
    }
    // sin gráfica 3D: velo casi opaco, borde y filo de luz
    Rectangle {
        visible: !vidrio.visible
        anchors.fill: parent
        radius: v.radio; antialiasing: true
        color: v.oscuro ? Qt.rgba(0.12, 0.11, 0.20, 0.96) : Qt.rgba(0.96, 0.96, 0.99, 0.97)
        border.width: 1
        border.color: v.oscuro ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.75)
    }
    Rectangle {
        visible: !vidrio.visible
        x: v.radio * 0.6; y: 1; width: v.width - v.radio * 1.2; height: 1
        gradient: Gradient { orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
            GradientStop { position: 0.2; color: Qt.rgba(1, 1, 1, v.oscuro ? 0.30 : 0.85) }
            GradientStop { position: 0.8; color: Qt.rgba(1, 1, 1, v.oscuro ? 0.30 : 0.85) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } }
    }
}
