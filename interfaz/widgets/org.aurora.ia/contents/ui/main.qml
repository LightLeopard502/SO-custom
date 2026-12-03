import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Widget «Auraxia»: saludo, sugerencias de un clic y estado de la IA local
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    // con cristal esmerilado (Cristal.qml) el widget pinta su propio fondo
    Plasmoid.backgroundHints: (fullRepresentationItem && fullRepresentationItem.activo)
        ? PlasmaCore.Types.NoBackground
        : (PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground)

    property var datos: ({})
    property string nombre: ""
    readonly property var sugerencias: ["Resumir un PDF", "Crear un script de Python", "Conectarme a mi VPS"]

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, d) => {
            if (fuente.indexOf("aurora-estado") === 0) {
                try { root.datos = JSON.parse(d["stdout"]) } catch (e) {}
            } else if (fuente.indexOf("getent") >= 0) {
                var g = (d["stdout"] || "").split(":")[4] || ""
                root.nombre = g.split(",")[0].split(" ").slice(0, 2).join(" ")
            }
            disconnectSource(fuente)
        }
        function lanzar(cmd) { connectSource(cmd) }
    }
    Component.onCompleted: exe.lanzar("sh -c 'getent passwd $(id -un)'")
    Timer {
        interval: 15000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: exe.lanzar("aurora-estado ia")
    }
    function saludo() {
        var h = new Date().getHours()
        var s = h < 6 ? "Buenas noches" : h < 13 ? "Buenos días" : h < 21 ? "Buenas tardes" : "Buenas noches"
        return s + (nombre ? ", " + nombre : "") + ". ¿Qué hacemos hoy?"
    }

    fullRepresentation: Cristal {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 15 + (activo ? relleno * 2 : 0)
        Layout.minimumHeight: Kirigami.Units.gridUnit * 11 + (activo ? relleno * 2 : 0)
        Layout.preferredWidth: Kirigami.Units.gridUnit * 19 + (activo ? relleno * 2 : 0)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 13 + (activo ? relleno * 2 : 0)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing * 1.5

            RowLayout {
                spacing: Kirigami.Units.smallSpacing * 2
                Kirigami.Icon { source: "aurora-auraxia"; Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: width }
                ColumnLayout {
                    spacing: 0
                    PC3.Label { text: "Auraxia"; font.weight: Font.DemiBold; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15 }
                    PC3.Label {
                        opacity: 0.6
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        text: root.datos.ollama ? "Asistente del sistema · IA local lista" : "Asistente del sistema"
                    }
                }
            }
            PC3.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                font.weight: Font.Medium
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                text: root.saludo()
            }
            Repeater {
                model: root.sugerencias
                delegate: Rectangle {
                    required property string modelData
                    Layout.fillWidth: true
                    implicitHeight: fila.implicitHeight + Kirigami.Units.smallSpacing * 2.5
                    radius: 10
                    color: zona.containsMouse ? Qt.alpha(Kirigami.Theme.highlightColor, 0.22) : Qt.alpha(Kirigami.Theme.textColor, 0.06)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    RowLayout {
                        id: fila
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left; anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                        Rectangle { width: 5; height: 5; radius: 3; color: Kirigami.Theme.highlightColor }
                        PC3.Label { text: modelData }
                    }
                    MouseArea {
                        id: zona
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: exe.lanzar("auraxia --escribir '" + modelData + "'")
                    }
                }
            }
            Item { Layout.fillHeight: true }
            Forma {
                implicitWidth: boton.implicitWidth + Kirigami.Units.gridUnit * 1.4
                implicitHeight: boton.implicitHeight + Kirigami.Units.smallSpacing * 2.5
                horizontal: true
                colores: ["#8B5CFF", "#B24CF5"]
                opacity: zonaBoton.pressed ? 0.8 : 1
                PC3.Label { id: boton; anchors.centerIn: parent; text: "Preguntar  ·  Super+A"; color: "white"; font.weight: Font.DemiBold }
                MouseArea { id: zonaBoton; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: exe.lanzar("auraxia --mostrar") }
            }
        }
    }
}
