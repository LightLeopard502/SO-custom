import QtQuick

// «Transparente ———|——— Sólido»: regulador del cristal (Aspecto y Ajustes). La marca del centro es el
// cristal normal de Aurora, y el botón se pega a ella al pasar cerca.
Item {
    id: r
    property int valor: 50            // 0..100, el que está guardado
    property real local: valor        // el que se ve mientras se arrastra
    signal soltar(int v)
    implicitHeight: 28; height: 28
    onValorChanged: if (!zona.pressed) local = valor
    Behavior on local { enabled: !zona.pressed; NumberAnimation { duration: Estilo.normal; easing.type: Estilo.curva } }

    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: "Cristal, de transparente a sólido"
    function poner(v) { v = Math.max(0, Math.min(100, Math.round(v))); local = v; soltar(v) }
    Keys.onLeftPressed: poner(local - 5)
    Keys.onRightPressed: poner(local + 5)

    component Rotulo: Text {
        anchors.verticalCenter: parent.verticalCenter
        color: Estilo.suave; font.family: Estilo.letra; font.pixelSize: Estilo.tamTexto; font.weight: Font.Medium
    }
    Rotulo { id: izq; text: "Transparente" }
    Rotulo { id: der; anchors.right: parent.right; text: "Sólido" }

    Item {
        id: pista
        anchors { left: izq.right; right: der.left; leftMargin: 26; rightMargin: 26; verticalCenter: parent.verticalCenter }
        height: 6
        readonly property real x0: width * r.local / 100
        Rectangle { anchors.fill: parent; radius: 3; color: Estilo.apagado }
        Rectangle { width: pista.x0; height: 6; radius: 3; color: Estilo.acento }
        Rectangle { anchors.centerIn: parent; width: 2; height: 10; radius: 1; color: Estilo.suave; opacity: 0.6 }
        Rectangle {     // sombra del botón
            x: boton.x; y: boton.y + 2; width: 24; height: 24; radius: 12; color: Qt.rgba(0.03, 0.04, 0.13, 0.16)
        }
        Rectangle {
            id: boton
            x: pista.x0 - 12; y: -9; width: 24; height: 24; radius: 12; color: "white"; antialiasing: true
            border.width: r.activeFocus ? 2 : 1
            border.color: r.activeFocus ? Estilo.acento : Qt.rgba(0, 0, 0, 0.12)
        }
        MouseArea {
            id: zona
            anchors.fill: parent; anchors.margins: -12
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            function mover(px) {
                const v = Math.max(0, Math.min(100, (px - 12) / pista.width * 100))
                r.local = Math.abs(v - 50) < 2.5 ? 50 : v
            }
            onPressed: (e) => mover(e.x)
            onPositionChanged: (e) => mover(e.x)
            onReleased: r.soltar(Math.round(r.local))
            onCanceled: r.local = r.valor
        }
    }
}
