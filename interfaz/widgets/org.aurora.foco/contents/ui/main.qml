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
    // con cristal esmerilado (Cristal.qml) el widget pinta su propio fondo
    Plasmoid.backgroundHints: (fullRepresentationItem && fullRepresentationItem.activo)
        ? PlasmaCore.Types.NoBackground
        : (PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground)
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
    // la isla dinámica enseña la cuenta atrás mientras el Foco está en marcha
    onEnMarchaChanged: exe.connectSource(enMarcha ? "aurora-isla foco " + quedan + " " + (minutos * 60) + " #" + Date.now()
                                                  : "aurora-isla foco fin #" + Date.now())
    function texto(s) { var m = Math.floor(s / 60), x = s % 60; return m + ":" + (x < 10 ? "0" : "") + x }

    fullRepresentation: Cristal {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 7 + (activo ? relleno * 2 : 0)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 7 + (activo ? relleno * 2 : 0)
        Layout.preferredWidth: Kirigami.Units.gridUnit * 9 + (activo ? relleno * 2 : 0)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 9 + (activo ? relleno * 2 : 0)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            PC3.Label { text: "FOCO"; opacity: 0.6; font.weight: Font.DemiBold; font.letterSpacing: 1; font.pointSize: Kirigami.Theme.smallFont.pointSize }
            Item {
                id: zonaAro
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                implicitHeight: 0
                clip: true
                // el aro siempre cabe dentro de la tarjeta, sea del tamaño que sea
                readonly property real lado: Math.max(0, Math.min(width, height) - 2)
                readonly property real radio: Math.max(1, lado / 2 - 4)
                readonly property real progreso: 1 - root.quedan / (root.minutos * 60)
                Shape {
                    id: aro
                    anchors.centerIn: parent
                    width: zonaAro.lado; height: zonaAro.lado
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.12); strokeWidth: 5; fillColor: "transparent"
                        PathAngleArc { centerX: aro.width / 2; centerY: aro.height / 2; radiusX: zonaAro.radio; radiusY: zonaAro.radio; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {
                        strokeWidth: 5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        strokeColor: "#8B5CFF"
                        PathAngleArc {
                            centerX: aro.width / 2; centerY: aro.height / 2; radiusX: zonaAro.radio; radiusY: zonaAro.radio
                            startAngle: -90; sweepAngle: Math.max(0.5, 360 * zonaAro.progreso)
                        }
                    }
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 0
                    PC3.Label { Layout.alignment: Qt.AlignHCenter; text: root.texto(root.quedan); font.weight: Font.DemiBold; font.pointSize: Math.max(9, Math.min(Kirigami.Theme.defaultFont.pointSize * 1.6, zonaAro.lado / 7)); font.features: { "tnum": 1 } }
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
