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

    function accion(que) {
        root.expanded = false
        const i = tareas.activeTask
        if (que === "ajustes") { exe.connectSource("systemsettings"); return }
        if (que === "apps") { exe.connectSource("aurora-apps"); return }
        if (!i || !i.valid) return
        if (que === "ocultar") tareas.requestToggleMinimized(i)
        else if (que === "maximizar") tareas.requestToggleMaximized(i)
        else if (que === "completa") tareas.requestToggleFullScreen(i)
        else if (que === "cerrar") tareas.requestClose(i)
        else if (que === "forzar" && root.pid > 0) exe.connectSource("kill -9 " + root.pid)
    }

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

    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 12
        Layout.preferredWidth: Kirigami.Units.gridUnit * 13
        spacing: 1
        readonly property var opciones: root.hayApp ? [
            ["Ocultar " + root.nombre, "ocultar"],
            ["Maximizar / restaurar", "maximizar"],
            ["Pantalla completa", "completa"],
            "-",
            ["Cerrar ventana", "cerrar"],
            ["Forzar salida de " + root.nombre, "forzar"],
            "-",
            ["Preferencias del sistema…", "ajustes"]
        ] : [
            ["Aplicaciones", "apps"],
            ["Preferencias del sistema…", "ajustes"]
        ]
        Repeater {
            model: parent.opciones
            delegate: Loader {
                required property var modelData
                Layout.fillWidth: true
                sourceComponent: modelData === "-" ? separador : opcion
                Component {
                    id: separador
                    Item {
                        implicitHeight: Kirigami.Units.smallSpacing * 2 + 1
                        Rectangle { anchors.centerIn: parent; width: parent.width - Kirigami.Units.smallSpacing * 2; height: 1; color: Kirigami.Theme.textColor; opacity: 0.12 }
                    }
                }
                Component {
                    id: opcion
                    Rectangle {
                        implicitHeight: Kirigami.Units.gridUnit * 1.6
                        radius: 6
                        color: zona.containsMouse ? Kirigami.Theme.highlightColor : "transparent"
                        PC3.Label {
                            anchors.fill: parent
                            anchors.leftMargin: Kirigami.Units.smallSpacing * 2.5
                            anchors.rightMargin: Kirigami.Units.smallSpacing * 2
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            text: modelData[0]
                            color: zona.containsMouse ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        }
                        MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: root.accion(modelData[1]) }
                    }
                }
            }
        }
    }
}
