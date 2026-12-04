import QtQuick

// Botón redondo de encender/apagar (Wi-Fi, Bluetooth, No molestar...).
Rectangle {
    id: bi
    property bool activo: false
    property url icono
    property url iconoActivo: icono
    signal pulsado()
    width: 34; height: 34; radius: width / 2
    color: activo ? Estilo.acento : Estilo.apagado
    Behavior on color { ColorAnimation { duration: Estilo.normal } }
    Image {
        anchors.centerIn: parent
        width: Math.round(bi.width * 0.53); height: width
        sourceSize: Qt.size(width * 2, height * 2); mipmap: true; smooth: true
        source: bi.activo ? bi.iconoActivo : bi.icono
    }
    // al cambiar, un pequeño rebote (vídeo de referencia «Switch»/«Like»: 0,14 s sube, 0,26 s se asienta)
    property real rebote: 1
    property bool listo: false
    Component.onCompleted: listo = true
    onActivoChanged: if (listo) animRebote.restart()
    SequentialAnimation { id: animRebote
        NumberAnimation { target: bi; property: "rebote"; to: 1.12; duration: 140; easing.type: Easing.OutQuad }
        NumberAnimation { target: bi; property: "rebote"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 }
    }
    scale: (zona.pressed ? 0.9 : 1) * rebote
    Behavior on scale { NumberAnimation { duration: Estilo.rapida; easing.type: Estilo.curva } }
    MouseArea { id: zona; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bi.pulsado() }
}
