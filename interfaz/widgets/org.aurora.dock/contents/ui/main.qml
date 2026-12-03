import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

// Dock de Aurora para Plasma: las apps salen del gestor de tareas de Plasma (TasksModel) y el
// dibujo y las animaciones están en Dock.qml.
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.constraintHints: Plasmoid.CanFillArea
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    // La barra del dock no pinta su fondo: el cristal lo dibuja el dock (así los iconos pueden
    // crecer con la lupa por encima sin que se corten)
    Component.onCompleted: {
        try { Plasmoid.containment.backgroundHints = PlasmaCore.Types.NoBackground } catch (e) {}
    }

    TaskManager.VirtualDesktopInfo { id: escritorios }
    TaskManager.ActivityInfo { id: actividades }

    readonly property var modeloApps: modeloTareas
    TaskManager.TasksModel {
        id: modeloTareas
        virtualDesktop: escritorios.currentDesktop
        screenGeometry: Plasmoid.containment.screenGeometry
        activity: actividades.currentActivity
        filterByVirtualDesktop: false
        filterByActivity: true
        filterByScreen: false
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        // al abrir una app fijada, su ventana ocupa el sitio del icono (si no, sale dos veces)
        hideActivatedLaunchers: true
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        property bool recargando: false
        onLauncherListChanged: if (!recargando) Plasmoid.configuration.launchers = launcherList
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
    }
    // Las apps fijadas pueden llegar después de crearse el dock (las escribe el instalador justo
    // tras añadirlo): hay que volver a leerlas cuando cambien, o el dock sale vacío.
    Connections {
        target: Plasmoid.configuration
        function onLaunchersChanged() {
            if (modeloTareas.launcherList.join("|") !== Plasmoid.configuration.launchers.join("|"))
                modeloTareas.launcherList = Plasmoid.configuration.launchers
        }
    }
    // Comprobación al arrancar: si hay apps fijadas guardadas pero el modelo sale vacío, se le vuelven
    // a pasar (y se deja una línea en el registro para poder ver qué pasa: journalctl --user | grep aurora-dock)
    Timer {
        id: revision
        interval: 2500; running: true
        property int intentos: 0
        onTriggered: {
            var guardadas = Plasmoid.configuration.launchers || []
            console.warn("aurora-dock: filas=" + modeloTareas.count + " lanzadores=" + modeloTareas.launcherCount
                         + " lista=" + modeloTareas.launcherList.length + " guardadas=" + guardadas.length
                         + " actividad=" + actividades.currentActivity)
            if (modeloTareas.count === 0 && guardadas.length > 0 && intentos < 3) {
                intentos++
                modeloTareas.recargando = true
                modeloTareas.launcherList = []
                modeloTareas.launcherList = guardadas
                modeloTareas.recargando = false
                restart()
            }
        }
    }
    // --- apps dobles: ventana que Plasma no une a su icono fijado ---
    property var oculto: []
    property var gemelo: ({})
    function normal(t) { return (t || "").toString().toLowerCase().replace(/[^a-z0-9]/g, "") }
    function calcularGemelos() {
        var A = TaskManager.AbstractTasksModel
        var n = modeloTareas.count, fijados = {}, oc = [], ge = {}
        for (var i = 0; i < n; ++i) {
            oc.push(false)
            if (dato(i, A.IsLauncher) === true) {
                var nombre = normal(dato(i, A.AppName) || dato(i, Qt.DisplayRole))
                if (nombre && fijados[nombre] === undefined) fijados[nombre] = i
            }
        }
        for (var j = 0; j < n; ++j) {
            if (dato(j, A.IsWindow) !== true || dato(j, A.HasLauncher) === true) continue
            var f = fijados[normal(dato(j, A.AppName) || dato(j, Qt.DisplayRole))]
            if (f !== undefined && ge[f] === undefined) { oc[j] = true; ge[f] = j }
        }
        oculto = oc; gemelo = ge
    }
    Timer { id: rehacerGemelos; interval: 120; onTriggered: root.calcularGemelos() }
    Connections {
        target: modeloTareas
        function onRowsInserted() { rehacerGemelos.restart() }
        function onRowsRemoved() { rehacerGemelos.restart() }
        function onRowsMoved() { rehacerGemelos.restart() }
        function onModelReset() { rehacerGemelos.restart() }
        function onDataChanged() { rehacerGemelos.restart() }
    }
    // índice que de verdad se usa: si el icono fijado tiene una ventana «gemela», la ventana
    function real(i) { return gemelo[i] !== undefined ? gemelo[i] : i }

    P5Support.DataSource { id: exe; engine: "executable"; connectedSources: []
        onNewData: (f, d) => {
            if (f.indexOf("aurora-papelera-llena") >= 0) root.papeleraLlena = (d["stdout"] || "").trim() === "si"
            disconnectSource(f)
        }
    }
    property bool papeleraLlena: false
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exe.connectSource("sh -c '[ -n \"$(ls -A ~/.local/share/Trash/files 2>/dev/null)\" ] && echo si || echo no' # aurora-papelera-llena") }

    function indice(i) { return modeloTareas.makeModelIndex(i) }
    function dato(i, rol) { return modeloTareas.data(indice(i), rol) }

    function activar(i, item) {
        i = real(i)
        var idx = indice(i)
        var A = TaskManager.AbstractTasksModel
        if (dato(i, A.IsLauncher) === true) {         // no está abierta: abrirla (y rebotar)
            modeloTareas.requestActivate(idx)
            dock.rebotar(i)
            return
        }
        if (dato(i, A.IsGroupParent) === true) {      // varias ventanas: ir pasando por ellas
            var n = modeloTareas.rowCount(idx), lista = []
            for (var j = 0; j < n; ++j) lista.push(modeloTareas.makeModelIndex(i, j))
            for (var k = 0; k < lista.length; ++k) {
                if (modeloTareas.data(lista[k], A.IsActive) === true) {
                    modeloTareas.requestActivate(lista[(k + 1) % lista.length]); return
                }
            }
            modeloTareas.requestActivate(idx)
            return
        }
        // una ventana: si ya está delante, se minimiza (como en el Mac al pulsar otra vez)
        if (dato(i, A.IsActive) === true && dato(i, A.IsMinimized) !== true)
            modeloTareas.requestToggleMinimized(idx)
        else
            modeloTareas.requestActivate(idx)
    }

    fullRepresentation: Item {
        Layout.minimumWidth: dock.implicitWidth
        Layout.preferredWidth: dock.implicitWidth
        Layout.maximumWidth: dock.implicitWidth
        Layout.fillHeight: true

        Dock {
            id: dock
            anchors.fill: parent
            tareas: root.modeloApps
            oscuro: root.oscuro
            // fondo de pantalla de ahora (lo mantiene aurora-fondo): se ve desenfocado detrás del cristal
            fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo.jpg"
            oculto: root.oculto
            gemelo: root.gemelo
            base: Plasmoid.configuration.tamano
            aumento: Plasmoid.configuration.lupa ? Plasmoid.configuration.aumento : 1.0
            extras: Plasmoid.configuration.finales ? [
                { nombre: "Descargas", fuente: "aurora-down", id: "descargas" },
                { nombre: "Papelera", fuente: root.papeleraLlena ? "aurora-trash-full" : "aurora-trash", id: "papelera" }
            ] : []
            icono: Component {
                Kirigami.Icon {
                    source: parent ? parent.fuente : ""
                    smooth: true
                    roundToIconSize: false
                }
            }
            onClic: (i, boton, item) => {
                if (boton === Qt.LeftButton) root.activar(i, item)
                else if (boton === Qt.MiddleButton) { modeloTareas.requestNewInstance(root.indice(i)); dock.rebotar(i) }
                else if (boton === Qt.RightButton) menu.abrir(i, item)
            }
            onClicExtra: (id) => {
                if (id === "descargas") exe.connectSource("sh -c 'xdg-open \"$(xdg-user-dir DOWNLOAD)\"'")
                else if (id === "papelera") exe.connectSource("xdg-open trash:/")
            }
            onMover: (desde, hasta) => { modeloTareas.move(desde, hasta); modeloTareas.syncLaunchers() }
            // dónde está cada icono: la animación de minimizar (lámpara mágica) va hacia él.
            // (Plasma 6 cambió esta función: se prueba la forma nueva y, si no, la antigua)
            onPublicar: (i, item) => {
                if (!item) return
                if (root.gemelo[i] !== undefined) i = root.gemelo[i]
                // Plasma 6.6 pide (índice, rectángulo en pantalla, delegado); versiones nuevas, (índice, delegado)
                var p = item.mapToGlobal(0, 0)
                var rect = Qt.rect(Math.round(p.x), Math.round(p.y), Math.round(item.width), Math.round(item.height))
                try { modeloTareas.requestPublishDelegateGeometry(root.indice(i), rect, item) }
                catch (e) {
                    try { modeloTareas.requestPublishDelegateGeometry(root.indice(i), item) } catch (e2) {}
                }
            }
        }
    }

    // Menú del clic derecho
    PlasmaExtras.Menu {
        id: menu
        property int i: -1
        property int orig: -1
        placement: PlasmaExtras.Menu.TopPosedLeftAlignedPopup
        function abrir(i, item) {
            menu.orig = i
            menu.i = root.real(i)
            var A = TaskManager.AbstractTasksModel
            var lanzador = root.dato(menu.i, A.IsLauncher) === true
            var fijada = root.dato(i, A.IsLauncher) === true || root.dato(i, A.HasLauncher) === true
            nueva.visible = !lanzador
            cerrar.visible = !lanzador
            fijar.text = fijada ? "Quitar del Dock" : "Mantener en el Dock"
            visualParent = item
            openRelative()
        }
        PlasmaExtras.MenuItem { id: nueva; text: "Nueva ventana"; icon: "window-new"
            onClicked: modeloTareas.requestNewInstance(root.indice(menu.i)) }
        PlasmaExtras.MenuItem { id: fijar; text: "Mantener en el Dock"; icon: "window-pin"
            onClicked: {
                var A = TaskManager.AbstractTasksModel
                var o = menu.orig
                if (root.dato(o, A.IsLauncher) === true || root.dato(o, A.HasLauncher) === true)
                    modeloTareas.requestRemoveLauncher(root.dato(o, A.LauncherUrlWithoutIcon))
                else
                    modeloTareas.requestAddLauncher(root.dato(o, A.LauncherUrl))
            } }
        PlasmaExtras.MenuItem { separator: true }
        PlasmaExtras.MenuItem { id: cerrar; text: "Salir"; icon: "application-exit"
            onClicked: modeloTareas.requestClose(root.indice(menu.i)) }
    }
}
