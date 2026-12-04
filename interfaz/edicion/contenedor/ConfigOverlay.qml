/*
    Aurora — lo que sale al pasar el ratón por un widget en «Editar widgets» (sustituye al
    ConfigOverlay.qml del escritorio de Plasma; lo pone aurora-bloqueo).

    Sin tiradores ni columna de botones: contorno violeta, insignia roja para quitarlo y, debajo,
    una pastilla de cristal con «Pequeño · Mediano · Grande» y la rueda de ajustes. Moverlo es
    cogerlo por cualquier parte (lo hace el propio escritorio).
*/
import QtQuick

import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.containmentlayoutmanager as ContainmentLayoutManager

ContainmentLayoutManager.ConfigOverlay {
    id: overlay

    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true

    opacity: open
    Behavior on opacity { OpacityAnimator { duration: 150; easing.type: Easing.InOutQuad } }

    readonly property bool oscuro: Kirigami.Theme.textColor.hslLightness > 0.5
    readonly property color tx: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color ac: oscuro ? "#9A7BFF" : "#7B4DFF"

    readonly property Item ic: overlay.itemContainer
    readonly property real pl: ic ? ic.leftPadding : 0
    readonly property real pt: ic ? ic.topPadding : 0
    readonly property real pr: ic ? ic.rightPadding : 0
    readonly property real pb: ic ? ic.bottomPadding : 0

    // tamaños de la tarjeta (sin márgenes): pequeño, mediano, grande
    readonly property var tamanos: [[176, 176], [368, 176], [368, 368]]
    readonly property int actual: {
        if (!ic) return -1
        const w = ic.width - pl - pr, h = ic.height - pt - pb
        let mejor = -1, dist = 1e9
        for (let i = 0; i < tamanos.length; i++) {
            const d = Math.abs(tamanos[i][0] - w) + Math.abs(tamanos[i][1] - h)
            if (d < dist) { dist = d; mejor = i }
        }
        return dist < 40 ? mejor : -1
    }
    function cambiarTamano(i) {
        if (!ic || !ic.layout) return
        ic.layout.releaseSpace(ic)
        ic.width = tamanos[i][0] + pl + pr
        ic.height = tamanos[i][1] + pt + pb
        ic.layout.positionItem(ic)
        ic.layout.save()
    }

    SequentialAnimation {
        id: quitarAnim
        NumberAnimation { target: overlay.itemContainer; property: "scale"; from: 1; to: 0; duration: 180; easing.type: Easing.InOutQuad }
        ScriptAction {
            script: {
                appletContainer.applet.plasmoid.internalAction("remove").trigger();
                appletContainer.editMode = false;
            }
        }
    }

    // contorno violeta alrededor de la tarjeta
    Rectangle {
        x: overlay.pl - 4; y: overlay.pt - 4
        width: overlay.width - overlay.pl - overlay.pr + 8
        height: overlay.height - overlay.pt - overlay.pb + 8
        radius: 26; antialiasing: true
        color: "transparent"
        border.width: 2; border.color: overlay.ac
    }

    // insignia roja: quitar
    Rectangle {
        id: quitar
        visible: {
            if (!applet) return false
            const a = applet.plasmoid.internalAction("remove")
            return a && a.enabled || false
        }
        x: overlay.pl - 9; y: overlay.pt - 9
        width: 22; height: 22; radius: 11; antialiasing: true
        color: quitarRaton.pressed ? "#D93A31" : "#FF453A"
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
        scale: quitarRaton.containsMouse ? 1.1 : 1
        Behavior on scale { NumberAnimation { duration: 100 } }
        Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: "white"; antialiasing: true }
        MouseArea {
            id: quitarRaton
            anchors.fill: parent; anchors.margins: -4
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: quitarAnim.restart()
        }
        Component.onCompleted: {
            const a = applet ? applet.plasmoid.internalAction("remove") : null
            if (a) a.enabled = true
        }
    }

    // pastilla de tamaño y ajustes (debajo; arriba si no cabe)
    readonly property bool arriba: overlay.bottomAvailableSpace < pastilla.height + 20
    MouseArea {
        // puente invisible: el ratón puede bajar a la pastilla sin que se cierre
        hoverEnabled: true
        x: pastilla.x; width: pastilla.width
        y: overlay.arriba ? pastilla.y + pastilla.height : overlay.height - overlay.pb
        height: overlay.arriba ? overlay.pt + 4 - (pastilla.y + pastilla.height) : pastilla.y - y
    }
    Item {
        id: pastilla
        width: fila.width + 10
        height: 40
        x: Math.round((overlay.width - width) / 2)
        y: overlay.arriba ? overlay.pt - height - 12 : overlay.height - overlay.pb + 12

        Vidrio { anchors.fill: parent; radio: height / 2; oscuro: overlay.oscuro }
        Row {
            id: fila
            anchors.centerIn: parent
            spacing: 2
            Repeater {
                model: ["Pequeño", "Mediano", "Grande"]
                Rectangle {
                    readonly property bool on: overlay.actual === index
                    width: txt.implicitWidth + 24; height: 30; radius: 15; antialiasing: true
                    color: on ? (overlay.oscuro ? Qt.rgba(1, 1, 1, 0.16) : "white")
                              : (r.containsMouse ? (overlay.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.06)) : "transparent")
                    Text {
                        id: txt
                        anchors.centerIn: parent
                        text: modelData
                        color: overlay.tx
                        font.family: "Inter"; font.pixelSize: 13; font.weight: parent.on ? Font.DemiBold : Font.Medium
                        renderType: Text.QtRendering
                    }
                    MouseArea { id: r; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.cambiarTamano(index) }
                }
            }
            Rectangle {
                visible: ajustes.visible
                width: 1; height: 18; anchors.verticalCenter: parent.verticalCenter
                color: overlay.oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.14)
            }
            Rectangle {
                id: ajustes
                readonly property QtObject accion: applet ? applet.plasmoid.internalAction("configure") : null
                visible: !!accion && !!applet && applet.plasmoid.hasConfigurationInterface
                width: 36; height: 30; radius: 15; antialiasing: true
                color: ar.containsMouse ? (overlay.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.06)) : "transparent"
                Glifo { anchors.centerIn: parent; nombre: "engranaje"; width: 16; height: 16; grosor: 1.6; color: overlay.tx }
                MouseArea { id: ar; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { ajustes.accion.enabled = true; ajustes.accion.trigger() } }
            }
        }
    }
}
