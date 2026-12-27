import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Icono monocromo de la barra (como la lupa o Siri en el Mac): un clic abre la orden configurada
PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    toolTipMainText: Plasmoid.configuration.texto
    toolTipSubText: ""
    Plasmoid.icon: Plasmoid.configuration.icono

    P5Support.DataSource { id: exe; engine: "executable"; connectedSources: []; onNewData: (f) => disconnectSource(f) }

    // sin ventana emergente: el clic abre directamente la orden
    fullRepresentation: Item {}

    Sitio { id: sitio; icono: root }
    compactRepresentation: MouseArea {
        id: boton
        hoverEnabled: true
        onClicked: exe.connectSource(Plasmoid.configuration.orden)
        Layout.minimumWidth: Math.round(height * 1.05 * sitio.ancho)
        opacity: sitio.ancho; scale: 0.4 + 0.6 * sitio.ancho
        transform: Translate { x: sitio.salto }
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Rectangle {
            anchors.centerIn: parent
            width: parent.width; height: Math.round(parent.height * 0.82); radius: 6
            color: Kirigami.Theme.textColor
            opacity: boton.pressed ? 0.14 : (boton.containsMouse ? 0.07 : 0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.round(parent.height * 0.62); height: width
            source: Plasmoid.configuration.icono
            isMask: true
            color: Kirigami.Theme.textColor
        }
    }
}
