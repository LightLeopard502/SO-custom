import QtQuick
import QtQuick.Layouts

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
    Text {
        Layout.alignment: Qt.AlignHCenter
        readonly property int tam: Math.max(88, Math.round(reloj.parent ? reloj.parent.height * 0.13 : 120))
        Layout.topMargin: -Math.round(tam * 0.08)
        text: Qt.formatTime(reloj.ahora, "H:mm")
        color: Qt.rgba(1, 1, 1, 0.94)
        font.family: "Sora"; font.pixelSize: tam
        font.weight: Font.Medium
        font.letterSpacing: -tam * 0.03
        font.features: { "tnum": 1 }
        renderType: Text.QtRendering
        style: reloj.sinGrafica ? Text.Outline : Text.Normal
        styleColor: Qt.rgba(0, 0, 0, 0.30)
    }
}
