import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Widget «IA local»: estado de Ollama y de la tarjeta gráfica
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground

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
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exe.lanzar("aurora-estado ia")
    }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14
        Layout.minimumHeight: Kirigami.Units.gridUnit * 8
        Layout.preferredWidth: Kirigami.Units.gridUnit * 17
        Layout.preferredHeight: Kirigami.Units.gridUnit * 10
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon { source: "aurora-auraxia"; Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium; Layout.preferredHeight: width }
                PC3.Label { text: "IA local"; font.bold: true; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.1; Layout.fillWidth: true }
                PC3.Button { text: "Auraxia"; icon.name: "aurora-auraxia"; onClicked: exe.lanzar("auraxia"); PC3.ToolTip.text: "Abrir Auraxia (Super+Espacio)"; PC3.ToolTip.visible: hovered }
            }

            RowLayout {
                Rectangle { width: 9; height: 9; radius: 5; color: root.datos.ollama ? "#3ad07a" : "#ff6b6b" }
                PC3.Label {
                    Layout.fillWidth: true
                    text: root.datos.ollama
                          ? ("Ollama activo · " + root.datos.modelos + (root.datos.modelos === 1 ? " modelo" : " modelos"))
                          : "Ollama parado"
                }
            }
            PC3.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                opacity: 0.75
                text: root.datos.cargado ? ("En memoria: " + root.datos.cargado) : "Ningún modelo cargado ahora mismo"
            }
            ColumnLayout {
                visible: (root.datos.vram_total || 0) > 0
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    PC3.Label { text: root.datos.gpu || ""; opacity: 0.75; Layout.fillWidth: true; elide: Text.ElideRight; font.pointSize: Kirigami.Theme.smallFont.pointSize }
                    PC3.Label { text: (root.datos.gpu_uso || 0) + "% uso"; opacity: 0.75; font.pointSize: Kirigami.Theme.smallFont.pointSize }
                }
                PC3.ProgressBar { Layout.fillWidth: true; from: 0; to: root.datos.vram_total || 1; value: root.datos.vram_usada || 0 }
                PC3.Label {
                    text: "Memoria de vídeo: " + ((root.datos.vram_usada || 0) / 1024).toFixed(1) + " de " + ((root.datos.vram_total || 0) / 1024).toFixed(1) + " GB"
                    opacity: 0.6
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                }
            }
            PC3.Label {
                visible: root.cargado && !((root.datos.vram_total || 0) > 0)
                opacity: 0.6
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                text: "No se ve la gráfica NVIDIA (normal en una máquina virtual)."
            }
            Item { Layout.fillHeight: true }
        }
    }
}
