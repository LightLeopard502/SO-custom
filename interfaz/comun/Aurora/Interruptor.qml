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
    scale: zona.pressed ? 0.9 : 1
    Behavior on scale { NumberAnimation { duration: Estilo.rapida; easing.type: Estilo.curva } }
    MouseArea { id: zona; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bi.pulsado() }
}
