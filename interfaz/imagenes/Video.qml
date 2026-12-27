import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import QtMultimedia
import Aurora

// Reproductor de los vídeos creados: sin sonido, se repite y enseña los mandos al pasar el ratón.
Item {
    id: cine
    property string url: ""
    component Texto: Text { color: "white"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
    MediaPlayer { id: repro; videoOutput: pantallaV; loops: MediaPlayer.Infinite
        source: cine.url
        onSourceChanged: if (String(source)) play() }
    VideoOutput { id: pantallaV; anchors.fill: parent; visible: false; fillMode: VideoOutput.PreserveAspectCrop }
    ShaderEffectSource { id: tomaV; anchors.fill: parent; sourceItem: pantallaV; visible: false; live: true }
    Rectangle { id: mascV; anchors.fill: parent; radius: 14; visible: false; layer.enabled: true; layer.smooth: true; antialiasing: true }
    MultiEffect { anchors.fill: parent; source: tomaV; visible: repro.hasVideo && repro.position > 0; autoPaddingEnabled: false
        maskEnabled: true; maskSource: mascV; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    HoverHandler { id: sobreV }
    TapHandler { onTapped: cine.alternar() }
    function alternar() { repro.playbackState === MediaPlayer.PlayingState ? repro.pause() : repro.play() }
    function reloj(ms) { const s = Math.floor(ms / 1000); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }
    Rectangle {
        x: 14; width: parent.width - 28; height: 40; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; radius: 20
        color: Qt.rgba(0.06, 0.055, 0.12, 0.66)
        opacity: sobreV.hovered || repro.playbackState !== MediaPlayer.PlayingState ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Estilo.normal } }
        Shape { x: 14; width: 16; height: 16; preferredRendererType: Shape.CurveRenderer; anchors.verticalCenter: parent.verticalCenter; 
            ShapePath { strokeColor: "white"; fillColor: repro.playbackState === MediaPlayer.PlayingState ? "transparent" : "white"; strokeWidth: 2.2
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; scale: Qt.size(0.8, 0.8)
                PathSvg { path: repro.playbackState === MediaPlayer.PlayingState ? "M7.2 5 V15 M12.8 5 V15" : "M7 5 L14.5 10 L7 15 Z" } } }
        Texto { id: tAhora; x: 42; anchors.verticalCenter: parent.verticalCenter; color: "white"; font.pixelSize: 12; font.features: { "tnum": 1 }; text: cine.reloj(repro.position) }
        Rectangle { id: carril; anchors.left: tAhora.right; anchors.right: tTotal.left; anchors.margins: 12; anchors.verticalCenter: parent.verticalCenter
            height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.28)
            Rectangle { height: 4; radius: 2; color: "white"; width: repro.duration > 0 ? parent.width * repro.position / repro.duration : 0 }
            MouseArea { anchors.fill: parent; anchors.margins: -12; cursorShape: Qt.PointingHandCursor
                function ir(x) { repro.position = Math.max(0, Math.min(1, (x - 12) / carril.width)) * repro.duration }
                onPressed: (e) => ir(e.x); onPositionChanged: (e) => ir(e.x) } }
        Texto { id: tTotal; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; color: "white"; font.pixelSize: 12
            font.features: { "tnum": 1 }; text: cine.reloj(repro.duration) }
    }
}
