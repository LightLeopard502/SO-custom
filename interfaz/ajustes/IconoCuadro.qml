import QtQuick

// Icono blanco dentro de un cuadradito redondeado de color (vectorial y centrado).
Item {
    id: q
    property string nombre
    property color color: "#2E8BFF"
    property var colores: []          // degradado (Auraxia)
    property real lado: 24
    width: lado; height: lado
    Forma {
        anchors.fill: parent
        radio: Math.round(q.lado * 0.29)
        relleno: q.color
        colores: q.colores
        posiciones: q.colores.length === 3 ? [0, 0.55, 1] : []
        horizontal: false
    }
    Icono {
        anchors.centerIn: parent
        nombre: q.nombre
        lado: Math.round(q.lado * (q.nombre === "auraxia" ? 0.7 : 0.62))
        color: "white"
    }
}
