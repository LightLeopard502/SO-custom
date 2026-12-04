import QtQuick
import QtQuick.Shapes
import "glifos.js" as Gl

// Icono de línea vectorial (ver glifos.js). Se dibuja con curvas: nítido a cualquier tamaño.
Item {
    id: g
    property string nombre
    property color color: "black"
    property real grosor: 1.5
    readonly property var def: Gl.G[nombre] || { d: "" }
    implicitWidth: 17; implicitHeight: 17
    Shape {
        width: 20; height: 20
        scale: g.width / 20
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: g.def.d ? g.color : "transparent"
            strokeWidth: g.grosor
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: g.def.d || "M0 0" }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: g.def.r ? g.color : "transparent"
            PathSvg { path: g.def.r || "M0 0" }
        }
    }
}
