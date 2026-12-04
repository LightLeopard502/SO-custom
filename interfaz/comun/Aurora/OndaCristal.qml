import QtQuick
import QtQuick.Shapes

// Onda de cristal: cada golpe de la música lanza un anillo de luz que recorre la lámina de
// cristal desde un punto (el botón de play). Golpe fuerte (bombo) = onda grande y lenta;
// golpe suave (palmas, caja) = onda pequeña y rápida; un toque lanza una onda desde el dedo.
// Barato: 6 anillos que se reciclan; cada uno es UNA forma dibujada una sola vez a su tamaño
// máximo y que solo cambia de escala y opacidad (la gráfica no vuelve a dibujar nada).
Item {
    id: onda
    property real origenX: width / 2
    property real origenY: height / 2
    property color tinte: "#8b5cff"     // color de la portada (el filo de la onda)
    property bool claro: false          // cristal claro (widget de día): luz más contenida
    property bool activa: true          // sin música: no se lanza nada y no se gasta nada
    property real intensidad: 1
    readonly property real alcance: {   // hasta la esquina más lejana
        var dx = Math.max(origenX, width - origenX), dy = Math.max(origenY, height - origenY)
        return Math.sqrt(dx * dx + dy * dy) + 12
    }
    property int siguiente: 0
    // pulso del último golpe (1 → 0): lo usan las barritas del ritmo
    property real pulso: 0
    NumberAnimation on pulso { id: caida; running: false; to: 0; duration: 380; easing.type: Easing.OutQuad }
    // tipo: "bombo" | "palma" | "toque"; fuerza 0..1
    function lanzar(tipo, fuerza, x, y) {
        if (!activa && tipo !== "toque") return
        var a = anillos.itemAt(siguiente); siguiente = (siguiente + 1) % anillos.count
        a.cx = x === undefined ? origenX : x
        a.cy = y === undefined ? origenY : y
        a.fuerza = Math.max(0.25, Math.min(1, fuerza === undefined ? 1 : fuerza)) * intensidad
        a.hasta = tipo === "palma" ? 0.55 : tipo === "toque" ? 0.8 : 1.0
        a.dur = tipo === "palma" ? 620 : tipo === "toque" ? 900 : 1150
        a.anim.restart()
        if (tipo !== "toque") { caida.stop(); pulso = Math.max(pulso, tipo === "bombo" ? 1 : 0.6) * 1; caida.start() }
    }

    Repeater {
        id: anillos
        model: 6
        Shape {
            id: an
            property real cx: 0; property real cy: 0
            property real fuerza: 1; property real hasta: 1; property int dur: 1000
            property real p: 0                 // 0 = nace, 1 = se ha ido
            property alias anim: vida
            readonly property real r: onda.alcance
            visible: vida.running
            x: cx - r; y: cy - r; width: 2 * r; height: 2 * r
            scale: 0.04 + p * hasta
            opacity: fuerza * Math.pow(1 - p, 1.4) * Math.min(1, p * 12)
            preferredRendererType: Shape.CurveRenderer
            NumberAnimation on p { id: vida; running: false; from: 0; to: 1; duration: an.dur
                easing.type: Easing.OutCubic }
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: an.r; centerY: an.r; centerRadius: an.r
                    focalX: an.r; focalY: an.r; focalRadius: 0
                    // de dentro a fuera: cristal tranquilo, lomo de luz, sombra del valle y
                    // un filo del color de la portada (como la luz que se separa en un prisma)
                    GradientStop { position: 0.00; color: "transparent" }
                    GradientStop { position: 0.72; color: "transparent" }
                    GradientStop { position: 0.84; color: Qt.rgba(1, 1, 1, onda.claro ? 0.10 : 0.07) }
                    GradientStop { position: 0.925; color: Qt.rgba(1, 1, 1, onda.claro ? 0.55 : 0.42) }
                    GradientStop { position: 0.950; color: Qt.rgba(0, 0, 0, onda.claro ? 0.18 : 0.30) }
                    GradientStop { position: 0.975; color: Qt.rgba(onda.tinte.r, onda.tinte.g, onda.tinte.b, 0.45) }
                    GradientStop { position: 1.00; color: "transparent" }
                }
                PathAngleArc { centerX: an.r; centerY: an.r; radiusX: an.r; radiusY: an.r; startAngle: 0; sweepAngle: 360 }
            }
        }
    }
}
