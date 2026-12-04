// COPIA de interfaz/comun/Aurora/PlayPausa.qml (los widgets de Plasma no ven ese módulo): cambia las dos a la vez.
import QtQuick
import QtQuick.Shapes

// Play / pausa que se transforma (vídeo de referencia «Play/Pause»): las dos barras de la pausa
// se juntan en el triángulo del play y al revés. 0,3 s con curva suave (ease-in-out).
Shape {
    id: pp
    property bool sonando: false        // true = se ve la pausa (está sonando)
    property color tinta: "white"
    property real lado: 24
    property real p: sonando ? 1 : 0    // 0 = play, 1 = pausa
    Behavior on p { NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }
    width: lado; height: lado
    preferredRendererType: Shape.CurveRenderer
    readonly property real k: lado / 24
    function m(a, b) { return (a + (b - a) * p) * k }
    // mitad izquierda: play (7,5)(13.2,8.6)(13.2,15.4)(7,19) -> barra (6.5,5)(10,5)(10,19)(6.5,19)
    ShapePath {
        strokeColor: "transparent"; fillColor: pp.tinta
        startX: pp.m(7, 6.5); startY: pp.m(5, 5)
        PathLine { x: pp.m(13.2, 10); y: pp.m(8.6, 5) }
        PathLine { x: pp.m(13.2, 10); y: pp.m(15.4, 19) }
        PathLine { x: pp.m(7, 6.5); y: pp.m(19, 19) }
        PathLine { x: pp.m(7, 6.5); y: pp.m(5, 5) }
    }
    // mitad derecha: play (13,8.5)(19,12)(19,12)(13,15.5) -> barra (14,5)(17.5,5)(17.5,19)(14,19)
    ShapePath {
        strokeColor: "transparent"; fillColor: pp.tinta
        startX: pp.m(13, 14); startY: pp.m(8.5, 5)
        PathLine { x: pp.m(19, 17.5); y: pp.m(12, 5) }
        PathLine { x: pp.m(19, 17.5); y: pp.m(12, 19) }
        PathLine { x: pp.m(13, 14); y: pp.m(15.5, 19) }
        PathLine { x: pp.m(13, 14); y: pp.m(8.5, 5) }
    }
}
