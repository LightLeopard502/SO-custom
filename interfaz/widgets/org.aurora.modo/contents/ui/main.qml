import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Pastilla de la barra de arriba con el modo de Aurora en marcha (aurora-modo):
//  - examen: birrete + cuenta atrás (naranja)
//  - concentración: campana + avisos que esperan (azul)
// Sin modo no ocupa nada.
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    property var estado: ({})
    readonly property string modo: estado.modo || ""
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor) === Kirigami.ColorUtils.Light
    readonly property bool examen: modo === "examen" && (estado.fin || 0) > 0
    readonly property bool espera: modo === "concentracion" && (estado.avisos || 0) > 0
    readonly property bool visible_: examen || espera
    property int quedan: 0

    P5Support.DataSource {
        id: exe; engine: "executable"; connectedSources: []
        onNewData: (f, d) => {
            var t = (d["stdout"] || "").trim()
            try { root.estado = t ? JSON.parse(t) : ({}) } catch (e) { root.estado = ({}) }
            disconnectSource(f)
        }
    }
    // poco gasto: solo lee un archivo pequeño cada 3 s
    Timer { interval: 3000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: exe.connectSource("sh -c 'f=\"${XDG_RUNTIME_DIR:-/tmp}/aurora-modo.json\"; [ -f \"$f\" ] && cat \"$f\"; true' # aurora-modo-barra") }
    Timer { interval: 1000; repeat: true; running: root.examen; triggeredOnStart: true
        onTriggered: root.quedan = Math.max(0, Math.round((root.estado.fin || 0) - Date.now() / 1000)) }

    fullRepresentation: Item {
        readonly property real ancho: root.visible_ ? pastilla.width + 6 : 0
        Layout.minimumWidth: ancho; Layout.preferredWidth: ancho; Layout.maximumWidth: ancho
        Layout.fillHeight: true
        visible: root.visible_
        Rectangle {
            id: pastilla
            readonly property color col: root.examen ? (root.oscuro ? "#ffc56b" : "#a85d00") : (root.oscuro ? "#8fd3ff" : "#0b6aa6")
            anchors.centerIn: parent
            height: 22; radius: 11
            width: fila.implicitWidth + 18
            color: root.examen ? Qt.rgba(1, 159 / 255, 10 / 255, 0.20) : Qt.rgba(48 / 255, 176 / 255, 1, 0.18)
            Row {
                id: fila
                anchors.centerIn: parent; spacing: 6
                Shape {
                    width: 14; height: 14; anchors.verticalCenter: parent.verticalCenter
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: pastilla.col; strokeWidth: 1.7 * 20 / 14; fillColor: "transparent"
                        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        scale: Qt.size(14 / 20, 14 / 20)
                        PathSvg { path: root.examen
                            ? "M10 3.5L2.5 7.3 10 11l7.5-3.7z M5.5 9v4c1.2 1.4 2.8 2 4.5 2s3.3-.6 4.5-2V9 M17.5 7.3v4.4"
                            : "M5 13.5V9a5 5 0 0 1 10 0v4.5l1.5 1.5h-13z M8.3 17a1.8 1.8 0 0 0 3.4 0" }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: pastilla.col; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                    text: {
                        if (root.examen) {
                            var s = root.quedan, h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
                            return (h > 0 ? h + ":" + ("0" + m).slice(-2) : m) + ":" + ("0" + (s % 60)).slice(-2)
                        }
                        return root.estado.avisos + " esperando"
                    }
                }
            }
        }
    }
    toolTipMainText: root.examen ? "Modo examen" : "Modo concentración"
    toolTipSubText: root.examen ? "Termina a las " + Qt.formatTime(new Date((root.estado.fin || 0) * 1000), "HH:mm")
                                : "Avisos guardados: los verás al terminar"
}
