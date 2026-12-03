import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Widget «Proyectos recientes»: tus carpetas con Git, abre en VS Code con un clic
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    // con cristal esmerilado (Cristal.qml) el widget pinta su propio fondo
    Plasmoid.backgroundHints: (fullRepresentationItem && fullRepresentationItem.activo)
        ? PlasmaCore.Types.NoBackground
        : (PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground)

    property var datos: ({})
    property bool cargado: false
    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, d) => {
            if (fuente.indexOf("aurora-estado") === 0) {
                try { root.datos = JSON.parse(d["stdout"]); root.cargado = true } catch (e) {}
            }
            disconnectSource(fuente)
        }
        function lanzar(cmd) { connectSource(cmd) }
    }
    Timer {
        interval: 120000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exe.lanzar("aurora-estado proyectos")
    }

    fullRepresentation: Cristal {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14 + (activo ? relleno * 2 : 0)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 6 + (activo ? relleno * 2 : 0)
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18 + (activo ? relleno * 2 : 0)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 9.5 + (activo ? relleno * 2 : 0)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                PC3.Label { text: "PROYECTOS RECIENTES"; opacity: 0.6; font.weight: Font.DemiBold; font.letterSpacing: 1; font.pointSize: Kirigami.Theme.smallFont.pointSize; Layout.fillWidth: true }
                PC3.ToolButton { icon.name: "folder-open"; onClicked: exe.lanzar("bash -c 'mkdir -p \"" + (root.datos.carpeta || "$HOME/Proyectos") + "\" && xdg-open \"" + (root.datos.carpeta || "$HOME/Proyectos") + "\"'"); PC3.ToolTip.text: "Abrir la carpeta Proyectos"; PC3.ToolTip.visible: hovered }
            }

            Repeater {
                model: root.datos.proyectos || []
                delegate: PC3.ItemDelegate {
                    Layout.fillWidth: true
                    onClicked: exe.lanzar("bash -c 'command -v code >/dev/null && code \"" + modelData.ruta + "\" || xdg-open \"" + modelData.ruta + "\"'")
                    PC3.ToolTip.text: "Clic: abrir en VS Code"
                    PC3.ToolTip.visible: hovered
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Icon { source: "folder-git"; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: width }
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            PC3.Label { text: modelData.nombre; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                            PC3.Label {
                                text: "⎇ " + modelData.rama + (modelData.cambios > 0 ? "  ·  " + modelData.cambios + (modelData.cambios === 1 ? " cambio sin guardar" : " cambios sin guardar") : "  ·  todo guardado")
                                opacity: 0.6
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                            }
                        }
                        PC3.Label { text: modelData.cuando; opacity: 0.6; font.pointSize: Kirigami.Theme.smallFont.pointSize }
                    }
                }
            }
            PC3.Label {
                visible: root.cargado && (root.datos.proyectos || []).length === 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.75
                text: "Guarda tus proyectos (webs, automatizaciones…) en la carpeta «Proyectos» y aparecerán aquí. Un clic los abre en VS Code."
            }
            Item { Layout.fillHeight: true }
        }
    }
}
