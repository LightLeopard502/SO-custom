import QtQuick
import QtQuick.Window

// Ventana del indicador en X11 (sesión antigua): sin bordes y siempre encima. indicador.py
// la coloca arriba a la derecha de la pantalla principal.
Window {
    width: 270; height: 64
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.X11BypassWindowManagerHint | Qt.WindowDoesNotAcceptFocus
    title: "Indicador de Aurora"
    visible: indicador.ventana
    TarjetaIndicador { anchors.fill: parent }
}
