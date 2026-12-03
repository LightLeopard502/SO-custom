import QtQuick
import QtQuick.Window

// Forma de los Ajustes: rectángulo / círculo / pastilla nítido y con bordes suavizados.
//  - De un color liso: Rectangle (Qt ya lo suaviza).
//  - Con degradado o con borde: dibujo vectorial (SVG) hecho al tamaño exacto de la pantalla.
// (No se usa Shape porque dentro de listas que se desplazan a veces no respeta el recorte.)
Item {
    id: forma
    property color relleno: "white"
    property var colores: []
    property var posiciones: []
    property bool horizontal: false
    property real radio: Math.min(width, height) / 2
    property color borde: "transparent"
    property real grosorBorde: 0

    readonly property bool conDegradado: !!colores && colores.length > 1
    readonly property bool vectorial: conDegradado || grosorBorde > 0
    readonly property real r: Math.max(0, Math.min(radio, Math.min(width, height) / 2))
    readonly property real dpr: Math.max(2, Screen.devicePixelRatio)

    function hex(c) {
        var q = Qt.color(c)
        function h(v) { var s = Math.round(v * 255).toString(16); return s.length < 2 ? "0" + s : s }
        return "#" + h(q.r) + h(q.g) + h(q.b)
    }
    function op(c) { return Qt.color(c).a.toFixed(3) }
    readonly property string svg: {
        if (!vectorial || width <= 0 || height <= 0) return ""
        var w = width, hgt = height, g = grosorBorde
        var paradas = ""
        if (conDegradado) {
            for (var i = 0; i < colores.length; i++) {
                var pos = (posiciones && posiciones.length === colores.length) ? posiciones[i] : i / (colores.length - 1)
                paradas += "<stop offset='" + pos + "' stop-color='" + hex(colores[i]) + "' stop-opacity='" + op(colores[i]) + "'/>"
            }
        }
        var defs = conDegradado ? "<defs><linearGradient id='d' x1='0' y1='0' x2='" + (horizontal ? 1 : 0) + "' y2='" + (horizontal ? 0 : 1) + "'>" + paradas + "</linearGradient></defs>" : ""
        var fill = conDegradado ? "url(#d)" : (Qt.color(relleno).a > 0 ? hex(relleno) : "none")
        var fop = conDegradado ? "1" : op(relleno)
        var trazo = g > 0 ? " stroke='" + hex(borde) + "' stroke-opacity='" + op(borde) + "' stroke-width='" + g + "'" : ""
        return "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 " + w + " " + hgt + "'>" + defs
             + "<rect x='" + g / 2 + "' y='" + g / 2 + "' width='" + Math.max(0, w - g) + "' height='" + Math.max(0, hgt - g)
             + "' rx='" + Math.max(0, r - g / 2) + "' fill='" + fill + "' fill-opacity='" + fop + "'" + trazo + "/></svg>"
    }

    Rectangle {
        anchors.fill: parent
        visible: !forma.vectorial
        radius: forma.r
        color: forma.relleno
    }
    Image {
        anchors.fill: parent
        visible: forma.vectorial
        source: forma.svg ? "image://svg/" + encodeURIComponent(forma.svg) : ""
        sourceSize: Qt.size(Math.ceil(forma.width * forma.dpr), Math.ceil(forma.height * forma.dpr))
        smooth: true
        cache: true
    }
}
