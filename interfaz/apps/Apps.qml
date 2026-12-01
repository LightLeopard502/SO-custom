import QtQuick
import QtQuick.Effects

// Lanzador de aplicaciones de Aurora (estilo Launchpad):
// fondo desenfocado, buscador arriba, cuadrícula de iconos por páginas.
Item {
    id: raiz
    property var ventana
    property bool abierto: false
    property string filtro: ""
    property int seleccion: 0
    property bool teclado: false

    // Medidas según la pantalla
    readonly property int columnas: width > 1700 ? 8 : (width > 1200 ? 7 : 6)
    readonly property int filas: height > 1000 ? 5 : 4
    readonly property int porPagina: columnas * filas
    readonly property int lado: Math.min(112, Math.round(height / 9.5))
    readonly property int celdaAncho: Math.min(Math.round(width * 0.8 / columnas), lado * 2)
    readonly property int celdaAlto: Math.round(lado * 1.55)

    readonly property var lista: {
        var f = filtro.trim().toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
        if (!f) return lanzador.apps
        var palabras = f.split(/\s+/)
        var r = lanzador.apps.filter(function (a) {
            for (var i = 0; i < palabras.length; i++) if (a.buscar.indexOf(palabras[i]) < 0) return false
            return true
        })
        // Primero las que empiezan por lo escrito, luego las que lo llevan en el nombre
        function nota(a) {
            if (a.n.indexOf(palabras[0]) === 0) return 0
            if (a.n.indexOf(" " + palabras[0]) >= 0) return 1
            if (a.n.indexOf(palabras[0]) >= 0) return 2
            return 3
        }
        r.sort(function (a, b) { return nota(a) - nota(b) || (a.n < b.n ? -1 : 1) })
        return r
    }
    readonly property int paginas: Math.max(1, Math.ceil(lista.length / porPagina))
    onFiltroChanged: { seleccion = 0; paginasVista.currentIndex = 0 }

    function abrir() {
        filtro = ""; buscador.text = ""; seleccion = 0; teclado = false
        paginasVista.positionViewAtIndex(0, ListView.Beginning); paginasVista.currentIndex = 0
        if (ventana.pantallaCompleta) ventana.showFullScreen(); else ventana.visible = true
        ventana.requestActivate()
        lanzador.marcarVisible(true)
        abierto = true
        buscador.forceActiveFocus()
    }
    function cerrar() {
        if (!abierto) return
        abierto = false
        lanzador.marcarVisible(false)
        ocultar.restart()
    }
    function lanzar(app) {
        if (!app) return
        lanzador.lanzar(app.archivo)
        cerrar()
    }
    Timer { id: ocultar; interval: 230; onTriggered: if (!raiz.abierto) ventana.visible = false }
    Connections {
        target: lanzador
        function onAbrir() { raiz.abrir() }
        function onCerrar() { raiz.cerrar() }
    }

    // ---------------------------------------------------------------- fondo
    Item {
        anchors.fill: parent
        opacity: raiz.abierto ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Rectangle { anchors.fill: parent; color: "#0b0d1a" }   // base opaca: no se ve nada de detrás
        Image {
            id: fondo
            anchors.fill: parent
            anchors.margins: -80          // más grande que la pantalla: el desenfoque no deja bordes claros
            source: lanzador.fondo
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 960      // pequeño: el desenfoque lo disimula y va mucho más rápido
            asynchronous: false
            visible: false
        }
        MultiEffect {
            anchors.fill: fondo
            source: fondo
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            saturation: 0.15
        }
        Rectangle { anchors.fill: parent; color: "#0b0d1a"; opacity: 0.42 }
        MouseArea { anchors.fill: parent; onClicked: raiz.cerrar() }
    }

    // ------------------------------------------------------------- contenido
    Item {
        id: contenido
        anchors.fill: parent
        opacity: raiz.abierto ? 1 : 0
        scale: raiz.abierto ? 1 : 1.08
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        // Buscador
        Rectangle {
            id: caja
            width: 280; height: 34; radius: 17
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(raiz.height * 0.06)
            color: Qt.rgba(1, 1, 1, buscador.activeFocus ? 0.20 : 0.14)
            border.color: Qt.rgba(1, 1, 1, 0.22)
            Behavior on color { ColorAnimation { duration: 150 } }

            Canvas {   // lupa
                id: lupa
                width: 14; height: 14
                anchors.verticalCenter: parent.verticalCenter
                x: buscador.text.length || buscador.activeFocus ? 12 : parent.width / 2 - 34
                Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                onPaint: {
                    var c = getContext("2d"); c.reset()
                    c.strokeStyle = "rgba(255,255,255,0.85)"; c.lineWidth = 1.6; c.lineCap = "round"
                    c.beginPath(); c.arc(5.8, 5.8, 4.6, 0, Math.PI * 2); c.stroke()
                    c.beginPath(); c.moveTo(9.4, 9.4); c.lineTo(13, 13); c.stroke()
                }
            }
            Text {
                text: "Buscar"
                visible: !buscador.text.length
                anchors.left: lupa.right; anchors.leftMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.rgba(1, 1, 1, 0.62)
                font.family: "Inter"; font.pixelSize: 14
            }
            TextInput {
                id: buscador
                anchors.left: lupa.right; anchors.leftMargin: 7
                anchors.right: parent.right; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                color: "white"
                selectionColor: "#8B5CFF"
                font.family: "Inter"; font.pixelSize: 14
                clip: true
                onTextChanged: raiz.filtro = text
                Keys.onEscapePressed: { if (text.length) text = ""; else raiz.cerrar() }
                Keys.onReturnPressed: raiz.lanzar(raiz.lista[raiz.seleccion])
                Keys.onEnterPressed: raiz.lanzar(raiz.lista[raiz.seleccion])
                Keys.onRightPressed: (e) => { if (cursorPosition < text.length) { e.accepted = false; return } raiz.mover(1) }
                Keys.onLeftPressed: (e) => { if (text.length && cursorPosition > 0) { e.accepted = false; return } raiz.mover(-1) }
                Keys.onDownPressed: raiz.mover(raiz.columnas)
                Keys.onUpPressed: raiz.mover(-raiz.columnas)
                Keys.onTabPressed: raiz.mover(1)
            }
        }

        // Páginas de iconos
        ListView {
            id: paginasVista
            anchors.top: caja.bottom; anchors.topMargin: Math.round(raiz.height * 0.05)
            anchors.bottom: puntos.top; anchors.bottomMargin: 16
            anchors.horizontalCenter: parent.horizontalCenter
            width: raiz.celdaAncho * raiz.columnas
            orientation: ListView.Horizontal
            snapMode: ListView.SnapOneItem
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: 320
            boundsBehavior: Flickable.StopAtBounds
            clip: false
            model: raiz.paginas
            delegate: Item {
                id: pagina
                required property int index
                width: paginasVista.width; height: paginasVista.height
                MouseArea { anchors.fill: parent; onClicked: raiz.cerrar() }
                Grid {
                    columns: raiz.columnas
                    anchors.horizontalCenter: parent.horizontalCenter
                    Repeater {
                        model: raiz.lista.slice(pagina.index * raiz.porPagina, (pagina.index + 1) * raiz.porPagina)
                        delegate: Item {
                            id: celda
                            required property var modelData
                            required property int index
                            readonly property int pos: pagina.index * raiz.porPagina + index
                            readonly property bool elegida: (raiz.filtro.length > 0 || raiz.teclado) && pos === raiz.seleccion
                            width: raiz.celdaAncho; height: raiz.celdaAlto

                            Rectangle {   // marca de la seleccionada con el teclado
                                anchors.centerIn: icono
                                width: raiz.lado + 16; height: raiz.lado + 16; radius: 26
                                color: Qt.rgba(1, 1, 1, 0.16)
                                visible: celda.elegida
                            }
                            Image {
                                id: icono
                                width: raiz.lado; height: raiz.lado
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 4
                                source: "image://icono/" + encodeURIComponent(celda.modelData.icono)
                                sourceSize.width: raiz.lado * 2; sourceSize.height: raiz.lado * 2
                                smooth: true; mipmap: true
                                scale: zona.pressed ? 0.88 : 1
                                opacity: zona.pressed ? 0.75 : 1
                                Behavior on scale { NumberAnimation { duration: 120 } }
                            }
                            Text {
                                anchors.top: icono.bottom; anchors.topMargin: 8
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 12
                                horizontalAlignment: Text.AlignHCenter
                                text: celda.modelData.nombre
                                elide: Text.ElideRight
                                color: "white"
                                font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
                                style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.35)
                            }
                            MouseArea {
                                id: zona
                                anchors.fill: parent
                                onClicked: raiz.lanzar(celda.modelData)
                            }
                        }
                    }
                }
            }
            // Rueda del ratón: página siguiente / anterior
            WheelHandler {
                property real acumulado: 0
                onWheel: (e) => {
                    acumulado += (e.angleDelta.y !== 0 ? -e.angleDelta.y : e.angleDelta.x)
                    if (acumulado > 100) { paginasVista.incrementCurrentIndex(); acumulado = 0 }
                    else if (acumulado < -100) { paginasVista.decrementCurrentIndex(); acumulado = 0 }
                }
            }
        }

        Text {
            anchors.centerIn: paginasVista
            visible: raiz.lista.length === 0
            text: "No hay ninguna app que se llame así"
            color: Qt.rgba(1, 1, 1, 0.7)
            font.family: "Inter"; font.pixelSize: 16
        }

        // Botones de apagar, reiniciar, suspender, bloquear y cerrar sesión (abajo a la derecha)
        Row {
            id: energia
            anchors.right: parent.right; anchors.rightMargin: Math.round(raiz.width * 0.03)
            anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(raiz.height * 0.045)
            spacing: 12
            Repeater {
                model: [["Bloquear", "system-lock-screen", "loginctl lock-session"],
                        ["Cerrar sesión", "system-log-out", "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptLogout"],
                        ["Suspender", "system-suspend", "systemctl suspend"],
                        ["Reiniciar", "system-reboot", "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptReboot"],
                        ["Apagar", "system-shutdown", "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptShutDown"]]
                delegate: Item {
                    id: bot
                    required property var modelData
                    width: 64; height: 66
                    Rectangle {
                        id: circulo
                        width: 44; height: 44; radius: 22
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Qt.rgba(1, 1, 1, zonaE.containsMouse ? 0.26 : 0.13)
                        border.color: Qt.rgba(1, 1, 1, 0.22)
                        scale: zonaE.pressed ? 0.9 : 1
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        Image {
                            anchors.centerIn: parent
                            width: 22; height: 22
                            source: "image://icono/" + encodeURIComponent(bot.modelData[1])
                            sourceSize.width: 44; sourceSize.height: 44
                        }
                    }
                    Text {
                        anchors.top: circulo.bottom; anchors.topMargin: 5
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: bot.modelData[0]
                        color: "white"; opacity: zonaE.containsMouse ? 1 : 0.75
                        font.family: "Inter"; font.pixelSize: 11
                    }
                    MouseArea {
                        id: zonaE
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { lanzador.ejecutar(bot.modelData[2]); raiz.cerrar() }
                    }
                }
            }
        }

        // Puntitos de página
        Row {
            id: puntos
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(raiz.height * 0.06)
            spacing: 10
            visible: raiz.paginas > 1
            Repeater {
                model: raiz.paginas
                delegate: Rectangle {
                    required property int index
                    width: 8; height: 8; radius: 4
                    color: Qt.rgba(1, 1, 1, index === paginasVista.currentIndex ? 0.95 : 0.35)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: paginasVista.currentIndex = parent.index }
                }
            }
        }
    }

    function mover(d) {
        if (!lista.length) return
        seleccion = Math.max(0, Math.min(lista.length - 1, seleccion + d))
        teclado = true
        paginasVista.currentIndex = Math.floor(seleccion / porPagina)
    }
}
