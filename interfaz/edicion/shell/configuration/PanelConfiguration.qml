/*
    Aurora — ajustes del dock y de la barra de arriba en «Editar widgets» (sustituye a
    «Preferencias del panel» de Plasma; lo pone aurora-bloqueo en su copia del escritorio).

    Solo lo útil, en español normal y sin «Clonar panel», «Borrar el panel» ni «Añadir nuevo»:
      · Dock: cuándo se ve, tamaño, lupa y nombre de la app al pasar el ratón.
      · Barra de arriba: fondo (cristal o sólido), grosor y esconderse con ventanas a pantalla completa.
*/
import QtQuick
import QtQuick.Layouts

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.shell.panel as Panel
import org.kde.plasma.plasma5support as P5Support

import "../explorer"

Item {
    id: dialogRoot

    signal closeContextMenu
    required property QtObject panelConfiguration
    // Plasma pregunta por esto; sin regla de medir (no hay longitud a mano en Aurora)
    property Item panelRuler: null

    readonly property bool esDock: panel.location === PlasmaCore.Types.BottomEdge
    readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5
    readonly property color tx: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color tx2: oscuro ? Qt.rgba(235 / 255, 233 / 255, 1, 0.58) : "#6B6A80"
    readonly property color ac: oscuro ? "#9A7BFF" : "#7B4DFF"
    readonly property color pista: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.08)

    implicitWidth: esDock ? 430 : 400
    implicitHeight: columna.implicitHeight + 36
    width: implicitWidth; height: implicitHeight

    // el widget del dock de Aurora (para su tamaño, lupa y nombres)
    property QtObject dock: null
    function buscarDock() {
        const l = plasmoid.applets || []
        for (let i = 0; i < l.length; i++) if (l[i].pluginName === "org.aurora.dock") { dock = l[i]; return }
    }
    Component.onCompleted: buscarDock()

    P5Support.DataSource {
        id: lanzar
        engine: "executable"
        connectedSources: []
        onNewData: (fuente) => disconnectSource(fuente)
        function abrir(orden) { connectSource(orden) }
    }

    Shortcut { sequence: "Escape"; onActivated: configDialog.close() }

    // ── piezas ────────────────────────────────────────────────────────────
    component Segmento: Rectangle {
        id: seg
        property var opciones: []
        property int actual: -1
        signal elegido(int i)
        implicitWidth: filaSeg.implicitWidth + 6
        implicitHeight: 34
        radius: 12; antialiasing: true
        color: dialogRoot.pista
        Row {
            id: filaSeg
            x: 3; anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Repeater {
                model: seg.opciones
                Rectangle {
                    readonly property bool on: seg.actual === index
                    width: t.implicitWidth + 22; height: 28; radius: 9; antialiasing: true
                    color: on ? (dialogRoot.oscuro ? Qt.rgba(1, 1, 1, 0.18) : "white") : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Text { id: t; anchors.centerIn: parent; text: modelData; color: dialogRoot.tx
                        font.family: "Inter"; font.pixelSize: 13; font.weight: parent.on ? Font.DemiBold : Font.Medium
                        renderType: Text.QtRendering }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: seg.elegido(index) }
                }
            }
        }
    }
    component Interruptor: Rectangle {
        id: sw
        property bool on: false
        signal cambiado(bool v)
        implicitWidth: 38; implicitHeight: 23
        radius: 11.5; antialiasing: true
        color: on ? "#30D158" : dialogRoot.pista
        Behavior on color { ColorAnimation { duration: 180 } }
        Rectangle {
            width: 19; height: 19; radius: 9.5; antialiasing: true; color: "white"
            y: 2; x: sw.on ? sw.width - width - 2 : 2
            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.cambiado(!sw.on) }
    }
    component Fila: RowLayout {
        property alias titulo: tit.text
        property alias sub: sb.text
        default property alias control: hueco.data
        Layout.fillWidth: true
        Layout.preferredWidth: columna.width
        spacing: 14
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text { id: tit; color: dialogRoot.tx; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold; renderType: Text.QtRendering }
            Text { id: sb; visible: text !== ""; color: dialogRoot.tx2; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium; renderType: Text.QtRendering }
        }
        Item { id: hueco; Layout.alignment: Qt.AlignRight | Qt.AlignVCenter; implicitWidth: childrenRect.width; implicitHeight: childrenRect.height }
    }

    ColumnLayout {
        id: columna
        x: 20; y: 18
        width: dialogRoot.width - 40
        spacing: 16

        // cabecera
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                width: 30; height: 30; radius: 15; antialiasing: true; color: dialogRoot.ac
                Glifo { anchors.centerIn: parent; nombre: dialogRoot.esDock ? "dock" : "barraArriba"; width: 16; height: 16; grosor: 1.6; color: "white" }
            }
            Text {
                text: dialogRoot.esDock ? "Dock" : "Barra de arriba"
                color: dialogRoot.tx; font.family: "Sora"; font.pixelSize: 17; font.weight: Font.DemiBold; renderType: Text.QtRendering
            }
            Item { Layout.fillWidth: true }
            BotonPastilla {
                visible: dialogRoot.esDock && dialogRoot.dock !== null
                texto: "Modo widgets"; glifo: "rejilla"; oscuro: dialogRoot.oscuro; alto: 28
                onPulsado: { configDialog.close(); plasmoid.corona.editMode = false; dialogRoot.dock.activated() }
            }
        }

        // ── Dock ──
        Fila {
            visible: dialogRoot.esDock
            titulo: "Mostrar"
            Segmento {
                opciones: ["Siempre", "Se aparta", "Escondido"]
                actual: panel.visibilityMode === Panel.Global.AutoHide ? 2
                      : (panel.visibilityMode === Panel.Global.DodgeWindows ? 1 : 0)
                onElegido: (i) => {
                    panel.visibilityMode = [Panel.Global.NormalPanel, Panel.Global.DodgeWindows, Panel.Global.AutoHide][i]
                    // aurora-dock lo guarda para que se respete al reinstalar
                    lanzar.abrir("aurora-dock " + ["fijo", "inteligente", "ocultar"][i])
                }
            }
        }
        Fila {
            visible: dialogRoot.esDock && dialogRoot.dock !== null
            titulo: "Tamaño"
            Item {
                id: desl
                width: 230; height: 24
                readonly property real minimo: 36
                readonly property real maximo: 72
                readonly property real valor: dialogRoot.dock ? dialogRoot.dock.configuration.tamano : 52
                readonly property real p: (valor - minimo) / (maximo - minimo)
                Glifo { nombre: "cuadroP"; width: 16; height: 16; color: dialogRoot.tx2; anchors.verticalCenter: parent.verticalCenter }
                Rectangle {
                    id: carril
                    x: 26; width: parent.width - 52; height: 6; radius: 3; antialiasing: true
                    anchors.verticalCenter: parent.verticalCenter
                    color: dialogRoot.pista
                    Rectangle { width: carril.width * desl.p; height: 6; radius: 3; antialiasing: true; color: dialogRoot.ac }
                    Rectangle {
                        x: carril.width * desl.p - width / 2; anchors.verticalCenter: parent.verticalCenter
                        width: 20; height: 20; radius: 10; antialiasing: true; color: "white"
                        border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.12)
                    }
                }
                Glifo { nombre: "cuadroG"; width: 20; height: 20; color: dialogRoot.tx2; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter }
                MouseArea {
                    x: carril.x - 10; width: carril.width + 20; height: parent.height
                    cursorShape: Qt.PointingHandCursor
                    function poner(mx) {
                        if (!dialogRoot.dock) return
                        const p = Math.max(0, Math.min(1, (mx - 10) / carril.width))
                        dialogRoot.dock.configuration.tamano = Math.round(desl.minimo + p * (desl.maximo - desl.minimo))
                    }
                    onPressed: (e) => poner(e.x)
                    onPositionChanged: (e) => { if (pressed) poner(e.x) }
                }
            }
        }
        Fila {
            visible: dialogRoot.esDock && dialogRoot.dock !== null
            titulo: "Lupa al pasar el ratón"
            sub: "Los iconos crecen bajo el cursor"
            Interruptor {
                on: dialogRoot.dock ? dialogRoot.dock.configuration.lupa : true
                onCambiado: (v) => dialogRoot.dock.configuration.lupa = v
            }
        }
        Fila {
            visible: dialogRoot.esDock && dialogRoot.dock !== null
            titulo: "Nombre de la app al pasar"
            Interruptor {
                on: dialogRoot.dock ? dialogRoot.dock.configuration.nombres !== false : true
                onCambiado: (v) => dialogRoot.dock.configuration.nombres = v
            }
        }

        // ── Barra de arriba ──
        Fila {
            visible: !dialogRoot.esDock
            titulo: "Fondo"
            Segmento {
                opciones: ["Cristal", "Sólido"]
                actual: panel.opacityMode === Panel.Global.Opaque ? 1 : 0
                onElegido: (i) => panel.opacityMode = i === 1 ? Panel.Global.Opaque : Panel.Global.Translucent
            }
        }
        Fila {
            visible: !dialogRoot.esDock
            titulo: "Grosor"
            Segmento {
                readonly property var grosores: [28, 34, 40]
                opciones: ["Fina", "Normal", "Ancha"]
                actual: {
                    let m = 0
                    for (let i = 1; i < grosores.length; i++)
                        if (Math.abs(grosores[i] - panel.thickness) < Math.abs(grosores[m] - panel.thickness)) m = i
                    return m
                }
                onElegido: (i) => panel.thickness = grosores[i]
            }
        }
        Fila {
            visible: !dialogRoot.esDock
            titulo: "Esconder en pantalla completa"
            sub: "Vuelve al llevar el ratón arriba"
            Interruptor {
                on: panel.visibilityMode === Panel.Global.DodgeWindows
                onCambiado: (v) => panel.visibilityMode = v ? Panel.Global.DodgeWindows : Panel.Global.NormalPanel
            }
        }
    }
}
