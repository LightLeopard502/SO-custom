import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Menú del logo de Aurora (arriba a la izquierda), como el menú  del Mac
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    Plasmoid.icon: "aurora-logo"
    toolTipMainText: "Aurora"
    toolTipSubText: "Apagar, reiniciar, suspender, preferencias..."

    P5Support.DataSource { id: exe; engine: "executable"; connectedSources: []; onNewData: (f) => disconnectSource(f) }
    function lanzar(cmd) { root.expanded = false; exe.connectSource(cmd) }

    // [texto, orden, icono]  ("-" = separador)
    readonly property var opciones: [
        ["Acerca de este equipo", "kinfocenter", "help-about"],
        ["Preferencias del sistema…", "systemsettings", "preferences-system"],
        ["Aplicaciones", "aurora-apps", "aurora-apps"],
        "-",
        ["Suspender", "systemctl suspend", "system-suspend"],
        ["Reiniciar…", "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptReboot", "system-reboot"],
        ["Apagar…", "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptShutDown", "system-shutdown"],
        "-",
        ["Bloquear pantalla", "loginctl lock-session", "system-lock-screen"],
        ["Cerrar sesión…", "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptLogout", "system-log-out"]
    ]

    compactRepresentation: MouseArea {
        id: boton
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Layout.minimumWidth: Kirigami.Units.iconSizes.small
        Layout.preferredWidth: height
        Rectangle {
            anchors.centerIn: parent
            width: parent.height * 0.95; height: width; radius: 6
            color: Kirigami.Theme.textColor
            opacity: root.expanded ? 0.16 : (boton.containsMouse ? 0.09 : 0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.round(parent.height * 0.6); height: width
            source: "aurora-logo"
            // monocromo, del color del texto (como la manzana del Mac)
            isMask: true
            color: Kirigami.Theme.textColor
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 13
        Layout.preferredWidth: Kirigami.Units.gridUnit * 14
        spacing: 1
        Repeater {
            model: root.opciones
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
                        implicitHeight: Kirigami.Units.gridUnit * 1.7
                        radius: 7
                        color: zona.containsMouse ? Kirigami.Theme.highlightColor : "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                            anchors.rightMargin: Kirigami.Units.smallSpacing * 2
                            spacing: Kirigami.Units.smallSpacing * 2
                            Kirigami.Icon {
                                source: modelData[2]
                                Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: width
                                isMask: zona.containsMouse
                                color: Kirigami.Theme.highlightedTextColor
                            }
                            PC3.Label {
                                Layout.fillWidth: true
                                text: modelData[0]
                                color: zona.containsMouse ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                            }
                        }
                        MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; onClicked: root.lanzar(modelData[1]) }
                    }
                }
            }
        }
    }
}
