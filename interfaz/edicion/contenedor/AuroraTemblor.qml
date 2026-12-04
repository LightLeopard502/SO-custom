import QtQuick

// Aurora: en «Editar widgets» cada widget del escritorio tiembla un poco y lleva la insignia roja
// (como en la maqueta aprobada). Va dentro de cada widget del escritorio (main.qml del escritorio,
// lo pone aurora-bloqueo). La insignia de aquí solo se ve: la que se pulsa es la del ConfigOverlay,
// que sale justo encima al pasar el ratón.
Item {
    id: tb
    property Item contenedor
    property bool activo: false
    // quieto mientras se arrastra o se tiene el ratón encima (así se apunta bien)
    readonly property bool temblando: activo && contenedor && !contenedor.editMode && !contenedor.dragActive

    anchors.fill: parent
    z: 1000

    Rotation {
        id: giro
        origin.x: tb.contenedor ? tb.contenedor.width / 2 : 0
        origin.y: tb.contenedor ? tb.contenedor.height / 2 : 0
        angle: 0
    }
    Component.onCompleted: if (contenedor) contenedor.transform = [giro]
    SequentialAnimation {
        running: tb.temblando
        loops: Animation.Infinite
        PauseAnimation { duration: Math.round(Math.random() * 180) }
        NumberAnimation { target: giro; property: "angle"; to: 0.7; duration: 130; easing.type: Easing.InOutSine }
        NumberAnimation { target: giro; property: "angle"; to: -0.7; duration: 260; easing.type: Easing.InOutSine }
        NumberAnimation { target: giro; property: "angle"; to: 0; duration: 130; easing.type: Easing.InOutSine }
        onRunningChanged: if (!running) giro.angle = 0
    }

    // insignia roja (arriba a la izquierda de la tarjeta)
    Rectangle {
        visible: tb.activo
        opacity: tb.activo ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
        x: (tb.contenedor ? tb.contenedor.leftPadding : 0) - 9
        y: (tb.contenedor ? tb.contenedor.topPadding : 0) - 9
        width: 22; height: 22; radius: 11; antialiasing: true
        color: "#FF453A"
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
        Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: "white"; antialiasing: true }
    }
}
