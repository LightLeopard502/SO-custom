import QtQuick
import QtQuick.Shapes

// Visto (✓) que se dibuja de izquierda a derecha (vídeos de referencia «Checkbox», «Download»,
// «Submit»): 0,3 s con curva suave. Pon «hecho» a true para dibujarlo; a false lo borra.
Shape {
    id: vi
    property bool hecho: true
    property color tinta: "white"
    property real lado: 16
    property real grosor: 2
    property real p: hecho ? 1 : 0
    Behavior on p { NumberAnimation { duration: vi.hecho ? 320 : 120; easing.type: Easing.InOutQuad } }
    // vuelve a dibujarlo desde cero (para cuando aparece algo nuevo)
    function dibujar() { pAnim.restart() }
    NumberAnimation { id: pAnim; target: vi; property: "p"; from: 0; to: 1; duration: 320; easing.type: Easing.InOutQuad }
    width: lado; height: lado
    preferredRendererType: Shape.CurveRenderer
    readonly property real k: lado / 24
    // tramos: (5,12.5)->(9.5,17) y (9.5,17)->(19,7.5); el primero es el 32 % del largo
    readonly property real t1: Math.min(1, p / 0.32)
    readonly property real t2: Math.max(0, (p - 0.32) / 0.68)
    visible: p > 0.001
    ShapePath {
        strokeColor: vi.tinta; strokeWidth: vi.grosor; fillColor: "transparent"
        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        startX: 5 * vi.k; startY: 12.5 * vi.k
        PathLine { x: (5 + 4.5 * vi.t1) * vi.k; y: (12.5 + 4.5 * vi.t1) * vi.k }
        PathLine { x: (vi.t2 > 0 ? 9.5 + 9.5 * vi.t2 : 5 + 4.5 * vi.t1) * vi.k; y: (vi.t2 > 0 ? 17 - 9.5 * vi.t2 : 12.5 + 4.5 * vi.t1) * vi.k }
    }
}
