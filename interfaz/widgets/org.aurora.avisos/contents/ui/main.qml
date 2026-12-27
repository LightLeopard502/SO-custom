import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.workspace.dbus as DBus

// La campana de Aurora (barra de arriba). Los avisos los guarda la isla (avisos.py), que es el
// servidor de notificaciones del sistema; aquí se leen por D-Bus y se dibujan en Panel.qml.
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    toolTipMainText: "Avisos"
    toolTipSubText: datos.nm ? "No molestar está activado" : (datos.nuevos > 0 ? datos.nuevos + " sin ver" : "Nada nuevo")
    Plasmoid.icon: "notifications"
    property var datos: ({ nm: false, nuevos: 0, lista: [] })
    property bool hayServidor: true
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    P5Support.DataSource { id: exe; engine: "executable"; connectedSources: []; onNewData: (f) => disconnectSource(f) }
    function llamar(metodo, argumentos, bien, mal) {
        DBus.SessionBus.asyncCall({ service: "org.aurora.Avisos", path: "/org/aurora/Avisos", iface: "org.aurora.Avisos",
                                    member: metodo, arguments: argumentos }, bien, mal)
    }
    property string ultimo: ""
    function pedir() {
        llamar("Estado", [], (r) => {
            const s = String(r.value)
            root.hayServidor = true
            if (s === root.ultimo) return           // nada nuevo: no se vuelve a dibujar
            root.ultimo = s
            try { root.datos = JSON.parse(s) } catch (e) {}
        }, () => root.hayServidor = false)
    }
    function orden(texto) {
        llamar("Orden", [new DBus.string(String(texto))], () => {}, () => {})
        tras.restart()
    }
    function ejecutar(orden) { exe.connectSource(orden) }

    // con el panel abierto se refresca seguido; cerrado, solo para el puntito rojo
    Timer { interval: root.expanded ? 1200 : 4000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.pedir() }
    Timer { id: tras; interval: 250; onTriggered: root.pedir() }
    onExpandedChanged: if (expanded && datos.nuevos > 0) orden("leidos")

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
            hayServidor: root.hayServidor
            oscuro: root.oscuro
            acento: Kirigami.Theme.highlightColor
            onAccion: (que, valor) => {
                if (que === "ajustes") { root.ejecutar("aurora-ajustes notificaciones"); root.expanded = false; return }
                if (que === "abrir") { root.orden("accion " + valor + " default"); root.expanded = false; return }
                if (que === "boton") { root.orden("accion " + valor); root.expanded = false; return }
                root.orden(que + (valor !== undefined && valor !== "" ? " " + valor : ""))
            }
        }
    }

    // En la barra: campana fina (luna con «No molestar») y un puntito rojo si hay algo sin ver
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
            que: root.datos.nm ? "luna" : "campana"
            tinta: Kirigami.Theme.textColor
            grosor: 1.7
        }
        Rectangle {
            visible: root.datos.nuevos > 0 && !root.datos.nm
            width: 6; height: 6; radius: 3; color: "#ff3b30"
            x: parent.width / 2 + parent.height * 0.16; y: parent.height * 0.2
        }
    }
}
