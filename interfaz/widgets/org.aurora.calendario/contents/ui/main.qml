import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

// Widget «Calendario»: el mes actual con hoy marcado (pulsa las flechas para cambiar de mes)
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    // con cristal esmerilado (Cristal.qml) el widget pinta su propio fondo
    Plasmoid.backgroundHints: (fullRepresentationItem && fullRepresentationItem.activo)
        ? PlasmaCore.Types.NoBackground
        : (PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground)

    property date hoy: new Date()
    property int desfase: 0
    readonly property date mes: new Date(hoy.getFullYear(), hoy.getMonth() + desfase, 1)
    readonly property var nombres: ["ENERO", "FEBRERO", "MARZO", "ABRIL", "MAYO", "JUNIO", "JULIO",
                                    "AGOSTO", "SEPTIEMBRE", "OCTUBRE", "NOVIEMBRE", "DICIEMBRE"]
    Timer { interval: 60000; running: true; repeat: true; onTriggered: root.hoy = new Date() }

    fullRepresentation: Cristal {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 9 + (activo ? relleno * 2 : 0)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 9 + (activo ? relleno * 2 : 0)
        Layout.preferredWidth: Kirigami.Units.gridUnit * 10 + (activo ? relleno * 2 : 0)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 10 + (activo ? relleno * 2 : 0)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            RowLayout {
                PC3.Label {
                    Layout.fillWidth: true
                    text: root.nombres[root.mes.getMonth()] + (root.mes.getFullYear() !== root.hoy.getFullYear() ? " " + root.mes.getFullYear() : "")
                    color: "#C84CF5"
                    font.weight: Font.Bold
                    font.letterSpacing: 1
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                }
                PC3.ToolButton { icon.name: "go-previous"; implicitWidth: Kirigami.Units.gridUnit * 1.3; implicitHeight: implicitWidth; onClicked: root.desfase-- }
                PC3.ToolButton { icon.name: "go-next"; implicitWidth: Kirigami.Units.gridUnit * 1.3; implicitHeight: implicitWidth; onClicked: root.desfase++ }
            }
            Grid {
                id: cuadricula
                columns: 7
                Layout.fillWidth: true
                Layout.fillHeight: true
                readonly property real celda: Math.min(width / 7, height / 7)
                Repeater {
                    model: ["L", "M", "X", "J", "V", "S", "D"]
                    delegate: PC3.Label {
                        required property string modelData
                        width: cuadricula.width / 7; height: cuadricula.celda
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: modelData; opacity: 0.5; font.weight: Font.DemiBold
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                    }
                }
                Repeater {
                    model: 42
                    delegate: Item {
                        required property int index
                        readonly property int primero: (root.mes.getDay() + 6) % 7
                        readonly property int dia: index - primero + 1
                        readonly property int diasMes: new Date(root.mes.getFullYear(), root.mes.getMonth() + 1, 0).getDate()
                        readonly property bool valido: dia >= 1 && dia <= diasMes
                        readonly property bool esHoy: valido && root.desfase === 0 && dia === root.hoy.getDate()
                        visible: index < 35 || primero + diasMes > 35
                        width: cuadricula.width / 7; height: cuadricula.celda
                        Forma {
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height) * 0.86; height: width
                            visible: parent.esHoy
                            colores: ["#3FE0FF", "#8B5CFF", "#E040FB"]
                        }
                        PC3.Label {
                            anchors.centerIn: parent
                            text: parent.valido ? parent.dia : ""
                            color: parent.esHoy ? "white" : Kirigami.Theme.textColor
                            font.weight: parent.esHoy ? Font.Bold : Font.Normal
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                        }
                    }
                }
            }
        }
    }
}
