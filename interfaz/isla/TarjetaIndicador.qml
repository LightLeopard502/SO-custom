import QtQuick
import Aurora

// Indicador de volumen / brillo de Aurora: una tarjeta de cristal pequeña arriba a la derecha,
// debajo de la barra, con el icono y un deslizador fino. Sale al cambiar el volumen o el brillo
// (teclas, ruedecita, otra app...) y se va sola. El volumen se puede mover con el ratón.
Item {
    id: raiz
    readonly property var d: indicador.datos       // {tipo, valor, silencio, texto}
    readonly property bool esVolumen: d.tipo === "volumen"
    readonly property real valor: d.silencio ? 0 : (d.valor || 0)
    property bool abierto: indicador.visible
    property int arriba: 0                          // hueco de la barra de arriba (Wayland)

    Binding { target: Estilo; property: "oscuro"; value: indicador.oscuro }

    function icono() {
        if (d.tipo === "brillo") return "sol"
        if (d.tipo === "micro") return d.silencio ? "micro" : "micro"
        if (d.tipo === "teclado") return "teclado"
        if (d.silencio || valor <= 0) return "mudo"
        return valor < 40 ? "altavoz-bajo" : "altavoz"
    }
    function titulo() {
        return ({ volumen: "Sonido", brillo: "Pantalla", micro: "Micrófono", teclado: "Teclado" })[d.tipo] || ""
    }

    Cristal {
        id: tarjeta
        popup: true
        width: 250; height: 46
        x: raiz.width - width - 8
        // entra bajando un poco y apareciendo; se va desvaneciéndose (como el resto de Aurora)
        y: raiz.arriba + (raiz.abierto ? 8 : 0)
        opacity: raiz.abierto ? 1 : 0
        scale: raiz.abierto ? 1 : 0.97
        Behavior on y { NumberAnimation { duration: raiz.abierto ? Estilo.normal : Estilo.lenta; easing.type: Estilo.curva } }
        Behavior on opacity { NumberAnimation { duration: raiz.abierto ? Estilo.normal : Estilo.lenta; easing.type: Easing.InOutQuad } }
        Behavior on scale { NumberAnimation { duration: Estilo.normal; easing.type: Estilo.curva } }

        Rectangle {   // sombra suave (sin efectos: va bien también en máquinas virtuales)
            z: -1; anchors.fill: parent; anchors.margins: -1; anchors.topMargin: 2
            radius: parent.radius + 1; color: "transparent"
            border.color: Estilo.sombra; border.width: 1; opacity: 0.6
        }
        Text {
            id: cifra
            anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
            width: 34; horizontalAlignment: Text.AlignRight
            text: raiz.d.silencio && raiz.esVolumen ? "—" : Math.round(raiz.valor)
            color: Estilo.suave; font.family: Estilo.letra; font.pixelSize: 12; font.weight: Font.Medium
            font.features: { "tnum": 1 }
        }
        Deslizador {
            id: barra
            x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 12 - 54
            fino: true
            interactivo: raiz.esVolumen
            valor: raiz.valor
            icono: Estilo.icono(raiz.icono(), false)
            iconoCero: Estilo.icono(raiz.esVolumen ? "mudo" : raiz.icono(), false)
            onMover: (v) => indicador.ajustar(v)
            onSoltar: (v) => indicador.ajustar(v)
        }
        HoverHandler { onHoveredChanged: indicador.encima(hovered) }
    }
}
