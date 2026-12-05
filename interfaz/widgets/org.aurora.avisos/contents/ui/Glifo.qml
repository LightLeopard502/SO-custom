import QtQuick
import QtQuick.Shapes

// Iconos de línea de Aurora dibujados como trazado vectorial (nítidos a cualquier tamaño).
Shape {
    id: gl
    property string que
    property color tinta: "black"
    property real lado: 16
    property real grosor: 1.7
    readonly property bool relleno: que === "telefono"
    width: lado; height: lado
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: gl.relleno ? "transparent" : gl.tinta
        fillColor: gl.relleno ? gl.tinta : "transparent"
        strokeWidth: gl.grosor; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        scale: Qt.size(gl.lado / 24, gl.lado / 24)
        PathSvg { path: ({
            "campana": "M6 16.5 V11 A6 6 0 0 1 18 11 V16.5 L19.5 18.5 H4.5 Z M10 21 A2.2 2.2 0 0 0 14 21",
            "luna": "M18.6 15 A7.8 7.8 0 0 1 9 5.4 A7.8 7.8 0 1 0 18.6 15 Z",
            "x": "M7 7 L17 17 M17 7 L7 17",
            "ajuste": "M12 8.9 A3.1 3.1 0 1 1 12 15.1 A3.1 3.1 0 1 1 12 8.9 Z M12 3 V5.4 M12 18.6 V21 M3 12 H5.4 M18.6 12 H21 M5.6 5.6 L7.3 7.3 M16.7 16.7 L18.4 18.4 M5.6 18.4 L7.3 16.7 M16.7 7.3 L18.4 5.6",
            "borrar": "M4.5 7 H19.5 M9.5 7 V4.8 H14.5 V7 M6.5 7 L7.4 19.2 A1.8 1.8 0 0 0 9.2 20.8 H14.8 A1.8 1.8 0 0 0 16.6 19.2 L17.5 7",
            "telefono": "M6.6 3.5 H9.2 L10.6 7.5 L8.6 9.1 A11 11 0 0 0 14.9 15.4 L16.5 13.4 L20.5 14.8 V17.4 A2 2 0 0 1 18.3 19.4 A16.5 16.5 0 0 1 4.6 5.7 A2 2 0 0 1 6.6 3.5 Z",
            "mensajes": "M5 5.5 H19 A2 2 0 0 1 21 7.5 V15 A2 2 0 0 1 19 17 H10 L6 20 V17 H5 A2 2 0 0 1 3 15 V7.5 A2 2 0 0 1 5 5.5 Z",
            "correo": "M4.5 6 H19.5 A1.5 1.5 0 0 1 21 7.5 V16.5 A1.5 1.5 0 0 1 19.5 18 H4.5 A1.5 1.5 0 0 1 3 16.5 V7.5 A1.5 1.5 0 0 1 4.5 6 Z M3.5 7 L12 13 L20.5 7",
            "arriba": "M7 14.5 L12 9.5 L17 14.5"
        })[gl.que] || "" }
    }
}
