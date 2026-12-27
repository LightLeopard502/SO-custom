import QtQuick
import QtQuick.Effects
import QtCore
import org.kde.kirigami as Kirigami

// Cristal de Aurora para los huecos de las ventanas: el fondo de pantalla de ahora ya desenfocado
// (~/.cache/aurora/fondo-cristal.png, lo prepara aurora-fondo), recortado y con su borde de luz.
Item {
    id: v
    property real radio: 16
    property point origen: Qt.point(0, 0)       // esquina de esta pieza en la pantalla
    property size pantalla: Qt.size(1, 1)
    property bool denso: false
    readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5
    readonly property bool conEfectos: GraphicsInfo.api !== GraphicsInfo.Software

    Item {
        id: dentro
        anchors.fill: parent
        clip: true
        visible: v.conEfectos && fondo.status === Image.Ready
        layer.enabled: visible
        layer.effect: MultiEffect { maskEnabled: true; maskSource: forma; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
        Image {
            id: fondo
            cache: false; asynchronous: true; smooth: true
            fillMode: Image.PreserveAspectCrop
            source: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo-cristal.png"
            x: -v.origen.x; y: -v.origen.y
            width: v.pantalla.width; height: v.pantalla.height
        }
    }
    Item {
        id: forma
        anchors.fill: parent
        visible: false; layer.enabled: true
        Rectangle { anchors.fill: parent; radius: v.radio; antialiasing: true }
    }
    Rectangle {
        anchors.fill: parent
        radius: v.radio; antialiasing: true
        color: !dentro.visible ? (v.oscuro ? Qt.rgba(0.12, 0.11, 0.20, v.denso ? 0.94 : 0.55) : Qt.rgba(0.96, 0.96, 0.99, v.denso ? 0.94 : 0.5))
             : v.oscuro ? Qt.rgba(0.09, 0.08, 0.17, v.denso ? 0.42 : 0.16) : Qt.rgba(1, 1, 1, v.denso ? 0.34 : 0.16)
        border.width: 1.5
        border.color: v.oscuro ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.75)
    }
}
