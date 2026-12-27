import QtQuick
import QtQuick.Effects
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin

// Alt+Tab de Aurora: las ventanas en fila sobre un panel de cristal (el mismo cristal que el Centro de
// control y los menús), con el icono de su app y su título. El marco de selección viaja de una a otra.
KWin.TabBoxSwitcher {
    id: caja
    currentIndex: (lanzador.object as Panel)?.actual ?? currentIndex

    Instantiator {
        id: lanzador
        active: caja.visible
        delegate: Panel {}
    }

    component Panel: PlasmaCore.Dialog {
        id: panel
        property alias actual: fila.currentIndex
        location: PlasmaCore.Types.Floating
        visible: caja.visible
        flags: Qt.Popup | Qt.X11BypassWindowManagerHint
        x: caja.screenGeometry.x + Math.round((caja.screenGeometry.width - width) / 2)
        y: caja.screenGeometry.y + Math.round((caja.screenGeometry.height - height) / 2)
        onSceneGraphError: () => {}      // si la gráfica se reinicia, que no se cierre KWin

        mainItem: Item {
            id: cuerpo
            readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5
            readonly property bool animado: Kirigami.Units.longDuration > 1
            readonly property real separa: 22
            readonly property real margen: 14
            readonly property real anchoMax: caja.screenGeometry.width * 0.92
            // alto de las miniaturas: 168, y menos cuando no caben todas (de ahí para abajo, la fila se desliza)
            property real suma: 0            // ancho de todas a tamaño 1
            function medir() {
                var s = 0
                for (var i = 0; i < fila.count; ++i) { var it = fila.itemAtIndex(i); s += it ? it.forma : 1.6 }
                suma = s
            }
            readonly property int cuantas: Math.max(1, fila.count)
            readonly property real sitio: anchoMax - margen * 2 - (cuantas - 1) * separa
            readonly property real alto: Math.round(Math.max(96, Math.min(168, suma > 0 ? sitio / suma : 168)))
            readonly property real anchoFila: suma * alto + (cuantas - 1) * separa

            width: Math.round(Math.max(260, Math.min(anchoMax, anchoFila + margen * 2)))
            height: Math.round(alto + 82)

            ListView {
                id: fila
                anchors.fill: parent
                anchors.leftMargin: cuerpo.margen; anchors.rightMargin: cuerpo.margen
                orientation: ListView.Horizontal
                spacing: cuerpo.separa
                model: caja.model
                currentIndex: caja.currentIndex
                focus: true
                cacheBuffer: 20000
                interactive: contentWidth > width
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationWraps: true
                highlightRangeMode: contentWidth > width ? ListView.ApplyRange : ListView.NoHighlightRange
                preferredHighlightBegin: 120; preferredHighlightEnd: width - 120
                highlightMoveDuration: cuerpo.animado ? 260 : 0
                highlightFollowsCurrentItem: true
                highlight: Item {}
                onCountChanged: Qt.callLater(cuerpo.medir)

                // marco de selección: viaja con el muelle de Aurora (respuesta 0,42 s, amortiguación 0,86)
                Rectangle {
                    parent: fila.contentItem
                    z: -1
                    visible: fila.currentItem !== null
                    readonly property Item suya: fila.currentItem
                    x: (suya ? suya.x : 0) - 12
                    width: (suya ? suya.width : 0) + 24
                    y: 2; height: cuerpo.alto + 38
                    radius: 17
                    color: cuerpo.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.80)
                    border.width: 1
                    border.color: cuerpo.oscuro ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0.1, 0.08, 0.25, 0.10)
                    Behavior on x { enabled: cuerpo.animado && panel.colocado; SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.2 } }
                    Behavior on width { enabled: cuerpo.animado && panel.colocado; SpringAnimation { spring: 5.4; damping: 0.48; epsilon: 0.2 } }
                }

                delegate: Item {
                    id: una
                    required property int index
                    required property var windowId
                    required property string caption
                    required property var icon
                    readonly property bool elegida: ListView.isCurrentItem
                    // proporción de la ventana (ni demasiado estrecha ni demasiado ancha)
                    readonly property real forma: {
                        const g = miniatura.client ? miniatura.client.frameGeometry : null
                        return g && g.height > 0 ? Math.max(0.75, Math.min(2.1, g.width / g.height)) : 1.6
                    }
                    onFormaChanged: Qt.callLater(cuerpo.medir)
                    width: Math.round(forma * cuerpo.alto)
                    height: fila.height
                    Accessible.name: caption

                    Item {
                        id: marco
                        y: 14
                        width: parent.width; height: cuerpo.alto
                        layer.enabled: true
                        layer.smooth: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: recorte; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                        // a su tamaño y reducida con mipmaps: el texto pequeño no se rompe
                        Item {
                            width: miniatura.client ? miniatura.client.width : marco.width
                            height: miniatura.client ? miniatura.client.height : marco.height
                            scale: marco.width / width; transformOrigin: Item.TopLeft
                            layer.enabled: true; layer.smooth: true; layer.mipmap: true
                            KWin.WindowThumbnail {
                                id: miniatura
                                anchors.fill: parent
                                wId: una.windowId
                            }
                        }
                    }
                    Item {
                        id: recorte
                        anchors.fill: marco
                        visible: false; layer.enabled: true
                        Rectangle { anchors.fill: parent; radius: 9; antialiasing: true }
                    }
                    Rectangle {
                        anchors.fill: marco
                        radius: 9; color: "transparent"
                        border.width: 1; border.color: Qt.rgba(0, 0, 0, cuerpo.oscuro ? 0.35 : 0.14)
                    }
                    Kirigami.Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: marco.y + marco.height - 24
                        width: 42; height: 42
                        source: una.icon
                        roundToIconSize: false
                        layer.enabled: true
                        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Qt.rgba(0.03, 0.04, 0.13, 0.45); shadowBlur: 0.35; shadowVerticalOffset: 3 }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: marco.y + marco.height + 32
                        width: parent.width + 14
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        // «Bar Pepe — Google Chrome» → «Bar Pepe»: la app ya la dice el icono
                        text: una.caption.replace(/\s+[-–—]\s+[^-–—]+$/, "")
                        textFormat: Text.PlainText
                        color: Kirigami.Theme.textColor
                        opacity: una.elegida ? 1 : 0.55
                        font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    }
                    TapHandler { onTapped: caja.model.activate(una.index) }
                }

                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width
                    text: "No hay ventanas abiertas"
                    visible: fila.count === 0
                }
            }
            Connections {
                target: caja
                function onCurrentIndexChanged() { fila.currentIndex = caja.currentIndex }
            }
            Keys.onPressed: (e) => {
                if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) fila.decrementCurrentIndex()
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) fila.incrementCurrentIndex()
            }
        }

        // el marco solo viaja cuando ya está puesto en la primera (si no, saldría desde la esquina)
        property bool colocado: false
        property Timer _espera: Timer { interval: 60; running: true; onTriggered: panel.colocado = true }
    }
}
