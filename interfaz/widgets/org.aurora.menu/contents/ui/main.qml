import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Menú del logo de Aurora (arriba a la izquierda), como el menú  del Mac
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    Plasmoid.icon: "aurora-logo"
    toolTipMainText: "Aurora"
    toolTipSubText: "Apagar, reiniciar, suspender, preferencias..."

    P5Support.DataSource {
        id: exe
        engine: "executable"
        connectedSources: []
        onNewData: (fuente, d) => {
            if (fuente === "aurora-control equipo") {
                try { root.equipo = JSON.parse(d["stdout"]) } catch (e) {}
            }
            disconnectSource(fuente)
        }
    }
    function lanzar(cmd) { root.expanded = false; exe.connectSource(cmd) }
    property var equipo: ({})
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
    onExpandedChanged: if (expanded && !equipo.nombre) exe.connectSource("aurora-control equipo")

    // [texto, orden, icono, atajo]  ("-" = separador)
    readonly property var opciones: [
        ["Acerca de este equipo", "kinfocenter", "info"],
        ["Ajustes…", "aurora-ajustes", "ajuste"],
        ["Aplicaciones", "aurora-apps", "apps"],
        "-",
        ["Suspender", "systemctl suspend", "suspender"],
        ["Reiniciar…", "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptReboot", "reiniciar"],
        ["Apagar…", "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptShutDown", "apagar"],
        "-",
        ["Bloquear pantalla", "loginctl lock-session", "candado", "Super+L"],
        ["Cerrar sesión" + (equipo.nombre ? " de " + equipo.nombre.split(" ")[0] : "") + "…",
         "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptLogout", "salir"]
    ]

    compactRepresentation: MouseArea {
        id: boton
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Layout.minimumWidth: Kirigami.Units.iconSizes.small
        Layout.preferredWidth: height
        Rectangle {
            anchors.centerIn: parent
            width: parent.height * 0.95; height: width; radius: 6
            color: Kirigami.Theme.textColor
            opacity: root.expanded ? 0.16 : (boton.containsMouse ? 0.09 : 0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.round(parent.height * 0.6); height: width
            source: "aurora-logo"
            // monocromo, del color del texto (como la manzana del Mac)
            isMask: true
            color: Kirigami.Theme.textColor
        }
    }

    // La ventanita de Plasma guarda el tamaño de la vez anterior: al abrir se le vuelve a decir
    // el tamaño de ahora (si no, sale cortada cuando el contenido ha crecido).
    fullRepresentation: Item {
        id: caja
        property int extra: 0
        readonly property int anchoP: menu.implicitWidth
        readonly property int altoP: menu.implicitHeight + extra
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
        MenuAurora {
            id: menu
            anchors.fill: parent
            opciones: root.opciones
            oscuro: root.oscuro
            acento: Kirigami.Theme.highlightColor
            onElegido: (id) => root.lanzar(id)
            // tu foto (o tus iniciales), tu nombre y tu equipo arriba
            cabecera: Component {
                Item {
                    width: parent ? parent.width : 0; height: 63
                    Item {
                        id: foto
                        x: 10; y: 8; width: 38; height: 38
                        Rectangle {
                            anchors.fill: parent; radius: 19; visible: imagen.status !== Image.Ready
                            gradient: Gradient { orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#7B4DFF" } GradientStop { position: 1; color: "#2F7CF6" } }
                            Text { anchors.centerIn: parent; color: "white"; font.family: "Sora"; font.weight: Font.DemiBold; font.pixelSize: 14
                                   text: { var p = (root.equipo.nombre || "").split(" "); return ((p[0] || "").charAt(0) + (p.length > 1 ? p[1].charAt(0) : "")).toUpperCase() } }
                        }
                        Image { id: imagen; anchors.fill: parent; source: root.equipo.foto ? "file://" + root.equipo.foto : ""
                                sourceSize: Qt.size(76, 76); fillMode: Image.PreserveAspectCrop; visible: false }
                        Kirigami.ShadowedTexture { anchors.fill: parent; radius: 19; source: imagen; visible: imagen.status === Image.Ready }
                    }
                    Column {
                        anchors.left: foto.right; anchors.leftMargin: 11; anchors.verticalCenter: foto.verticalCenter
                        width: parent.width - 70; spacing: 1
                        Text { text: root.equipo.nombre || "Aurora"; color: menu.cTexto; elide: Text.ElideRight; width: parent.width
                               font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { text: ["Aurora", root.equipo.cpu, root.equipo.gpu].filter(x => !!x).join(" · "); color: menu.cTenue
                               elide: Text.ElideRight; width: parent.width; font.family: "Inter"; font.pixelSize: 12 }
                    }
                    Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 6; x: 4; width: parent.width - 8; height: 1; color: menu.cRaya }
                }
            }
        }
    }
}
