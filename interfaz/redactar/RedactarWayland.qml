import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// Wayland: capa transparente. Tiene el teclado mientras eliges; al ponerse a escribir se lo
// devuelve a tu app, que es donde aparece el texto.
Window {
    id: ventana
    property real px: -1
    property real py: -1
    color: "transparent"
    title: "Escribir con Auraxia"
    visible: true
    LayerShell.Window.scope: "aurora-redactar"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: redactar.estado === "pedir" || redactar.estado === "error" || redactar.estado === "largo"
        ? LayerShell.Window.KeyboardInteractivityExclusive : LayerShell.Window.KeyboardInteractivityNone
    Redactar { anchors.fill: parent; focus: true; px: ventana.px; py: ventana.py }
}
