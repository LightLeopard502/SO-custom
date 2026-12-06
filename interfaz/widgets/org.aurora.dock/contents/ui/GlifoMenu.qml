import QtQuick
import QtQuick.Shapes

// Iconos de línea del menú del dock (copia de los de la barra) (trazado vectorial: nítidos a cualquier tamaño).
Shape {
    id: gl
    property string que
    property color tinta: "black"
    property real lado: 16
    property real grosor: 1.6
    width: lado; height: lado
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: gl.tinta; fillColor: "transparent"
        strokeWidth: gl.grosor; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        scale: Qt.size(gl.lado / 24, gl.lado / 24)
        PathSvg { path: ({
            "info": "M12 3.5 A8.5 8.5 0 1 1 12 20.5 A8.5 8.5 0 1 1 12 3.5 Z M12 11 V16.5 M12 7.8 V8",
            "ajuste": "M12 8.9 A3.1 3.1 0 1 1 12 15.1 A3.1 3.1 0 1 1 12 8.9 Z M12 3 V5.4 M12 18.6 V21 M3 12 H5.4 M18.6 12 H21 M5.6 5.6 L7.3 7.3 M16.7 16.7 L18.4 18.4 M5.6 18.4 L7.3 16.7 M16.7 7.3 L18.4 5.6",
            "apps": "M4.5 4 H9.5 A0.5 0.5 0 0 1 10 4.5 V9.5 A0.5 0.5 0 0 1 9.5 10 H4.5 A0.5 0.5 0 0 1 4 9.5 V4.5 A0.5 0.5 0 0 1 4.5 4 Z M14.5 4 H19.5 A0.5 0.5 0 0 1 20 4.5 V9.5 A0.5 0.5 0 0 1 19.5 10 H14.5 A0.5 0.5 0 0 1 14 9.5 V4.5 A0.5 0.5 0 0 1 14.5 4 Z M4.5 14 H9.5 A0.5 0.5 0 0 1 10 14.5 V19.5 A0.5 0.5 0 0 1 9.5 20 H4.5 A0.5 0.5 0 0 1 4 19.5 V14.5 A0.5 0.5 0 0 1 4.5 14 Z M14.5 14 H19.5 A0.5 0.5 0 0 1 20 14.5 V19.5 A0.5 0.5 0 0 1 19.5 20 H14.5 A0.5 0.5 0 0 1 14 19.5 V14.5 A0.5 0.5 0 0 1 14.5 14 Z",
            "suspender": "M12 3.5 A8.5 8.5 0 1 1 12 20.5 A8.5 8.5 0 1 1 12 3.5 Z M9.6 9 V15 M14.4 9 V15",
            "reiniciar": "M19.2 12 A7.2 7.2 0 1 1 17 6.8 M19.2 4.2 V8 H15.4",
            "apagar": "M12 3.5 V11.5 M7.2 6.6 A7.6 7.6 0 1 0 16.8 6.6",
            "candado": "M6.5 10.8 H17.5 A1.8 1.8 0 0 1 19.3 12.6 V18.7 A1.8 1.8 0 0 1 17.5 20.5 H6.5 A1.8 1.8 0 0 1 4.7 18.7 V12.6 A1.8 1.8 0 0 1 6.5 10.8 Z M8.3 10.8 V8 A3.7 3.7 0 0 1 15.7 8 V10.8",
            "salir": "M9.5 4.5 H6.5 A1.8 1.8 0 0 0 4.7 6.3 V17.7 A1.8 1.8 0 0 0 6.5 19.5 H9.5 M14.5 7.8 L18.7 12 L14.5 16.2 M18.7 12 H9.5",
            "carpeta": "M3.5 7 A1.8 1.8 0 0 1 5.3 5.2 H9.4 L11.5 7.6 H18.7 A1.8 1.8 0 0 1 20.5 9.4 V17.2 A1.8 1.8 0 0 1 18.7 19 H5.3 A1.8 1.8 0 0 1 3.5 17.2 Z",
            "doc": "M6.5 3.5 H14 L18 7.5 V20.5 H6.5 Z M14 3.5 V7.5 H18",
            "pegar": "M7 5 H17 A1.5 1.5 0 0 1 18.5 6.5 V19 A1.5 1.5 0 0 1 17 20.5 H7 A1.5 1.5 0 0 1 5.5 19 V6.5 A1.5 1.5 0 0 1 7 5 Z M9.5 5 V3.6 H14.5 V5",
            "fondo": "M4.5 5 H19.5 A1.5 1.5 0 0 1 21 6.5 V17.5 A1.5 1.5 0 0 1 19.5 19 H4.5 A1.5 1.5 0 0 1 3 17.5 V6.5 A1.5 1.5 0 0 1 4.5 5 Z M8.5 8.5 A1.8 1.8 0 1 1 8.5 12.1 A1.8 1.8 0 1 1 8.5 8.5 Z M21 15 L16 10 L7.5 19",
            "lapiz": "M5 19 L6.1 14.4 L15.8 4.7 A2.1 2.1 0 0 1 18.8 7.7 L9.1 17.4 Z M14.3 6.2 L17.3 9.2",
            "escritorio": "M4.5 4.5 H19.5 A1.5 1.5 0 0 1 21 6 V15 A1.5 1.5 0 0 1 19.5 16.5 H4.5 A1.5 1.5 0 0 1 3 15 V6 A1.5 1.5 0 0 1 4.5 4.5 Z M8.5 20 H15.5 M12 16.5 V20",
            "ocultar": "M5.5 17.5 H18.5",
            "maximizar": "M5 9 V5 H9 M15 5 H19 V9 M19 15 V19 H15 M9 19 H5 V15",
            "completa": "M4 8 V4 H8 M16 4 H20 V8 M20 16 V20 H16 M8 20 H4 V16 M9 9 H15 V15 H9 Z",
            "cerrar": "M7 7 L17 17 M17 7 L7 17",
            "nueva": "M4.5 5 H19.5 A1.5 1.5 0 0 1 21 6.5 V17.5 A1.5 1.5 0 0 1 19.5 19 H4.5 A1.5 1.5 0 0 1 3 17.5 V6.5 A1.5 1.5 0 0 1 4.5 5 Z M3 9 H21 M12 11.8 V16.6 M9.6 14.2 H14.4",
            "fijar": "M9 3.5 H15 M10 3.5 V9.5 L7 13 H17 L14 9.5 V3.5 M12 13 V20.5",
            "quitar": "M9 3.5 H15 M10 3.5 V9.5 L7 13 H17 L14 9.5 V3.5 M12 13 V20.5 M4 4 L20 20",
            "cerrarapp": "M12 3.5 A8.5 8.5 0 1 1 12 20.5 A8.5 8.5 0 1 1 12 3.5 Z M9 9 L15 15 M15 9 L9 15",
            "forzar": "M12 3.5 A8.5 8.5 0 1 1 12 20.5 A8.5 8.5 0 1 1 12 3.5 Z M6 6 L18 18",
            "der": "M9.5 6 L15.5 12 L9.5 18"
        })[gl.que] || "" }
    }
}
