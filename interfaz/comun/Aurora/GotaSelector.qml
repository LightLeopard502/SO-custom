import QtQuick

// Gota de cristal que marca la opción elegida en un selector (pestañas, categorías).
// Al cambiar de opción el borde que va delante corre más que el de detrás, así que
// la gota se estira, se vuelve de cristal mientras viaja y se recoge al llegar.
// Se pone DETRÁS de las opciones, en el mismo padre, y se le pasa dónde está la elegida.
Item {
    id: g
    property real ox: 0              // x de la opción elegida (en coordenadas del padre)
    property real ow: 0              // ancho de la opción elegida
    property real alto: 30
    property color relleno: Qt.rgba(1, 1, 1, 0.92)
    property real radio: -1           // -1 = pastilla
    property color aro: "transparent" // borde de color cuando está quieta (tarjetas)
    property real grosorAro: 2
    property bool listo: false

    property real izq: ox
    property real der: ox + ow
    property bool haciaDer: true
    readonly property real vidrio: Math.min(1, Math.max(0, (der - izq) - ow) / 36)

    function ir() {
        if (!listo) { izq = ox; der = ox + ow; return }
        haciaDer = ox > izq
        izq = ox; der = ox + ow
    }
    onOxChanged: ir()
    onOwChanged: ir()
    Component.onCompleted: { izq = ox; der = ox + ow; listo = true }

    Behavior on izq { enabled: g.listo; NumberAnimation { duration: g.haciaDer ? 420 : 250; easing.type: g.haciaDer ? Easing.InOutCubic : Easing.OutCubic } }
    Behavior on der { enabled: g.listo; NumberAnimation { duration: g.haciaDer ? 250 : 420; easing.type: g.haciaDer ? Easing.OutCubic : Easing.InOutCubic } }

    x: izq; width: Math.max(alto, der - izq)
    height: alto

    Item {
        anchors.centerIn: parent; width: parent.width; height: g.alto * (1 - 0.08 * g.vidrio)
        Rectangle {   // cuerpo: opaco quieta, cristal mientras viaja
            anchors.fill: parent; radius: g.radio < 0 ? height / 2 : g.radio; antialiasing: true
            color: Qt.rgba(g.relleno.r, g.relleno.g, g.relleno.b, g.relleno.a * (1 - 0.72 * g.vidrio))
            border.width: g.aro.a > 0 ? g.grosorAro : (g.vidrio > 0.02 ? 1 : 0)
            border.color: g.aro.a > 0 ? Qt.tint(g.aro, Qt.rgba(1, 1, 1, 0.45 * g.vidrio)) : Qt.rgba(1, 1, 1, 0.85 * g.vidrio)
        }
        Rectangle {   // brillo arriba
            visible: g.vidrio > 0.02; opacity: g.vidrio
            x: Math.min(parent.height * 0.3, 14); width: parent.width - 2 * x; y: 2; height: Math.min(parent.height * 0.36, 14)
            radius: height / 2
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.75) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        Rectangle {   // reflejo abajo
            visible: g.vidrio > 0.02
            x: Math.min(parent.height * 0.4, 18); width: parent.width - 2 * x; height: 1.2; y: parent.height - 3
            radius: 1; color: Qt.rgba(1, 1, 1, 0.55 * g.vidrio)
        }
    }
}
