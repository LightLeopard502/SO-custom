import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support

// Marca invisible que va justo detrás del menú de la app (Archivo, Editar...).
// Dice a la isla dónde acaba el menú: si llega hasta ella, la isla se aparta (no tapa nada).
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    P5Support.DataSource { id: exe; engine: "executable"; connectedSources: []; onNewData: (f) => disconnectSource(f) }

    property int enviado: -1
    property int anchoEnviado: -1

    fullRepresentation: Item {
        id: marca
        Layout.minimumWidth: 1
        Layout.preferredWidth: 1
        Layout.maximumWidth: 1
        onXChanged: espera.restart()
        onWidthChanged: espera.restart()
        Window.onWidthChanged: espera.restart()
        Component.onCompleted: espera.restart()
        Timer {
            id: espera; interval: 250
            onTriggered: {
                if (!marca.Window.window) return
                const fin = Math.round(marca.mapToItem(null, 0, 0).x)
                const ancho = Math.round(marca.Window.window.width)
                if (fin === root.enviado && ancho === root.anchoEnviado) return
                root.enviado = fin; root.anchoEnviado = ancho
                exe.connectSource("aurora-isla menu " + fin + " " + ancho)
            }
        }
        // por si la isla arranca después o el panel se recoloca sin avisar
        Timer { interval: 5000; repeat: true; running: true; onTriggered: espera.restart() }
    }
}
