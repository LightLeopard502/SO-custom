import QtQuick
import QtQuick.Shapes
import QtMultimedia
import Aurora

// Vídeo y música: suena solo al abrir, con una barra de tiempo como la del resto de Aurora
Item {
    id: v
    property var d: ({})
    property bool delante: false
    signal proporcion(real w, real h)
    readonly property bool esVideo: d.tipo === "video"
    function reloj(ms) { const s = Math.floor(ms / 1000), m = Math.floor(s / 60); return m + ":" + ("0" + s % 60).slice(-2) }

    MediaPlayer {
        id: repro
        source: v.d.url
        videoOutput: v.esVideo ? pantalla : null
        audioOutput: AudioOutput {}
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && v.delante) play()
    }
    onDelanteChanged: if (!delante) repro.pause()
    Rectangle { anchors.fill: parent; color: "black"; visible: v.esVideo }
    VideoOutput {
        id: pantalla
        anchors.fill: parent; visible: v.esVideo
        property bool medido: false
        onSourceRectChanged: if (!medido && sourceRect.width > 0) { medido = true; v.proporcion(sourceRect.width, sourceRect.height) }
    }
    MouseArea { id: encima; anchors.fill: parent; hoverEnabled: true; onClicked: v.alternar() }
    function alternar() { repro.playbackState === MediaPlayer.PlayingState ? repro.pause() : repro.play() }

    Text {
        visible: !v.esVideo
        x: 28; y: 30; width: parent.width - 56; elide: Text.ElideRight; textFormat: Text.PlainText
        text: repro.metaData.stringValue(MediaMetaData.Title) || v.d.nombre || ""
        color: Estilo.texto; font.family: Estilo.letraTitulo; font.pixelSize: 19; font.weight: Font.DemiBold
    }
    Text {
        visible: !v.esVideo
        x: 28; y: 60; width: parent.width - 56; elide: Text.ElideRight; textFormat: Text.PlainText
        text: repro.metaData.stringValue(MediaMetaData.ContributingArtist) || (v.d.detalle || "").split("\n")[0]
        color: Estilo.suave; font.family: Estilo.letra; font.pixelSize: 14
    }

    Rectangle {
        id: mandos
        readonly property color tinta: v.esVideo ? "white" : Estilo.texto
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: v.esVideo ? 14 : 12 }
        height: 44; radius: 22
        color: v.esVideo ? Qt.rgba(0.07, 0.07, 0.12, 0.72) : Estilo.apagado
        opacity: !v.esVideo || encima.containsMouse || tirador.containsMouse || botonZona.containsMouse
                 || repro.playbackState !== MediaPlayer.PlayingState ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Item {
            width: 44; height: 44
            Shape {
                anchors.centerIn: parent; width: 16; height: 16; preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: mandos.tinta; strokeColor: mandos.tinta; strokeWidth: 1.6; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: repro.playbackState === MediaPlayer.PlayingState ? "M3 2 H6 V14 H3 Z M10 2 H13 V14 H10 Z" : "M4 2 L14 8 L4 14 Z" }
                }
            }
            MouseArea { id: botonZona; anchors.fill: parent; hoverEnabled: true; onClicked: v.alternar() }
        }
        Text {
            id: lleva
            x: 44; anchors.verticalCenter: parent.verticalCenter; width: 40
            text: v.reloj(repro.position); color: mandos.tinta; font.family: Estilo.letra; font.pixelSize: 13; font.features: ({ "tnum": 1 })
        }
        Item {
            id: carril
            anchors { left: lleva.right; right: queda.left; leftMargin: 6; rightMargin: 12; verticalCenter: parent.verticalCenter }
            height: 30
            readonly property real t: repro.duration > 0 ? repro.position / repro.duration : 0
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 5; radius: 2.5; color: mandos.tinta; opacity: 0.22 }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(5, parent.width * parent.t); height: 5; radius: 2.5; color: mandos.tinta }
            MouseArea {
                id: tirador
                anchors.fill: parent; hoverEnabled: true
                function ir(x) { repro.position = Math.max(0, Math.min(1, x / width)) * repro.duration }
                onPressed: (m) => ir(m.x)
                onPositionChanged: (m) => { if (pressed) ir(m.x) }
            }
        }
        Text {
            id: queda
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            text: v.reloj(repro.duration); color: mandos.tinta; opacity: 0.7; font.family: Estilo.letra; font.pixelSize: 13; font.features: ({ "tnum": 1 })
        }
    }
}
