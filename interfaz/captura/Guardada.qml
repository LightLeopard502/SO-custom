import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Aurora

// Al terminar de grabar: abajo a la derecha, el vídeo con su nombre y lo que dura. Un clic lo abre.
Item {
    id: g
    width: 300 + 48; height: 226 + 48
    property bool dentro: false
    property bool fuera: false
    signal acabado()
    Component.onCompleted: dentro = true
    function irse() { fuera = true; salir.start() }
    Timer { interval: 6500; running: !raton.hovered && !g.fuera; onTriggered: g.irse() }
    Timer { id: salir; interval: 190; onTriggered: g.acabado() }

    Item {
        id: hoja
        x: 24 + (g.dentro ? 0 : 60); y: 24; width: 300; height: 226
        opacity: g.fuera || !g.dentro ? 0 : 1
        scale: g.dentro ? (g.fuera ? 0.96 : raton.hovered ? 1.015 : 1) : 0.94
        Behavior on x { SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.2 } }
        Behavior on scale { SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.001 } }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
        Cristal { anchors.fill: parent; popup: true; radius: 18 }
        Item {
            x: 10; y: 10; width: 280; height: 160
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: recorte; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
            Rectangle { anchors.fill: parent; color: "#0B0A16" }
            Image { anchors.fill: parent; source: captura.miniatura; cache: false; fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true }
        }
        Item { id: recorte; x: 10; y: 10; width: 280; height: 160; visible: false; layer.enabled: true
            Rectangle { anchors.fill: parent; radius: 10; antialiasing: true } }
        Rectangle {
            x: 150 - 22; y: 90 - 22; width: 44; height: 44; radius: 22; color: Qt.rgba(0, 0, 0, 0.5)
            scale: raton.hovered ? 1.08 : 1
            Behavior on scale { SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.002 } }
            Shape {
                x: 16; y: 13; width: 16; height: 18; preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: "white"; strokeColor: "white"; strokeWidth: 2; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M1.500 1.500 L13.500 9 L1.500 16.500 Z" } }
            }
        }
        Text { x: 16; y: 180; text: "Grabación guardada"; color: Estilo.texto; font.family: Estilo.letra; font.pixelSize: 13; font.weight: Font.DemiBold }
        Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 180; text: captura.duracion; color: Estilo.suave
            font.family: Estilo.letra; font.pixelSize: 13; font.features: { "tnum": 1 } }
        Text { x: 16; y: 200; text: captura.carpetaVideo; color: Estilo.suave; font.family: Estilo.letra; font.pixelSize: 12 }
        HoverHandler { id: raton; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: { captura.abrirVideo(); g.irse() } }
    }
}
