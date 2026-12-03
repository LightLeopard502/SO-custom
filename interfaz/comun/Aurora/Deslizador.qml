import QtQuick

// Deslizador de Aurora con el icono dentro (volumen, brillo). El mismo en el centro de
// control y en el indicador que sale arriba a la derecha al cambiar el volumen o el brillo.
Item {
    id: sl
    property real valor: 0            // 0..100 (lo que llega del sistema)
    property url icono
    property url iconoCero: icono
    property bool interactivo: true
    property bool fino: false         // versión fina (indicador)
    signal mover(int v)
    signal soltar(int v)
    property real local: valor
    property bool arrastrando: false
    onValorChanged: if (!arrastrando && !espera.running) local = valor
    height: fino ? 22 : 30

    Rectangle {
        id: pista
        anchors.fill: parent; radius: height / 2
        color: Estilo.apagado; clip: true
        Rectangle {
            width: Math.max(pista.height, pista.width * Math.max(0, Math.min(100, sl.local)) / 100)
            height: parent.height; radius: height / 2
            color: Estilo.oscuro ? "#F2F2FA" : "white"
            border.color: Estilo.oscuro ? "transparent" : Qt.rgba(0, 0, 0, 0.06)
            Behavior on width { enabled: !sl.arrastrando; NumberAnimation { duration: Estilo.normal; easing.type: Estilo.curva } }
        }
        Image {
            x: Math.round(pista.height * 0.27); anchors.verticalCenter: parent.verticalCenter
            width: Math.round(pista.height * 0.53); height: width
            sourceSize: Qt.size(width * 2, height * 2); mipmap: true; smooth: true
            source: sl.local <= 0 ? sl.iconoCero : sl.icono
            opacity: 0.75
        }
    }
    Timer { id: espera; interval: 1200 }     // tras soltar, no hacer caso a datos viejos un momento
    Timer { id: freno; interval: 90; onTriggered: sl.mover(Math.round(sl.local)) }
    MouseArea {
        anchors.fill: parent; enabled: sl.interactivo
        cursorShape: Qt.PointingHandCursor
        function pon(x) { sl.local = Math.max(0, Math.min(100, x / width * 100)); if (!freno.running) freno.start() }
        onPressed: (e) => { sl.arrastrando = true; pon(e.x) }
        onPositionChanged: (e) => pon(e.x)
        onReleased: { sl.arrastrando = false; espera.restart(); sl.soltar(Math.round(sl.local)) }
        onWheel: (e) => { sl.local = Math.max(0, Math.min(100, sl.local + (e.angleDelta.y > 0 ? 5 : -5))); espera.restart(); sl.soltar(Math.round(sl.local)) }
    }
}
