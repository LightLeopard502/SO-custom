import QtQuick

// Bola de un interruptor que, mientras viaja, se vuelve una lupa de cristal (vídeo «cristal líquido»).
// vidrio = 0 → bola blanca normal; vidrio = 1 → más grande, transparente, con filo de luz.
// Se coloca por su centro (cx, cy) dentro del interruptor.
Item {
    id: b
    property real lado: 20
    property real vidrio: 0
    property real cx: 0
    property real cy: 0
    width: lado * (1 + 0.75 * vidrio); height: lado * (1 + 0.38 * vidrio)
    x: cx - width / 2; y: cy - height / 2
    Rectangle {    // sombra suave (desaparece al volverse cristal)
        anchors.centerIn: parent; anchors.verticalCenterOffset: 1
        width: parent.width + 1; height: parent.height + 1; radius: height / 2
        color: Qt.rgba(0, 0, 0, 0.13 * (1 - b.vidrio))
    }
    Rectangle {    // cuerpo: blanco → cristal casi transparente
        anchors.fill: parent; radius: height / 2; antialiasing: true
        color: Qt.rgba(1, 1, 1, 1 - 0.86 * b.vidrio)
        border.width: b.vidrio > 0.01 ? 1 : 0
        border.color: Qt.rgba(1, 1, 1, 0.85 * b.vidrio)
    }
    Rectangle {    // brillo de arriba, como un cristal curvo
        visible: b.vidrio > 0.01
        x: parent.height * 0.32; width: parent.width - 2 * x; y: 1.5; height: parent.height * 0.34
        radius: height / 2; opacity: b.vidrio
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.75) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
        }
    }
    Rectangle {    // reflejo de abajo
        visible: b.vidrio > 0.01
        x: parent.height * 0.4; width: parent.width - 2 * x; height: 1.2; y: parent.height - 3
        radius: 1; color: Qt.rgba(1, 1, 1, 0.55 * b.vidrio)
    }
}
