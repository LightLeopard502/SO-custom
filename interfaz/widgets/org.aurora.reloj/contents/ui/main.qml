import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Fecha y hora de la barra de Aurora («sáb 5 dic  16:40»). Al pulsarla sale el calendario del mes
// con tus eventos de Google Calendar (Panel.qml). Sustituye al reloj de Plasma.
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    toolTipMainText: Qt.locale().toString(ahora, "dddd d 'de' MMMM 'de' yyyy")
    toolTipSubText: ""
    Plasmoid.icon: "view-calendar"
    property date ahora: new Date()
    property var datos: ({})
    property string mesVisto: ""
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    // cada segundo solo cerca del cambio de minuto (ahorra trabajo)
    Timer { interval: 1000 * (60 - new Date().getSeconds()) > 2000 ? 2000 : 1000; repeat: true; running: true
            onTriggered: root.ahora = new Date() }

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, d) => {
            if (fuente.indexOf("aurora-isla eventos") === 0) {
                try { root.datos = JSON.parse(d["stdout"]) } catch (e) {}
            }
            disconnectSource(fuente)
        }
    }
    function pedir(mes) {
        root.mesVisto = mes || Qt.formatDate(new Date(), "yyyy-MM")
        exe.connectSource("aurora-isla eventos " + root.mesVisto)
    }
    onExpandedChanged: if (expanded) pedir("")

    // La ventanita de Plasma guarda el tamaño de la vez anterior: al abrir se le vuelve a decir
    // el tamaño de ahora (si no, sale cortada cuando el contenido ha crecido).
    fullRepresentation: Item {
        id: caja
        property int extra: 0
        readonly property int anchoP: panel.implicitWidth
        readonly property int altoP: panel.implicitHeight + extra
        implicitWidth: anchoP; implicitHeight: altoP
        Layout.preferredWidth: anchoP
        Layout.preferredHeight: altoP
        Layout.minimumWidth: anchoP
        Layout.minimumHeight: altoP
        Layout.maximumWidth: anchoP
        Layout.maximumHeight: altoP
        Timer { id: vuelta; interval: 40; onTriggered: caja.extra = 0 }
        Connections {
            target: root
            function onExpandedChanged() { if (root.expanded) { caja.extra = 1; vuelta.restart() } }
        }
        Panel {
            id: panel
            anchors.fill: parent
            transformOrigin: Item.Top
            scale: root.expanded ? 1 : 0.98
            Behavior on scale { NumberAnimation { duration: root.expanded ? 140 : 0
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.15, 0.5, 0.6, 1, 1, 1] } }
            datos: root.datos
            hoy: root.ahora
            oscuro: root.oscuro
            acento: Kirigami.Theme.highlightColor
            onCambiarMes: (m) => root.pedir(m)
            onAccion: (que, valor) => {
                root.expanded = false
                if (que === "nuevo") {
                    var f = String(valor).replace(/-/g, "")
                    Qt.openUrlExternally("https://calendar.google.com/calendar/r/eventedit?dates=" + f + "T090000/" + f + "T100000")
                } else if (que === "abrir") {
                    Qt.openUrlExternally(valor)
                } else if (que === "conectar") {
                    exe.connectSource("aurora-isla calendario")
                }
            }
        }
        // al abrirlo otra vez, vuelve a hoy
        Connections { target: root; function onExpandedChanged() { if (root.expanded) { panel.desfase = 0; panel.elegido = "" } } }
    }

    // En la barra: «sáb 5 dic  16:40», misma letra que el resto de la barra
    compactRepresentation: MouseArea {
        id: boton
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Layout.minimumWidth: texto.implicitWidth + 16
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Rectangle {
            anchors.centerIn: parent
            width: parent.width; height: Math.round(parent.height * 0.82); radius: 6
            color: Kirigami.Theme.textColor
            opacity: root.expanded ? 0.14 : (boton.containsMouse ? 0.07 : 0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Text {
            id: texto
            anchors.centerIn: parent
            text: Qt.locale().toString(root.ahora, "ddd d MMM").replace(/\./g, "") + " " + Qt.formatTime(root.ahora, "HH:mm")
            color: Kirigami.Theme.textColor
            font.family: "Inter"; font.weight: Font.DemiBold
            font.pixelSize: Math.max(12, Math.round(parent.height * 0.48))
            font.features: { "tnum": 1 }
        }
    }
}
