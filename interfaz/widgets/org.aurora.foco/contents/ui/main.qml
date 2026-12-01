import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Widget «Foco»: temporizador para concentrarte. Clic: empezar / pausar.
// Rueda del ratón (parado): cambiar los minutos. Doble clic: volver a empezar.
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground
    property int minutos: 25
    property int quedan: minutos * 60
    property bool enMarcha: false

    P5Support.DataSource { id: exe; engine: "executable"; connectedSources: []; onNewData: (f) => disconnectSource(f) }
    Timer {
        interval: 1000; repeat: true; running: root.enMarcha
        onTriggered: {
            root.quedan--
            if (root.quedan <= 0) {
                root.enMarcha = false
                root.quedan = root.minutos * 60
                exe.connectSource("aurora-isla aviso 'Foco terminado' 'Buen trabajo. Tómate 5 minutos de descanso.'")
            }
        }
    }
    function texto(s) { var m = Math.floor(s / 60), x = s % 60; return m + ":" + (x < 10 ? "0" : "") + x }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 7
        Layout.minimumHeight: Kirigami.Units.gridUnit * 7
        Layout.preferredWidth: Kirigami.Units.gridUnit * 9
        Layout.preferredHeight: Kirigami.Units.gridUnit * 9

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            PC3.Label { text: "FOCO"; opacity: 0.6; font.weight: Font.DemiBold; font.letterSpacing: 1; font.pointSize: Kirigami.Theme.smallFont.pointSize }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                readonly property real lado: Math.min(width, height)
                Shape {
                    anchors.centerIn: parent
                    width: parent.lado; height: width
                    preferredRendererType: Shape.CurveRenderer
                    readonly property real progreso: 1 - root.quedan / (root.minutos * 60)
                    ShapePath {
                        strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.12); strokeWidth: 5; fillColor: "transparent"
                        PathAngleArc { centerX: parent.width / 2; centerY: parent.height / 2; radiusX: parent.width / 2 - 4; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {
                        strokeWidth: 5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        strokeColor: "#8B5CFF"
                        PathAngleArc {
                            centerX: parent.width / 2; centerY: parent.height / 2; radiusX: parent.width / 2 - 4; radiusY: radiusX
                            startAngle: -90; sweepAngle: Math.max(0.5, 360 * parent.parent.progreso)
                        }
                    }
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 0
                    PC3.Label { Layout.alignment: Qt.AlignHCenter; text: root.texto(root.quedan); font.weight: Font.DemiBold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6; font.features: { "tnum": 1 } }
                    PC3.Label {
                        Layout.alignment: Qt.AlignHCenter; opacity: 0.6; font.pointSize: Kirigami.Theme.smallFont.pointSize
                        text: root.enMarcha ? "de " + root.minutos + " min" : (root.quedan < root.minutos * 60 ? "en pausa" : "clic para empezar")
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.enMarcha = !root.enMarcha
                    onDoubleClicked: { root.enMarcha = false; root.quedan = root.minutos * 60 }
                    onWheel: (w) => {
                        if (root.enMarcha) return
                        root.minutos = Math.max(5, Math.min(90, root.minutos + (w.angleDelta.y > 0 ? 5 : -5)))
                        root.quedan = root.minutos * 60
                    }
                }
            }
        }
    }
}
