import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

Window {
    id: v
    width: hoja.width; height: hoja.height
    color: "transparent"; visible: true; title: "Grabación guardada"
    LayerShell.Window.scope: "aurora-captura"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorRight
    LayerShell.Window.margins.bottom: 72
    LayerShell.Window.exclusionZone: 0
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    Guardada { id: hoja; onAcabado: { v.visible = false; captura.cerrar() } }
}
