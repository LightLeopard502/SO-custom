import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Widget «Red»: velocidad de bajada y subida en este momento
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    // con cristal esmerilado (Cristal.qml) el widget pinta su propio fondo
    Plasmoid.backgroundHints: (fullRepresentationItem && fullRepresentationItem.activo)
        ? PlasmaCore.Types.NoBackground
        : (PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground)
    property var antes: null
    property real bajada: 0   // Mb/s
    property real subida: 0

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, datos) => {
            try {
                var n = JSON.parse(datos["stdout"])
                if (root.antes) {
                    var dt = Math.max(0.5, n.t - root.antes.t)
                    root.bajada = (n.rx - root.antes.rx) * 8 / 1e6 / dt
                    root.subida = (n.tx - root.antes.tx) * 8 / 1e6 / dt
                }
                root.antes = n
            } catch (e) {}
            disconnectSource(fuente)
        }
    }
    Timer {
        interval: 3000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exe.connectSource("aurora-estado red")
    }
    function bonito(v) { return v >= 100 ? Math.round(v) : v >= 10 ? v.toFixed(0) : v.toFixed(1).replace(".", ",") }

    fullRepresentation: Cristal {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 7 + (activo ? relleno * 2 : 0)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 7 + (activo ? relleno * 2 : 0)
        Layout.preferredWidth: Kirigami.Units.gridUnit * 9 + (activo ? relleno * 2 : 0)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 9 + (activo ? relleno * 2 : 0)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: 2
            PC3.Label { text: "RED"; opacity: 0.6; font.weight: Font.DemiBold; font.letterSpacing: 1; font.pointSize: Kirigami.Theme.smallFont.pointSize }
            Item { implicitHeight: Kirigami.Units.smallSpacing }
            RowLayout {
                PC3.Label { text: "↓"; color: "#34C759"; font.weight: Font.Bold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.4 }
                PC3.Label { text: root.bonito(root.bajada); font.weight: Font.DemiBold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.7 }
            }
            PC3.Label { text: "Mb/s bajada"; opacity: 0.6; font.pointSize: Kirigami.Theme.smallFont.pointSize }
            Item { implicitHeight: Kirigami.Units.smallSpacing }
            RowLayout {
                PC3.Label { text: "↑"; color: "#8B5CFF"; font.weight: Font.Bold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.4 }
                PC3.Label { text: root.bonito(root.subida); font.weight: Font.DemiBold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.7 }
            }
            PC3.Label { text: "Mb/s subida"; opacity: 0.6; font.pointSize: Kirigami.Theme.smallFont.pointSize }
            Item { Layout.fillHeight: true }
        }
    }
}
