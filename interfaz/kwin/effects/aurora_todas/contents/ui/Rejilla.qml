import QtQuick
import QtQuick.Effects
import QtCore
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

// Lo que se ve en cada pantalla mientras están todas las ventanas a la vista.
Item {
    id: r
    property var efecto
    readonly property var pantalla: KWin.SceneView.screen
    readonly property var marco: pantalla ? pantalla.geometry : Qt.rect(0, 0, 1, 1)
    readonly property bool animado: Kirigami.Units.longDuration > 1
    readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5
    readonly property bool dentro: efecto.dentro && listo
    property bool listo: false           // primero un fotograma con todo en su sitio; luego, el viaje
    property var fijas: []               // la barra, el dock y la isla
    property var ventanas: []            // de abajo arriba, como están
    property var sitios: ({})            // id -> rectángulo en la rejilla
    property int bajoTecla: -1
    focus: true

    Component.onCompleted: { repasar(); Qt.callLater(() => { listo = true }) }
    Connections { target: KWin.Workspace; function onWindowRemoved() { r.repasar() } }
    function repasar() {
        const f = [], v = []
        for (const w of KWin.Workspace.stackingOrder) {
            if (!w || w.deleted || w.output !== pantalla) continue
            if (efecto.sirve(w)) v.push(w)
            else if (!w.desktopWindow && !w.moveable && !w.hidden && !w.minimized && w.width >= 8 && w.height >= 8
                     && !w.popupWindow && !w.fullScreen) f.push(w)
        }
        fijas = f; ventanas = v
        sitios = repartir(v)
    }

    // Reparto en filas: se prueban todos los números de filas y gana el que enseña las ventanas más grandes.
    // Cada ventana queda cerca de donde estaba: por filas según su altura y, dentro, de izquierda a derecha.
    function repartir(lista) {
        const izq = 64, arr = 72, ancho = marco.width - 128, alto = marco.height - 72 - 112, hueco = 44
        if (!lista.length) return ({})
        let mejor = null
        for (let filas = 1; filas <= lista.length; ++filas) {
            const cols = Math.ceil(lista.length / filas)
            if (filas > 1 && Math.ceil(lista.length / (filas - 1)) === cols) continue
            const cw = (ancho - hueco * (cols - 1)) / cols, ch = (alto - hueco * (filas - 1)) / filas
            if (cw < 80 || ch < 60) continue
            let area = 0
            for (const w of lista) { const s = Math.min(cw / w.width, ch / w.height, 0.92); area += Math.min(s * s * w.width * w.height, cw * ch) }
            if (!mejor || area > mejor.area) mejor = { area: area, cols: cols, filas: filas, cw: cw, ch: ch }
        }
        if (!mejor) return ({})
        const o = lista.slice().sort((a, b) => (a.y + a.height / 2) - (b.y + b.height / 2)), s = {}
        for (let f = 0; f < mejor.filas; ++f) {
            const fila = o.slice(f * mejor.cols, (f + 1) * mejor.cols).sort((a, b) => (a.x + a.width / 2) - (b.x + b.width / 2))
            const t = fila.map((w) => { const e = Math.min(mejor.cw / w.width, mejor.ch / w.height, 0.92); return [w.width * e, w.height * e] })
            let x = izq + (ancho - t.reduce((a, b) => a + b[0], 0) - hueco * (fila.length - 1)) / 2
            const y = arr + f * (mejor.ch + hueco)
            fila.forEach((w, i) => {
                s[String(w.internalId)] = Qt.rect(x, y + (mejor.ch - t[i][1]) / 2, t[i][0], t[i][1])
                x += t[i][0] + hueco
            })
        }
        return s
    }
    function enOrden() {
        return ventanas.slice().sort((a, b) => { const p = sitios[String(a.internalId)], q = sitios[String(b.internalId)]
            return Math.abs(p.y + p.height / 2 - q.y - q.height / 2) > 40 ? p.y - q.y : p.x - q.x })
    }
    Keys.onPressed: (e) => {
        const n = ventanas.length
        if (e.key === Qt.Key_Escape) efecto.cerrar(null)
        else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down || e.key === Qt.Key_Tab) bajoTecla = n ? (bajoTecla + 1) % n : -1
        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) bajoTecla = n ? (bajoTecla + n - 1) % n : -1
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && bajoTecla >= 0) efecto.cerrar(enOrden()[bajoTecla])
        else return
        e.accepted = true
    }

    // --- el fondo: el escritorio tal cual y, encima, el mismo fondo ya desenfocado (lo prepara aurora-fondo)
    KWin.DesktopBackground {
        anchors.fill: parent
        output: r.pantalla; activity: KWin.Workspace.currentActivity; desktop: KWin.Workspace.currentDesktop
    }
    Item {
        anchors.fill: parent
        opacity: r.dentro ? 1 : 0
        Behavior on opacity { enabled: r.animado; NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
        Image {
            anchors.fill: parent; cache: false; smooth: true; fillMode: Image.PreserveAspectCrop
            source: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo-cristal.png"
        }
        Rectangle { anchors.fill: parent; color: r.oscuro ? Qt.rgba(0.02, 0.02, 0.07, 0.36) : Qt.rgba(0.06, 0.06, 0.16, 0.12) }
        TapHandler { onTapped: r.efecto.cerrar(null) }
    }

    // --- la barra, el dock y la isla, en su sitio
    Repeater {
        model: r.fijas
        KWin.WindowThumbnail {
            required property var modelData
            client: modelData
            x: modelData.x - r.marco.x; y: modelData.y - r.marco.y; width: modelData.width; height: modelData.height
        }
    }

    // --- las ventanas
    Repeater {
        model: r.ventanas
        Item {
            id: v
            required property var modelData
            required property int index
            readonly property rect sitio: r.sitios[String(modelData.internalId)] || Qt.rect(x0, y0, modelData.width, modelData.height)
            readonly property bool marcada: r.dentro && (raton.hovered || (r.bajoTecla >= 0 && r.enOrden()[r.bajoTecla] === modelData))
            // de su sitio de verdad (0) a la rejilla (1)
            property real p: r.dentro ? 1 : 0
            Behavior on p { enabled: r.animado; SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.0006 } }
            property real cerca: marcada ? 1 : 0
            Behavior on cerca { enabled: r.animado; SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.002 } }
            readonly property real x0: modelData.x - r.marco.x
            readonly property real y0: modelData.y - r.marco.y
            readonly property real tam: 1 + (sitio.width / Math.max(1, modelData.width) - 1) * p
            x: x0 + (sitio.x - x0) * p; y: y0 + (sitio.y - y0) * p
            width: modelData.width * tam; height: modelData.height * tam
            scale: 1 + 0.025 * cerca * p
            z: r.efecto.elegida === modelData ? 1000 : index

            RectangularShadow {
                anchors.fill: parent; radius: 12; blur: 40; offset.y: 14; opacity: Math.min(1, v.p)
                color: Qt.rgba(0.02, 0.02, 0.1, r.oscuro ? 0.5 : 0.28)
            }
            Item {   // a su tamaño y reducida con mipmaps: el texto pequeño no se rompe
                width: v.modelData.width; height: v.modelData.height
                scale: v.tam; transformOrigin: Item.TopLeft
                layer.enabled: v.p > 0.01; layer.smooth: true; layer.mipmap: true
                KWin.WindowThumbnail { anchors.fill: parent; client: v.modelData }
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: -5; radius: 15; antialiasing: true
                color: "transparent"; border.width: 3; border.color: "white"; opacity: 0.95 * v.cerca
                visible: opacity > 0.01
            }
            // de qué app es, en una pastilla de cristal
            Rectangle {
                id: pastilla
                x: 14; y: parent.height - 17 + 8 * (1 - opacity)
                height: 34; radius: 17; antialiasing: true
                width: Math.min(fila.implicitWidth + 20, v.width - 28)
                opacity: r.dentro ? 1 : 0
                Behavior on opacity { enabled: r.animado; SequentialAnimation {
                    PauseAnimation { duration: r.dentro ? 170 : 0 } NumberAnimation { duration: r.dentro ? 180 : 90; easing.type: Easing.OutQuad } } }
                color: r.oscuro ? Qt.rgba(0.13, 0.12, 0.21, 0.92) : Qt.rgba(0.97, 0.97, 0.99, 0.92)
                border.width: 1; border.color: r.oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.9)
                RectangularShadow { z: -1; anchors.fill: parent; radius: 17; blur: 16; offset.y: 4; color: Qt.rgba(0.02, 0.02, 0.1, 0.22) }
                Row {
                    id: fila
                    x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 9
                    Kirigami.Icon { width: 24; height: 24; source: v.modelData.icon; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, Math.max(0, v.width - 28 - 53)); elide: Text.ElideRight; textFormat: Text.PlainText
                        text: v.modelData.caption.replace(/\s+[-–—]\s+[^-–—]+$/, "")
                        color: r.oscuro ? "#F2F2FA" : "#16152B"
                        font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                    }
                }
            }
            HoverHandler { id: raton; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) r.bajoTecla = -1 }
            TapHandler { onTapped: r.efecto.cerrar(v.modelData) }
        }
    }
}
