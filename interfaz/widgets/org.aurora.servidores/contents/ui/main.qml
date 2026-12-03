import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Widget «Servidores»: estado de tus VPS (por ejemplo, el de n8n)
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
        interval: 60000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exe.lanzar("aurora-estado servidores")
    }

    fullRepresentation: Cristal {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14 + (activo ? relleno * 2 : 0)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 6 + (activo ? relleno * 2 : 0)
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18 + (activo ? relleno * 2 : 0)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 9 + (activo ? relleno * 2 : 0)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                PC3.Label { text: "SERVIDORES"; opacity: 0.6; font.weight: Font.DemiBold; font.letterSpacing: 1; font.pointSize: Kirigami.Theme.smallFont.pointSize; Layout.fillWidth: true }
                PC3.ToolButton { icon.name: "configure"; onClicked: exe.lanzar("xdg-open " + (root.datos.config || "")); PC3.ToolTip.text: "Añadir o cambiar servidores"; PC3.ToolTip.visible: hovered }
            }

            Repeater {
                model: root.datos.servidores || []
                delegate: PC3.ItemDelegate {
                    Layout.fillWidth: true
                    onClicked: exe.lanzar("konsole -e ssh " + modelData.host)
                    PC3.ToolTip.text: "Clic: abrir terminal conectada (SSH) a " + modelData.host
                    PC3.ToolTip.visible: hovered
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Rectangle { width: 9; height: 9; radius: 5; color: modelData.ok ? "#34C759" : "#FF453A" }
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            PC3.Label { text: modelData.nombre; font.bold: true }
                            PC3.Label { text: modelData.host; opacity: 0.6; font.pointSize: Kirigami.Theme.smallFont.pointSize }
                        }
                        PC3.Label {
                            visible: modelData.web !== ""
                            text: modelData.web_ok ? "web ✓" : "web ✗"
                            color: modelData.web_ok ? "#34C759" : "#FF453A"
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                        }
                        PC3.Label {
                            text: modelData.ok ? modelData.ping + " ms" : "sin conexión"
                            opacity: 0.75
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                        }
                    }
                }
            }
            ColumnLayout {
                visible: root.cargado && (root.datos.servidores || []).length === 0
                Layout.fillWidth: true
                PC3.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.75
                    text: "Aún no hay servidores. Cuando tengas tu VPS (para n8n), añádelo y aquí verás si está encendido y su ping."
                }
                PC3.Button {
                    text: "Añadir mi VPS"
                    icon.name: "list-add"
                    onClicked: exe.lanzar("xdg-open " + (root.datos.config || ""))
                }
            }
            Item { Layout.fillHeight: true }
        }
    }
}
