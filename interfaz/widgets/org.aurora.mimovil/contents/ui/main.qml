import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// «Mi móvil» en la barra de arriba (en lugar de la ventanita de KDE Connect). Datos y acciones
// con «aurora-control movil»; el dibujo está en Panel.qml.
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    toolTipMainText: datos.hay ? (datos.nombre || "Mi móvil") : "Mi móvil"
    toolTipSubText: datos.conectado ? ("Conectado" + (datos.bateria >= 0 ? " · " + datos.bateria + " %" : "")) : "No conectado"
    Plasmoid.icon: "smartphone"
    property var datos: ({})
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, d) => {
            if (fuente === "aurora-control movil") {
                try { root.datos = JSON.parse(d["stdout"]) } catch (e) {}
            }
            disconnectSource(fuente)
        }
    }
    function pedir() { exe.connectSource("aurora-control movil") }
    Timer { interval: root.expanded ? 2500 : 60000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.pedir() }
    Timer { id: tras; interval: 600; onTriggered: root.pedir() }

    fullRepresentation: Item {
        Layout.preferredWidth: panel.implicitWidth
        Layout.preferredHeight: panel.implicitHeight
        Layout.minimumWidth: panel.implicitWidth
        Layout.minimumHeight: panel.implicitHeight
        Layout.maximumWidth: panel.implicitWidth
        Layout.maximumHeight: panel.implicitHeight
        Panel {
            id: panel
            anchors.fill: parent
            transformOrigin: Item.Top
            scale: root.expanded ? 1 : 0.98
            Behavior on scale { NumberAnimation { duration: root.expanded ? 140 : 0
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.15, 0.5, 0.6, 1, 1, 1] } }
            datos: root.datos
            oscuro: root.oscuro
            acento: Kirigami.Theme.highlightColor
            onAccion: (que, valor) => {
                if (que === "emparejar") { exe.connectSource("aurora-movil emparejar"); root.expanded = false; return }
                if (que === "enviar" || que === "pantalla" || que === "pegar") root.expanded = false
                if (que === "borrar") {      // se quita al momento
                    var d = Object.assign({}, root.datos)
                    d.avisos = (d.avisos || []).filter(a => a.id !== valor)
                    root.datos = d
                }
                exe.connectSource("aurora-control movil " + que + (valor ? " " + valor : ""))
                tras.restart()
            }
        }
    }

    // En la barra: el móvil (con un puntito verde si está conectado)
    compactRepresentation: MouseArea {
        id: boton
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Layout.minimumWidth: Math.round(height * 1.05)
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Rectangle {
            anchors.centerIn: parent
            width: parent.width; height: Math.round(parent.height * 0.82); radius: 6
            color: Kirigami.Theme.textColor
            opacity: root.expanded ? 0.14 : (boton.containsMouse ? 0.07 : 0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Glifo {
            anchors.centerIn: parent
            lado: Math.round(parent.height * 0.62)
            que: "movil"
            tinta: Kirigami.Theme.textColor
            opacity: root.datos.conectado ? 1 : 0.55
        }
    }
}
