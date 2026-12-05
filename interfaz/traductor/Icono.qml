import QtQuick
import QtQuick.Shapes

// Iconos de línea dibujados en vectorial (nítidos a cualquier tamaño) para la burbuja y los subtítulos
Shape {
    property string que
    property color tinta: "white"
    property real lado: 16
    property real grosor: 1.9
    width: lado; height: lado
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: tinta; fillColor: "transparent"
        strokeWidth: grosor; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        scale: Qt.size(lado / 24, lado / 24)
        PathSvg { path: ({
            "copiar":   "M8 8 H18 A3 3 0 0 1 21 11 V18 A3 3 0 0 1 18 21 H11 A3 3 0 0 1 8 18 Z M16 8 V6 A3 3 0 0 0 13 3 H6 A3 3 0 0 0 3 6 V13 A3 3 0 0 0 6 16 H8",
            "cambiar":  "M4 7 H17 L14 4 M20 17 H7 L10 20",
            "altavoz":  "M4 9 V15 H8 L13 19 V5 L8 9 Z M16.5 8.5 A5 5 0 0 1 16.5 15.5 M19 6 A8.5 8.5 0 0 1 19 18",
            "bombilla": "M9 18 H15 M10 21 H14 M12 3 A6 6 0 0 0 8.5 13.9 C9.1 14.4 9.5 15.1 9.5 16 H14.5 C14.5 15.1 14.9 14.4 15.5 13.9 A6 6 0 0 0 12 3 Z",
            "globo":    "M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12 Z M3 12 H21 M12 3 C14.5 5.6 15.8 8.6 15.8 12 C15.8 15.4 14.5 18.4 12 21 C9.5 18.4 8.2 15.4 8.2 12 C8.2 8.6 9.5 5.6 12 3 Z",
            "cc":       "M6 5 H18 A3.5 3.5 0 0 1 21.5 8.5 V15.5 A3.5 3.5 0 0 1 18 19 H6 A3.5 3.5 0 0 1 2.5 15.5 V8.5 A3.5 3.5 0 0 1 6 5 Z M10.5 10.2 A2.4 2.4 0 1 0 10.5 13.8 M17 10.2 A2.4 2.4 0 1 0 17 13.8",
            "cerrar":   "M6 6 L18 18 M18 6 L6 18",
            "mover":    "M9 6 V6.1 M15 6 V6.1 M9 12 V12.1 M15 12 V12.1 M9 18 V18.1 M15 18 V18.1",
            "tam":      "M4 18 L9 6 L14 18 M5.8 14 H12.2 M15 18 L18 10.5 L21 18 M16 16 H20",
            "lista":    "M8 6 H21 M8 12 H21 M8 18 H17 M3.5 6 V6.1 M3.5 12 V12.1 M3.5 18 V18.1",
            "ok":       "M5 12.5 L9.5 17 L19 7.5",
            "pausa":    "M8 5 V19 M16 5 V19"
        })[que] || "" }
    }
}
