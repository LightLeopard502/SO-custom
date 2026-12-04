/*
    Aurora — modo edición del escritorio (sustituye a DesktopEditMode.qml de Plasma).
    Lo pone aurora-bloqueo (sincronizar) en su copia del paquete de escritorio de Plasma.

    Sin marco azul, sin encoger el escritorio y sin barras técnicas: una pastilla de cristal
    arriba con «Añadir widgets · Fondo · Aspecto · Listo» y una pista abajo. Los widgets tiemblan
    y llevan la insignia roja (eso lo pone el escritorio, ver interfaz/edicion/contenedor).
*/
import QtQuick
import QtQuick.Window

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

import "../explorer"

Item {
    id: edicion

    // Desktop.qml centra el escritorio en este punto: sin zoom, el centro de la pantalla
    readonly property real centerX: Math.round(root.width / 2)
    readonly property real centerY: Math.round(root.height / 2)

    property bool open: false
    Component.onCompleted: open = Qt.binding(() => containment.plasmoid.corona.editMode)

    readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5
    readonly property rect zona: desktop.strictAvailableScreenRect
    readonly property bool panelAbierto: sidePanel.visible

    function terminar() { containment.plasmoid.corona.editMode = false }

    P5Support.DataSource {
        id: lanzar
        engine: "executable"
        connectedSources: []
        onNewData: (fuente) => disconnectSource(fuente)
        function abrir(orden) { connectSource(orden) }
    }

    Shortcut {
        sequence: "Escape"
        enabled: edicion.open
        onActivated: edicion.terminar()
    }

    // ── Pastilla de arriba ──────────────────────────────────────────────
    Item {
        id: pastilla
        width: filaBotones.width + 26
        height: 48
        // con el panel de widgets abierto, se centra en lo que queda libre a su derecha
        readonly property real libreX: edicion.panelAbierto ? edicion.zona.x + 432 : edicion.zona.x
        x: Math.round(libreX + (edicion.zona.x + edicion.zona.width - libreX - width) / 2)
        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        y: Math.round(edicion.zona.y + 14) + (edicion.open ? 0 : -10)
        opacity: edicion.open ? 1 : 0
        scale: edicion.open ? 1 : 0.98
        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.15, 0.5, 0.6, 1, 1, 1] } }

        Vidrio { anchors.fill: parent; radio: height / 2; oscuro: edicion.oscuro }

        Row {
            id: filaBotones
            anchors.verticalCenter: parent.verticalCenter
            x: 18
            spacing: 4
            Text {
                text: "Editando el escritorio"
                color: edicion.oscuro ? "#F3F2FB" : "#16152B"
                font.family: "Sora"; font.pixelSize: 14; font.weight: Font.DemiBold
                renderType: Text.QtRendering
                anchors.verticalCenter: parent.verticalCenter
            }
            Item { width: 10; height: 1 }
            Rectangle {
                width: 1; height: 20
                color: edicion.oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.14)
                anchors.verticalCenter: parent.verticalCenter
            }
            Item { width: 4; height: 1 }
            BotonPastilla {
                texto: "Añadir widgets"; glifo: "rejilla"; oscuro: edicion.oscuro
                marcado: edicion.panelAbierto
                anchors.verticalCenter: parent.verticalCenter
                onPulsado: {
                    const a = containment.plasmoid.internalAction("add widgets")
                    if (a) a.trigger()
                }
            }
            BotonPastilla {
                texto: "Fondo"; glifo: "imagen"; oscuro: edicion.oscuro
                anchors.verticalCenter: parent.verticalCenter
                onPulsado: {
                    const a = containment.plasmoid.internalAction("configure")
                    if (a) a.trigger()
                }
            }
            BotonPastilla {
                texto: "Aspecto"; glifo: "paleta"; oscuro: edicion.oscuro
                anchors.verticalCenter: parent.verticalCenter
                onPulsado: lanzar.abrir("aurora-aspecto")
            }
            Item { width: 2; height: 1 }
            BotonPastilla {
                texto: "Listo"; principal: true; oscuro: edicion.oscuro
                anchors.verticalCenter: parent.verticalCenter
                onPulsado: edicion.terminar()
            }
        }
    }

    // ── Pista de abajo ──────────────────────────────────────────────────
    Item {
        id: pista
        visible: !edicion.panelAbierto
        width: textoPista.implicitWidth + 32
        height: 34
        x: Math.round((root.width - width) / 2)
        y: Math.round(root.height - 96 - height - 10)
        opacity: edicion.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Vidrio { anchors.fill: parent; radio: height / 2; oscuro: edicion.oscuro; denso: false; sombra: false }
        Text {
            id: textoPista
            anchors.centerIn: parent
            textFormat: Text.StyledText
            text: "Arrastra para mover · pulsa <b><font color=\"#FF453A\">–</font></b> para quitar · Esc para terminar"
            color: edicion.oscuro ? "#F3F2FB" : "#16152B"
            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
            renderType: Text.QtRendering
        }
    }
}
