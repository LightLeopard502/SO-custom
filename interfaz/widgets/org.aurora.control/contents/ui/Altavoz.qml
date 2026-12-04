// COPIA de interfaz/comun/Aurora/Altavoz.qml (los widgets de Plasma no ven ese módulo): cambia las dos a la vez.
import QtQuick
import QtQuick.Shapes

// Altavoz que se silencia (vídeo de referencia «Mute»): las ondas se apagan de fuera hacia dentro
// y entra la X; al quitar el silencio, sale la X y vuelven las ondas, la pequeña primero.
Item {
    id: av
    property bool mudo: false
    property color tinta: "white"
    property real lado: 16
    property real grosor: 2
    property bool relleno: true         // cuerpo del altavoz relleno
    property real nivel: 100            // con poco volumen solo se ve la onda pequeña
    width: lado; height: lado
    readonly property real k: lado / 24
    property real o1: mudo ? 0 : 1      // onda pequeña
    property real o2: mudo || nivel < 34 ? 0 : 1      // onda grande
    property real x1: mudo ? 1 : 0      // la X
    Behavior on o1 { NumberAnimation { duration: av.mudo ? 160 : 260; easing.type: av.mudo ? Easing.InQuad : Easing.OutBack } }
    Behavior on o2 { NumberAnimation { duration: av.mudo ? 120 : 340; easing.type: av.mudo ? Easing.InQuad : Easing.OutBack } }
    Behavior on x1 { NumberAnimation { duration: av.mudo ? 300 : 140; easing.type: av.mudo ? Easing.OutBack : Easing.InQuad } }

    component Trazo: Shape {
        property alias camino: ps.d
        property real s: 1
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Scale { origin.x: 12 * av.k; origin.y: 12 * av.k; xScale: s; yScale: s }
        ShapePath {
            id: ps
            property string d
            strokeColor: av.tinta; strokeWidth: av.grosor; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(av.k, av.k)
            PathSvg { path: ps.d }
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: av.tinta; strokeWidth: av.grosor; fillColor: av.relleno ? av.tinta : "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(av.k, av.k)
            PathSvg { path: "M4 9.5 h3.5 L12 5.5 v13 l-4.5 -4 H4 Z" }
        }
    }
    Trazo { camino: "M15.5 9 a4.5 4.5 0 0 1 0 6"; opacity: Math.max(0, Math.min(1, av.o1)); s: 0.6 + 0.4 * av.o1 }
    Trazo { camino: "M18.3 6.3 a8.5 8.5 0 0 1 0 11.4"; opacity: Math.max(0, Math.min(1, av.o2)); s: 0.6 + 0.4 * av.o2 }
    Trazo { camino: "M16 9.5 L21 14.5 M21 9.5 L16 14.5"; opacity: Math.max(0, Math.min(1, av.x1))
            transform: [ Scale { origin.x: 18.5 * av.k; origin.y: 12 * av.k; xScale: 0.4 + 0.6 * av.x1; yScale: 0.4 + 0.6 * av.x1 },
                         Rotation { origin.x: 18.5 * av.k; origin.y: 12 * av.k; angle: (1 - av.x1) * -45 } ] }
}
