import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Effects
import Aurora

// Ajustes de Aurora: barra lateral por grupos + la página elegida, centrada.
Window {
    id: ventana
    width: 1180; height: 800
    minimumWidth: 880; minimumHeight: 560
    visible: true
    title: "Ajustes"
    Binding { target: Estilo; property: "oscuro"; value: aj.oscuro }
    color: Estilo.oscuro ? "#16152A" : "#F7F7FC"
    Behavior on color { ColorAnimation { duration: 300 } }

    readonly property var degradadoAuraxia: ["#3FE0FF", "#8B5CFF", "#E040FB"]
    // id, título, icono, color, palabras para el buscador
    readonly property var grupos: [
        [
            { id: "wifi", titulo: "Wi-Fi", color: "#2E8BFF", claves: "internet red inalambrica contraseña conectar" },
            { id: "bluetooth", titulo: "Bluetooth", color: "#2E8BFF", claves: "auriculares cascos raton mando altavoz" },
            { id: "red", titulo: "Red", color: "#2E8BFF", claves: "cable ethernet ip dns vpn proxy internet" },
            { id: "servidores", titulo: "Servidores (VPS)", color: "#5B6CFF", claves: "n8n vps ssh servidor automatizaciones" }
        ], [
            { id: "notificaciones", titulo: "Notificaciones", color: "#FF453A", claves: "avisos no molestar foco" },
            { id: "modos", titulo: "Modos", color: "#FF9F0A", claves: "examen cine concentracion foco bloquear webs distracciones estudiar" },
            { id: "sonido", titulo: "Sonido", color: "#FF2D78", claves: "volumen altavoces auriculares microfono salida entrada" }
        ], [
            { id: "pantalla", titulo: "Pantalla", color: "#2E8BFF", claves: "resolucion brillo luz nocturna hz frecuencia escala monitor" },
            { id: "aspecto", titulo: "Aspecto", color: "#2A2A3A", claves: "modo oscuro claro tema iconos color" },
            { id: "fondo", titulo: "Fondo de pantalla", color: "#22B8E0", claves: "fondo imagen wallpaper dinamico" },
            { id: "dock", titulo: "Dock y barra", color: "#2A2A3A", claves: "dock barra lupa ocultar iconos orden" },
            { id: "ventanas", titulo: "Ventanas", color: "#5B6CFF", claves: "esquinas pantalla todas las ventanas escritorio colocar" },
            { id: "isla", titulo: "Isla", color: "#000000", claves: "isla musica avisos whatsapp calendario" }
        ], [
            { id: "auraxia", titulo: "Auraxia", color: "#8B5CFF", claves: "ia inteligencia artificial modelo ollama control asistente" },
            { id: "teclado", titulo: "Teclado y atajos", color: "#8E8EA0", claves: "atajos teclas distribucion idioma" },
            { id: "raton", titulo: "Ratón", color: "#8E8EA0", claves: "raton zurdo velocidad touchpad panel tactil" },
            { id: "movil", titulo: "Mi móvil", color: "#34C759", claves: "movil telefono android kde connect samsung" },
            { id: "impresoras", titulo: "Impresoras", color: "#8E8EA0", claves: "imprimir impresora escaner" }
        ], [
            { id: "energia", titulo: "Energía", color: "#34C759", claves: "energia bateria suspender apagar pantalla rendimiento ahorro" },
            { id: "privacidad", titulo: "Privacidad y seguridad", color: "#2E8BFF", claves: "permisos apps microfono camara grabar pantalla documentos bloqueo contraseña privacidad seguridad recientes" },
            { id: "usuarios", titulo: "Usuarios", color: "#2E8BFF", claves: "usuario cuenta contraseña foto" },
            { id: "hora", titulo: "Fecha y hora", color: "#8E8EA0", claves: "hora fecha zona horaria reloj" },
            { id: "actualizaciones", titulo: "Actualizaciones", color: "#8E8EA0", claves: "actualizar actualizacion aurora sistema apt flatpak" },
            { id: "general", titulo: "General", color: "#8E8EA0", claves: "acerca equipo informacion sistema version memoria disco grafica" }
        ]
    ]
    function info(id) {
        for (var g = 0; g < grupos.length; g++)
            for (var i = 0; i < grupos[g].length; i++)
                if (grupos[g][i].id === id) return grupos[g][i]
        return grupos[0][0]
    }
    function sinTildes(s) { return s.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "") }

    // --- navegación con historial (‹ ›)
    property string actual: ""
    property var atras: []
    property var adelante: []
    function ir(id, sinHistorial) {
        if (id === actual) return
        if (!sinHistorial && actual !== "") { atras = atras.concat([actual]); adelante = [] }
        actual = id
        aj.abrir(id)
    }
    function volver() { if (!atras.length) return; adelante = [actual].concat(adelante); var a = atras[atras.length - 1]; atras = atras.slice(0, -1); ir(a, true) }
    function avanzar() { if (!adelante.length) return; atras = atras.concat([actual]); var a = adelante[0]; adelante = adelante.slice(1); ir(a, true) }
    Component.onCompleted: { ir(paginaInicial || "wifi", true); aj.precargar("usuarios"); aj.precargar("general") }

    // ============================================================ barra lateral
    Rectangle {
        id: lateral
        width: 290; height: parent.height
        color: Estilo.oscuro ? "#1E1D34" : "#ECECF5"
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height
            color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0.08, 0.08, 0.16, 0.07) }

        // tapa de arriba: las formas vectoriales no siempre respetan el recorte al desplazar la lista
        Rectangle { z: 1; width: parent.width - 1; height: buscador.y + buscador.height + 12; color: lateral.color }
        Campo {
            id: buscador
            z: 2
            x: 14; y: 16; width: parent.width - 28
            icono: "buscar"; pista: "Buscar"
            onAceptar: if (resultados.count > 0) { ventana.ir(resultados.itemAt(0).idPag); texto = "" }
            Keys.onEscapePressed: texto = ""
        }
        Shortcut { sequences: [StandardKey.Find]; onActivated: buscador.entrada.forceActiveFocus() }

        Flickable {
            id: listaLat
            property real ySel: 0
            property real hSel: 0
            Timer { interval: 250; running: true; onTriggered: listaLat.asegurar(listaLat.ySel, listaLat.hSel) }
            function asegurar(y, h) {
                if (height <= 0 || h <= 0) return
                if (y < contentY) contentY = Math.max(0, y - 8)
                else if (y + h > contentY + height) contentY = Math.min(contentHeight - height, y + h - height + 8)
            }
            anchors.top: buscador.bottom; anchors.topMargin: 12
            anchors.bottom: parent.bottom; anchors.bottomMargin: 8
            width: parent.width
            contentHeight: colLat.implicitHeight + 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            Column {
                id: colLat
                x: 12; width: parent.width - 24
                spacing: 2

                // tarjeta de la cuenta
                Rectangle {
                    id: tarjetaYo
                    visible: buscador.texto === ""
                    width: parent.width; height: 62; radius: 10
                    color: ventana.actual === "usuarios" ? Qt.rgba(0.545, 0.36, 1, 0.16)
                         : (zonaYo.containsMouse ? Estilo.hover : "transparent")
                    readonly property var u: aj.datos.usuarios || {}
                    Row {
                        anchors.verticalCenter: parent.verticalCenter; x: 8; spacing: 12
                        Item {
                            width: 44; height: 44; anchors.verticalCenter: parent.verticalCenter
                            Forma { anchors.fill: parent; colores: ventana.degradadoAuraxia; posiciones: [0, 0.55, 1] }
                            Texto { anchors.centerIn: parent; text: tarjetaYo.u.iniciales || ""
                                color: "white"; font.family: "Sora"; font.weight: Font.DemiBold; font.pixelSize: 16
                                visible: !foto.visible }
                            Image { id: foto; anchors.fill: parent; visible: !!tarjetaYo.u.foto && status === Image.Ready
                                source: tarjetaYo.u.foto || ""; layer.enabled: false; fillMode: Image.PreserveAspectCrop }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Texto { text: tarjetaYo.u.nombre || ""; font.weight: Font.DemiBold; font.pixelSize: 14 }
                            Texto { text: "Cuenta y contraseña"; font.pixelSize: 12; color: Estilo.suave }
                        }
                    }
                    MouseArea { id: zonaYo; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: ventana.ir("usuarios") }
                }
                Item { width: 1; height: 8; visible: buscador.texto === "" }

                // grupos
                Repeater {
                    id: resultados
                    model: {
                        var q = ventana.sinTildes(buscador.texto.trim())
                        var out = []
                        for (var g = 0; g < ventana.grupos.length; g++) {
                            for (var i = 0; i < ventana.grupos[g].length; i++) {
                                var p = ventana.grupos[g][i]
                                if (q === "" || ventana.sinTildes(p.titulo + " " + p.claves).indexOf(q) >= 0)
                                    out.push({ p: p, hueco: q === "" && i === 0 && g > 0 })
                            }
                        }
                        return out
                    }
                    Column {
                        id: elem
                        required property var modelData
                        readonly property string idPag: modelData.p.id
                        width: colLat.width
                        Item { width: 1; height: elem.modelData.hueco ? 12 : 0 }
                        Rectangle {
                            width: parent.width; height: 36; radius: 8
                            readonly property bool sel: ventana.actual === elem.modelData.p.id
                            onSelChanged: if (sel) { listaLat.ySel = elem.y + y; listaLat.hSel = height; listaLat.asegurar(listaLat.ySel, height) }
                            Component.onCompleted: if (sel) { listaLat.ySel = Qt.binding(() => elem.y + y); listaLat.hSel = height }
                            color: sel ? "#8B5CFF" : (zonaIt.containsMouse ? Estilo.hover : "transparent")
                            Behavior on color { ColorAnimation { duration: Estilo.rapida } }
                            Row {
                                x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 11
                                IconoCuadro {
                                    anchors.verticalCenter: parent.verticalCenter
                                    nombre: elem.modelData.p.id; lado: 24
                                    // los iconos negros se aclaran un poco en modo oscuro para que se vean
                                    color: Estilo.oscuro && (elem.modelData.p.color === "#2A2A3A" || elem.modelData.p.color === "#000000")
                                           ? "#3D3C58" : elem.modelData.p.color
                                    colores: elem.modelData.p.id === "auraxia" ? ventana.degradadoAuraxia : []
                                }
                                Texto { anchors.verticalCenter: parent.verticalCenter; text: elem.modelData.p.titulo
                                    color: parent.parent.sel ? "white" : Estilo.texto }
                            }
                            MouseArea { id: zonaIt; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: ventana.ir(elem.modelData.p.id) }
                        }
                    }
                }
                Texto { visible: resultados.count === 0; x: 8; height: 40; text: "No hay ajustes con ese nombre"; color: Estilo.suave }

                Item { width: 1; height: 12 }
                Rectangle {
                    width: parent.width; height: 36; radius: 8
                    color: zonaMas.containsMouse ? Estilo.hover : "transparent"
                    Row {
                        x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 11
                        IconoCuadro { anchors.verticalCenter: parent.verticalCenter; nombre: "mas"; lado: 24; color: "#6E6E80" }
                        Texto { anchors.verticalCenter: parent.verticalCenter; text: "Más opciones del sistema"; opacity: 0.8 }
                    }
                    MouseArea { id: zonaMas; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: aj.hacer("systemsettings", []) }
                }
            }
        }
    }

    // ============================================================ contenido
    Item {
        id: contenido
        anchors.left: lateral.right; anchors.right: parent.right
        height: parent.height

        // Barra de arriba flotante: una pastilla de cristal; la página pasa por debajo desenfocada
        Item {
            id: cabecera
            z: 1
            width: parent.width; height: 64
            readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software
            Item {
                id: pastillaCab
                x: Math.round((parent.width - width) / 2)   // centrada, como en la maqueta
                y: 11; height: 42
                width: filaCab.implicitWidth + 14
                // lo que hay debajo (la página), desenfocado y recortado con la forma de la pastilla
                RectangularShadow {   // sombra suave para que flote
                    anchors.fill: parent; radius: height / 2; visible: !cabecera.sinGrafica
                    blur: 16; offset.y: 4; spread: -2
                    color: Qt.rgba(0.1, 0.05, 0.3, Estilo.oscuro ? 0.55 : 0.16)
                }
                Rectangle { id: formaCab; anchors.fill: parent; radius: height / 2; visible: false; layer.enabled: true }
                // fondo macizo de la ventana debajo del desenfoque (la página no tiene fondo propio)
                Rectangle { anchors.fill: parent; radius: height / 2; color: ventana.color }
                MultiEffect {
                    anchors.fill: parent; visible: !cabecera.sinGrafica
                    source: ShaderEffectSource {
                        sourceItem: cargador
                        sourceRect: Qt.rect(pastillaCab.x, pastillaCab.y, pastillaCab.width, pastillaCab.height)
                    }
                    autoPaddingEnabled: false
                    blurEnabled: true; blur: 1; blurMax: 32; saturation: 0.3
                    maskEnabled: true; maskSource: formaCab; maskThresholdMin: 0.5; maskSpreadAtMin: 0.5
                }
                Rectangle {
                    anchors.fill: parent; radius: height / 2
                    color: cabecera.sinGrafica ? ventana.color
                         : (Estilo.oscuro ? Qt.rgba(0.16, 0.15, 0.28, 0.72) : Qt.rgba(0.99, 0.99, 1, 0.74))
                    border.width: 1; border.color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0.08, 0.08, 0.2, 0.08)
                }
                Rectangle {   // brillo de arriba
                    x: parent.height * 0.4; width: parent.width - 2 * x; y: 1; height: 1
                    color: Qt.rgba(1, 1, 1, Estilo.oscuro ? 0.18 : 0.9)
                }
                Row {
                    id: filaCab
                    x: 8; anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Repeater {
                        model: [{ n: "izquierda", ok: ventana.atras.length > 0 }, { n: "derecha", ok: ventana.adelante.length > 0 }]
                        Rectangle {
                            required property var modelData
                            required property int index
                            // «adelante» solo aparece cuando hay a dónde ir (como en la maqueta: solo «atrás»)
                            visible: index === 0 || modelData.ok
                            width: 30; height: 30; radius: 15; anchors.verticalCenter: parent.verticalCenter
                            color: zonaN.containsMouse && modelData.ok ? Estilo.hover : "transparent"
                            Icono { anchors.centerIn: parent; nombre: modelData.n; lado: 16; color: Estilo.texto
                                opacity: modelData.ok ? 0.75 : 0.25 }
                            MouseArea { id: zonaN; anchors.fill: parent; hoverEnabled: true
                                onClicked: index === 0 ? ventana.volver() : ventana.avanzar() }
                        }
                    }
                    Item { width: 6; height: 1 }
                    Texto {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ventana.info(ventana.actual).titulo
                        font.family: "Sora"; font.weight: Font.DemiBold; font.pixelSize: 17
                    }
                    Item { width: 14; height: 1 }
                    // buscador dentro de la pastilla: escribe en el mismo buscador de la barra lateral
                    Campo {
                        id: buscaCab
                        anchors.verticalCenter: parent.verticalCenter
                        width: 196; height: 30; radius: 15
                        color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.55, 0.36, 1, 0.08)
                        icono: "buscar"; pista: "Buscar ajuste"
                        onTextoChanged: if (buscador.texto !== texto) buscador.texto = texto
                        onAceptar: if (resultados.count > 0) { ventana.ir(resultados.itemAt(0).idPag); texto = "" }
                        Keys.onEscapePressed: texto = ""
                        Connections { target: buscador; function onTextoChanged() { if (buscaCab.texto !== buscador.texto) buscaCab.texto = buscador.texto } }
                    }
                    Item { width: 0; height: 1 }
                }
            }
        }

        Loader {
            id: cargador
            objectName: "cargador"
            anchors.top: parent.top; anchors.bottom: parent.bottom
            width: parent.width
            source: ventana.actual ? "paginas/" + ventana.actual + ".qml" : ""
            onStatusChanged: if (status === Loader.Error) console.log("Ajustes: no se pudo abrir la página", ventana.actual)
        }

        // aviso de error abajo
        Rectangle {
            id: aviso
            property string texto
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - (visible ? 70 : 0)
            visible: opacity > 0
            opacity: 0
            width: Math.min(parent.width - 60, avisoT.implicitWidth + 40); height: 40; radius: 20
            color: Estilo.oscuro ? "#3A2B3A" : "#2A2A3A"
            Texto { id: avisoT; anchors.centerIn: parent; text: aviso.texto; color: "white"; font.pixelSize: 13 }
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Timer { id: quitarAviso; interval: 5000; onTriggered: aviso.opacity = 0 }
        }
        Connections {
            target: aj
            function onAviso(t) { aviso.texto = t; aviso.opacity = 1; quitarAviso.restart() }
            function onPideClave(red) { claveWifi.red = red; claveWifi.abrir() }
        }
    }

    // ============================================================ contraseña del Wi-Fi
    Rectangle {
        id: claveWifi
        property string red
        function abrir() { campoClave.texto = ""; visible = true; campoClave.entrada.forceActiveFocus() }
        visible: false
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.35)
        MouseArea { anchors.fill: parent }
        Rectangle {
            anchors.centerIn: parent
            width: 400; height: colClave.implicitHeight + 48; radius: 24
            color: Estilo.oscuro ? "#24233D" : "#FFFFFF"
            border.color: Estilo.borde
            Column {
                id: colClave
                x: 24; y: 24; width: parent.width - 48; spacing: 14
                IconoCuadro { anchors.horizontalCenter: parent.horizontalCenter; nombre: "wifi"; lado: 44 }
                Texto { width: parent.width; horizontalAlignment: Text.AlignHCenter
                    text: "Contraseña de «" + claveWifi.red + "»"; font.weight: Font.DemiBold; font.pixelSize: 15 }
                Campo { id: campoClave; width: parent.width; clave: true; pista: "Contraseña"
                    onAceptar: { aj.conectarWifi(claveWifi.red, texto); claveWifi.visible = false } }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                    Boton { texto: "Cancelar"; onPulsado: claveWifi.visible = false }
                    Boton { texto: "Conectar"; principal: true
                        onPulsado: { aj.conectarWifi(claveWifi.red, campoClave.texto); claveWifi.visible = false } }
                }
            }
        }
    }
}
