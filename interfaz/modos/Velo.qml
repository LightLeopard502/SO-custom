import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// Lo que pinta un modo de Aurora debajo de las ventanas (lo abre aurora-modo, una por pantalla):
//  - cine: telón oscuro que «apaga las luces» alrededor de lo que ves + una pista que se va sola
//  - concentración: el fondo sin color y difuminado (tapa los widgets) + la tarjeta con la cuenta atrás
Item {
    id: v
    property bool principal: true
    readonly property var m: modoAurora
    readonly property bool cine: m.modo === "cine"
    readonly property bool oscuro: m.oscuro
    readonly property color cTexto: oscuro ? "#f3f2fb" : "#16152b"
    readonly property color cSuave: oscuro ? Qt.rgba(235 / 255, 233 / 255, 1, 0.58) : "#6b6a80"
    readonly property color cPista: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.10)
    readonly property color azul: "#30b0ff"

    // entra con un fundido suave
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity { NumberAnimation { duration: v.cine ? 700 : 500; easing.type: Easing.OutCubic } }

    // ---------------- cine ----------------
    Rectangle {
        anchors.fill: parent
        visible: v.cine
        color: Qt.rgba(0, 0, 0, v.m.oscurecer)
    }
    Rectangle {
        id: pista
        visible: v.cine && v.principal
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 30
        width: textoPista.implicitWidth + 28; height: 30; radius: 15
        color: Qt.rgba(1, 1, 1, 0.08); border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
        Text {
            id: textoPista
            anchors.centerIn: parent
            text: "Lleva el ratón arriba o abajo para ver la barra y el dock · Super+M para salir"
            color: Qt.rgba(1, 1, 1, 0.6); font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium
        }
        SequentialAnimation on opacity {
            running: pista.visible
            PauseAnimation { duration: 7000 }
            NumberAnimation { to: 0; duration: 900; easing.type: Easing.InOutQuad }
        }
    }

    // ---------------- concentración ----------------
    Item {
        anchors.fill: parent
        visible: !v.cine && v.m.fondo !== ""
        Image {
            id: fondo
            anchors.fill: parent; anchors.margins: -24     // margen: el desenfoque no deja borde
            source: v.m.fondo
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1280                          // difuminado: no hace falta más (y gasta poco)
            asynchronous: true; smooth: true
            visible: false
        }
        MultiEffect {
            anchors.fill: fondo
            source: fondo
            saturation: -0.65
            brightness: v.oscuro ? -0.12 : 0.04
            blurEnabled: true; blur: 0.55; blurMax: 48
        }
        Rectangle {          // velo cálido de día, azulado de noche
            anchors.fill: parent
            color: v.oscuro ? Qt.rgba(10 / 255, 14 / 255, 30 / 255, 0.25) : Qt.rgba(1, 248 / 255, 236 / 255, 0.18)
        }
    }

    // tarjeta «Concentración» (arriba a la derecha, como un widget)
    Item {
        id: tarjeta
        visible: !v.cine && v.principal && v.m.total > 0
        width: 210; height: col.implicitHeight + 32
        anchors.right: parent.right; anchors.rightMargin: 40
        anchors.top: parent.top; anchors.topMargin: 64
        onVisibleChanged: publicar()
        onXChanged: publicar(); onYChanged: publicar(); onHeightChanged: publicar()
        function publicar() { if (visible) v.m.zona(Math.round(x), Math.round(y), Math.round(width), Math.round(height)) }
        Component.onCompleted: Qt.callLater(publicar)

        RectangularShadow {
            anchors.fill: parent; radius: 22; blur: 40; offset.y: 14; spread: -6
            color: v.oscuro ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(20 / 255, 30 / 255, 80 / 255, 0.22)
        }
        Rectangle {
            anchors.fill: parent; radius: 22
            color: v.oscuro ? Qt.rgba(24 / 255, 22 / 255, 44 / 255, 0.70) : Qt.rgba(1, 1, 1, 0.58)
            border.width: 1; border.color: v.oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.6)
            Rectangle {      // brillo fino arriba
                x: 18; width: parent.width - 36; y: 1; height: 1
                color: Qt.rgba(1, 1, 1, v.oscuro ? 0.2 : 0.8)
            }
        }
        Column {
            id: col
            x: 18; y: 16; width: parent.width - 36
            spacing: 0
            Item {
                width: parent.width; height: 20
                Text { text: "Concentración"; color: v.cTexto; font.family: "Sora"; font.pixelSize: 14; font.weight: Font.DemiBold
                       anchors.verticalCenter: parent.verticalCenter }
                Shape {      // diana
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16; preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: v.azul; strokeWidth: 1.3; fillColor: "transparent"
                        PathAngleArc { centerX: 8; centerY: 8; radiusX: 5.8; radiusY: 5.8; startAngle: 0; sweepAngle: 360 } }
                    ShapePath { strokeColor: v.azul; strokeWidth: 1.3; fillColor: "transparent"
                        PathAngleArc { centerX: 8; centerY: 8; radiusX: 3.1; radiusY: 3.1; startAngle: 0; sweepAngle: 360 } }
                    ShapePath { strokeColor: "transparent"; fillColor: v.azul
                        PathAngleArc { centerX: 8; centerY: 8; radiusX: 0.9; radiusY: 0.9; startAngle: 0; sweepAngle: 360 } }
                }
            }
            Item { width: 1; height: 14 }
            Item {
                id: aro
                width: parent.width; height: 108
                property int quedan: 0
                Timer { interval: 1000; repeat: true; running: tarjeta.visible; triggeredOnStart: true
                    onTriggered: aro.quedan = Math.max(0, Math.round(v.m.fin - Date.now() / 1000)) }
                Shape {
                    anchors.centerIn: parent; width: 108; height: 108
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: v.cPista; strokeWidth: 8; fillColor: "transparent"
                        PathAngleArc { centerX: 54; centerY: 54; radiusX: 50; radiusY: 50; startAngle: 0; sweepAngle: 360 } }
                    ShapePath { strokeColor: v.azul; strokeWidth: 8; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 54; centerY: 54; radiusX: 50; radiusY: 50; startAngle: -90
                            sweepAngle: 360 * aro.quedan / Math.max(1, v.m.total) } }
                }
                Column {
                    anchors.centerIn: parent
                    Text { anchors.horizontalCenter: parent.horizontalCenter; color: v.cTexto
                        font.family: "Sora"; font.pixelSize: 23; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                        text: {
                            var s = aro.quedan, h = Math.floor(s / 3600), mi = Math.floor(s % 3600 / 60), se = s % 60
                            return (h > 0 ? h + ":" + ("0" + mi).slice(-2) : mi) + ":" + ("0" + se).slice(-2)
                        } }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; color: v.cSuave
                        font.family: "Inter"; font.pointSize: 8.6; font.weight: Font.Medium
                        text: "de " + Math.round(v.m.total / 60) + " min" }
                }
            }
            Item { width: 1; height: 12 }
            Text {
                width: parent.width; visible: text !== ""
                text: v.m.apps
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; lineHeight: 1.15
                color: v.cSuave; font.family: "Inter"; font.pointSize: 8.6; font.weight: Font.Medium
            }
            Item { width: 1; height: 12 }
            Rectangle {
                width: parent.width; height: 32; radius: 16
                color: pulsar.pressed ? Qt.darker(v.cPista, 1.3) : (sobre.hovered ? Qt.rgba(v.cPista.r, v.cPista.g, v.cPista.b, v.cPista.a * 1.6) : v.cPista)
                scale: pulsar.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: 110 } }
                Text { anchors.centerIn: parent; text: "Terminar"; color: v.cTexto
                       font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold }
                HoverHandler { id: sobre; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: pulsar; onTapped: v.m.terminar() }
            }
        }
    }
}
