import QtQuick
import QtQuick.Layouts
import QtCore
import QtQuick.Window
import Qt.labs.folderlistmodel
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager
import "catalogo.js" as Cat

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
        // modos de Aurora (aurora-modo): en concentración solo las apps permitidas; en examen, candados
        var bl = []
        var permitidas = (modoAurora.modo === "concentracion" ? (modoAurora.permitidas || []) : []).map(function (x) { return x.toLowerCase() })
        var bloqueadas = (modoAurora.modo === "examen" ? (modoAurora.bloqueadas || []) : []).map(function (x) { return x.toLowerCase() })
        for (var k = 0; k < n; ++k) {
            var ids = idsApp(k)
            var esta = function (l) { return l.indexOf(ids[0]) >= 0 || (ids[1] !== "" && l.indexOf(ids[1]) >= 0) }
            if (permitidas.length && !esta(permitidas)) oc[k] = true
            bl.push(bloqueadas.length > 0 && esta(bloqueadas))
        }
        oculto = oc; gemelo = ge; bloqueado = bl
    }
    function idsApp(i) {
        var A = TaskManager.AbstractTasksModel
        var a = String(dato(i, A.AppId) || "").toLowerCase().replace(/\.desktop$/, "")
        var u = String(dato(i, A.LauncherUrlWithoutIcon) || "").toLowerCase().replace(/^.*[\/:]/, "").replace(/\.desktop$/, "")
        return [a, u]
    }
    // modo de Aurora en marcha (lo escribe aurora-modo)
    readonly property var modoAurora: lectorModo.estado
    property var bloqueado: []
    onModoAuroraChanged: rehacerGemelos.restart()
    ModoAurora { id: lectorModo }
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
        onNewData: (f) => disconnectSource(f)
    }
    // papelera llena o vacía: avisa la propia carpeta cuando cambia
    readonly property bool papeleraLlena: papelera.count > 0
    FolderListModel { id: papelera; folder: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/Trash/files"; showHidden: true }

    function indice(i) { return modeloTareas.makeModelIndex(i) }
    function dato(i, rol) { return modeloTareas.data(indice(i), rol) }

    function activar(i, item) {
        if (bloqueado[i]) {            // modo examen: no se abre, la isla dice hasta cuándo
            exe.connectSource("aurora-modo aviso-bloqueo '" + String(dato(i, Qt.DisplayRole) || "").replace(/'/g, "") + "'")
            return
        }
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
        id: marco
        // Plasma calcula la zona de la barra que hace caso al ratón ANTES de que cambie de tamaño y no la
        // rehace después (PanelView::resizeEvent). Al encender, la barra nace con 176 px y luego se
        // ensancha: el dock se veía pero no se podía pulsar. Se le pide rehacerla en cada cambio de tamaño.
        readonly property var barra: Window.window
        function rehacerZona() {
            var raiz = marco
            while (raiz && raiz.panelMask === undefined) raiz = raiz.parent
            if (!raiz || !barra) return
            raiz.panelMaskChanged()          // PanelView la escucha y vuelve a medir la barra
            barra.update()                   // la zona nueva no vale hasta el siguiente fotograma
        }
        onBarraChanged: Qt.callLater(rehacerZona)
        Connections {
            target: marco.barra
            function onWidthChanged() { Qt.callLater(marco.rehacerZona) }
            function onHeightChanged() { Qt.callLater(marco.rehacerZona) }
            function onVisibleChanged() { Qt.callLater(marco.rehacerZona) }
        }
        readonly property real ancho: dock.implicitWidth
        Layout.minimumWidth: ancho
        Layout.preferredWidth: ancho
        Layout.maximumWidth: ancho
        Layout.fillHeight: true

        Dock {
            id: dock
            Component.onCompleted: root.dockItem = dock
            anchors.fill: parent
            tareas: root.modeloApps
            oscuro: root.oscuro
            // fondo de pantalla de ahora (lo mantiene aurora-fondo): se ve desenfocado detrás del cristal
            fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo-cristal.png"
            oculto: root.oculto
            gemelo: root.gemelo
            base: Plasmoid.configuration.tamano
            aumento: Plasmoid.configuration.lupa ? Plasmoid.configuration.aumento : 1.0
            nombres: Plasmoid.configuration.nombres
            bloqueado: root.bloqueado
            extras: root.modoAurora.modo === "concentracion" ? [] : [{ nombre: "Widgets", fuente: Qt.resolvedUrl("../iconos/widgets.svg"), id: "widgets" }].concat(
                Plasmoid.configuration.finales ? [
                { nombre: "Descargas", fuente: "aurora-down", id: "descargas" },
                { nombre: "Papelera", fuente: root.papeleraLlena ? "aurora-trash-full" : "aurora-trash", id: "papelera" }
            ] : [])
            // modo widgets
            modo: root.modo
            widgets: root.lista
            datos: root.datos
            editando: root.editando
            onCambiarModo: (m) => root.ponerModo(m)
            onAccionWidget: (w, q, v) => root.accionWidget(w, q, v)
            onAbrirWidget: (w, it) => root.abrirVentana(w, it, false)
            onQuitarWidget: (w) => root.quitarWidget(w)
            onMoverWidget: (a, b) => root.moverWidget(a, b)
            onAnadirWidget: (it) => root.abrirVentana("galeria", it, false)
            onEditarWidgets: (si) => { root.editando = si; if (si) ventana.cerrar() }
            icono: Component {
                Kirigami.Icon {
                    source: parent ? parent.fuente : ""
                    smooth: true
                    roundToIconSize: false
                }
            }
            onClic: (i, boton, item) => {
                previas.quitar()
                root.callada = i
                if (boton === Qt.LeftButton) root.activar(i, item)
                else if (boton === Qt.MiddleButton) { modeloTareas.requestNewInstance(root.indice(i)); dock.rebotar(i) }
                else if (boton === Qt.RightButton) menu.abrir(i, item)
            }
            onClicExtra: (id) => {
                if (id === "widgets") root.ponerModo("widgets")
                else if (id === "descargas") exe.connectSource("sh -c 'xdg-open \"$(xdg-user-dir DOWNLOAD)\"'")
                else if (id === "papelera") exe.connectSource("xdg-open trash:/")
            }
            onMover: (desde, hasta) => { modeloTareas.move(desde, hasta); modeloTareas.syncLaunchers() }
            // dónde está cada icono: la animación de minimizar (lámpara mágica) va hacia él.
            // (Plasma 6 cambió esta función: se prueba la forma nueva y, si no, la antigua)
            conPrevias: previas.dentro
            onSenaladoChanged: root.mirarPrevias()
            onArrastrando: (si) => { if (si) previas.quitar(); else publicarIconos.restart() }
            onNVisChanged: publicarIconos.restart()
            onPublicar: (i, item) => {
                publicarIconos.restart()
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

    // =============================================================================================
    //  VISTAS PREVIAS: parar el ratón medio segundo en una app abierta enseña sus ventanas; con la
    //  tarjeta ya puesta, pasar a otra app la lleva hasta allí sin esperar.
    // =============================================================================================
    property int callada: -1            // tras un clic no salen hasta que el ratón cambia de icono
    readonly property int senalada: dockItem ? dockItem.senalado : -1
    function mirarPrevias() {
        var k = dockItem ? dockItem.senalado : -1
        if (k !== callada) callada = -1
        if (k >= 0 && k < dockItem.n && callada < 0) {
            irse.stop()
            if (previas.dentro) cambiarPrevia.restart(); else esperarPrevia.restart()
        } else {
            esperarPrevia.stop(); cambiarPrevia.stop()
            if (previas.dentro) irse.restart()
        }
    }
    Timer { id: esperarPrevia; interval: 480; onTriggered: root.ensenarPrevias() }
    Timer { id: cambiarPrevia; interval: 70; onTriggered: root.ensenarPrevias() }
    Timer { id: irse; interval: 220; onTriggered: if (!previas.encima && (root.senalada < 0 || root.senalada >= dock_n())) previas.quitar()
        function dock_n() { return root.dockItem ? root.dockItem.n : 0 } }
    Connections { target: previas; function onEncimaChanged() { if (!previas.encima && previas.dentro) irse.restart() } }
    function ventanasDe(i) {
        var A = TaskManager.AbstractTasksModel, idx = indice(real(i)), l = []
        var una = (ix) => {
            if (modeloTareas.data(ix, A.IsWindow) !== true) return
            var g = modeloTareas.data(ix, A.Geometry), ids = modeloTareas.data(ix, A.WinIdList) || []
            l.push({ wid: String(ids[0] || ""), titulo: String(modeloTareas.data(ix, Qt.DisplayRole) || "").replace(/\s+[-–—]\s+[^-–—]+$/, ""),
                     minimizada: modeloTareas.data(ix, A.IsMinimized) === true, forma: g && g.height > 0 ? g.width / g.height : 1.6,
                     fuente: modeloTareas.data(ix, Qt.DecorationRole), indice: ix })
        }
        if (modeloTareas.data(idx, A.IsGroupParent) === true)
            for (var j = 0; j < modeloTareas.rowCount(idx) && j < 8; ++j) una(modeloTareas.makeModelIndex(real(i), j))
        else una(idx)
        return l
    }
    function ensenarPrevias() {
        var k = senalada
        if (k < 0 || !dockItem || k >= dockItem.n || modo !== "apps" || menu.visible || ventana.visible || bloqueado[k]
                || !Plasmoid.configuration.previas) { previas.quitar(); return }
        colocarPrevias()
        previas.ensenar(k, ventanasDe(k), dockItem.centroVisto(k))
    }
    // si se cierra o se abre una ventana con la tarjeta puesta, se rehace en su sitio
    Timer { id: rehacerPrevias; interval: 60
        onTriggered: if (previas.dentro && previas.app >= 0) previas.ensenar(previas.app, root.ventanasDe(previas.app), previas.centro) }
    Connections {
        target: modeloTareas
        enabled: previas.dentro
        function onRowsInserted() { rehacerPrevias.restart() }
        function onRowsRemoved() { rehacerPrevias.restart() }
        function onModelReset() { rehacerPrevias.restart() }
    }
    function colocarPrevias() {
        var g = dockItem.mapToGlobal(0, 0), s = dockItem.Screen
        previas.margenIzq = Math.round(g.x - s.virtualX)
        previas.margenAbajo = Math.round(dockItem.abajo + dockItem.relleno + dockItem.maximo + 14 - previas.aire)
        previas.nombrePantalla = s.name
    }
    Previas {
        id: previas
        dock: root.dockItem
        icono: root.dockItem ? root.dockItem.icono : null
        oscuro: root.oscuro
        fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo-cristal.png"
        onElegida: (ix) => modeloTareas.requestActivate(ix)
        onCerrada: (ix) => modeloTareas.requestClose(ix)
    }

    // --- dónde está cada icono: lo lee el efecto de ventanas de KWin (aurora_ventanas) para que cada
    //     ventana salga del suyo, y Aplicaciones para salir de su botón
    property string iconosDichos: ""
    Timer { id: publicarIconos; interval: 1200; onTriggered: root.decirIconos() }
    function decirIconos() {
        if (!dockItem || modo !== "apps") return
        var g = dockItem.mapToGlobal(0, 0), t = []
        var y = Math.round(g.y + dockItem.height - dockItem.abajo - dockItem.relleno - dockItem.base / 2)
        for (var i = 0; i < dockItem.n; ++i) {
            if (oculto[i]) continue
            var ids = idsApp(i).filter((x, k, l) => /^[\w.\-]+$/.test(x) && l.indexOf(x) === k)
            for (var a of ids) t.push(a + ":" + Math.round(g.x + dockItem.centroReposo(i)) + "," + y)
        }
        var texto = t.join(";")
        if (texto === iconosDichos) return
        iconosDichos = texto
        exe.connectSource("sh -c \"kwriteconfig6 --file kwinrc --group Effect-aurora_ventanas --key Iconos '" + texto + "' && "
            + "dbus-send --session --dest=org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect string:aurora_ventanas\"")
    }

    // =============================================================================================
    //  MODO WIDGETS (maquetas aprobadas el 4-dic): Super+W, el botón «Widgets» o la rueda del ratón
    //  cambian el dock a una fila de widgets. Al pulsar uno sale una ventanita de cristal.
    //  Los datos solo se piden mientras se ven (en modo apps no gasta nada, salvo los avisos de agua).
    // =============================================================================================
    property var dockItem: null
    property string modo: "apps"
    property bool editando: false
    readonly property var lista: (Plasmoid.configuration.widgets || []).filter(w => Cat.W[w] !== undefined)
    function tiene(w) { return lista.indexOf(w) >= 0 }
    function ponerModo(m) {
        if (m === modo) return
        if (m === "apps") { editando = false; ventana.cerrar() }
        modo = m
        if (m === "widgets") pedirTodo()
    }
    function alternar() { ponerModo(modo === "apps" ? "widgets" : "apps") }

    // Super+W (lo pone aurora-atajos) llega como «activar» el widget
    Connections {
        target: Plasmoid
        function onActivated() { root.alternar() }
    }

    // --- datos ---
    property var datos: ({ iconos: "file:///usr/local/share/icons/" + (oscuro ? "AuroraOscuro" : "Aurora") + "/scalable/apps/", hora: new Date(), foco: { quedan: focoMin * 60, total: focoMin * 60, enMarcha: false },
                           vista: { quedan: 1200, total: 1200 }, agua: { vasos: 0, meta: 8 }, historiaCpu: [] })
    onOscuroChanged: poner("iconos", "file:///usr/local/share/icons/" + (oscuro ? "AuroraOscuro" : "Aurora") + "/scalable/apps/")
    function poner(clave, valor) { var d = Object.assign({}, datos); d[clave] = valor; datos = d }
    readonly property bool viendo: modo === "widgets" || ventana.visible
    readonly property string abierta: ventana.visible ? ventana.que : ""

    P5Support.DataSource {
        id: datosW
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, d) => {
            var salida = d["stdout"] || ""
            disconnectSource(fuente)
            var clave = fuente.split("# w:")[1]
            if (!clave) return
            var j = null
            try { j = JSON.parse(salida) } catch (e) { return }
            root.llegaDato(clave, j)
        }
    }
    Datos { id: servicio; onLlega: (que, j) => root.llegaDato(que, j) }
    function llegaDato(clave, j) {
        if (clave === "equipo") {
            var h = (root.datos.historiaCpu || []).concat([j.cpu || 0])
            if (h.length > 40) h = h.slice(h.length - 40)
            var d2 = Object.assign({}, root.datos); d2.equipo = j; d2.historiaCpu = h; root.datos = d2
        } else if (clave === "red") {
            var antes = root.redAntes
            root.redAntes = j
            if (antes && j.t > antes.t)
                root.poner("red", { bajada: (j.rx - antes.rx) * 8 / 1e6 / (j.t - antes.t), subida: (j.tx - antes.tx) * 8 / 1e6 / (j.t - antes.t) })
        } else if (clave === "control") {
            var d3 = Object.assign({}, root.datos); d3.control = j; d3.musica = j.musica || {}; root.datos = d3
        } else if (clave === "juego") {
            root.poner("juego", !!j.activo)
        } else {
            root.poner(clave, j)
        }
    }
    property var redAntes: null
    function pedir(clave, orden) {
        if (orden === "aurora-estado " + clave) servicio.pedir(clave)
        else datosW.connectSource(orden + " # w:" + clave)
    }
    function pedirTodo() {
        pedir("agua", "aurora-widgets agua")
        if (tiene("evento")) pedir("evento", "aurora-widgets evento")
        if (tiene("equipo")) pedir("equipo", "aurora-estado equipo")
        if (tiene("musica") || tiene("rapidos")) pedir("control", "aurora-control estado")
        if (tiene("rapidos")) pedir("juego", "aurora-widgets juego")
        if (tiene("movil") || tiene("rapidos")) pedir("movil", "aurora-widgets movil")
        if (tiene("portapapeles")) pedir("portapapeles", "aurora-estado portapapeles")
        if (tiene("proyectos")) pedir("proyectos", "aurora-estado proyectos")
        if (tiene("red")) pedir("red", "aurora-estado red")
    }
    Timer { interval: 1000; repeat: true; running: root.viendo; onTriggered: root.poner("hora", new Date()) }
    Timer { interval: 3000; repeat: true; running: root.viendo && (root.tiene("musica") || root.tiene("rapidos") || root.abierta === "rapidos")
        onTriggered: root.pedir("control", "aurora-control estado") }
    Timer { interval: 4000; repeat: true; running: root.viendo && (root.tiene("equipo") || root.abierta === "equipo")
        onTriggered: root.pedir("equipo", "aurora-estado equipo") }
    Timer { interval: 2000; repeat: true; running: root.viendo && root.tiene("red"); onTriggered: root.pedir("red", "aurora-estado red") }
    Timer { interval: 5000; repeat: true; running: root.viendo && (root.tiene("portapapeles") || root.abierta === "portapapeles")
        onTriggered: root.pedir("portapapeles", "aurora-estado portapapeles") }
    Timer { interval: 60000; repeat: true; running: root.viendo
        onTriggered: {
            if (root.tiene("evento")) root.pedir("evento", "aurora-widgets evento")
            if (root.tiene("proyectos")) root.pedir("proyectos", "aurora-estado proyectos")
        } }
    Timer { interval: 15000; repeat: true; running: root.viendo && (root.tiene("movil") || root.tiene("rapidos"))
        onTriggered: { root.pedir("movil", "aurora-widgets movil"); if (root.tiene("rapidos")) root.pedir("juego", "aurora-widgets juego") } }

    // --- acciones ---
    P5Support.DataSource { id: orden; engine: "executable"; connectedSources: []
        onNewData: (f, d) => {
            disconnectSource(f)
            if (f.indexOf("aurora-widgets agua") === 0) { try { root.poner("agua", JSON.parse(d["stdout"])) } catch (e) {} }
        } }
    function ejecutar(o) { orden.connectSource(o + " # " + Date.now()) }
    function comillas(t) { return "'" + String(t).replace(/'/g, "'\\''") + "'" }
    Timer { id: refrescarControl; interval: 400; onTriggered: { root.pedir("control", "aurora-control estado"); root.pedir("juego", "aurora-widgets juego") } }

    function accionWidget(w, q, v) {
        switch (q) {
        case "volver": ponerModo("apps"); return
        case "control":
            if (v === "juego") ejecutar("aurora-juego")
            else if (v === "dictado") { ventana.cerrar(); ejecutar("aurora-dictado") }
            else if (v === "captura") { ventana.cerrar(); ejecutar("sh -c 'sleep 0.4; exec aurora-captura'") }
            else if (v === "movil") { ventana.cerrar(); ejecutar("aurora-movil") }
            else ejecutar("aurora-control " + v)
            refrescarControl.restart()
            return
        case "volumen": case "brillo": ejecutar("aurora-control " + q + " " + parseInt(v)); refrescarControl.restart(); return
        case "musica":
            ejecutar("aurora-control musica " + (["play", "siguiente", "anterior", "abrir"].indexOf(v) >= 0 ? v : "abrir"))
            refrescarControl.restart(); return
        case "evento":
            var e = datos.evento || {}
            if (e.hay && e.enlace) ejecutar("xdg-open " + comillas(e.enlace))
            else if (e.conectado) ejecutar("xdg-open https://calendar.google.com")
            else ejecutar("aurora-isla calendario")
            return
        case "foco": focoMarcha = !focoMarcha; return
        case "foco-minutos":
            if (focoMarcha) return
            Plasmoid.configuration.focoMinutos = Math.max(5, Math.min(90, focoMin + parseInt(v)))
            focoQuedan = focoMin * 60; actualizarFoco(); return
        case "vista": vistaQuedan = 1200; actualizarVista(); return
        case "auraxia": ejecutar("auraxia"); return
        case "movil": ejecutar("aurora-movil"); return
        case "agua":
            ejecutar("aurora-widgets agua " + (v === "posponer" ? "posponer 15" : (v === "menos" ? "menos" : "mas")))
            if (ventana.aviso) ventana.cerrar()
            aguaUltimo = Date.now()
            return
        case "copiar": ejecutar("sh -c " + comillas("printf %s " + comillas(v) + " | wl-copy")); ventana.cerrar(); return
        case "proyecto": ejecutar("code " + comillas(v)); ventana.cerrar(); return
        case "poner": if (!tiene(v)) Plasmoid.configuration.widgets = lista.concat([v]); return
        case "quitar": quitarWidget(v); return
        case "editar": ventana.cerrar(); ponerModo("widgets"); editando = true; return
        }
    }
    function quitarWidget(w) {
        var l = lista.filter(x => x !== w)
        Plasmoid.configuration.widgets = l
    }
    function moverWidget(a, b) {
        var l = lista.slice()
        var x = l.splice(a, 1)[0]
        l.splice(b, 0, x)
        Plasmoid.configuration.widgets = l
    }

    // --- Foco (como el widget Foco del escritorio, y también lo enseña la isla) ---
    readonly property int focoMin: Plasmoid.configuration.focoMinutos || 25
    property int focoQuedan: focoMin * 60
    property bool focoMarcha: false
    function actualizarFoco() { poner("foco", { quedan: focoQuedan, total: focoMin * 60, enMarcha: focoMarcha }) }
    onFocoMarchaChanged: {
        actualizarFoco()
        ejecutar(focoMarcha ? "aurora-isla foco " + focoQuedan + " " + (focoMin * 60) : "aurora-isla foco fin")
    }
    Timer { interval: 1000; repeat: true; running: root.focoMarcha
        onTriggered: {
            root.focoQuedan--
            if (root.focoQuedan <= 0) {
                root.focoMarcha = false
                root.focoQuedan = root.focoMin * 60
                root.ejecutar("aurora-isla aviso 'Foco terminado' 'Buen trabajo. Tómate 5 minutos de descanso.'")
            }
            root.actualizarFoco()
        } }

    // --- Descanso de vista (20-20-20): cada 20 min, aviso en la isla ---
    property int vistaQuedan: 1200
    function actualizarVista() { poner("vista", { quedan: vistaQuedan, total: 1200 }) }
    Timer { interval: 10000; repeat: true; running: root.tiene("vista")
        onTriggered: {
            root.vistaQuedan -= 10
            if (root.vistaQuedan <= 0) {
                root.vistaQuedan = 1200
                if (!root.datos.juego) root.ejecutar("aurora-isla aviso 'Descansa la vista' 'Mira algo lejos durante 20 segundos.'")
            }
            if (root.viendo) root.actualizarVista()
        } }

    // --- Beber agua: aviso cada «aguaCada» minutos, de 9:00 a 22:00, si no has llegado a la meta ---
    property double aguaUltimo: Date.now()
    Timer { interval: 60000; repeat: true; running: root.tiene("agua") && Plasmoid.configuration.aguaCada > 0; triggeredOnStart: true
        onTriggered: aguaLeer.connectSource("aurora-widgets agua # " + Date.now()) }
    P5Support.DataSource { id: aguaLeer; engine: "executable"; connectedSources: []
        onNewData: (f, d) => {
            disconnectSource(f)
            var a; try { a = JSON.parse(d["stdout"]) } catch (e) { return }
            root.poner("agua", a)
            var ahora = new Date(), h = ahora.getHours()
            var toca = Date.now() - root.aguaUltimo >= Plasmoid.configuration.aguaCada * 60000
                       && Date.now() / 1000 >= (a.proximo || 0) && a.vasos < a.meta && h >= 9 && h < 22
            if (!toca || root.datos.juego) return
            root.aguaUltimo = Date.now()
            if (root.modo === "widgets" && root.dockItem) {
                var t = root.dockItem.filaWidgets.tarjeta("agua")
                if (t) { root.abrirVentana("agua", t, true); return }
            }
            root.ejecutar("aurora-isla aviso 'Hora de beber agua' " + root.comillas("Llevas " + a.vasos + " de " + a.meta + " vasos hoy"))
        } }

    // --- ventanita de cristal ---
    function abrirVentana(que, item, esAviso) {
        if (que === "volver") return
        if (ventana.visible && ventana.que === que && !esAviso) { ventana.cerrar(); return }
        // el panel de widgets sale centrado encima del dock
        if (que === "galeria" && dockItem) item = dockItem.filaWidgets
        // si ya había otra abierta, se cierra antes: así Plasma vuelve a medir y colocar la ventana
        if (ventana.visible) ventana.visible = false
        ventana.que = que
        ventana.aviso = !!esAviso
        ventana.ancla = item
        ventana.visualParent = item
        if (que === "equipo") pedir("equipo", "aurora-estado equipo")
        if (que === "rapidos") { pedir("control", "aurora-control estado"); pedir("movil", "aurora-widgets movil") }
        if (que === "portapapeles") pedir("portapapeles", "aurora-estado portapapeles")
        if (que === "galeria") { pedir("control", "aurora-control estado"); pedir("equipo", "aurora-estado equipo") }
        cristalV.ajustar()          // tamaño de este contenido (no el de la ventanita anterior)
        ventana.visible = true
        ventana.requestActivate()
        cristalV.aparecer()
        if (esAviso) cerrarAviso.restart()
    }
    Timer { id: cerrarAviso; interval: 60000; onTriggered: if (ventana.aviso) ventana.cerrar() }
    PlasmaCore.Dialog {
        id: ventana
        property string que: ""
        property bool aviso: false
        property Item ancla: null
        function cerrar() { visible = false }
        location: PlasmaCore.Types.BottomEdge
        type: PlasmaCore.Dialog.PopupMenu
        flags: Qt.WindowStaysOnTopHint
        backgroundHints: PlasmaCore.Dialog.NoBackground
        hideOnWindowDeactivate: !aviso
        onVisibleChanged: if (!visible) { que = ""; aviso = false }
        mainItem: VentanaCristal {
            id: cristalV
            oscuro: root.oscuro
            fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo-cristal.png"
            anchoContenido: paneles.implicitWidth
            altoContenido: paneles.implicitHeight
            conPico: ventana.que !== "galeria"
            // el piquito apunta al centro del widget pulsado
            picoX: {
                ventana.x; ventana.width; ventana.visible
                if (!ventana.ancla || !ventana.ancla.Window.window) return width / 2
                var g = ventana.ancla.mapToGlobal(ventana.ancla.width / 2, 0)
                return g.x - ventana.x - 6
            }
            focus: true
            Keys.onEscapePressed: ventana.cerrar()
            Paneles {
                id: paneles
                anchors.fill: parent
                que: ventana.que
                datos: root.datos
                oscuro: root.oscuro
                enDock: root.lista
                aviso: ventana.aviso
                onAccion: (q, v) => root.accionWidget(ventana.que, q, v)
                onCerrar: ventana.cerrar()
            }
        }
    }

    // Menú del clic derecho: cristal de Aurora pegado encima del icono, con piquito hacia él
    // (antes era el menú genérico de Plasma y en Wayland salía lejos, arriba a la derecha).
    PlasmaCore.Dialog {
        id: menu
        property int i: -1
        property int orig: -1
        property Item ancla: null
        property var opciones: []
        function abrir(i, item) {
            if (ventana.visible) ventana.cerrar()
            previas.quitar()
            if (visible) visible = false
            menu.orig = i
            menu.i = root.real(i)
            var A = TaskManager.AbstractTasksModel
            var lanzador = root.dato(menu.i, A.IsLauncher) === true
            var fijada = root.dato(i, A.IsLauncher) === true || root.dato(i, A.HasLauncher) === true
            var o = []
            if (!lanzador) o.push(["Nueva ventana", "nueva", "nueva"])
            o.push(fijada ? ["Quitar del Dock", "fijar", "quitar"] : ["Mantener en el Dock", "fijar", "fijar"])
            if (!lanzador) { o.push("-"); o.push(["Salir", "salir", "cerrarapp"]) }
            menu.opciones = o
            menu.ancla = item
            menu.visualParent = item
            cristalM.ajustar()
            menu.visible = true
            menu.requestActivate()
            cristalM.aparecer()
        }
        function elegir(que) {
            menu.visible = false
            var A = TaskManager.AbstractTasksModel
            if (que === "nueva") modeloTareas.requestNewInstance(root.indice(menu.i))
            else if (que === "salir") modeloTareas.requestClose(root.indice(menu.i))
            else if (que === "fijar") {
                var o = menu.orig
                if (root.dato(o, A.IsLauncher) === true || root.dato(o, A.HasLauncher) === true)
                    modeloTareas.requestRemoveLauncher(root.dato(o, A.LauncherUrlWithoutIcon))
                else
                    modeloTareas.requestAddLauncher(root.dato(o, A.LauncherUrl))
            }
        }
        location: PlasmaCore.Types.BottomEdge
        type: PlasmaCore.Dialog.PopupMenu
        flags: Qt.WindowStaysOnTopHint
        backgroundHints: PlasmaCore.Dialog.NoBackground
        hideOnWindowDeactivate: true
        mainItem: VentanaCristal {
            id: cristalM
            radio: 14
            oscuro: root.oscuro
            fondo: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo-cristal.png"
            anchoContenido: opcionesM.implicitWidth
            altoContenido: opcionesM.implicitHeight
            picoX: {
                menu.x; menu.width; menu.visible
                if (!menu.ancla || !menu.ancla.Window.window) return width / 2
                var g = menu.ancla.mapToGlobal(menu.ancla.width / 2, 0)
                return g.x - menu.x - 6
            }
            focus: true
            Keys.onEscapePressed: menu.visible = false
            MenuAurora {
                id: opcionesM
                anchors.fill: parent
                ancho: 206
                opciones: menu.opciones
                oscuro: root.oscuro
                acento: Kirigami.Theme.highlightColor
                onElegido: (id) => menu.elegir(id)
            }
        }
    }
}
