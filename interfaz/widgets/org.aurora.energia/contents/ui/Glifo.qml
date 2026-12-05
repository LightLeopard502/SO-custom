import QtQuick
import QtQuick.Shapes

// Iconos de línea de Aurora dibujados como trazado vectorial (nítidos a cualquier tamaño).
Shape {
    id: gl
    property string que
    property color tinta: "black"
    property real lado: 16
    property real grosor: 1.7
    width: lado; height: lado
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: gl.tinta
        fillColor: gl.que === "equilibrado-lleno" ? gl.tinta : "transparent"
        strokeWidth: gl.grosor; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        scale: Qt.size(gl.lado / 24, gl.lado / 24)
        PathSvg { path: ({
            "ahorro": "M5 19 C5 10 10.5 5 19.5 4.5 C19 13.5 14 19 5 19 Z M5 19 L13 11",
            "equilibrado": "M12 3.5 A8.5 8.5 0 1 1 12 20.5 A8.5 8.5 0 1 1 12 3.5 Z M12 3.5 V20.5",
            "rendimiento": "M14 4.5 C17 3.8 19.4 4 20 4.6 C20.6 5.2 20.8 7.6 20 10.6 L13.3 17.3 L7.3 11.3 Z M7.3 11.3 L4.3 11.7 L3 14.8 L7 14.4 M13.3 17.3 L12.9 20.3 L9.8 21.6 L10.2 17.6 M15.6 7.4 A1.5 1.5 0 1 1 15.6 10.4 A1.5 1.5 0 1 1 15.6 7.4 Z M6 18.6 C5 19.6 4.8 21.2 4.8 21.2 C4.8 21.2 6.4 21 7.4 20",
            "sol": "M12 8.2 A3.8 3.8 0 1 1 12 15.8 A3.8 3.8 0 1 1 12 8.2 Z M12 3 V5.2 M12 18.8 V21 M3 12 H5.2 M18.8 12 H21 M5.6 5.6 L7.2 7.2 M16.8 16.8 L18.4 18.4 M5.6 18.4 L7.2 16.8 M16.8 7.2 L18.4 5.6",
            "info": "M12 3.5 A8.5 8.5 0 1 1 12 20.5 A8.5 8.5 0 1 1 12 3.5 Z M12 11 V16.5 M12 7.8 V8",
            "ajuste": "M12 8.9 A3.1 3.1 0 1 1 12 15.1 A3.1 3.1 0 1 1 12 8.9 Z M12 3 V5.4 M12 18.6 V21 M3 12 H5.4 M18.6 12 H21 M5.6 5.6 L7.3 7.3 M16.7 16.7 L18.4 18.4 M5.6 18.4 L7.3 16.7 M16.7 7.3 L18.4 5.6",
            "bateria": "M4.5 7.5 H17.5 A1.5 1.5 0 0 1 19 9 V15 A1.5 1.5 0 0 1 17.5 16.5 H4.5 A1.5 1.5 0 0 1 3 15 V9 A1.5 1.5 0 0 1 4.5 7.5 Z M21.2 10.5 V13.5"
        })[gl.que] || "" }
    }
    // media luna rellena del icono «equilibrado»
    ShapePath {
        strokeWidth: -1
        fillColor: gl.que === "equilibrado" ? gl.tinta : "transparent"
        scale: Qt.size(gl.lado / 24, gl.lado / 24)
        PathSvg { path: "M12 3.5 A8.5 8.5 0 0 1 12 20.5 Z" }
    }
}
