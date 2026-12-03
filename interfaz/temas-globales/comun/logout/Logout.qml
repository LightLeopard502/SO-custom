/*
    Pantalla de apagar, reiniciar y cerrar sesión de Aurora.
    Basada en la de Brisa (KDE, GPL-2.0-or-later): misma lógica, aspecto nuevo.
    - Fondo: tu fondo de pantalla desenfocado y oscurecido (como en el Mac)
    - Tarjeta de cristal en el centro con tu foto, la pregunta y botones redondos grandes
    - Cuenta atrás con un anillo alrededor del botón (se cancela al tocar cualquier cosa)
    - Entra y sale con una animación suave
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Effects
import QtQuick.Shapes
import QtCore

import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import "timer.js" as AutoTriggerTimer
import org.kde.plasma.private.sessions

Item {
    id: root
    height: screenGeometry.height
    width: screenGeometry.width

    signal logoutRequested()
    signal haltRequested()
    signal haltUpdateRequested()
    signal suspendRequested(int spdMethod)
    signal rebootRequested()
    signal rebootRequested2(int opt)
    signal rebootUpdateRequested()
    signal cancelRequested()
    signal lockScreenRequested()
    signal cancelSoftwareUpdateRequested()

    // ---- colores (modo claro u oscuro según tu tema) ----
    readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software   // máquina virtual sin 3D
    readonly property bool oscuro: {
        const c = Kirigami.Theme.backgroundColor
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) < 0.5
    }
    readonly property color tinta: oscuro ? "#f4f4fa" : "#17171f"
    readonly property color tintaSuave: oscuro ? "#a9a9c0" : "#5c5c70"
    readonly property color cristal: oscuro ? Qt.rgba(0.11, 0.11, 0.16, 0.72) : Qt.rgba(1, 1, 1, 0.74)
    readonly property color borde: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.9)
    readonly property color boton: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06)

    property real timeout: 30
    property real remainingTime: root.timeout
    property bool saliendo: false

    function hacer(accion) {
        // pequeña animación de salida y luego la acción
        root.saliendo = true
        salida.accion = accion
        salida.start()
    }
    Timer { id: salida; property var accion; interval: 260; onTriggered: accion() }

    property var currentAction: {
        switch (sdtype) {
        case ShutdownType.ShutdownTypeReboot:
            return () => softwareUpdatePending ? rebootUpdateRequested() : rebootRequested();
        case ShutdownType.ShutdownTypeHalt:
            return () => softwareUpdatePending ? haltUpdateRequested() : haltRequested();
        default:
            return () => logoutRequested();
        }
    }
    readonly property bool showAllOptions: sdtype === ShutdownType.ShutdownTypeDefault
    // la acción que se hará sola al acabar la cuenta atrás
    readonly property string principal: sdtype === ShutdownType.ShutdownTypeReboot ? "reiniciar"
                                       : sdtype === ShutdownType.ShutdownTypeHalt ? "apagar"
                                       : sdtype === ShutdownType.ShutdownTypeNone ? "salir" : "apagar"

    KCoreAddons.KUser { id: kuser }
    SessionsModel { id: otrasSesiones; includeUnusedSessions: false; includeOwnSession: false }

    QQC2.Action { onTriggered: root.cancelRequested(); shortcut: "Escape" }

    onRemainingTimeChanged: if (remainingTime <= 0) root.hacer(currentAction)

    Timer {
        id: cuentaAtras
        running: !showAllOptions
        repeat: true
        interval: 1000
        onTriggered: remainingTime--
        Component.onCompleted: AutoTriggerTimer.addCancelAutoTriggerCallback(function() { cuentaAtras.running = false })
    }

    // ---- fondo: el fondo de pantalla de Aurora, desenfocado ----
    Rectangle { anchors.fill: parent; color: "black" }
    Image {
        id: fondo
        anchors.fill: parent
        anchors.margins: -60
        // el fondo de ahora (fondo dinámico, enlace de aurora-fondo) o, si no hay, el clásico
        readonly property url clasico: root.oscuro ? "file:///usr/local/share/wallpapers/Aurora/contents/images_dark/3840x2160.jpg"
                                                   : "file:///usr/local/share/wallpapers/Aurora/contents/images/3840x2160.jpg"
        source: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/aurora/fondo.jpg"
        onStatusChanged: if (status === Image.Error && source !== clasico) source = clasico
        sourceSize.width: 1280
        fillMode: Image.PreserveAspectCrop
        visible: root.sinGrafica   // sin gráfica (máquina virtual): el fondo tal cual, oscurecido
        asynchronous: false
    }
    Rectangle {   // sin gráfica no hay desenfoque: se oscurece el fondo para que se lea todo
        anchors.fill: parent; visible: root.sinGrafica
        color: "black"; opacity: root.saliendo ? 1 : 0.45
    }
    MultiEffect {
        visible: !root.sinGrafica
        anchors.fill: fondo
        source: fondo
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        saturation: 0.15
        brightness: root.oscuro ? -0.12 : -0.04
        opacity: root.saliendo ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 240 } }
    }
    Rectangle {
        anchors.fill: parent
        color: root.oscuro ? Qt.rgba(0, 0, 0, 0.30) : Qt.rgba(0.08, 0.06, 0.18, 0.16)
    }
    MouseArea { anchors.fill: parent; onClicked: root.cancelRequested() }

    // ---- tarjeta de cristal ----
    Rectangle {
        id: tarjeta
        anchors.centerIn: parent
        width: Math.max(contenido.implicitWidth + 72, 440)
        height: contenido.implicitHeight + 64
        radius: 30
        color: root.cristal
        border.width: 1
        border.color: root.borde
        opacity: root.saliendo ? 0 : 1
        scale: root.saliendo ? 0.96 : 1
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        // entrada
        NumberAnimation on scale { from: 0.9; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
        NumberAnimation on opacity { from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
        MouseArea { anchors.fill: parent }   // los clics en la tarjeta no la cierran

        ColumnLayout {
            id: contenido
            anchors.centerIn: parent
            spacing: 0

            // foto
            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 76; implicitHeight: 76
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#3fe0ff" }
                        GradientStop { position: 0.5; color: "#8b5cff" }
                        GradientStop { position: 1; color: "#e040fb" }
                    }
                }
                Image {
                    id: foto
                    anchors.fill: parent; anchors.margins: 3
                    source: kuser.faceIconUrl
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                    sourceSize: Qt.size(160, 160)
                }
                Rectangle { id: mascara; anchors.fill: foto; radius: width / 2; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: foto; source: foto
                    maskEnabled: true; maskSource: mascara
                    visible: foto.status === Image.Ready && !root.sinGrafica
                }
                Text {
                    anchors.centerIn: parent
                    visible: foto.status !== Image.Ready || root.sinGrafica
                    text: (kuser.fullName || kuser.loginName || "?").charAt(0).toUpperCase()
                    color: "white"; font.pixelSize: 32; font.weight: Font.DemiBold
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 16
                text: {
                    switch (root.principal) {
                    case "reiniciar": return "¿Quieres reiniciar el equipo ahora?"
                    case "salir": return "¿Quieres cerrar la sesión ahora?"
                    default: return root.showAllOptions ? "Hasta luego, " + (kuser.fullName || kuser.loginName).split(" ")[0]
                                                        : "¿Quieres apagar el equipo ahora?"
                    }
                }
                color: root.tinta
                font.pixelSize: 19; font.weight: Font.DemiBold
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 6
                Layout.maximumWidth: 420
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: root.tintaSuave
                font.pixelSize: 13
                text: {
                    let t = ""
                    if (cuentaAtras.running) {
                        const s = Math.max(0, root.remainingTime)
                        t = (root.principal === "reiniciar" ? "Se reiniciará solo en " : root.principal === "salir" ? "Se cerrará la sesión sola en " : "Se apagará solo en ")
                            + s + (s === 1 ? " segundo." : " segundos.")
                    } else if (root.showAllOptions) {
                        t = "¿Qué quieres hacer?"
                    }
                    if (softwareUpdatePending) t += " Se instalarán las actualizaciones pendientes."
                    if (otrasSesiones.count > 0 && sdtype !== ShutdownType.ShutdownTypeNone)
                        t += " Hay otra sesión abierta en este equipo: podría perder su trabajo."
                    if (rebootToFirmwareSetup) t += " Al reiniciar entrará en la configuración de la placa (BIOS/UEFI)."
                    if (rebootToBootLoaderMenu) t += " Al reiniciar se mostrará el menú de arranque."
                    return t.trim()
                }
            }

            // botones redondos
            RowLayout {
                id: fila
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 26
                spacing: 22

                Boton { id: bSuspender; clave: "suspender"; texto: "Suspender"; icono: "luna"
                    visible: spdMethods.SuspendState && root.showAllOptions
                    onPulsado: root.hacer(() => root.suspendRequested(2)) }
                Boton { id: bHibernar; clave: "hibernar"; texto: "Hibernar"; icono: "luna"
                    visible: spdMethods.HibernateState && root.showAllOptions
                    onPulsado: root.hacer(() => root.suspendRequested(4)) }
                Boton { id: bReiniciar; clave: "reiniciar"; texto: softwareUpdatePending ? "Actualizar y reiniciar" : "Reiniciar"; icono: "reiniciar"
                    visible: maysd && (sdtype === ShutdownType.ShutdownTypeReboot || root.showAllOptions)
                    onPulsado: root.hacer(() => softwareUpdatePending ? root.rebootUpdateRequested() : root.rebootRequested()) }
                Boton { id: bApagar; clave: "apagar"; texto: softwareUpdatePending ? "Actualizar y apagar" : "Apagar"; icono: "apagar"
                    visible: maysd && (sdtype === ShutdownType.ShutdownTypeHalt || root.showAllOptions)
                    onPulsado: root.hacer(() => softwareUpdatePending ? root.haltUpdateRequested() : root.haltRequested()) }
                Boton { id: bSalir; clave: "salir"; texto: "Cerrar sesión"; icono: "salir"
                    visible: canLogout && (sdtype === ShutdownType.ShutdownTypeNone || root.showAllOptions)
                    onPulsado: root.hacer(() => root.logoutRequested()) }
            }

            // cancelar
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 26
                implicitWidth: cancelar.implicitWidth + 44
                implicitHeight: 34
                radius: 17
                color: zonaCancelar.containsMouse ? Qt.darker(root.boton, 1.6) : root.boton
                border.width: zonaCancelar.activeFocus ? 2 : 0
                border.color: "#8b5cff"
                Text { id: cancelar; anchors.centerIn: parent; text: "Cancelar"; color: root.tinta; font.pixelSize: 13; font.weight: Font.Medium }
                MouseArea { id: zonaCancelar; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.cancelRequested() }
            }
        }
    }

    // ---- botón redondo grande con icono dibujado ----
    component Boton: Item {
        id: b
        property string clave
        property string texto
        property string icono
        signal pulsado()
        readonly property bool esPrincipal: root.principal === clave && (cuentaAtras.running || root.showAllOptions)
        implicitWidth: Math.max(76, etiqueta.implicitWidth)
        implicitHeight: 64 + 14 + etiqueta.implicitHeight
        activeFocusOnTab: true
        focus: esPrincipal
        Keys.onReturnPressed: b.pulsado()
        Keys.onEnterPressed: b.pulsado()
        Keys.onSpacePressed: b.pulsado()
        Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus()
        Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus()

        Rectangle {
            id: circulo
            width: 64; height: 64; radius: 32
            anchors.horizontalCenter: parent.horizontalCenter
            color: b.esPrincipal ? "transparent" : (zona.containsMouse ? Qt.darker(root.boton, 1.7) : root.boton)
            scale: zona.pressed ? 0.93 : (zona.containsMouse || b.activeFocus ? 1.06 : 1)
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            gradient: b.esPrincipal ? degradado : null
            Gradient {
                id: degradado
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#3fb8ff" }
                GradientStop { position: 0.55; color: "#8b5cff" }
                GradientStop { position: 1; color: "#d44cf5" }
            }
            border.width: b.activeFocus && !b.esPrincipal ? 2 : 0
            border.color: "#8b5cff"

            Shape {
                anchors.centerIn: parent
                width: 26; height: 26
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: b.esPrincipal ? "white" : root.tinta
                    fillColor: b.icono === "luna" ? strokeColor : "transparent"
                    strokeWidth: b.icono === "luna" ? 0 : 2.2
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    scale: Qt.size(26 / 24, 26 / 24)
                    PathSvg { path: ({
                        "apagar":    "M12 3.2 V11.2 M7.2 6.4 A7.8 7.8 0 1 0 16.8 6.4",
                        "reiniciar": "M19.6 12 A7.6 7.6 0 1 1 16.9 6.2 M17.4 2.6 V6.6 H13.4",
                        "luna":      "M19.8 14.6 A8.4 8.4 0 1 1 9.4 4.2 A6.6 6.6 0 0 0 19.8 14.6 Z",
                        "salir":     "M10 4 H6.5 A2.2 2.2 0 0 0 4.3 6.2 V17.8 A2.2 2.2 0 0 0 6.5 20 H10 M15 8 L19 12 L15 16 M9.5 12 H19"
                    })[b.icono] || "" }
                }
            }
            // anillo de la cuenta atrás alrededor del botón principal
            Shape {
                anchors.centerIn: parent
                width: 76; height: 76
                visible: b.esPrincipal && cuentaAtras.running
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: root.oscuro ? Qt.rgba(1, 1, 1, 0.85) : "#8b5cff"
                    fillColor: "transparent"; strokeWidth: 2.5; capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 38; centerY: 38; radiusX: 36; radiusY: 36; startAngle: -90
                        sweepAngle: 360 * Math.max(0, root.remainingTime) / root.timeout
                        Behavior on sweepAngle { NumberAnimation { duration: 950 } }
                    }
                }
            }
        }
        Text {
            id: etiqueta
            anchors.top: circulo.bottom; anchors.topMargin: 14
            anchors.horizontalCenter: parent.horizontalCenter
            text: b.texto; color: root.tinta; font.pixelSize: 13
            font.weight: b.esPrincipal ? Font.DemiBold : Font.Normal
        }
        MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: b.pulsado() }
    }
}
