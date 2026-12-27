import QtQuick
import QtQuick.Window

Window {
    id: v
    width: hoja.width; height: hoja.height
    x: Screen.width - width; y: Screen.height - height - 64
    color: "transparent"; visible: true; title: "Grabación guardada"
    flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
    Guardada { id: hoja; onAcabado: { v.visible = false; captura.cerrar() } }
}
