import QtQuick
import org.kde.kwin as KWin

// Colocar ventanas en Aurora.
//  · Al llevar una ventana hacia la isla, la isla se abre con cinco repartos; se suelta sobre un hueco
//    y la ventana va a su sitio (la encoge y la mueve el efecto «aurora_ventanas»).
//  · Después, el hueco que queda libre pregunta «¿Qué pones al lado?» (también al colocar una
//    ventana en media pantalla arrastrándola al borde).
// Mitades, dos tercios y cuartos usan los huecos rápidos de KWin: al volver a arrastrar la ventana
// recupera su tamaño, y al cambiar el ancho de una mitad la otra se ajusta sola.
Item {
    id: raiz

    // --- medidas compartidas con la isla (Isla.qml, capa «colocar») y con el efecto aurora_ventanas ---
    readonly property int islaAncho: 560
    readonly property var repartos: [
        [[0, 0, 1, 1]],
        [[0, 0, 0.5, 1], [0.5, 0, 0.5, 1]],
        [[0, 0, 0.66, 1], [0.66, 0, 0.34, 1]],
        [[0, 0, 1 / 3, 1], [1 / 3, 0, 1 / 3, 1], [2 / 3, 0, 1 / 3, 1]],
        [[0, 0, 0.5, 0.5], [0.5, 0, 0.5, 0.5], [0, 0.5, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]]
    ]
    readonly property int separacion: 8        // entre ventanas colocadas y con el borde de la pantalla

    property var isla: null                    // la ventana de la isla (si está en marcha)
    property var llevada: null                 // la que se está arrastrando
    property var inicio: null                  // dónde estaba al empezar
    property bool abierta: false
    property var zona: null                    // [reparto, hueco] bajo el ratón
    property var fantasma: null                // rectángulo que se enseña
    property var recuerda: ({})                // tamaño que tenían las ventanas puestas en tercios

    KWin.DBusCall {
        id: aviso
        service: "org.aurora.Isla"; path: "/Isla"; dbusInterface: "org.aurora.Isla"; method: "Colocar"
    }
    function decir(que) { aviso.arguments = [que]; aviso.call() }

    // --- vista rápida: dónde está el explorador, para que la vista salga de su icono
    KWin.DBusCall {
        id: explorador
        service: "org.aurora.Vista"; path: "/Vista"; dbusInterface: "org.aurora.Vista"; method: "Ventana"
    }
    property var archivos: null
    Timer {
        id: contar; interval: 120
        onTriggered: {
            const w = raiz.archivos
            if (!w || w !== KWin.Workspace.activeWindow || w.move || w.resize) return
            const g = w.clientGeometry
            explorador.arguments = [[g.x, g.y, g.width, g.height].map(Math.round).join(" ")]
            explorador.call()
        }
    }
    Connections { target: raiz.archivos; function onFrameGeometryChanged() { contar.restart() } }

    // --- qué hay en pantalla
    // (las superficies como la isla no dicen su nombre a KWin: se la reconoce por su programa y su tamaño,
    //  el de IslaWayland.qml)
    function esIsla(w) { return !w.moveable && w.width === 860 && w.height === 420 && /^python/.test(w.resourceName) }
    function vigilar(w) {
        if (!w) return
        if (esIsla(w)) { isla = w; return }
        if (!w.normalWindow || !w.moveable) return
        w.interactiveMoveResizeStarted.connect(() => raiz.coge(w))
        w.interactiveMoveResizeStepped.connect(() => raiz.lleva(w))
        w.interactiveMoveResizeFinished.connect(() => raiz.suelta(w))
    }
    Component.onCompleted: KWin.Workspace.stackingOrder.forEach(vigilar)
    Connections {
        target: KWin.Workspace
        function onWindowAdded(w) { raiz.vigilar(w) }
        function onWindowRemoved(w) {
            if (w === raiz.isla) raiz.isla = null
            if (w === raiz.llevada) raiz.llevada = null
            delete raiz.recuerda[w.internalId]
            if (lado.visible && (w === lado.puesta || lado.lista.indexOf(w) >= 0)) lado.cerrar()
        }
        function onWindowActivated(w) {
            raiz.archivos = w && /dolphin$/.test(w.resourceClass) ? w : null
            if (raiz.archivos) contar.restart()
            if (lado.visible && w && w !== lado.puesta && w.moveable) lado.cerrar()
        }
        function onCurrentDesktopChanged() { lado.cerrar() }
    }

    function area(w) { return KWin.Workspace.clientArea(KWin.Workspace.MaximizeArea, w) }
    // rectángulo de un hueco, con sus separaciones
    function hueco(w, r, h) {
        const a = area(w), z = repartos[r][h], s = separacion
        if (r === 0) return Qt.rect(a.x, a.y, a.width, a.height)
        const i = z[0] > 0.001 ? s / 2 : s, ar = z[1] > 0.001 ? s / 2 : s
        const d = z[0] + z[2] < 0.999 ? s / 2 : s, ab = z[1] + z[3] < 0.999 ? s / 2 : s
        const x = Math.round(a.x + a.width * z[0] + i), y = Math.round(a.y + a.height * z[1] + ar)
        return Qt.rect(x, y, Math.round(a.x + a.width * (z[0] + z[2]) - d) - x, Math.round(a.y + a.height * (z[1] + z[3]) - ab) - y)
    }
    // hueco que hay bajo el ratón en la bandeja de la isla
    function bajoRaton(p, w) {
        const g = isla.output.geometry
        const x = p.x - (g.x + (g.width - islaAncho) / 2) - 41, y = p.y - g.y - 38
        if (x < -30 || x > 508 || y > 74) return null
        if (p.y <= area(w).y + 5) return [0, 0]         // pegada arriba: a pantalla entera, como siempre
        const r = Math.max(0, Math.min(4, Math.floor((x + 11) / 100)))
        const u = Math.max(0.001, Math.min(0.999, (x - r * 100) / 78)), v = Math.max(0.001, Math.min(0.999, y / 50))
        for (let i = 0; i < repartos[r].length; ++i) {
            const z = repartos[r][i]
            if (u >= z[0] && u <= z[0] + z[2] && v >= z[1] && v <= z[1] + z[3]) return [r, i]
        }
        return null
    }

    // --- arrastrar
    function coge(w) {
        if (!w.move) return
        lado.cerrar()
        llevada = w
        inicio = { x: w.x, y: w.y }
        zona = null; fantasma = null
        // las puestas en tercios recuperan su tamaño al cogerlas
        const antes = recuerda[w.internalId]
        if (antes) {
            delete recuerda[w.internalId]
            const p = KWin.Workspace.cursorPos
            const ancho = Math.max(antes.width, p.x - w.x + 60)
            w.frameGeometry = Qt.rect(w.x, w.y, ancho, antes.height)
        }
    }
    function lleva(w) {
        if (w !== llevada || !w.move || !isla || isla.hidden || w.output !== isla.output || !w.resizeable) {
            if (abierta) cerrarIsla()
            return
        }
        const p = KWin.Workspace.cursorPos, g = isla.output.geometry
        const cerca = p.y - g.y < 130 && Math.abs(p.x - (g.x + g.width / 2)) < 340
        if (!cerca) { if (abierta) cerrarIsla(); return }
        if (!abierta) { abierta = true; decir("abre") }
        const z = bajoRaton(p, w)
        if (String(z) !== String(zona)) {
            zona = z
            decir(z ? "zona " + z[0] + " " + z[1] : "zona")
        }
        fantasma = z && !(z[0] === 0 && p.y <= area(w).y + 5) ? hueco(w, z[0], z[1]) : null
        // KWin decide sus propios bordes justo después de avisar: se pinta tras él
        Qt.callLater(pintar)
    }
    property bool pintado: false
    function pintar() {
        if (fantasma) { KWin.Workspace.showOutline(fantasma); pintado = true }
        else if (pintado) {
            pintado = false
            const w = llevada
            if (!w || KWin.Workspace.cursorPos.y > area(w).y + 5) KWin.Workspace.hideOutline()
        }
    }
    function cerrarIsla() {
        abierta = false; zona = null; fantasma = null
        decir("cierra")
        Qt.callLater(pintar)
    }
    function suelta(w) {
        if (w !== llevada) return
        const z = zona, estaba = abierta
        const cancelada = w.x === inicio.x && w.y === inicio.y
        const arriba = KWin.Workspace.cursorPos.y <= area(w).y + 5
        llevada = null
        if (abierta) cerrarIsla()
        if (cancelada) return
        if (estaba && z && !arriba) {
            colocar(w, z[0], z[1])
            if (z[0] > 0) preguntar(w, z[0], z[1])
        } else if (!estaba) {
            alBorde.w = w; alBorde.restart()
        }
    }

    // --- poner una ventana en un hueco
    readonly property var rapidos: ({
        "1,0": "Left", "1,1": "Right", "2,0": "Left", "2,1": "Right",
        "4,0": "TopLeft", "4,1": "TopRight", "4,2": "BottomLeft", "4,3": "BottomRight"
    })
    function colocar(w, r, h) {
        if (w.minimized) w.minimized = false
        if (w.fullScreen) w.fullScreen = false
        if (r === 0) { w.setMaximize(true, true); return }
        if (w.maximizeMode) w.setMaximize(false, false)
        const lado_ = rapidos[r + "," + h]
        if (!lado_) {                                   // tercios: KWin no tiene ese hueco
            if (w.tile) w.tile.unmanage(w)
            if (!recuerda[w.internalId]) recuerda[w.internalId] = { width: w.width, height: w.height }
            w.frameGeometry = hueco(w, r, h)
            return
        }
        if (w.tile) w.tile.unmanage(w)
        KWin.Workspace.activeWindow = w
        KWin.Workspace["slotWindowQuickTile" + lado_]()
        const t = w.tile
        if (!t) return
        t.parent.padding = separacion
        if (r !== 4) {
            const corte = repartos[r][0][2]
            t.relativeGeometry = h === 0 ? Qt.rect(0, 0, corte, 1) : Qt.rect(corte, 0, 1 - corte, 1)
        }
    }

    // --- ventana puesta en media pantalla arrastrándola al borde: también se pregunta
    Timer {
        id: alBorde
        property var w: null
        interval: 60
        onTriggered: {
            if (!w || w.deleted || !w.tile || !w.tile.parent) return
            const z = w.tile.relativeGeometry
            if (w.tile.parent.padding !== raiz.separacion && w.tile.parent.tiles.length === 8) w.tile.parent.padding = raiz.separacion
            if (z.height > 0.99 && z.width < 0.99 && (z.x < 0.01 || z.x + z.width > 0.99))
                raiz.preguntar(w, z.width > 0.6 && z.x < 0.01 ? 2 : 1, z.x < 0.01 ? 0 : 1)
        }
    }

    // --- «¿Qué pones al lado?»
    function candidatas(w, fuera) {
        const s = KWin.Workspace.stackingOrder, v = []
        for (let i = s.length - 1; i >= 0 && v.length < 6; --i) {
            const o = s[i]
            if (!o.normalWindow || !o.moveable || o.skipTaskbar || o.skipSwitcher || !o.resizeable || o.output !== w.output) continue
            if (fuera.indexOf(String(o.internalId)) >= 0) continue
            if (!o.onAllDesktops && o.desktops.indexOf(KWin.Workspace.currentDesktop) < 0) continue
            if (o.activities.length && o.activities.indexOf(KWin.Workspace.currentActivity) < 0) continue
            v.push(o)
        }
        return v
    }
    function preguntar(w, r, h) {
        const libres = []
        for (let i = 0; i < repartos[r].length; ++i) if (i !== h) libres.push(i)
        lado.empezar(w, r, libres, [String(w.internalId)])
    }

    // (suelto, sin padre: una ventana dentro de un elemento que no está en pantalla no llega a enseñarse)
    Component { id: hoja; AlLado { control: raiz } }
    readonly property var lado: hoja.createObject(null)
    Component.onDestruction: lado.destroy()
}
