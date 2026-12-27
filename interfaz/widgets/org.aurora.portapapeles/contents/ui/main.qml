import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Widget «Portapapeles»: lo último que has copiado. Clic en una línea: copiarla otra vez.
// Botones de IA: Auraxia resume, traduce o explica lo último que copiaste.
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    // con cristal esmerilado (Cristal.qml) el widget pinta su propio fondo
    Plasmoid.backgroundHints: (fullRepresentationItem && fullRepresentationItem.activo)
        ? PlasmaCore.Types.NoBackground
        : (PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground)
    property var items: []

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (f) => disconnectSource(f)
    }
    // (si no ha cambiado nada no se toca la lista: así no se vuelve a dibujar)
    Datos { id: fuente; onLlega: (que, j) => { if (JSON.stringify(j.items) !== JSON.stringify(root.items)) root.items = j.items } }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: fuente.pedir("portapapeles") }
    function comillas(t) { return "'" + t.replace(/'/g, "'\\''") + "'" }

    fullRepresentation: Cristal {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14 + (activo ? relleno * 2 : 0)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 9 + (activo ? relleno * 2 : 0)
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18 + (activo ? relleno * 2 : 0)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 10.5 + (activo ? relleno * 2 : 0)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            RowLayout {
                PC3.Label { text: "PORTAPAPELES"; opacity: 0.6; font.weight: Font.DemiBold; font.letterSpacing: 1; font.pointSize: Kirigami.Theme.smallFont.pointSize; Layout.fillWidth: true }
                PC3.Label { text: "Super + V"; opacity: 0.6; font.weight: Font.DemiBold; font.pointSize: Kirigami.Theme.smallFont.pointSize }
            }
            PC3.Label {
                visible: root.items.length === 0
                Layout.fillWidth: true; wrapMode: Text.WordWrap; opacity: 0.6
                text: "Aquí verás lo último que copies (Ctrl+C)."
            }
            Repeater {
                model: root.items
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: Kirigami.Units.gridUnit * 1.9
                    radius: 10
                    color: index === 0 ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                                       : (zona.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent")
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Kirigami.Units.smallSpacing * 2; anchors.rightMargin: Kirigami.Units.smallSpacing * 2
                        PC3.Label {
                            Layout.fillWidth: true; elide: Text.ElideRight; maximumLineCount: 1
                            text: modelData.replace(/\s+/g, " ")
                            font.family: /^[\w.@:\/-]+( [\w.@:\/-]+)*$/.test(modelData) && modelData.length < 60 ? "JetBrains Mono" : Kirigami.Theme.defaultFont.family
                        }
                        Kirigami.Icon { source: "edit-copy"; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: width; opacity: 0.6 }
                    }
                    MouseArea {
                        id: zona
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: exe.connectSource("qdbus6 org.kde.klipper /klipper org.kde.klipper.klipper.setClipboardContents " + root.comillas(modelData))
                    }
                }
            }
            Item { Layout.fillHeight: true }
            RowLayout {
                visible: root.items.length > 0
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: [["✦ Resumir", "Resume esto: "], ["✦ Traducir", "Traduce esto al español: "], ["✦ Explicar", "Explícame esto de forma sencilla: "]]
                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: et.implicitWidth + Kirigami.Units.gridUnit
                        implicitHeight: et.implicitHeight + Kirigami.Units.smallSpacing * 2
                        radius: height / 2
                        color: zb.containsMouse ? Qt.alpha(Kirigami.Theme.highlightColor, 0.25) : Qt.alpha(Kirigami.Theme.textColor, 0.07)
                        PC3.Label { id: et; anchors.centerIn: parent; text: modelData[0]; font.pointSize: Kirigami.Theme.smallFont.pointSize }
                        MouseArea {
                            id: zb; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: exe.connectSource("auraxia --escribir " + root.comillas(modelData[1] + root.items[0]))
                        }
                    }
                }
            }
        }
    }
}
