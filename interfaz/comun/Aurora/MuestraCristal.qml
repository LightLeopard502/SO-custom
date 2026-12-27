import QtQuick
import QtQuick.Effects

// Vista previa del cristal: un panel de Aurora encima del fondo de ahora, con las mismas opacidades
// que pone aurora-cristal a los paneles y los menús de verdad.
Rectangle {
    id: m
    property url fondo
    property bool oscuro: false
    property real nivel: 0.5
    readonly property bool conEfectos: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property real velo: nivel < 0.5 ? 0.34 + (0.78 - 0.34) * nivel * 2 : 0.78 + (0.97 - 0.78) * (nivel - 0.5) * 2
    height: 178; radius: 14; color: "transparent"

    Item {
        id: escena
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect { maskEnabled: true; maskSource: forma; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
        Image {
            id: paisaje
            anchors.fill: parent; source: m.fondo; fillMode: Image.PreserveAspectCrop; asynchronous: true
        }
        Item {
            id: panel
            anchors.centerIn: parent
            width: Math.min(348, parent.width - 48); height: 126
            Item {
                anchors.fill: parent; visible: m.conEfectos
                layer.enabled: visible
                layer.effect: MultiEffect { maskEnabled: true; maskSource: formaPanel; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                clip: true
                MultiEffect {
                    x: -panel.x; y: -panel.y; width: m.width; height: m.height
                    source: paisaje; blurEnabled: true; blur: 1; blurMax: 32; saturation: 0.35; autoPaddingEnabled: false
                }
            }
            Rectangle {
                anchors.fill: parent; radius: Estilo.radioPopup; antialiasing: true
                color: m.oscuro ? Qt.rgba(0.086, 0.082, 0.165, m.velo) : Qt.rgba(0.965, 0.961, 0.988, m.velo)
                border.width: 1; border.color: m.oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.75)
            }
            Column {
                x: 20; y: 20; spacing: 9
                Text {
                    // «Domingo, 27 de diciembre»
                    text: { const t = new Date().toLocaleDateString(Qt.locale("es_ES"), "dddd, d 'de' MMMM"); return t[0].toUpperCase() + t.slice(1) }
                    color: Estilo.texto; font.family: Estilo.letra; font.pixelSize: 15; font.weight: Font.DemiBold
                }
                Text {
                    text: "10:00  Reunión\n17:30  Entregar el proyecto"
                    color: Estilo.texto; opacity: 0.8; lineHeight: 1.3
                    font.family: Estilo.letra; font.pixelSize: 13
                }
            }
        }
    }
    Rectangle { id: forma; anchors.fill: parent; radius: 14; visible: false; layer.enabled: true }
    Rectangle { id: formaPanel; width: panel.width; height: panel.height; radius: Estilo.radioPopup; visible: false; layer.enabled: true }
}
