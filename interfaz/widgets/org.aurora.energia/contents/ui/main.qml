import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Energía de Aurora (el cohete de la barra): modo Ahorro / Equilibrado / Rendimiento y
// «No apagar la pantalla». Datos y acciones con «aurora-control»; el dibujo está en Panel.qml.
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    toolTipMainText: "Energía"
    toolTipSubText: ({ ahorro: "Ahorro", equilibrado: "Equilibrado", rendimiento: "Rendimiento" })[datos.perfil] || ""
    Plasmoid.icon: "battery"
    property var datos: ({})
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, d) => {
            if (fuente === "aurora-control energia") {
                try { root.datos = JSON.parse(d["stdout"]) } catch (e) {}
            }
            disconnectSource(fuente)
        }
    }
    function pedir() { exe.connectSource("aurora-control energia") }
    Timer { interval: root.expanded ? 2000 : 30000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.pedir() }
    Timer { id: tras; interval: 400; onTriggered: root.pedir() }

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
            oscuro: root.oscuro
            acento: Kirigami.Theme.highlightColor
            onAccion: (que, valor) => {
                if (que === "ajustes") { exe.connectSource("aurora-ajustes energia"); root.expanded = false; return }
                // se ve al momento (luego se confirma con lo que diga el sistema)
                var d = Object.assign({}, root.datos)
                if (que === "perfil") d.perfil = valor
                if (que === "despierto") d.despierto = valor === "on"
                root.datos = d
                exe.connectSource("aurora-control " + que + " " + valor)
                tras.restart()
            }
        }
    }

    // En la barra: el icono del modo que está puesto (hoja, círculo o cohete)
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
        Glifo {
            anchors.centerIn: parent
            lado: Math.round(parent.height * 0.62)
            que: root.datos.perfil || "rendimiento"
            tinta: Kirigami.Theme.textColor
        }
    }
}
