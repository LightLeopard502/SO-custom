import QtQuick
import QtQuick.Effects
import QtQuick.Window
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

// El hueco libre pregunta «¿Qué pones al lado?» con las demás ventanas. Se elige una y va a su sitio.
// Un clic en el cristal, otra ventana o esperar un poco lo quita.
Window {
    id: l
    property var control
    property var puesta: null
    property int reparto: 0
    property var libres: []
    property var usadas: []
    property var lista: []
    property bool dentro: false
    readonly property bool animado: Kirigami.Units.longDuration > 1

    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
    color: "transparent"
    visible: false
    title: "Colocar ventanas"

    function empezar(w, r, huecos, fuera) {
        puesta = w; reparto = r; libres = huecos; usadas = fuera
        espera.restart()
    }
    // espera a que la ventana llegue a su sitio
    Timer { id: espera; interval: l.animado ? 240 : 20; onTriggered: l.abrir() }
    function abrir() {
        if (!puesta || puesta.deleted || !libres.length) return
        lista = control.candidatas(puesta, usadas)
        if (!lista.length) return
        const g = control.hueco(puesta, reparto, libres[0])
        x = g.x; y = g.y; width = g.width; height = g.height
        apagar.stop()
        visible = true
        dentro = true
        aburrido.restart()
    }
    function cerrar() {
        espera.stop()
        if (!visible) return
        dentro = false
        libres = []
        apagar.restart()
    }
    Timer { id: apagar; interval: l.animado ? 130 : 10; onTriggered: { l.visible = false; l.lista = [] } }
    Timer { id: aburrido; interval: 15000; onTriggered: sobre.hovered ? restart() : l.cerrar() }

    function elegir(w) {
        const h = libres[0], quedan = libres.slice(1), r = reparto, primera = puesta
        const fuera = usadas.concat([String(w.internalId)])
        dentro = false
        libres = []
        apagar.restart()
        control.colocar(w, r, h)
        KWin.Workspace.activeWindow = w
        if (quedan.length) empezar(w, r, quedan, fuera)
    }

    Item {
        id: cuerpo
        anchors.fill: parent
        opacity: l.dentro ? 1 : 0
        scale: l.dentro ? 1 : 0.97
        Behavior on opacity { enabled: l.animado; NumberAnimation { duration: l.dentro ? 160 : 110; easing.type: Easing.OutQuad } }
        Behavior on scale { enabled: l.animado; SpringAnimation { spring: 3.6; damping: 0.41; epsilon: 0.0005 } }

        readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5
        HoverHandler { id: sobre }
        TapHandler { onTapped: l.cerrar() }

        Vidrio {
            anchors.fill: parent
            denso: true
            origen: Qt.point(l.x - l.screen.virtualX, l.y - l.screen.virtualY)
            pantalla: Qt.size(l.screen.width, l.screen.height)
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(20, Math.min(parent.height * 0.15, (parent.height - height) / 2))
            spacing: Math.min(42, cuerpo.height * 0.05)
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "¿Qué pones al lado?"
                color: cuerpo.oscuro ? "#F2F2FA" : "#16152B"
                font.family: "Sora"; font.pixelSize: cuerpo.width < 460 ? 16 : 19; font.weight: Font.DemiBold; font.letterSpacing: -0.3
            }
            Grid {
                id: rejilla
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property int total: l.lista.length
                columns: Math.max(1, Math.min(total, cuerpo.width < 560 || (total <= 4 && total !== 3) ? 2 : 3))
                readonly property int filas: Math.ceil(total / columns)
                readonly property real lado: Math.floor(Math.min(270, (cuerpo.width - 72 - (columns - 1) * columnSpacing) / columns,
                                                       ((cuerpo.height - 130) / filas - 30 - rowSpacing) * 1.55))
                columnSpacing: 28; rowSpacing: 22
                horizontalItemAlignment: Grid.AlignHCenter
                Repeater {
                    model: l.lista
                    delegate: Item {
                        id: una
                        required property var modelData
                        readonly property real forma: modelData && modelData.height > 0 ? modelData.width / modelData.height : 1.6
                        width: rejilla.lado; height: marco.height + 32
                        scale: toque.pressed ? 0.97 : raton.hovered ? 1.04 : 1
                        Behavior on scale { enabled: l.animado; SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.0005 } }
                        Item {
                            id: marco
                            width: parent.width; height: Math.round(rejilla.lado / 1.55)
                            readonly property real w: Math.min(width, height * una.forma)
                            readonly property real h: Math.min(height, width / una.forma)
                            RectangularShadow {
                                anchors.fill: vista; radius: 9; blur: 22; offset.y: 6
                                color: Qt.rgba(0.03, 0.04, 0.13, raton.hovered ? 0.34 : 0.22)
                            }
                            Item {
                                id: vista
                                width: marco.w; height: marco.h
                                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                                layer.enabled: true
                                layer.effect: MultiEffect { maskEnabled: true; maskSource: recorte; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                                // a su tamaño y reducida con mipmaps: el texto pequeño no se rompe
                                Item {
                                    width: una.modelData ? una.modelData.width : 1; height: una.modelData ? una.modelData.height : 1
                                    scale: vista.width / width; transformOrigin: Item.TopLeft
                                    layer.enabled: true; layer.smooth: true; layer.mipmap: true
                                    KWin.WindowThumbnail { anchors.fill: parent; client: una.modelData }
                                }
                            }
                            Item {
                                id: recorte
                                anchors.fill: vista; visible: false; layer.enabled: true
                                Rectangle { anchors.fill: parent; radius: 9; antialiasing: true }
                            }
                            Rectangle { anchors.fill: vista; radius: 9; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.16) }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: una.modelData ? una.modelData.caption.replace(/\s+[-–—]\s+[^-–—]+$/, "") : ""
                            color: cuerpo.oscuro ? "#F2F2FA" : "#16152B"
                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
                        }
                        HoverHandler { id: raton; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: toque; gesturePolicy: TapHandler.WithinBounds; onTapped: l.elegir(una.modelData) }
                    }
                }
            }
        }
    }
    
}
