import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Widget «Tu equipo»: procesador, memoria y gráfica (se actualiza cada 4 s, gasta casi nada)
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    // con cristal esmerilado (Cristal.qml) el widget pinta su propio fondo
    Plasmoid.backgroundHints: (fullRepresentationItem && fullRepresentationItem.activo)
        ? PlasmaCore.Types.NoBackground
        : (PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground)
    property var d: ({})

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, datos) => {
            try { root.d = JSON.parse(datos["stdout"]) } catch (e) {}
            disconnectSource(fuente)
        }
    }
    Timer {
        interval: 4000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exe.connectSource("aurora-estado equipo")
    }

    component Barra: RowLayout {
        property string nombre
        property real valor: 0      // 0..1
        property string texto
        spacing: Kirigami.Units.smallSpacing * 2
        PC3.Label { text: nombre; opacity: 0.75; Layout.preferredWidth: Kirigami.Units.gridUnit * 2.2 }
        Rectangle {
            Layout.fillWidth: true
            height: 6; radius: 3
            color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
            Forma {
                width: Math.max(height, parent.width * Math.min(1, valor)); height: parent.height
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                horizontal: true
                colores: ["#3FE0FF", "#8B5CFF", "#E040FB"]
                posiciones: [0, 0.6, 1]
            }
        }
        PC3.Label { text: texto; horizontalAlignment: Text.AlignRight; Layout.preferredWidth: Kirigami.Units.gridUnit * 5.5; font.features: { "tnum": 1 } }
    }

    fullRepresentation: Cristal {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 15 + (activo ? relleno * 2 : 0)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 6 + (activo ? relleno * 2 : 0)
        Layout.preferredWidth: Kirigami.Units.gridUnit * 19 + (activo ? relleno * 2 : 0)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 6.5 + (activo ? relleno * 2 : 0)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing * 1.5
            RowLayout {
                PC3.Label { text: "TU EQUIPO"; opacity: 0.6; font.weight: Font.DemiBold; font.letterSpacing: 1; font.pointSize: Kirigami.Theme.smallFont.pointSize; Layout.fillWidth: true }
                PC3.Label {
                    visible: !!root.d.gpu
                    text: (root.d.gpu || "") + (root.d.temp !== null && root.d.temp !== undefined ? " · " + root.d.temp + " °C" : "")
                    opacity: 0.6; font.weight: Font.DemiBold; font.pointSize: Kirigami.Theme.smallFont.pointSize
                }
            }
            Barra { Layout.fillWidth: true; nombre: "CPU"; valor: (root.d.cpu || 0) / 100; texto: (root.d.cpu || 0) + " %" }
            Barra {
                Layout.fillWidth: true; nombre: "RAM"
                valor: (root.d.ram_usada || 0) / (root.d.ram_total || 1)
                texto: (root.d.ram_usada || 0).toFixed(1).replace(".", ",") + " de " + Math.round(root.d.ram_total || 0) + " GB"
            }
            Barra {
                visible: (root.d.vram_total || 0) > 0
                Layout.fillWidth: true; nombre: "GPU"
                valor: (root.d.vram_usada || 0) / (root.d.vram_total || 1)
                texto: "VRAM " + (root.d.vram_usada || 0).toFixed(1).replace(".", ",") + " de " + Math.round(root.d.vram_total || 0) + " GB"
            }
            Item { Layout.fillHeight: true }
        }
    }
}
