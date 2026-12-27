import QtQuick
import QtQuick.Effects
import Aurora

// Lo que has dicho, en grande. Se escribe (o se dicta) aquí mismo; si llega sola, entra palabra a palabra.
Item {
    id: q
    property alias texto: campo.text
    property bool pensando: false
    signal dicha(string texto)
    height: Math.max(campo.implicitHeight, 62)
    onActiveFocusChanged: if (activeFocus) campo.forceActiveFocus()

    property var palabras: []
    function poner(t, sola) {
        palabras = []
        campo.text = t
        campo.cursorPosition = t.length
        if (sola && t !== "") { palabras = t.trim().split(/\s+/); acaba.interval = palabras.length * 75 + 420; acaba.restart() }
    }
    Timer { id: acaba; onTriggered: { q.palabras = []; q.dicha(campo.text) } }

    TextEdit {
        id: campo
        width: parent.width
        opacity: q.palabras.length ? 0 : 1
        color: Estilo.texto; selectionColor: "#8B5CFF"; selectedTextColor: "white"
        font.family: "Sora"; font.pixelSize: 22; font.weight: Font.DemiBold; font.letterSpacing: -0.5
        wrapMode: TextEdit.Wrap; selectByMouse: true; textFormat: TextEdit.PlainText
        cursorDelegate: Rectangle { width: 2; radius: 1; color: "#8B5CFF"; visible: campo.activeFocus && !q.pensando
            SequentialAnimation on opacity { loops: Animation.Infinite; running: campo.activeFocus
                PauseAnimation { duration: 500 } NumberAnimation { to: 0; duration: 120 } PauseAnimation { duration: 360 } NumberAnimation { to: 1; duration: 120 } } }
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { e.accepted = true; q.dicha(text) }
        }
        // mientras lo entiende, respira
        SequentialAnimation { running: q.pensando; loops: Animation.Infinite
            NumberAnimation { target: campo; property: "opacity"; to: 0.45; duration: 620; easing.type: Easing.InOutSine }
            NumberAnimation { target: campo; property: "opacity"; to: 1; duration: 620; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) campo.opacity = Qt.binding(() => q.palabras.length ? 0 : 1) }
    }
    Text {
        visible: campo.text === "" && campo.preeditText === ""
        text: "¿Qué quieres que pase solo?"; color: Estilo.suave; opacity: 0.75; font: campo.font
    }
    Flow {
        id: suelta
        width: parent.width
        TextMetrics { id: hueco; font: campo.font; text: "a a" }
        TextMetrics { id: letra; font: campo.font; text: "aa" }
        spacing: 0
        Repeater {
            model: q.palabras
            Text {
                required property string modelData
                required property int index
                text: modelData; font: campo.font; color: Estilo.texto
                rightPadding: hueco.advanceWidth - letra.advanceWidth
                opacity: 0
                SequentialAnimation on opacity { PauseAnimation { duration: 60 + index * 75 } NumberAnimation { to: 1; duration: 260; easing.type: Easing.OutCubic } }
                layer.enabled: opacity > 0.01 && opacity < 0.99
                layer.effect: MultiEffect { blurEnabled: true; blurMax: 12; blur: 1 - opacity }
            }
        }
    }
}
