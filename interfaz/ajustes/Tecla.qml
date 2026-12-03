import QtQuick
import Aurora

// Combinación de teclas en una cajita (Super + A).
Rectangle {
    property string texto
    width: t.implicitWidth + 18; height: 26; radius: 6
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.08, 0.08, 0.16, 0.06)
    border.color: Estilo.borde
    Texto { id: t; anchors.centerIn: parent; text: parent.texto; font.family: "JetBrains Mono"; font.pixelSize: 12 }
}
