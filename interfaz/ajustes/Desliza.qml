import QtQuick
import Aurora

// Deslizador fino: barra con degradado de Aurora y bolita blanca.
Item {
    id: sl
    property real valor: 0          // 0..100
    property real local: valor
    property bool arrastrando: false
    property string iconoIzq
    property string iconoDer
    signal mover(int v)
    signal soltar(int v)
    onValorChanged: if (!arrastrando && !espera.running) local = valor
    width: 320; height: 28
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    Icono { id: ii; visible: sl.iconoIzq !== ""; nombre: sl.iconoIzq; lado: 14; color: Estilo.suave
        anchors.verticalCenter: parent.verticalCenter }
    Icono { id: id_; visible: sl.iconoDer !== ""; nombre: sl.iconoDer; lado: 18; color: Estilo.suave
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter }
    Item {
        id: pista
        anchors.left: ii.visible ? ii.right : parent.left; anchors.leftMargin: ii.visible ? 12 : 10
        anchors.right: id_.visible ? id_.left : parent.right; anchors.rightMargin: id_.visible ? 12 : 10
        anchors.verticalCenter: parent.verticalCenter
        height: 6
        Forma { anchors.fill: parent; relleno: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0.08, 0.08, 0.16, 0.13) }
        Forma { width: Math.max(height, parent.width * sl.local / 100); height: parent.height
            horizontal: true; colores: ["#3FE0FF", "#8B5CFF"] }
        Forma {
            width: 20; height: 20; x: parent.width * sl.local / 100 - 10
            anchors.verticalCenter: parent.verticalCenter
            relleno: "white"; borde: Qt.rgba(0, 0, 0, 0.12); grosorBorde: 1
        }
    }
    Timer { id: espera; interval: 1500 }
    Timer { id: freno; interval: 100; onTriggered: sl.mover(Math.round(sl.local)) }
    MouseArea {
        anchors.fill: pista; anchors.margins: -10
        cursorShape: Qt.PointingHandCursor
        function pon(x) { sl.local = Math.max(0, Math.min(100, (x - 10) / pista.width * 100)); if (!freno.running) freno.start() }
        onPressed: (e) => { sl.arrastrando = true; pon(e.x) }
        onPositionChanged: (e) => pon(e.x)
        onReleased: { sl.arrastrando = false; espera.restart(); sl.soltar(Math.round(sl.local)) }
    }
}
