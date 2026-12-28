import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Ventana de la isla en Wayland: capa «overlay» (por encima de las ventanas y de las barras) y
// «exclusionZone: -1», que la pega al borde de arriba de la pantalla: la isla queda dentro de la
// barra de arriba, en el centro, como en el Mac.
Window {
    // ancho: el resumen (780), lo que crece con el ratón encima y su sombra, sin cortarse en los lados
    width: 860; height: 420   // (KWin la reconoce por este tamaño: aurora_colocar y aurora_ventanas) alto de sobra para el menú del clic derecho (fuera de la pastilla no recibe el ratón)
    color: "transparent"
    title: "Isla de Aurora"
    LayerShell.Window.scope: "aurora-isla"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.exclusionZone: -1
    // sin teclado (no roba el foco a tus ventanas), salvo para contestar un SMS del móvil
    LayerShell.Window.keyboardInteractivity: (isla.estado === "movilSms" && isla.movil.puedeResponder)
        ? LayerShell.Window.KeyboardInteractivityOnDemand : LayerShell.Window.KeyboardInteractivityNone
    Isla { anchors.fill: parent }
}
