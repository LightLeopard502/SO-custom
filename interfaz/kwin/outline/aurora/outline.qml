import QtQuick
import QtQuick.Window
import org.kde.kwin
import org.kde.kirigami as Kirigami

// El hueco donde va a caer una ventana al arrastrarla (a un borde o a la isla): cristal de Aurora.
Window {
    id: v
    property bool listo: false
    readonly property bool animado: Kirigami.Units.longDuration > 1

    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.WindowTransparentForInput
    color: "transparent"
    // ocupa toda la pantalla: así el cristal puede viajar de un hueco a otro sin cortes
    x: Screen.virtualX; y: Screen.virtualY
    width: Screen.width; height: Screen.height
    visible: outline.active
    onSceneGraphError: () => {}

    onVisibleChanged: if (visible) nacer()
    function nacer() {
        listo = false
        const g = outline.geometry
        const s = Workspace.screenAt(Qt.point(g.x + g.width / 2, g.y + g.height / 2)).geometry
        v.x = s.x; v.y = s.y; v.width = s.width; v.height = s.height
        // nace un poco más pequeño y crece hasta su sitio
        hueco.poner(g.x + 40, g.y + 40, g.width - 80, g.height - 80)
        hueco.opacity = 0
        listo = true
        hueco.poner(g.x, g.y, g.width, g.height)
        hueco.opacity = 1
    }
    Connections {
        target: outline
        function onGeometryChanged() { if (v.visible) hueco.poner(outline.geometry.x, outline.geometry.y, outline.geometry.width, outline.geometry.height) }
    }

    component Muelle: SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.2 }
    Vidrio {
        id: hueco
        function poner(gx, gy, gw, gh) { x = gx - v.x; y = gy - v.y; width = gw; height = gh }
        origen: Qt.point(x, y)
        pantalla: Qt.size(v.width, v.height)
        Behavior on x { enabled: v.listo && v.animado; Muelle {} }
        Behavior on y { enabled: v.listo && v.animado; Muelle {} }
        Behavior on width { enabled: v.listo && v.animado; Muelle {} }
        Behavior on height { enabled: v.listo && v.animado; Muelle {} }
        Behavior on opacity { enabled: v.listo && v.animado; NumberAnimation { duration: 120 } }
    }
}
