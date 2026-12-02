import QtQuick
import QtQuick.Layouts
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

    TaskManager.TasksModel {
        id: tareas
        virtualDesktop: escritorios.currentDesktop
        screenGeometry: Plasmoid.containment.screenGeometry
        activity: actividades.currentActivity
        filterByVirtualDesktop: false
        filterByActivity: true
        filterByScreen: false
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        hideActivatedLaunchers: false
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
            if (tareas.launcherList.join("|") !== Plasmoid.configuration.launchers.join("|"))
                tareas.launcherList = Plasmoid.configuration.launchers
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
            console.warn("aurora-dock: filas=" + tareas.count + " lanzadores=" + tareas.launcherCount
                         + " lista=" + tareas.launcherList.length + " guardadas=" + guardadas.length
                         + " actividad=" + actividades.currentActivity)
            if (tareas.count === 0 && guardadas.length > 0 && intentos < 3) {
                intentos++
                tareas.recargando = true
                tareas.launcherList = []
                tareas.launcherList = guardadas
                tareas.recargando = false
                restart()
            }
        }
    }
    P5Support.DataSource { id: exe; engine: "executable"; connectedSources: []
        onNewData: (f, d) => {
            if (f.indexOf("aurora-papelera-llena") >= 0) root.papeleraLlena = (d["stdout"] || "").trim() === "si"
            disconnectSource(f)
        }
    }
    property bool papeleraLlena: false
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exe.connectSource("sh -c '[ -n \"$(ls -A ~/.local/share/Trash/files 2>/dev/null)\" ] && echo si || echo no' # aurora-papelera-llena") }

    function indice(i) { return tareas.makeModelIndex(i) }
    function dato(i, rol) { return tareas.data(indice(i), rol) }

    function activar(i, item) {
        var idx = indice(i)
        var A = TaskManager.AbstractTasksModel
        if (dato(i, A.IsLauncher) === true) {         // no está abierta: abrirla (y rebotar)
            tareas.requestActivate(idx)
            dock.rebotar(i)
            return
        }
        if (dato(i, A.IsGroupParent) === true) {      // varias ventanas: ir pasando por ellas
            var n = tareas.rowCount(idx), lista = []
            for (var j = 0; j < n; ++j) lista.push(tareas.makeModelIndex(i, j))
            for (var k = 0; k < lista.length; ++k) {
                if (tareas.data(lista[k], A.IsActive) === true) {
                    tareas.requestActivate(lista[(k + 1) % lista.length]); return
                }
            }
            tareas.requestActivate(idx)
            return
        }
        // una ventana: si ya está delante, se minimiza (como en el Mac al pulsar otra vez)
        if (dato(i, A.IsActive) === true && dato(i, A.IsMinimized) !== true)
            tareas.requestToggleMinimized(idx)
        else
            tareas.requestActivate(idx)
    }

    fullRepresentation: Item {
        Layout.minimumWidth: dock.implicitWidth
        Layout.preferredWidth: dock.implicitWidth
        Layout.maximumWidth: dock.implicitWidth
        Layout.fillHeight: true

        Dock {
            id: dock
            anchors.fill: parent
            tareas: tareas
            oscuro: root.oscuro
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
                else if (boton === Qt.MiddleButton) { tareas.requestNewInstance(root.indice(i)); dock.rebotar(i) }
                else if (boton === Qt.RightButton) menu.abrir(i, item)
            }
            onClicExtra: (id) => {
                if (id === "descargas") exe.connectSource("sh -c 'xdg-open \"$(xdg-user-dir DOWNLOAD)\"'")
                else if (id === "papelera") exe.connectSource("xdg-open trash:/")
            }
            onMover: (desde, hasta) => { tareas.move(desde, hasta); tareas.syncLaunchers() }
            // dónde está cada icono: la animación de minimizar (lámpara mágica) va hacia él.
            // (Plasma 6 cambió esta función: se prueba la forma nueva y, si no, la antigua)
            onPublicar: (i, item) => {
                if (!item) return
                try { tareas.requestPublishDelegateGeometry(root.indice(i), item) }
                catch (e) {
                    var p = item.mapToGlobal(0, 0)
                    try { tareas.requestPublishDelegateGeometry(root.indice(i), Qt.rect(p.x, p.y, item.width, item.height), item) } catch (e2) {}
                }
            }
        }
    }

    // Menú del clic derecho
    PlasmaExtras.Menu {
        id: menu
        property int i: -1
        placement: PlasmaExtras.Menu.TopPosedLeftAlignedPopup
        function abrir(i, item) {
            menu.i = i
            var A = TaskManager.AbstractTasksModel
            var lanzador = root.dato(i, A.IsLauncher) === true
            var fijada = root.dato(i, A.HasLauncher) === true
            nueva.visible = !lanzador
            cerrar.visible = !lanzador
            fijar.text = fijada ? "Quitar del Dock" : "Mantener en el Dock"
            visualParent = item
            openRelative()
        }
        PlasmaExtras.MenuItem { id: nueva; text: "Nueva ventana"; icon: "window-new"
            onClicked: tareas.requestNewInstance(root.indice(menu.i)) }
        PlasmaExtras.MenuItem { id: fijar; text: "Mantener en el Dock"; icon: "window-pin"
            onClicked: {
                var A = TaskManager.AbstractTasksModel
                if (root.dato(menu.i, A.HasLauncher) === true)
                    tareas.requestRemoveLauncher(root.dato(menu.i, A.LauncherUrlWithoutIcon))
                else
                    tareas.requestAddLauncher(root.dato(menu.i, A.LauncherUrl))
            } }
        PlasmaExtras.MenuItem { separator: true }
        PlasmaExtras.MenuItem { id: cerrar; text: "Salir"; icon: "application-exit"
            onClicked: tareas.requestClose(root.indice(menu.i)) }
    }
}
