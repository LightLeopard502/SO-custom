import QtQuick
import Aurora

// Puntito de estado (verde = bien, rojo = mal) con su texto.
Row {
    property bool bien: true
    property string texto: bien ? "Bien" : "Mal"
    spacing: 7
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    Forma { width: 9; height: 9; anchors.verticalCenter: parent.verticalCenter; relleno: parent.bien ? "#34C759" : "#FF453A" }
    Texto { text: parent.texto; font.pixelSize: 13; color: Estilo.suave; anchors.verticalCenter: parent.verticalCenter }
}
