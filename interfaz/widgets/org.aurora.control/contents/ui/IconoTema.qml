// COPIA de interfaz/comun/Aurora/IconoTema.qml (los widgets de Plasma no ven ese módulo): cambia las dos a la vez.
import QtQuick
import QtQuick.Shapes

// Icono del tema que se transforma (vídeo de referencia «Dark Mode»):
// luna -> círculo -> sol (salen los rayos girando) y al revés. Cada paso ~0,25 s.
Item {
    id: it
    property bool sol: true             // true = sol (claro), false = luna (oscuro)
    property color tinta: "white"
    property real lado: 20
    width: lado; height: lado
    // q: forma del centro (-1,15 = luna, 1 = círculo entero); r: rayos (0 = escondidos, 1 = fuera)
    // (sin enlazar a «sol»: si no, saltarían al valor final antes de que empiece la animación)
    property real q: 1
    property real r: 1
    property bool listo: false
    Component.onCompleted: { q = sol ? 1 : -1.15; r = sol ? 1 : 0; listo = true }
    onSolChanged: if (listo) { aLuna.stop(); aSol.stop(); (sol ? aSol : aLuna).start() }
    SequentialAnimation { id: aSol
        NumberAnimation { target: it; property: "q"; to: 1; duration: 240; easing.type: Easing.InOutQuad }
        NumberAnimation { target: it; property: "r"; to: 1; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
    }
    SequentialAnimation { id: aLuna
        NumberAnimation { target: it; property: "r"; to: 0; duration: 180; easing.type: Easing.InQuad }
        NumberAnimation { target: it; property: "q"; to: -1.15; duration: 260; easing.type: Easing.InOutQuad }
    }
    readonly property real c: lado / 2
    // el círculo encoge un poco cuando es sol, para que quepan los rayos
    readonly property real radio: lado * (0.40 - 0.16 * Math.max(0, Math.min(1, r)))

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        // media luna: arco exterior grande por la izquierda (de A a B) y arco interior de vuelta
        // cuya curva pasa de hundida (luna) a recta y a abombada (círculo entero)
        ShapePath {
            strokeColor: "transparent"; fillColor: it.tinta
            startX: it.c + it.radio * 0.643; startY: it.c - it.radio * 0.766
            PathArc { x: it.c + it.radio * 0.643; y: it.c + it.radio * 0.766; radiusX: it.radio; radiusY: it.radio
                      useLargeArc: true; direction: PathArc.Counterclockwise }
            PathArc { x: it.c + it.radio * 0.643; y: it.c - it.radio * 0.766
                      radiusX: Math.min(10000, it.radio / Math.max(0.0001, Math.abs(it.q)))
                      radiusY: Math.min(10000, it.radio / Math.max(0.0001, Math.abs(it.q)))
                      direction: it.q >= 0 ? PathArc.Counterclockwise : PathArc.Clockwise }
        }
    }
    // rayos
    Repeater {
        model: 8
        Rectangle {
            required property int index
            readonly property real a: index * 45 + (1 - it.r) * 45
            width: Math.max(0.1, it.lado * 0.08); height: it.lado * 0.14 * Math.max(0, it.r); radius: width / 2
            color: it.tinta; antialiasing: true
            opacity: Math.min(1, it.r * 1.5)
            x: it.c - width / 2 + Math.sin(a * Math.PI / 180) * it.lado * 0.38
            y: it.c - height / 2 - Math.cos(a * Math.PI / 180) * it.lado * 0.38
            rotation: a
        }
    }
}
