import QtQuick
import QtQuick.Shapes

// Indicador de carga (vídeo de referencia «Dot Ring»): una cola de puntos encendidos que da
// vueltas a velocidad constante. Úsalo mientras Auraxia piensa o algo está cargando.
Item {
    id: ap
    property color tinta: "white"
    property real lado: 16
    property int puntos: 10
    property bool activo: visible
    property int vuelta: 1100           // ms por vuelta
    width: lado; height: lado
    property real fase: 0
    NumberAnimation on fase { running: ap.activo; from: 0; to: 1; duration: ap.vuelta; loops: Animation.Infinite }
    Repeater {
        model: ap.puntos
        // cada punto es un círculo vectorial (un Rectangle tan pequeño sale cuadrado)
        Shape {
            id: punto
            required property int index
            readonly property real a: index / ap.puntos
            // distancia (hacia atrás) a la cabeza de la cola
            readonly property real d: ((ap.fase - a) % 1 + 1) % 1
            readonly property real luz: Math.max(0, 1 - d * 2.2)
            readonly property real rad: ap.lado * (0.065 + 0.03 * luz)
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: 0.22 + 0.78 * luz
            ShapePath {
                strokeColor: "transparent"; fillColor: ap.tinta
                PathAngleArc {
                    centerX: ap.lado / 2 + Math.sin(punto.a * 2 * Math.PI) * ap.lado * 0.40
                    centerY: ap.lado / 2 - Math.cos(punto.a * 2 * Math.PI) * ap.lado * 0.40
                    radiusX: punto.rad; radiusY: punto.rad; startAngle: 0; sweepAngle: 360
                }
            }
        }
    }
}
