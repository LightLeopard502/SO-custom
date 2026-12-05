import QtQuick
import QtQuick.Shapes

// Iconos de línea de Aurora dibujados como trazado vectorial (nítidos a cualquier tamaño).
Shape {
    id: gl
    property string que
    property color tinta: "black"
    property real lado: 16
    property real grosor: 1.8
    width: lado; height: lado
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: gl.tinta; fillColor: "transparent"
        strokeWidth: gl.grosor; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        scale: Qt.size(gl.lado / 24, gl.lado / 24)
        PathSvg { path: ({
            "izq": "M14.5 6 L8.5 12 L14.5 18",
            "der": "M9.5 6 L15.5 12 L9.5 18",
            "mas": "M12 5.5 V18.5 M5.5 12 H18.5",
            "calendario": "M5 6 H19 A1.5 1.5 0 0 1 20.5 7.5 V18.5 A1.5 1.5 0 0 1 19 20 H5 A1.5 1.5 0 0 1 3.5 18.5 V7.5 A1.5 1.5 0 0 1 5 6 Z M3.5 10.5 H20.5 M8 3.5 V7.5 M16 3.5 V7.5"
        })[gl.que] || "" }
    }
}
