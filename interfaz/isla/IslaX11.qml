import QtQuick
import QtQuick.Window

// Ventana de la isla en X11 (sesión antigua): sin bordes, siempre encima, fuera del gestor de ventanas
// para poder ponerse encima de la barra. Kubuntu 26.04 usa Wayland (IslaWayland.qml).
Window {
    width: 800; height: 420   // alto de sobra para el menú del clic derecho (fuera de la pastilla no recibe el ratón)
    // isla.py la centra arriba en la pantalla principal (y la recoloca si cambia la resolución)
    color: "transparent"
    // sin foco (no se lo roba a tus ventanas), salvo para contestar un SMS del móvil
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.X11BypassWindowManagerHint
           | ((isla.estado === "movilSms" && isla.movil.puedeResponder) ? 0 : Qt.WindowDoesNotAcceptFocus)
    title: "Isla de Aurora"
    Isla { anchors.fill: parent }
}
