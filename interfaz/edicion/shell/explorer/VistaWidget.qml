import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// Vista previa de un widget de Aurora en el panel de widgets (como en la maqueta aprobada).
// Se dibuja con formas y texto (vectorial): nítida a cualquier escala.
Rectangle {
    id: w
    property string tipo
    property bool oscuro: false
    readonly property color tx: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color tx2: oscuro ? Qt.rgba(235 / 255, 233 / 255, 1, 0.58) : "#6B6A80"
    readonly property color ac: oscuro ? "#9A7BFF" : "#7B4DFF"
    readonly property color pista: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.10)
    readonly property var tam: ({ calendario: [196, 196], equipo: [296, 196], foco: [196, 196], red: [196, 94],
                                  ia: [296, 94], portapapeles: [296, 196], proyectos: [296, 196], servidores: [196, 196] })
    width: (tam[tipo] || [196, 196])[0]
    height: (tam[tipo] || [196, 196])[1]
    radius: 22; antialiasing: true
    color: oscuro ? Qt.rgba(0.14, 0.13, 0.24, 0.92) : Qt.rgba(1, 1, 1, 0.86)
    border.width: 1
    border.color: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.9)

    component T: Text { color: w.tx; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium; renderType: Text.QtRendering }
    component Tit: T { font.family: "Sora"; font.pixelSize: 14; font.weight: Font.DemiBold }
    component T2: T { color: w.tx2; font.pixelSize: 12 }
    component Barra: Rectangle {
        property real valor: 0
        property color tinte: w.ac
        height: 6; radius: 3; color: w.pista; antialiasing: true
        Rectangle { height: 6; radius: 3; color: parent.tinte; width: parent.width * parent.valor; antialiasing: true }
    }
    component Cabecera: Item {
        property string titulo
        property string glifo
        property color tinte: w.tx
        width: parent.width; height: 20
        Tit { text: parent.titulo; color: parent.tinte; anchors.verticalCenter: parent.verticalCenter }
        Glifo { nombre: parent.glifo; width: 16; height: 16; color: w.tx2; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 18
        anchors.topMargin: 16

        // Calendario
        Column {
            visible: w.tipo === "calendario"
            width: parent.width; spacing: 8
            Item { width: parent.width; height: 20
                Tit { text: "Diciembre"; color: "#FF453A" }
                T2 { text: "2026"; anchors.right: parent.right } }
            Grid {
                columns: 7; width: parent.width; rowSpacing: 2
                Repeater {
                    model: 7 + 32
                    Item {
                        width: 160 / 7; height: 20
                        Rectangle { visible: index === 7 + 4; anchors.centerIn: parent; width: 20; height: 20; radius: 10; color: w.ac; antialiasing: true }
                        T {
                            anchors.centerIn: parent
                            font.pixelSize: index < 7 ? 11 : 12
                            color: index < 7 ? w.tx2 : (index === 7 + 4 ? "white" : w.tx)
                            text: index < 7 ? ["L", "M", "X", "J", "V", "S", "D"][index] : (index - 7 >= 1 ? (index - 7) : "")
                        }
                    }
                }
            }
        }
        // Equipo
        Column {
            visible: w.tipo === "equipo"
            width: parent.width; spacing: 12
            Cabecera { titulo: "Equipo"; glifo: "chip" }
            Repeater {
                model: [["Procesador", "14 % · 52 °C", 0.14, "#30D158"], ["Gráfica", "23 % · 41 °C", 0.23, "ac"], ["Memoria", "6,2 de 16 GB", 0.39, "#32B4FF"]]
                Column {
                    width: parent.width; spacing: 6
                    Item { width: parent.width; height: 16
                        T { text: modelData[0] }
                        T2 { text: modelData[1]; anchors.right: parent.right } }
                    Barra { width: parent.width; valor: modelData[2]; tinte: modelData[3] === "ac" ? w.ac : modelData[3] }
                }
            }
        }
        // Foco
        Column {
            visible: w.tipo === "foco"
            width: parent.width; spacing: 10
            Cabecera { titulo: "Foco"; glifo: "ojo" }
            Item {
                width: parent.width; height: 96
                Shape {
                    anchors.centerIn: parent; width: 96; height: 96
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: w.pista; strokeWidth: 8; fillColor: "transparent"
                        PathAngleArc { centerX: 48; centerY: 48; radiusX: 44; radiusY: 44; startAngle: 0; sweepAngle: 360 } }
                    ShapePath { strokeColor: "#FF6B3D"; strokeWidth: 8; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 48; centerY: 48; radiusX: 44; radiusY: 44; startAngle: -90; sweepAngle: 223 } }
                }
                Tit { anchors.centerIn: parent; text: "15:32"; font.pixelSize: 21 }
            }
            T2 { text: "Hasta las 17:00"; anchors.horizontalCenter: parent.horizontalCenter }
        }
        // Red
        Column {
            visible: w.tipo === "red"
            width: parent.width; spacing: 10
            Cabecera { titulo: "Red"; glifo: "wifi" }
            Row {
                spacing: 18
                Row { spacing: 4; Tit { text: "48"; font.pixelSize: 20 } T2 { text: "Mb/s ↓"; anchors.baseline: parent.children[0].baseline } }
                Row { spacing: 4; Tit { text: "12"; font.pixelSize: 20 } T2 { text: "Mb/s ↑"; anchors.baseline: parent.children[0].baseline } }
            }
        }
        // Pregunta rápida (Auraxia)
        Column {
            visible: w.tipo === "ia"
            width: parent.width; spacing: 10
            Row { spacing: 9
                Kirigami.Icon { source: "aurora-auraxia"; fallback: "auraxia"; width: 24; height: 24 }
                Tit { text: "Pregunta rápida"; anchors.verticalCenter: parent.verticalCenter } }
            Rectangle { width: parent.width; height: 30; radius: 15; antialiasing: true; color: w.pista
                T2 { text: "Pregúntale a Auraxia…"; x: 12; anchors.verticalCenter: parent.verticalCenter } }
        }
        // Portapapeles
        Column {
            visible: w.tipo === "portapapeles"
            width: parent.width; spacing: 7
            Cabecera { titulo: "Portapapeles"; glifo: "clip" }
            Repeater {
                model: ["npm run build", "https://aurora.local/clientes", "Factura cliente.pdf", "Hola, te paso el presupuesto…"]
                Rectangle { width: parent.width; height: 29; radius: 10; antialiasing: true; color: w.pista
                    T { text: modelData; x: 11; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 12
                        font.family: index === 0 ? "JetBrains Mono" : "Inter" } }
            }
        }
        // Proyectos
        Column {
            visible: w.tipo === "proyectos"
            width: parent.width; spacing: 12
            Cabecera { titulo: "Proyectos"; glifo: "carpeta" }
            Repeater {
                model: [["Web panadería", "main · 2 cambios", "hoy"], ["Bot de reservas", "main", "ayer"], ["SO-custom", "claude/…", "2 d"]]
                Item { width: parent.width; height: 28
                    Rectangle { width: 28; height: 28; radius: 14; color: w.pista; antialiasing: true
                        Glifo { anchors.centerIn: parent; nombre: "carpeta"; width: 14; height: 14; color: w.ac; grosor: 1.6 } }
                    Column { x: 38; anchors.verticalCenter: parent.verticalCenter
                        T { text: modelData[0] }
                        T2 { text: modelData[1]; font.pixelSize: 11 } }
                    T2 { text: modelData[2]; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter } }
            }
        }
        // Servidores
        Column {
            visible: w.tipo === "servidores"
            width: parent.width; spacing: 13
            Cabecera { titulo: "Servidores"; glifo: "servidor" }
            Repeater {
                model: [["VPS n8n", "#30D158", "38 ms"], ["Web clientes", "#30D158", "41 ms"], ["Pruebas", "#FF9F0A", "lento"]]
                Item { width: parent.width; height: 16
                    Rectangle { width: 8; height: 8; radius: 4; color: modelData[1]; anchors.verticalCenter: parent.verticalCenter; antialiasing: true }
                    T { x: 16; text: modelData[0]; anchors.verticalCenter: parent.verticalCenter }
                    T2 { text: modelData[2]; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter } }
            }
        }
    }
}
