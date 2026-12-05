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
            "movil": "M8.5 2.5 H15.5 A2 2 0 0 1 17.5 4.5 V19.5 A2 2 0 0 1 15.5 21.5 H8.5 A2 2 0 0 1 6.5 19.5 V4.5 A2 2 0 0 1 8.5 2.5 Z M10.8 18.5 H13.2",
            "sonar": "M12 9.8 A2.2 2.2 0 1 1 12 14.2 A2.2 2.2 0 1 1 12 9.8 Z M7.4 7.4 A6.5 6.5 0 0 0 7.4 16.6 M16.6 7.4 A6.5 6.5 0 0 1 16.6 16.6 M4.3 4.3 A11 11 0 0 0 4.3 19.7 M19.7 4.3 A11 11 0 0 1 19.7 19.7",
            "enviar": "M3.5 12 L20.5 4.5 L13 20.5 L11 13 Z M11 13 L20.5 4.5",
            "pegar": "M9.5 9 H19 A1.5 1.5 0 0 1 20.5 10.5 V19 A1.5 1.5 0 0 1 19 20.5 H10.5 A1.5 1.5 0 0 1 9 19 V9.5 M15 9 V5 A1.5 1.5 0 0 0 13.5 3.5 H5 A1.5 1.5 0 0 0 3.5 5 V13.5 A1.5 1.5 0 0 0 5 15 H9",
            "pantalla": "M8.5 2.5 H15.5 A2 2 0 0 1 17.5 4.5 V15.5 A2 2 0 0 1 15.5 17.5 H8.5 A2 2 0 0 1 6.5 15.5 V4.5 A2 2 0 0 1 8.5 2.5 Z M4 21 H20 M12 17.5 V21",
            "x": "M7 7 L17 17 M17 7 L7 17",
            "telefono": "M6.6 3.5 H9.2 L10.6 7.5 L8.6 9.1 A11 11 0 0 0 14.9 15.4 L16.5 13.4 L20.5 14.8 V17.4 A2 2 0 0 1 18.3 19.4 A16.5 16.5 0 0 1 4.6 5.7 A2 2 0 0 1 6.6 3.5 Z",
            "mensajes": "M5 5.5 H19 A2 2 0 0 1 21 7.5 V15 A2 2 0 0 1 19 17 H10 L6 20 V17 H5 A2 2 0 0 1 3 15 V7.5 A2 2 0 0 1 5 5.5 Z",
            "aviso": "M6 16.5 V11 A6 6 0 0 1 18 11 V16.5 L19.5 18.5 H4.5 Z M10 21 A2.2 2.2 0 0 0 14 21"
        })[gl.que] || "" }
    }
}
