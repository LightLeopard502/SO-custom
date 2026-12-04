import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

// Reloj de la pantalla de bloqueo de Aurora: la fecha arriba, pequeña, y la hora grande debajo,
// en la parte de arriba de la pantalla (como el reloj del inicio de sesión de Aurora).
// Sustituye al reloj de Plasma en LockScreenUi.qml (lo pone «aurora-bloqueo sincronizar»).
ColumnLayout {
    id: reloj
    property Item shadow           // la sombra que le pone LockScreenUi (WallpaperFader la usa)
    readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software   // p. ej. en una máquina virtual
    property date ahora: new Date()
    spacing: 0

    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: reloj.ahora = new Date()
    }

    Text {
        Layout.alignment: Qt.AlignHCenter
        // «jueves, 3 de diciembre»
        text: {
            var t = reloj.ahora.toLocaleDateString(Qt.locale(), "dddd, d 'de' MMMM")
            return t.charAt(0).toUpperCase() + t.slice(1)
        }
        color: Qt.rgba(1, 1, 1, 0.88)
        font.family: "Inter"; font.pixelSize: Math.max(18, Math.round(reloj.parent ? reloj.parent.height * 0.024 : 22))
        font.weight: Font.DemiBold
        style: reloj.sinGrafica ? Text.Outline : Text.Normal
        styleColor: Qt.rgba(0, 0, 0, 0.35)
    }
    // La hora, de cristal: relleno blanco translúcido (más brillante arriba, con un reflejo abajo)
    // y una sombra suave detrás, así el fondo se ve a través de los números.
    // Sin gráfica (máquina virtual) se queda en blanco liso con contorno.
    Item {
        id: hora
        Layout.alignment: Qt.AlignHCenter
        readonly property int tam: Math.max(88, Math.round(reloj.parent ? reloj.parent.height * 0.13 : 120))
        Layout.topMargin: -Math.round(tam * 0.08)
        implicitWidth: forma.implicitWidth; implicitHeight: forma.implicitHeight

        Text {
            id: forma
            text: Qt.formatTime(reloj.ahora, "H:mm")
            color: reloj.sinGrafica ? Qt.rgba(1, 1, 1, 0.94) : "white"
            font.family: "Sora"; font.pixelSize: hora.tam
            font.weight: Font.Medium
            font.letterSpacing: -hora.tam * 0.03
            font.features: { "tnum": 1 }
            renderType: Text.QtRendering
            style: reloj.sinGrafica ? Text.Outline : Text.Normal
            styleColor: Qt.rgba(0, 0, 0, 0.30)
            visible: reloj.sinGrafica
            layer.enabled: !reloj.sinGrafica
        }
        // sombra
        MultiEffect {
            visible: !reloj.sinGrafica
            source: forma; anchors.fill: forma; anchors.topMargin: 5; anchors.bottomMargin: -5
            autoPaddingEnabled: false
            blurEnabled: true; blur: 0.5; blurMax: 24
            colorization: 1; colorizationColor: "black"
            opacity: 0.22
        }
        // cristal
        Rectangle {
            id: relleno
            anchors.fill: forma; visible: false; layer.enabled: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.92) }
                GradientStop { position: 0.30; color: Qt.rgba(1, 1, 1, 0.62) }
                GradientStop { position: 0.62; color: Qt.rgba(1, 1, 1, 0.34) }
                GradientStop { position: 0.85; color: Qt.rgba(1, 1, 1, 0.44) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.70) }
            }
        }
        MultiEffect {
            visible: !reloj.sinGrafica
            source: relleno; anchors.fill: forma
            autoPaddingEnabled: false
            maskEnabled: true; maskSource: forma
            maskThresholdMin: 0.3; maskSpreadAtMin: 0.2
        }
    }
}
