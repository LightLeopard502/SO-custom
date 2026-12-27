import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Centro de control de Aurora (arriba a la derecha, como en el Mac).
// Los datos y las acciones van por «aurora-control»; el dibujo está en Panel.qml.
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    toolTipMainText: "Centro de control"
    toolTipSubText: "Sonido, brillo, red, No molestar, modos y más"
    Plasmoid.icon: "preferences-system"
    property var datos: ({})
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, d) => {
            if (fuente === "aurora-control estado") {
                try { root.datos = JSON.parse(d["stdout"]) } catch (e) {}
            }
            disconnectSource(fuente)
        }
    }
    function pedir() { exe.connectSource("aurora-control estado") }
    function ejecutar(orden) { exe.connectSource(orden) }

    Timer { interval: 1500; repeat: true; running: root.expanded; triggeredOnStart: true; onTriggered: root.pedir() }
    Timer { id: tras; interval: 350; onTriggered: root.pedir() }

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
            // al abrirse, el contenido sale al 98 % y se asienta en 0,14 s (vídeo de referencia)
            transformOrigin: Item.Top
            scale: root.expanded ? 1 : 0.98
            Behavior on scale { NumberAnimation { duration: root.expanded ? 140 : 0
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.15, 0.5, 0.6, 1, 1, 1] } }
            datos: root.datos
            oscuro: root.oscuro
            acento: Kirigami.Theme.highlightColor
            ocultos: Plasmoid.configuration.ocultos
            onCambiarOcultos: (l) => Plasmoid.configuration.ocultos = l
            onAccion: (que, valor) => {
                if (que === "abrir") {
                    root.ejecutar(valor)
                    root.expanded = false
                    return
                }
                if (que === "captura") {
                    root.expanded = false
                    root.ejecutar("sh -c 'sleep 0.4; spectacle -r'")
                    return
                }
                // al empezar o terminar un modo se cierra el panel (el cine se ve mejor sin nada delante)
                if (que === "modo" && String(valor).indexOf("poner") !== 0) root.expanded = false
                root.ejecutar("aurora-control " + que + (valor !== "" && valor !== undefined ? " " + valor : ""))
                if (que !== "volumen" && que !== "brillo") tras.restart()
            }
        }
        onVisibleChanged: if (!visible) panel.editando = false
    }

    // En la barra: dos interruptores, monocromo como el resto de iconos
    Sitio { id: sitio; icono: root }
    compactRepresentation: MouseArea {
        id: boton
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Layout.minimumWidth: Math.round(height * 1.05 * sitio.ancho)
        opacity: sitio.ancho; scale: 0.4 + 0.6 * sitio.ancho
        transform: Translate { x: sitio.salto }
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Rectangle {
            anchors.centerIn: parent
            width: parent.width; height: Math.round(parent.height * 0.82); radius: 6
            color: Kirigami.Theme.textColor
            opacity: root.expanded ? 0.14 : (boton.containsMouse ? 0.07 : 0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.round(parent.height * 0.62); height: width
            source: Qt.resolvedUrl("../iconos/control.svg")
            isMask: true
            color: Kirigami.Theme.textColor
        }
    }
}
