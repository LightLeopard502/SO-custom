// Forma: rectángulo / círculo / pastilla dibujado como trazado vectorial
// con suavizado (Rectangle con degradado y radio sale con los bordes en
// dientes de sierra). Copia idéntica en cada carpeta que la usa; la de
// referencia es comun/Aurora/Forma.qml.
//   relleno:   color liso
//   colores:   lista de 2 a 4 colores para un degradado (gana a relleno)
//   posiciones: dónde va cada color (0..1); por defecto, repartidos
//   horizontal: degradado de izquierda a derecha (si no, de arriba abajo)
//   radio, borde, grosorBorde
import QtQuick
import QtQuick.Shapes

Shape {
    id: forma
    property color relleno: "white"
    property var colores: []
    property var posiciones: []
    property bool horizontal: false
    property real radio: Math.min(width, height) / 2
    property color borde: "transparent"
    property real grosorBorde: 0

    readonly property bool conDegradado: colores && colores.length > 1
    function _c(i) { return conDegradado ? colores[Math.min(i, colores.length - 1)] : relleno }
    function _p(i) {
        if (!conDegradado) return i / 3
        var n = colores.length
        if (i >= n) return 1
        return (posiciones && posiciones.length === n) ? posiciones[i] : i / (n - 1)
    }

    preferredRendererType: Shape.CurveRenderer
    antialiasing: true

    ShapePath {
        strokeWidth: forma.grosorBorde > 0 ? forma.grosorBorde : -1
        strokeColor: forma.borde
        fillColor: forma.relleno
        fillGradient: forma.conDegradado ? lineal : null
        PathRectangle {
            x: forma.grosorBorde / 2; y: forma.grosorBorde / 2
            width: Math.max(0, forma.width - forma.grosorBorde)
            height: Math.max(0, forma.height - forma.grosorBorde)
            radius: Math.max(0, Math.min(forma.radio, Math.min(forma.width, forma.height) / 2) - forma.grosorBorde / 2)
        }
    }
    LinearGradient {
        id: lineal
        x1: 0; y1: 0
        x2: forma.horizontal ? forma.width : 0
        y2: forma.horizontal ? 0 : forma.height
        GradientStop { position: forma._p(0); color: forma._c(0) }
        GradientStop { position: forma._p(1); color: forma._c(1) }
        GradientStop { position: forma._p(2); color: forma._c(2) }
        GradientStop { position: forma._p(3); color: forma._c(3) }
    }
}
