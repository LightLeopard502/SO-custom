import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5Support

// Nombre de la app activa en negrita (como «Finder» en el Mac). Al pulsarlo: su menú.
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    toolTipMainText: nombre
    toolTipSubText: ""

    TaskManager.TasksModel {
        id: tareas
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
        onActiveTaskChanged: root.actualizar()
        onDataChanged: root.actualizar()
        onCountChanged: root.actualizar()
    }

    P5Support.DataSource { id: exe; engine: "executable"; connectedSources: []; onNewData: (f) => disconnectSource(f) }

    property string nombre: "Escritorio"
    property bool hayApp: false
    property int pid: 0

    function actualizar() {
        const i = tareas.activeTask
        if (i && i.valid) {
            const app = tareas.data(i, TaskManager.AbstractTasksModel.AppName)
            const titulo = tareas.data(i, Qt.DisplayRole)
            nombre = (app && app.length) ? app : (titulo || "Escritorio")
            pid = tareas.data(i, TaskManager.AbstractTasksModel.AppPid) || 0
            hayApp = true
        } else {
            nombre = "Escritorio"; pid = 0; hayApp = false
        }
    }
    Component.onCompleted: actualizar()

    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    function accion(que) {
        root.expanded = false
        const i = tareas.activeTask
        if (que === "ajustes") { exe.connectSource("aurora-ajustes"); return }
        if (que === "apps") { exe.connectSource("aurora-apps"); return }
        if (que === "fondo") { exe.connectSource("aurora-ajustes fondo"); return }
        if (["carpeta", "documento", "pegar", "editar", "mostrar"].indexOf(que) >= 0) {
            exe.connectSource("aurora-control escritorio " + que); return
        }
        if (!i || !i.valid) return
        if (que === "ocultar") tareas.requestToggleMinimized(i)
        else if (que === "maximizar") tareas.requestToggleMaximized(i)
        else if (que === "completa") tareas.requestToggleFullScreen(i)
        else if (que === "cerrar") tareas.requestClose(i)
        else if (que === "forzar" && root.pid > 0) exe.connectSource("kill -9 " + root.pid)
    }

    // [texto, id, icono, atajo]  ("-" = separador)
    readonly property var opciones: root.hayApp ? [
        ["Ocultar " + root.nombre, "ocultar", "ocultar"],
        ["Maximizar / restaurar", "maximizar", "maximizar"],
        ["Pantalla completa", "completa", "completa"],
        "-",
        ["Cerrar ventana", "cerrar", "cerrar", "Alt+F4"],
        ["Forzar salida de " + root.nombre, "forzar", "forzar"],
        "-",
        ["Ajustes…", "ajustes", "ajuste"]
    ] : [
        ["Nueva carpeta", "carpeta", "carpeta"],
        ["Nuevo documento de texto", "documento", "doc"],
        ["Pegar", "pegar", "pegar", "Ctrl+V"],
        "-",
        ["Cambiar fondo…", "fondo", "fondo"],
        ["Modo edición", "editar", "lapiz"],
        ["Mostrar escritorio", "mostrar", "escritorio", "Super+Ctrl+D"],
        "-",
        ["Aplicaciones", "apps", "apps"],
        ["Ajustes…", "ajustes", "ajuste"]
    ]

    compactRepresentation: MouseArea {
        id: boton
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Layout.minimumWidth: etiqueta.implicitWidth + Kirigami.Units.smallSpacing * 3
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Rectangle {
            anchors.centerIn: parent
            width: parent.width; height: Math.round(parent.height * 0.82); radius: 6
            color: Kirigami.Theme.textColor
            opacity: root.expanded ? 0.14 : (boton.containsMouse ? 0.07 : 0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        PC3.Label {
            id: etiqueta
            anchors.centerIn: parent
            text: root.nombre
            font.weight: Font.Bold
            elide: Text.ElideRight
            width: Math.min(implicitWidth, Kirigami.Units.gridUnit * 14)
        }
    }

    // Menú compacto con el estilo de Aurora (MenuAurora.qml): mide lo que ocupan sus opciones,
    // así Plasma ya no lo estira (antes salían huecos enormes entre «Aplicaciones» y «Preferencias»)
    // Ojo: el menú cambia de largo (app abierta o escritorio) y la ventanita de Plasma se quedaba
    // con el tamaño de la vez anterior (salía cortado). Al abrirlo se le vuelve a decir el tamaño.
    fullRepresentation: Item {
        id: caja
        property int extra: 0
        readonly property int anchoMenu: menu.implicitWidth
        readonly property int altoMenu: menu.implicitHeight + extra
        implicitWidth: anchoMenu; implicitHeight: altoMenu
        Layout.preferredWidth: anchoMenu
        Layout.preferredHeight: altoMenu
        Layout.minimumWidth: anchoMenu
        Layout.minimumHeight: altoMenu
        Layout.maximumWidth: anchoMenu
        Layout.maximumHeight: altoMenu
        function reajustar() { extra = 1; vuelta.restart() }
        Timer { id: vuelta; interval: 40; onTriggered: caja.extra = 0 }
        Connections {
            target: root
            function onExpandedChanged() { if (root.expanded) caja.reajustar() }
            function onOpcionesChanged() { caja.reajustar() }
        }
        MenuAurora {
            id: menu
            anchors.fill: parent
            opciones: root.opciones
            oscuro: root.oscuro
            acento: Kirigami.Theme.highlightColor
            onElegido: (id) => root.accion(id)
        }
    }
}
