import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Ventana de los avisos en Wayland: arriba a la derecha, pegada al borde (las tarjetas se dibujan
// debajo de la barra). Capa «top»: por encima de las ventanas, pero por debajo de un juego o un
// vídeo a pantalla completa (ahí no molestan; esperan en la campana). Solo las tarjetas reciben
// el ratón (máscara en avisos.py). Teclado solo si pulsas «Responder…».
Window {
    width: 392; height: 760
    color: "transparent"
    title: "Avisos de Aurora"
    visible: false
    LayerShell.Window.scope: "aurora-avisos"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
    Avisos { anchors.fill: parent; arriba: avisos.arribaBarra }
}
