import QtQuick
import QtQuick.Window
import QtCore
import org.kde.kirigami as Kirigami

// Vidrio líquido de los widgets del escritorio (mismo archivo en todos los widgets de Aurora).
// KWin no desenfoca lo que hay detrás de un widget del escritorio, así que el vidrio se hace aquí con
// el fondo de pantalla de ahora (~/.cache/aurora: lo prepara aurora-fondo una vez para todo el sistema).
// Sin gráfica (máquina virtual sin 3D) no se dibuja y el widget usa el fondo normal del tema.
Item {
    id: c
    default property alias contenido: interior.data
    readonly property url fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo-cristal.png"
    readonly property bool activo: GraphicsInfo.api !== GraphicsInfo.Software && vidrio.lista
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
    Nivel { id: nivel }
    HoverHandler { id: encima }
    VidrioLiquido {
        id: vidrio
        anchors.fill: parent
        fondo: c.fondo; oscuro: c.oscuro; radio: c.radio
        origen: Qt.point(-c.origen.x, -c.origen.y)
        velo: c.oscuro ? Qt.rgba(0.11, 0.10, 0.19, nivel.opacidad(0.44, 0.22, 0.95)) : Qt.rgba(1, 1, 1, nivel.opacidad(0.46, 0.26, 0.95))
        raton: encima.point.position
        luz: encima.hovered ? 0.7 : 0
        Behavior on luz { NumberAnimation { duration: 180; easing.type: Easing.InOutQuad } }
    }
    Item {
        id: interior
        anchors.fill: parent
        anchors.margins: c.activo ? c.relleno : 0
    }
}
