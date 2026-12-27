import QtQuick
import org.kde.kwin as KWin

// Todas las ventanas: al llevar el ratón a una esquina, las ventanas viajan desde donde están hasta una
// rejilla ordenada, sobre el fondo desenfocado. Se elige una y vuelven todas a su sitio con ella delante.
// Las otras esquinas pueden enseñar el escritorio, abrir Aplicaciones o bloquear (Ajustes › Ventanas).
KWin.SceneEffect {
    id: efecto

    property bool dentro: false              // las ventanas van hacia la rejilla (o vuelven)
    property var elegida: null
    property string ai: "nada"
    property string ad: "nada"
    property string bi: "nada"
    property string bd: "nada"
    function leer() {
        ai = configuration.ArribaIzquierda || "nada"
        ad = configuration.ArribaDerecha || "todas"
        bi = configuration.AbajoIzquierda || "nada"
        bd = configuration.AbajoDerecha || "nada"
    }
    onConfigurationChanged: leer()
    Component.onCompleted: leer()

    // --- abrir y cerrar
    function abrir() {
        if (visible) { cerrar(null); return }
        if (KWin.Workspace.stackingOrder.every((w) => !efecto.sirve(w))) return      // sin ventanas no hay nada que enseñar
        elegida = null
        visible = true
        dentro = true
    }
    function cerrar(w) {
        if (!visible || !dentro) return
        elegida = w
        if (w) KWin.Workspace.activeWindow = w
        dentro = false
        apagar.restart()
    }
    KWin.ShortcutHandler {
        name: "Aurora Todas las ventanas"; text: "Todas las ventanas"; sequence: "Meta+Shift+W"
        onActivated: efecto.abrir()
    }
    Timer { id: apagar; interval: 480; onTriggered: { efecto.visible = false; efecto.elegida = null } }

    // las ventanas de verdad, de este escritorio (la isla, el dock o los menús no son ventanas)
    function sirve(w) {
        return w && !w.deleted && w.managed && (w.normalWindow || (w.dialog && !w.transient)) && !w.minimized && !w.skipSwitcher
            && (w.moveable || w.fullScreen) && w.width >= 8 && w.height >= 8
            && (w.onAllDesktops || w.desktops.indexOf(KWin.Workspace.currentDesktop) >= 0)
            && (!w.activities.length || w.activities.indexOf(KWin.Workspace.currentActivity) >= 0)
    }

    // --- las esquinas
    function hacer(que) {
        if (que === "todas") abrir()
        else if (que === "escritorio") { if (visible) cerrar(null); KWin.Workspace.slotToggleShowDesktop() }
        else if (que === "apps") aplicaciones.call()
        else if (que === "bloquear") bloqueo.call()
    }
    KWin.DBusCall { id: aplicaciones; service: "org.aurora.Apps"; path: "/Apps"; dbusInterface: "org.aurora.Apps"; method: "alternar" }
    KWin.DBusCall { id: bloqueo; service: "org.freedesktop.ScreenSaver"; path: "/ScreenSaver"; dbusInterface: "org.freedesktop.ScreenSaver"; method: "Lock" }
    KWin.ScreenEdgeHandler { edge: KWin.ScreenEdgeHandler.TopLeftEdge; enabled: efecto.ai !== "nada"; onActivated: efecto.hacer(efecto.ai) }
    KWin.ScreenEdgeHandler { edge: KWin.ScreenEdgeHandler.TopRightEdge; enabled: efecto.ad !== "nada"; onActivated: efecto.hacer(efecto.ad) }
    KWin.ScreenEdgeHandler { edge: KWin.ScreenEdgeHandler.BottomLeftEdge; enabled: efecto.bi !== "nada"; onActivated: efecto.hacer(efecto.bi) }
    KWin.ScreenEdgeHandler { edge: KWin.ScreenEdgeHandler.BottomRightEdge; enabled: efecto.bd !== "nada"; onActivated: efecto.hacer(efecto.bd) }

    delegate: Rejilla { efecto: KWin.SceneView.effect }
}
