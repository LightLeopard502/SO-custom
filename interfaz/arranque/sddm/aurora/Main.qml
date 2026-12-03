// Inicio de sesión de Aurora (SDDM, Qt 6)
import QtQuick
import QtQuick.Window
import Qt5Compat.GraphicalEffects
import QtQuick.Shapes

Rectangle {
    id: raiz
    width: 1920; height: 1080
    color: "#05050d"

    // ---- claro u oscuro según la hora (igual que el escritorio)
    property int hora: new Date().getHours()
    readonly property bool oscuro: hora < Number(config.claroDesde || 8) || hora >= Number(config.oscuroDesde || 20)
    readonly property color tinta: oscuro ? "#f4f3ff" : "#17162c"
    readonly property color suave: oscuro ? Qt.rgba(0.92, 0.91, 1, 0.72) : Qt.rgba(0.09, 0.086, 0.17, 0.62)
    readonly property color cristal: oscuro ? Qt.rgba(0.07, 0.06, 0.16, 0.45) : Qt.rgba(1, 1, 1, 0.5)
    readonly property color borde: oscuro ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.8)

    // ---- usuario elegido
    property int usuario: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string nombreUsuario: ""
    property string nombreVisible: ""
    property string cara: ""
    property int sesion: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0

    // Lee los datos del usuario con un Repeater invisible (así se accede a los roles del modelo)
    Repeater {
        model: userModel
        Item {
            visible: false
            Component.onCompleted: if (index === raiz.usuario) raiz.cargarUsuario(model.name, model.realName, model.icon)
            Connections { target: raiz; function onUsuarioChanged() { if (index === raiz.usuario) raiz.cargarUsuario(model.name, model.realName, model.icon) } }
        }
    }
    function cargarUsuario(n, real, icono) {
        nombreUsuario = n
        nombreVisible = (real && real.length) ? real : n
        cara = icono || ""
    }

    // ---- fondo de aurora desenfocado
    Image {
        anchors.fill: parent
        source: raiz.oscuro ? "fondo-oscuro.jpg" : "fondo-claro.jpg"
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
    }
    Rectangle { anchors.fill: parent; color: raiz.oscuro ? Qt.rgba(0.016, 0.016, 0.055, 0.28) : Qt.rgba(1, 1, 1, 0.12) }

    // ---- fecha y hora
    Timer { interval: 1000; running: true; repeat: true; onTriggered: { reloj.ahora = new Date(); raiz.hora = reloj.ahora.getHours() } }
    Column {
        id: reloj
        property date ahora: new Date()
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.11
        spacing: 2
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: reloj.ahora.toLocaleDateString(Qt.locale(), "dddd, d 'de' MMMM")
            color: raiz.suave; font.family: "Inter"; font.pixelSize: Math.round(raiz.height * 0.0195); font.weight: Font.Medium
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(reloj.ahora, "H:mm")
            color: raiz.tinta; font.family: "Inter"; font.pixelSize: Math.round(raiz.height * 0.139); font.weight: Font.ExtraLight
            font.letterSpacing: -4
        }
    }

    // ---- usuario y contraseña
    Column {
        id: centro
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.54
        spacing: 0

        // avatar con anillo de colores
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 104; height: 104
            Rectangle {
                anchors.fill: parent; radius: width / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#3fe0ff" }
                    GradientStop { position: 0.5; color: "#8b5cff" }
                    GradientStop { position: 1; color: "#e040fb" }
                }
            }
            Rectangle {
                id: circulo
                anchors.fill: parent; anchors.margins: 3; radius: width / 2
                color: raiz.oscuro ? "#17142f" : "#f1edff"
                clip: true
                Text {
                    anchors.centerIn: parent
                    visible: foto.status !== Image.Ready || GraphicsInfo.api === GraphicsInfo.Software
                    text: raiz.nombreVisible.length ? raiz.nombreVisible.charAt(0).toUpperCase() : "?"
                    color: raiz.tinta; font.family: "Inter"; font.pixelSize: 44; font.weight: Font.DemiBold
                }
                Image {
                    id: foto
                    anchors.fill: parent
                    // la cara genérica de SDDM no se usa: se enseña la inicial
                    source: raiz.cara.length && raiz.cara.indexOf("/usr/share/") < 0 ? raiz.cara : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready && GraphicsInfo.api !== GraphicsInfo.Software   // sin gráfica: la inicial
                    layer.enabled: true
                    layer.effect: OpacityMask { maskSource: Rectangle { width: foto.width; height: foto.height; radius: width / 2 } }
                }
            }
        }

        // nombre + flechas si hay más de un usuario
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 18
            spacing: 14
            Text {
                visible: userModel.count > 1; text: "‹"; color: raiz.suave; font.pixelSize: 26
                anchors.verticalCenter: nombreT.verticalCenter
                MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor
                    onClicked: { raiz.usuario = (raiz.usuario - 1 + userModel.count) % userModel.count; clave.text = ""; clave.forceActiveFocus() } }
            }
            Text {
                id: nombreT
                text: raiz.nombreVisible
                color: raiz.tinta; font.family: "Inter"; font.pixelSize: 22; font.weight: Font.DemiBold
            }
            Text {
                visible: userModel.count > 1; text: "›"; color: raiz.suave; font.pixelSize: 26
                anchors.verticalCenter: nombreT.verticalCenter
                MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor
                    onClicked: { raiz.usuario = (raiz.usuario + 1) % userModel.count; clave.text = ""; clave.forceActiveFocus() } }
            }
        }

        Item { width: 1; height: 20 }

        // pastilla de la contraseña
        Rectangle {
            id: caja
            anchors.horizontalCenter: parent.horizontalCenter
            width: 290; height: 44; radius: 22
            color: raiz.cristal
            border.width: 1; border.color: raiz.error ? "#ff6b81" : raiz.borde
            Behavior on border.color { ColorAnimation { duration: 200 } }

            TextInput {
                id: clave
                anchors.left: parent.left; anchors.leftMargin: 20
                anchors.right: boton.left; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                echoMode: TextInput.Password
                passwordCharacter: "●"
                color: raiz.tinta
                font.family: "Inter"; font.pixelSize: text.length ? 16 : 15; font.letterSpacing: text.length ? 2 : 0
                clip: true
                focus: true
                selectByMouse: true
                cursorDelegate: Rectangle { width: 2; color: raiz.tinta
                    SequentialAnimation on opacity { loops: Animation.Infinite; running: clave.activeFocus
                        NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } } }
                Keys.onReturnPressed: raiz.entrar()
                Keys.onEnterPressed: raiz.entrar()
                onTextChanged: raiz.error = false
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !clave.text.length
                    text: "Contraseña"; color: raiz.suave; font.family: "Inter"; font.pixelSize: 15
                }
            }
            Rectangle {
                id: boton
                anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                width: 32; height: 32; radius: 16
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: clave.text.length ? "#8b5cff" : (raiz.oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0.09, 0.086, 0.17, 0.08)) }
                    GradientStop { position: 1; color: clave.text.length ? "#e040fb" : (raiz.oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0.09, 0.086, 0.17, 0.08)) }
                }
                Text { anchors.centerIn: parent; text: "→"; font.pixelSize: 17; font.weight: Font.Bold
                    color: clave.text.length ? "white" : raiz.suave }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: raiz.entrar() }
            }

            // sacudida si la contraseña es incorrecta
            SequentialAnimation {
                id: sacudida
                NumberAnimation { target: caja; property: "anchors.horizontalCenterOffset"; to: -14; duration: 50 }
                NumberAnimation { target: caja; property: "anchors.horizontalCenterOffset"; to: 12; duration: 70 }
                NumberAnimation { target: caja; property: "anchors.horizontalCenterOffset"; to: -8; duration: 60 }
                NumberAnimation { target: caja; property: "anchors.horizontalCenterOffset"; to: 4; duration: 50 }
                NumberAnimation { target: caja; property: "anchors.horizontalCenterOffset"; to: 0; duration: 40 }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 14
            text: raiz.error ? "Contraseña incorrecta" : (raiz.mayusculas ? "Bloq Mayús activado" : "Pulsa Intro para entrar")
            color: raiz.error ? "#ff8a9a" : raiz.suave
            font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Medium
        }
    }

    property bool error: false
    property bool mayusculas: typeof keyboard !== "undefined" && keyboard.capsLock

    function entrar() {
        if (raiz.nombreUsuario.length === 0) return
        sddm.login(raiz.nombreUsuario, clave.text, raiz.sesion)
    }
    Connections {
        target: sddm
        function onLoginFailed() { raiz.error = true; clave.selectAll(); sacudida.start() }
        function onLoginSucceeded() { }
    }

    // ---- botones de apagar, reiniciar y reposo
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 42
        spacing: 46
        component BotonEnergia: Column {
            property string icono; property string texto; signal pulsado
            spacing: 9
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 50; height: 50; radius: 25
                color: zona.containsMouse ? (raiz.oscuro ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.75)) : raiz.cristal
                border.width: 1; border.color: raiz.borde
                Behavior on color { ColorAnimation { duration: 150 } }
                Shape {
                    anchors.centerIn: parent; width: 21; height: 21
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: raiz.tinta; strokeWidth: 1.8; fillColor: "transparent"
                        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        scale: Qt.size(21 / 24, 21 / 24)
                        PathSvg { path: ({
                            "reposo": "M20 14.5 A8.5 8.5 0 0 1 9.5 4 A8.5 8.5 0 1 0 20 14.5 Z",
                            "reiniciar": "M4 12 a8 8 0 0 1 14 -5.3 M20 12 a8 8 0 0 1 -14 5.3 M18 3 v4 h-4 M6 21 v-4 h4",
                            "apagar": "M12 3 v8 M6.3 7.5 a7.5 7.5 0 1 0 11.4 0"
                        })[icono] }
                    }
                }
                MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.parent.pulsado() }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: texto; color: raiz.suave
                font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
        }
        BotonEnergia { icono: "reposo"; texto: "Reposo"; visible: sddm.canSuspend; onPulsado: sddm.suspend() }
        BotonEnergia { icono: "reiniciar"; texto: "Reiniciar"; visible: sddm.canReboot; onPulsado: sddm.reboot() }
        BotonEnergia { icono: "apagar"; texto: "Apagar"; visible: sddm.canPowerOff; onPulsado: sddm.powerOff() }
    }

    // ---- marca discreta abajo a la izquierda (clic: elegir sesión si hay varias)
    Row {
        anchors.left: parent.left; anchors.leftMargin: 34
        anchors.bottom: parent.bottom; anchors.bottomMargin: 34
        spacing: 9
        opacity: 0.8
        Image { source: "logo.svg"; width: 20; height: 20; sourceSize.width: 40; sourceSize.height: 40; anchors.verticalCenter: parent.verticalCenter }
        Text { text: "Aurora"; color: raiz.tinta; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
    }

    Component.onCompleted: clave.forceActiveFocus()
}
