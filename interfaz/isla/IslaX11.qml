import QtQuick
import QtQuick.Window

// Ventana de la isla en X11 (sesión antigua): sin bordes, siempre encima, fuera del gestor de ventanas
// para poder ponerse encima de la barra. Kubuntu 26.04 usa Wayland (IslaWayland.qml).
Window {
    width: 560; height: 200
    // centrada arriba en la pantalla principal (se recoloca si cambia la resolución)
    x: Screen.virtualX + (Screen.width - width) / 2
    y: Screen.virtualY
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.X11BypassWindowManagerHint | Qt.WindowDoesNotAcceptFocus
    title: "Isla de Aurora"
    Isla { anchors.fill: parent }
}
