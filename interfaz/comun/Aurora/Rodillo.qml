import QtQuick

// Porcentaje con números que ruedan, como un cuentakilómetros: cada cifra es una tira 0-9 que
// gira. El valor sigue al real con un muelle (igual que la barra). «rueda: false» = números fijos.
Item {
    id: r
    property real valor: 0            // 0..100
    property bool rueda: true
    property color color: "white"
    property string familia: "Sora"
    property int tam: 24
    property int peso: Font.DemiBold
    property real opacidadPc: 0.6

    property real v: Math.max(0, Math.min(100, valor))
    Behavior on v { enabled: r.rueda; SpringAnimation { spring: 3.2; damping: 0.3; epsilon: 0.05 } }
    // sin rodar se enseña el número entero, sin decimales a medio girar
    readonly property real vv: rueda ? v : Math.round(v)
    readonly property real alto: tam * 1.2
    readonly property real anchoCifra: tam * 0.64
    readonly property int cifras: vv >= 99.5 ? 3 : (vv >= 9.5 ? 2 : 1)
    implicitWidth: cifras * anchoCifra + pc.implicitWidth + tam * 0.12
    implicitHeight: alto

    // posición de cada tira (unidades continuas; decenas y centenas saltan al pasar de 9 a 0)
    readonly property real u: vv % 10
    readonly property real frac: Math.max(0, u - 9)
    readonly property var pos: [vv >= 100 ? 1 : 0, Math.floor(vv / 10) % 10 + (vv < 100 ? frac : 0), u]

    Row {
        id: fila
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: 3
            Item {
                required property int index
                visible: index >= 3 - r.cifras
                width: visible ? r.anchoCifra : 0; height: r.alto; clip: true
                Column {
                    y: -r.pos[index] * r.alto
                    Repeater {
                        model: 11
                        Text {
                            required property int index
                            width: r.anchoCifra; height: r.alto
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            text: index % 10; color: r.color
                            font.family: r.familia; font.pixelSize: r.tam; font.weight: r.peso
                            font.features: { "tnum": 1 }
                            renderType: Text.CurveRendering
                        }
                    }
                }
            }
        }
        Text {
            id: pc
            text: "%"; color: r.color; opacity: r.opacidadPc
            leftPadding: r.tam * 0.05; topPadding: r.tam * 0.3
            font.family: r.familia; font.pixelSize: Math.round(r.tam * 0.62); font.weight: r.peso
            height: r.alto; verticalAlignment: Text.AlignVCenter
            renderType: Text.CurveRendering
        }
    }
}
