import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window
import Aurora as A

// Aplicaciones y Buscador de Aurora (como el Launchpad y el Spotlight del Mac, con estilo Aurora)
//  - modo «apps»   (tecla Super): pantalla completa con todas las apps por categorías
//  - modo «buscar» (Super+Espacio): barra de búsqueda con 4 pestañas:
//        1 Aplicaciones · 2 Archivos · 3 Acciones · 4 Portapapeles   (Ctrl+1..4)
Item {
    id: raiz
    property var ventana
    objectName: "raiz"
    property bool abierto: false
    property bool aLaVista: false           // = abierto, desde que la ventana ya se está pintando
    // sin gráfica (máquina virtual sin aceleración 3D) Qt no puede hacer desenfoques ni máscaras:
    // entonces se usa una versión sencilla que se ve bien igual
    readonly property bool sinGrafica: GraphicsInfo.api === GraphicsInfo.Software
    property string modo: "apps"

    // ---------------------------------------------------------------- utilidades comunes
    function sinAcentos(t) { return (t || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "") }
    function filtrarApps(lista, texto) {
        var f = sinAcentos(texto).trim()
        if (!f) return lista
        var palabras = f.split(/\s+/)
        var r = lista.filter(function (a) {
            for (var i = 0; i < palabras.length; i++) if (a.buscar.indexOf(palabras[i]) < 0) return false
            return true
        })
        function nota(a) {
            if (a.n.indexOf(palabras[0]) === 0) return 0
            if (a.n.indexOf(" " + palabras[0]) >= 0) return 1
            if (a.n.indexOf(palabras[0]) >= 0) return 2
            return 3
        }
        r.sort(function (a, b) { return nota(a) - nota(b) || (a.n < b.n ? -1 : 1) })
        return r
    }
    function icono(nombre) { return "image://icono/" + encodeURIComponent(nombre || "application-x-executable") }
    function haceCuanto(t) {
        if (!t) return ""
        var s = Math.max(0, Date.now() / 1000 - t)
        if (s < 60) return "ahora"
        if (s < 3600) return "hace " + Math.floor(s / 60) + " min"
        return "hace " + Math.floor(s / 3600) + " h"
    }

    // curvas de animación de Aurora (las mismas en todo el sistema)
    // misma familia de movimientos que el dock y la isla: rápidos, suaves y casi sin rebote
    component Suave: NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    component Muelle: NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 0.6 }

    function abrir(m, pestana) {
        modo = m
        if (m === "apps") vistaApps.preparar()
        else buscador.preparar(pestana)
        ocultar.stop()
        if (ventana.pantallaCompleta) ventana.showFullScreen(); else ventana.visible = true
        ventana.requestActivate()
        lanzador.marcarVisible(true)
        abierto = true
        primera.fotogramas = 0
        primera.enabled = true
        porSiAcaso.restart()
        if (m === "apps") vistaApps.enfocar(); else buscador.enfocar()
    }
    function cerrar() {
        if (!abierto) return
        abierto = false
        primera.enabled = false; porSiAcaso.stop()
        aLaVista = false
        lanzador.marcarVisible(false)
        if (modo === "apps") vistaApps.vuelven()
        ocultar.restart()
    }
    // El movimiento empieza cuando la pantalla ya ha enseñado la ventana: si empezara antes, se perdería
    // el principio (que es justo cuando los iconos salen del dock).
    function mostrar() {
        if (!abierto || aLaVista) return
        primera.enabled = false; porSiAcaso.stop()
        if (modo === "apps") {
            vistaApps.origen = lanzador.origenApps(Screen.virtualX, Screen.virtualY, Screen.width, Screen.height)
            vistaApps.salen()
        }
        aLaVista = true
    }
    Connections {
        id: primera
        property int fotogramas: 0
        target: raiz.ventana
        enabled: false
        function onFrameSwapped() { if (++fotogramas >= 2) raiz.mostrar(); else raiz.ventana.update() }
    }
    Timer { id: porSiAcaso; interval: 400; onTriggered: raiz.mostrar() }
    Timer { id: ocultar; interval: lanzador.animado ? 300 : 20; onTriggered: if (!raiz.abierto) ventana.visible = false }
    Connections {
        target: lanzador
        function onAbrir(m, pestana) { raiz.abrir(m, pestana) }
        function onCerrar() { raiz.cerrar() }
        function onEscribir(t) { buscador.escribir(t) }
    }

    // icono de trazo fino (dibujado: siempre nítido y del color que toque)
    component Trazo: Shape {
        property string que
        property color tinta: "white"
        property real lado: 18
        property real grosor: 1.8
        width: lado; height: lado
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: tinta; fillColor: "transparent"; strokeWidth: grosor
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            scale: Qt.size(lado / 24, lado / 24)
            PathSvg { path: ({
                "lupa": "M10.5 4 A6.5 6.5 0 1 1 10.49 4 Z M15.3 15.3 L20 20",
                "apps": "M4 4 H10 V10 H4 Z M14 4 H20 V10 H14 Z M4 14 H10 V20 H4 Z M14 14 H20 V20 H14 Z",
                "archivo": "M6 3 H14 L19 8 V21 H6 Z M14 3 V8 H19 M9 13 H16 M9 17 H14",
                "rayo": "M13 2.5 L5 13.5 H11.5 L10.5 21.5 L18.5 10.5 H12 Z",
                "clip": "M9 4.5 H15 V7 H9 Z M7 5.5 H5.5 V21 H18.5 V5.5 H17 M8.5 12 H15.5 M8.5 16 H13.5",
                "cerrar": "M6 6 L18 18 M18 6 L6 18",
                "flecha": "M5 12 H19 M13 6 L19 12 L13 18",
                "papelera": "M5 7 H19 M9.5 7 V4.5 H14.5 V7 M7 7 L8 20 H16 L17 7"
            })[que] || "" }
        }
    }

    // ================================================================ APLICACIONES (Super)
    Item {
        id: vistaApps
        anchors.fill: parent
        visible: raiz.modo === "apps"
        property string filtro: ""
        property string cat: "Todas"
        property int seleccion: -1
        property bool teclado: false
        property point origen: Qt.point(raiz.width / 2, raiz.height - 41)     // su botón del dock
        signal salen()       // los iconos salen de su botón del dock
        signal vuelven()     // y vuelven a él al cerrar

        readonly property int lado: Math.round(Math.max(64, Math.min(92, raiz.height * 0.06)))
        readonly property int columnas: Math.max(5, Math.min(9, Math.floor(raiz.width * 0.78 / (lado * 1.9))))
        readonly property int celdaAncho: Math.round(lado * 1.9)
        readonly property int celdaAlto: lado + 50

        // Secciones que se ven: con búsqueda, una lista; si no, «Frecuentes» y todas (o una categoría)
        readonly property var secciones: {
            if (filtro.trim().length)
                return [{ titulo: "", apps: raiz.filtrarApps(lanzador.apps, filtro) }]
            var s = []
            if (cat === "Todas") {
                // «Todas»: una fila de frecuentes y debajo todas las apps por orden alfabético, en una
                // cuadrícula llena (filas completas, sin huecos). Las categorías se ven con los filtros.
                s.push({ titulo: "Frecuentes", apps: lanzador.frecuentes.slice(0, columnas) })
                s.push({ titulo: "Todas las apps", apps: lanzador.apps })
            } else {
                s.push({ titulo: cat, apps: lanzador.apps.filter(function (a) { return a.cat === vistaApps.cat }) })
            }
            return s
        }
        // todas seguidas (para moverse con el teclado)
        readonly property var plana: {
            var p = []
            for (var i = 0; i < secciones.length; i++) p = p.concat(secciones[i].apps)
            return p
        }
        onFiltroChanged: { seleccion = filtro.length ? 0 : -1; lista.contentY = 0 }
        onCatChanged: { gotaChips.listo = raiz.aLaVista; seleccion = -1; teclado = false; lista.contentY = 0 }

        function preparar() {
            filtro = ""; buscadorApps.text = ""; cat = "Todas"; seleccion = -1; teclado = false
            lista.contentY = 0
            gotaChips.listo = false          // la gota de «Todas» ya está en su sitio al abrir
        }
        onVuelven: gotaChips.listo = false
        function enfocar() { buscadorApps.forceActiveFocus() }
        function lanzar(app) {
            if (!app) return
            lanzador.lanzar(app.archivo, app.id)
            raiz.cerrar()
        }
        function mover(d) {
            if (!plana.length) return
            teclado = true
            seleccion = Math.max(0, Math.min(plana.length - 1, (seleccion < 0 ? 0 : seleccion + d)))
        }
        function siguienteCat(d) {
            var cs = ["Todas"].concat(lanzador.categorias)
            var i = cs.indexOf(cat)
            cat = cs[(i + d + cs.length) % cs.length]
        }

        // fondo: el de Aurora desenfocado (no se ve nada de lo que hay detrás)
        Item {
            anchors.fill: parent
            opacity: raiz.aLaVista ? 1 : 0
            Behavior on opacity { enabled: lanzador.animado; Suave { duration: raiz.aLaVista ? 240 : 220 } }
            Rectangle { anchors.fill: parent; color: "#0b0d1a" }
            // el fondo de pantalla ya desenfocado que comparte todo Aurora (lo prepara aurora-fondo)
            Image {
                id: fondo
                anchors.fill: parent
                source: lanzador.fondoCristal || lanzador.fondo
                fillMode: Image.PreserveAspectCrop
                cache: false; retainWhileLoading: true
                sourceSize.width: 960
                visible: raiz.sinGrafica || lanzador.fondoCristal !== ""
            }
            MultiEffect {                      // con el fondo clásico no hay imagen preparada: se desenfoca aquí
                visible: !fondo.visible
                anchors.fill: fondo; anchors.margins: -80; source: fondo
                blurEnabled: visible; blur: 1.0; blurMax: 64; saturation: 0.25
            }
            Rectangle { anchors.fill: parent; color: "#0b0d1a"; opacity: (lanzador.oscuro ? 0.45 : 0.30) + (raiz.sinGrafica && !lanzador.fondoCristal ? 0.25 : 0) }
            MouseArea { anchors.fill: parent; onClicked: raiz.cerrar() }
        }

        Item {
            id: contenidoApps
            anchors.fill: parent
            opacity: raiz.aLaVista ? 1 : 0
            Behavior on opacity { enabled: lanzador.animado; Suave { duration: raiz.aLaVista ? 140 : 240; easing.type: raiz.aLaVista ? Easing.OutQuad : Easing.InQuad } }

            // ---- buscador
            Rectangle {
                id: cajaApps
                width: 380; height: 40; radius: 20
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(raiz.height * 0.05)
                transform: Translate { id: subeCaja }
                color: Qt.rgba(1, 1, 1, buscadorApps.activeFocus ? 0.20 : 0.14)
                border.color: Qt.rgba(1, 1, 1, 0.25)
                Behavior on color { ColorAnimation { duration: 150 } }
                Trazo {
                    id: lupaApps; que: "lupa"; lado: 17; grosor: 2; tinta: Qt.rgba(1, 1, 1, 0.85)
                    anchors.verticalCenter: parent.verticalCenter
                    x: buscadorApps.text.length || buscadorApps.activeFocus ? 14 : parent.width / 2 - 40
                    Behavior on x { Suave { duration: 200 } }
                }
                Text {
                    text: "Buscar apps"
                    visible: !buscadorApps.text.length
                    anchors.left: lupaApps.right; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                    color: Qt.rgba(1, 1, 1, 0.62); font.family: "Inter"; font.pixelSize: 15
                }
                TextInput {
                    id: buscadorApps
                    anchors.left: lupaApps.right; anchors.leftMargin: 8
                    anchors.right: parent.right; anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    color: "white"; selectionColor: "#8B5CFF"
                    font.family: "Inter"; font.pixelSize: 15
                    clip: true
                    onTextChanged: vistaApps.filtro = text
                    Keys.onEscapePressed: { if (text.length) text = ""; else raiz.cerrar() }
                    Keys.onReturnPressed: vistaApps.lanzar(vistaApps.plana[Math.max(0, vistaApps.seleccion)])
                    Keys.onEnterPressed: vistaApps.lanzar(vistaApps.plana[Math.max(0, vistaApps.seleccion)])
                    Keys.onRightPressed: (e) => { if (cursorPosition < text.length) { e.accepted = false; return } vistaApps.mover(1) }
                    Keys.onLeftPressed: (e) => { if (text.length && cursorPosition > 0) { e.accepted = false; return } vistaApps.mover(-1) }
                    Keys.onDownPressed: vistaApps.mover(vistaApps.seleccion < 0 ? 0 : vistaApps.columnas)
                    Keys.onUpPressed: vistaApps.mover(-vistaApps.columnas)
                    Keys.onTabPressed: vistaApps.siguienteCat(1)
                    Keys.onBacktabPressed: vistaApps.siguienteCat(-1)
                }
            }

            // la caja, los filtros y los botones suben 16 px a su sitio
            SpringAnimation { id: sube; target: subeCaja; property: "y"; from: 16; to: 0; spring: 3.6; damping: 0.41; epsilon: 0.05 }
            NumberAnimation { id: baja; target: subeCaja; property: "y"; to: 16; duration: 220; easing.type: Easing.InQuad }
            Connections {
                target: vistaApps
                enabled: lanzador.animado
                function onSalen() { baja.stop(); sube.restart() }
                function onVuelven() { sube.stop(); baja.restart() }
            }

            // ---- categorías (como los filtros de Aplicaciones del Mac)
            // la elegida la marca una gota de cristal que viaja entre ellas
            A.GotaSelector {
                id: gotaChips
                readonly property Item meta: repChips.count, repChips.itemAt(Math.max(0, ["Todas"].concat(lanzador.categorias).indexOf(vistaApps.cat)))
                y: chips.y; alto: 32
                ox: chips.x + (meta ? meta.x : 0); ow: meta ? meta.width : 0
                opacity: chips.opacity
                transform: Translate { y: subeCaja.y }
            }
            Row {
                id: chips
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: cajaApps.bottom; anchors.topMargin: 18
                spacing: 8
                transform: Translate { y: subeCaja.y }
                opacity: vistaApps.filtro.length ? 0.35 : 1
                Behavior on opacity { Suave {} }
                Repeater {
                    id: repChips
                    model: ["Todas"].concat(lanzador.categorias)
                    delegate: Rectangle {
                        id: chip
                        required property string modelData
                        readonly property bool activo: vistaApps.cat === modelData && gotaChips.vidrio < 0.4
                        height: 32; radius: 16
                        width: etChip.implicitWidth + 30
                        color: activo ? "transparent" : (zonaChip.containsMouse ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(1, 1, 1, 0.11))
                        border.color: Qt.rgba(1, 1, 1, activo ? 0 : 0.18)
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Text {
                            id: etChip; anchors.centerIn: parent; text: chip.modelData
                            color: chip.activo ? "#14142a" : "white"
                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                            Behavior on color { ColorAnimation { duration: 160 } }
                        }
                        MouseArea {
                            id: zonaChip; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { buscadorApps.text = ""; vistaApps.cat = chip.modelData; buscadorApps.forceActiveFocus() }
                        }
                    }
                }
            }

            // ---- apps (desplazamiento vertical, por secciones)
            Flickable {
                id: lista
                anchors.top: chips.bottom; anchors.topMargin: 26
                anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(raiz.height * 0.08)
                anchors.horizontalCenter: parent.horizontalCenter
                width: vistaApps.celdaAncho * vistaApps.columnas
                contentHeight: columnaSecciones.height + 20
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 2600
                maximumFlickVelocity: 5000
                Behavior on contentY { enabled: !lista.moving; Suave { duration: 260 } }
                // los bordes de arriba y abajo se difuminan en vez de cortar las apps de golpe
                layer.enabled: !raiz.sinGrafica
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: mascaraLista
                    maskThresholdMin: 0.0; maskSpreadAtMin: 1.0
                }

                // al cambiar de categoría, el contenido aparece con un fundido corto
                Column {
                    id: columnaSecciones
                    width: parent.width
                    spacing: 18
                    Repeater {
                        model: vistaApps.secciones
                        delegate: Column {
                            id: seccion
                            required property var modelData
                            required property int index
                            // posición de la primera app de esta sección en la lista «plana»
                            readonly property int base: {
                                var b = 0
                                for (var i = 0; i < index; i++) b += vistaApps.secciones[i].apps.length
                                return b
                            }
                            width: parent.width
                            spacing: 6
                            visible: modelData.apps.length > 0
                            Text {
                                visible: seccion.modelData.titulo !== ""
                                leftPadding: 18
                                text: seccion.modelData.titulo
                                color: Qt.rgba(1, 1, 1, 0.78)
                                font.family: "Inter"; font.pixelSize: 15; font.weight: Font.DemiBold
                            }
                            Grid {
                                columns: vistaApps.columnas
                                Repeater {
                                    model: seccion.modelData.apps
                                    delegate: Item {
                                        id: celda
                                        required property var modelData
                                        required property int index
                                        readonly property bool elegida: vistaApps.seleccion === seccion.base + index
                                                                        && (vistaApps.teclado || vistaApps.filtro.length > 0)
                                        width: vistaApps.celdaAncho; height: vistaApps.celdaAlto

                                        // --- sale del botón de Aplicaciones del dock y vuelve a él.
                                        // Las de abajo (más cerca del dock) salen antes: van llegando una tras otra.
                                        property real sale: 1            // 0 = en el dock, 1 = en su sitio
                                        property real lejosX: 0
                                        property real lejosY: 0
                                        opacity: Math.min(1, Math.max(0, sale * 1.8))
                                        transform: [
                                            Scale {
                                                origin.x: celda.width / 2; origin.y: vistaApps.lado / 2 + 8
                                                xScale: 0.5 + 0.5 * celda.sale; yScale: xScale
                                            },
                                            Translate { x: celda.lejosX * 0.38 * (1 - celda.sale); y: celda.lejosY * 0.38 * (1 - celda.sale) }
                                        ]
                                        function medir() {               // dónde queda y cuánto espera (-1: no se ve)
                                            var p = celda.parent.mapToItem(lista, celda.x + width / 2, celda.y + vistaApps.lado / 2 + 8)
                                            if (!seccion.visible || p.y < -height || p.y > lista.height + height) return -1
                                            lejosX = vistaApps.origen.x - lista.x - p.x
                                            lejosY = vistaApps.origen.y - lista.y - p.y
                                            var f = Math.floor(Math.max(0, lista.height - p.y) / height), c = index % vistaApps.columnas
                                            return Math.min(5, f) * 22 + c * 8
                                        }
                                        Connections {
                                            target: vistaApps
                                            enabled: lanzador.animado
                                            function onSalen() {
                                                vuelve.stop(); sale1.stop()
                                                var e = celda.medir()
                                                if (e < 0) { celda.sale = 1; return }
                                                celda.sale = 0
                                                pausaS.duration = e
                                                sale1.restart()
                                            }
                                            function onVuelven() {
                                                sale1.stop()
                                                var e = celda.medir()
                                                if (e < 0) return
                                                pausaV.duration = Math.max(0, 60 - e * 0.35)
                                                vuelve.restart()
                                            }
                                        }
                                        SequentialAnimation {
                                            id: sale1
                                            PauseAnimation { id: pausaS }
                                            SpringAnimation { target: celda; property: "sale"; to: 1; spring: 2.6; damping: 0.34; epsilon: 0.002 }
                                        }
                                        SequentialAnimation {
                                            id: vuelve
                                            PauseAnimation { id: pausaV }
                                            NumberAnimation { target: celda; property: "sale"; to: 0; duration: 210; easing.type: Easing.InQuad }
                                        }
                                        onElegidaChanged: if (elegida) {
                                            var p = celda.mapToItem(columnaSecciones, 0, 0)
                                            if (p.y < lista.contentY) lista.contentY = Math.max(0, p.y - 40)
                                            else if (p.y + height > lista.contentY + lista.height)
                                                lista.contentY = p.y + height - lista.height + 20
                                        }
                                        Rectangle {
                                            anchors.centerIn: iconoApp
                                            width: vistaApps.lado + 22; height: width; radius: width * 0.28
                                            color: Qt.rgba(1, 1, 1, 0.16)
                                            border.color: Qt.rgba(1, 1, 1, 0.22)
                                            opacity: celda.elegida ? 1 : 0
                                            Behavior on opacity { Suave { duration: 140 } }
                                        }
                                        Image {
                                            id: iconoApp
                                            width: vistaApps.lado; height: vistaApps.lado
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 8
                                            source: raiz.icono(celda.modelData.icono)
                                            sourceSize: Qt.size(vistaApps.lado * 2, vistaApps.lado * 2); mipmap: true
                                            smooth: true; asynchronous: true
                                            scale: zonaCelda.pressed ? 0.88 : (zonaCelda.containsMouse ? 1.07 : 1)
                                            Behavior on scale { Muelle { duration: 260 } }
                                        }
                                        Text {
                                            anchors.top: iconoApp.bottom; anchors.topMargin: 8
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: parent.width - 14
                                            horizontalAlignment: Text.AlignHCenter
                                            text: celda.modelData.nombre
                                            elide: Text.ElideRight
                                            color: "white"
                                            font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
                                            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.30)
                                        }
                                        MouseArea {
                                            id: zonaCelda
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: vistaApps.lanzar(celda.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Item {
                id: mascaraLista
                width: lista.width; height: lista.height
                visible: false; layer.enabled: true
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: lista.contentY > 4 ? "transparent" : "white" }
                        GradientStop { position: 0.05; color: "white" }
                        GradientStop { position: 0.92; color: "white" }
                        GradientStop { position: 1.0; color: lista.contentY + lista.height < lista.contentHeight - 4 ? "transparent" : "white" }
                    }
                }
            }
            // barrita de desplazamiento fina (solo si hay más apps de las que caben)
            Rectangle {
                visible: lista.contentHeight > lista.height
                anchors.left: lista.right; anchors.leftMargin: 8
                y: lista.y + lista.visibleArea.yPosition * lista.height
                width: 4; radius: 2
                height: Math.max(30, lista.visibleArea.heightRatio * lista.height)
                color: Qt.rgba(1, 1, 1, lista.moving ? 0.5 : 0.22)
                Behavior on color { ColorAnimation { duration: 200 } }
            }

            Text {
                anchors.centerIn: lista
                visible: vistaApps.plana.length === 0
                text: "No hay ninguna app que se llame así.\nPulsa Super+Espacio para buscar también en archivos."
                horizontalAlignment: Text.AlignHCenter
                color: Qt.rgba(1, 1, 1, 0.7); font.family: "Inter"; font.pixelSize: 16
            }

            // ---- apagar, reiniciar, suspender, bloquear y cerrar sesión (abajo a la derecha)
            Row {
                anchors.right: parent.right; anchors.rightMargin: Math.round(raiz.width * 0.03)
                anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(raiz.height * 0.035)
                spacing: 12
                transform: Translate { y: subeCaja.y }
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
                            Behavior on scale { Suave { duration: 120 } }
                            Image {
                                anchors.centerIn: parent; width: 22; height: 22
                                source: raiz.icono(bot.modelData[1]); sourceSize: Qt.size(44, 44); mipmap: true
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
                            id: zonaE; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { lanzador.ejecutar(bot.modelData[2]); raiz.cerrar() }
                        }
                    }
                }
            }
            Text {
                anchors.left: parent.left; anchors.leftMargin: Math.round(raiz.width * 0.03)
                anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(raiz.height * 0.035) + 24
                text: "Tab: siguiente categoría  ·  Super+Espacio: buscar en todo"
                color: Qt.rgba(1, 1, 1, 0.45); font.family: "Inter"; font.pixelSize: 12
            }
        }
    }

    // ================================================================ BUSCADOR (Super+Espacio)
    Item {
        id: buscador
        anchors.fill: parent
        visible: raiz.modo === "buscar"

        // colores según el modo claro / oscuro
        readonly property bool o: lanzador.oscuro
        readonly property color cPanel: o ? Qt.rgba(0.11, 0.11, 0.16, 0.93) : Qt.rgba(0.975, 0.975, 0.99, 0.94)
        readonly property color cBorde: o ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)
        readonly property color cTexto: o ? "#F2F2FA" : "#17172A"
        readonly property color cSuave: o ? "#9C9CB8" : "#6A6A82"
        readonly property color cAcento: o ? "#A58BFF" : "#7B4DFF"
        readonly property color cSel: o ? Qt.rgba(0.65, 0.55, 1, 0.20) : Qt.rgba(0.48, 0.30, 1, 0.13)
        readonly property color cRaya: o ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07)

        property int pestana: 0          // 0 todo · 1 apps · 2 archivos · 3 acciones · 4 portapapeles
        property string texto: ""
        property int seleccion: 0
        property string catApps: "Todas"
        property string tipoArchivos: "todo"
        property real ratonX: -1          // última posición real del ratón (para no confundir movimientos)
        property real ratonY: -1
        readonly property var nombresPestana: ["", "Aplicaciones", "Archivos", "Acciones", "Portapapeles"]

        function preparar(p) {
            entrada.text = ""; texto = ""; catApps = "Todas"; tipoArchivos = "todo"; ratonX = -1; ratonY = -1
            pestana = p || 0
            seleccion = 0
            lanzador.buscarArchivos("")
        }
        function enfocar() { entrada.forceActiveFocus() }
        // lo que se escribe en el escritorio sin nada seleccionado llega aquí
        function escribir(t) { entrada.text = t; entrada.cursorPosition = t.length; entrada.forceActiveFocus() }
        function ponerPestana(p) {
            pestana = (pestana === p && p !== 0) ? 0 : p
            seleccion = 0
            if (pestana === 2 || pestana === 0) lanzador.buscarArchivos(texto)
            entrada.forceActiveFocus()
        }
        onTextoChanged: { seleccion = 0; esperaArchivos.restart() }
        Timer { id: esperaArchivos; interval: 220; onTriggered: if (buscador.pestana === 0 || buscador.pestana === 2) lanzador.buscarArchivos(buscador.texto) }

        // acción elegida con su atajo de letras («co hola» -> correo con «hola»)
        function accionPorAtajo(t) {
            var partes = t.trim().split(/\s+/)
            var at = sinAcentos(partes[0])
            var ac = lanzador.acciones
            for (var i = 0; i < ac.length; i++)
                if (ac[i].atajo === at) return { accion: ac[i], resto: t.trim().slice(partes[0].length).trim() }
            return null
        }

        // ---- filas de resultados (las secciones con título no se pueden elegir)
        readonly property var filas: {
            var t = texto.trim(), f = [], i, n
            var ap = lanzador.apps, ac = lanzador.acciones, ar = lanzador.archivos, cl = lanzador.portapapeles
            function titulo(s) { f.push({ clase: "titulo", titulo: s }) }
            function app(a) { f.push({ clase: "app", titulo: a.nombre, sub: a.cat, icono: a.icono, dato: a }) }
            function accion(a, resto) {
                f.push({ clase: "accion", titulo: a.nombre + (resto ? ":  " + resto : ""), sub: a.texto && !resto ? "Escribe «" + a.atajo + " …» y pulsa Enter" : "",
                         icono: a.icono, insignia: a.atajo, dato: a, resto: resto || "" })
            }
            function archivo(a) { f.push({ clase: "archivo", titulo: a.nombre, sub: a.carpeta, icono: a.icono, dato: a }) }
            if (pestana === 0) {
                if (!t) return f
                var porAtajo = accionPorAtajo(t)
                if (porAtajo && porAtajo.resto) accion(porAtajo.accion, porAtajo.resto)
                var calc = lanzador.calcular(t)
                if (calc) f.push({ clase: "calc", titulo: "= " + calc, sub: "Enter para copiar el resultado", icono: "accessories-calculator", dato: calc })
                var aps = filtrarApps(ap, t).slice(0, 6)
                if (aps.length) { titulo("Aplicaciones"); for (i = 0; i < aps.length; i++) app(aps[i]) }
                var acs = ac.filter(function (a) { return sinAcentos(a.nombre).indexOf(sinAcentos(t)) >= 0 }).slice(0, 3)
                if (acs.length) { titulo("Acciones"); for (i = 0; i < acs.length; i++) accion(acs[i], "") }
                if (ar.length) { titulo("Archivos"); for (i = 0; i < Math.min(5, ar.length); i++) archivo(ar[i]) }
                titulo("Auraxia")
                f.push({ clase: "auraxia", titulo: "Preguntar a Auraxia: «" + t + "»", sub: "Tu IA, en el PC o en la nube", icono: "aurora-auraxia", dato: t })
                f.push({ clase: "web", titulo: "Buscar en Google: «" + t + "»", sub: "", icono: "internet-web-browser", dato: t })
            } else if (pestana === 2) {
                var lista = ar.filter(function (a) {
                    if (tipoArchivos === "todo") return true
                    if (tipoArchivos === "media") return a.tipo === "media"
                    return a.tipo === tipoArchivos
                })
                if (!t && lista.length) titulo("Recientes")
                for (i = 0; i < lista.length; i++) archivo(lista[i])
            } else if (pestana === 3) {
                var pa = t ? accionPorAtajo(t) : null
                if (pa) accion(pa.accion, pa.resto)
                for (i = 0; i < ac.length; i++) {
                    if (pa && ac[i] === pa.accion) continue
                    if (!t || sinAcentos(ac[i].nombre).indexOf(sinAcentos(t)) >= 0 || ac[i].atajo.indexOf(sinAcentos(t)) === 0)
                        accion(ac[i], "")
                }
            } else if (pestana === 4) {
                for (i = 0; i < cl.length; i++) {
                    if (t && sinAcentos(cl[i].texto).indexOf(sinAcentos(t)) < 0) continue
                    f.push({ clase: "clip", titulo: cl[i].texto.replace(/\s+/g, " ").slice(0, 160), sub: cl[i].tipo + (cl[i].t ? " · " + haceCuanto(cl[i].t) : "") + (cl[i].app ? " · " + cl[i].app : ""),
                             icono: "", dato: cl[i] })
                }
            }
            return f
        }
        readonly property var elegibles: {
            var r = []
            for (var i = 0; i < filas.length; i++) if (filas[i].clase !== "titulo") r.push(i)
            return r
        }
        readonly property var appsPestana: {
            var l = filtrarApps(lanzador.apps, texto)
            if (catApps !== "Todas") l = l.filter(function (a) { return a.cat === buscador.catApps })
            return l
        }
        readonly property int columnasApps: 7

        function mover(d) {
            if (pestana === 1) { seleccion = Math.max(0, Math.min(appsPestana.length - 1, seleccion + d)); return }
            seleccion = Math.max(0, Math.min(elegibles.length - 1, seleccion + (d > 0 ? 1 : -1)))
        }
        function ejecutarActual() {
            if (pestana === 1) { var a = appsPestana[seleccion]; if (a) { lanzador.lanzar(a.archivo, a.id); raiz.cerrar() } return }
            if (pestana === 0 && !texto.trim()) {
                var fr = lanzador.frecuentes[seleccion]
                if (fr) { lanzador.lanzar(fr.archivo, fr.id); raiz.cerrar() }
                return
            }
            if (!elegibles.length) {
                if (texto.trim()) { lanzador.preguntarAuraxia(texto); raiz.cerrar() }
                return
            }
            ejecutar(filas[elegibles[seleccion]])
        }
        function ejecutar(f) {
            if (!f) return
            if (f.clase === "app") lanzador.lanzar(f.dato.archivo, f.dato.id)
            else if (f.clase === "archivo") lanzador.abrirArchivo(f.dato.ruta)
            else if (f.clase === "calc") lanzador.copiar(f.dato.replace(/\s/g, ""))
            else if (f.clase === "auraxia") lanzador.preguntarAuraxia(f.dato)
            else if (f.clase === "web") lanzador.accion("google", f.dato)
            else if (f.clase === "clip") lanzador.copiar(f.dato.texto)
            else if (f.clase === "accion") {
                if (f.dato.texto && !f.resto) {      // le falta el texto: se prepara para escribirlo
                    entrada.text = f.dato.atajo + " "; entrada.cursorPosition = entrada.text.length
                    if (pestana !== 3) pestana = 3
                    return
                }
                lanzador.accion(f.dato.que, f.resto)
            }
            raiz.cerrar()
        }

        // fondo: un velo suave; clic fuera = cerrar
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: raiz.aLaVista ? (buscador.o ? 0.30 : 0.16) : 0
            Behavior on opacity { Suave { duration: 200 } }
            MouseArea { anchors.fill: parent; onClicked: raiz.cerrar() }
        }

        // ---- el panel
        Item {
            id: panelB
            width: Math.min(780, raiz.width - 80)
            height: cabecera.height + (cuerpo.visible ? cuerpo.height + 1 : 0)
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(raiz.height * 0.2)
            // como los paneles del vídeo de referencia: sale de golpe al 98 % y se asienta en 0,14 s;
            // al cerrar se desvanece en 0,13 s
            opacity: raiz.aLaVista ? 1 : 0
            scale: raiz.aLaVista ? 1 : 0.98
            transformOrigin: Item.Top
            Behavior on opacity { NumberAnimation { duration: raiz.aLaVista ? 16 : 130; easing.type: Easing.OutQuad } }
            Behavior on scale { NumberAnimation { duration: raiz.aLaVista ? 140 : 130
                easing.type: Easing.BezierSpline; easing.bezierCurve: [0.15, 0.5, 0.6, 1, 1, 1] } }
            Behavior on height { Suave { duration: 220 } }

            RectangularShadow {
                anchors.fill: fondoPanel; radius: fondoPanel.radius
                offset.y: 18; blur: 48; spread: -6
                color: Qt.rgba(0, 0, 0, buscador.o ? 0.55 : 0.28)
            }
            Rectangle {
                id: fondoPanel
                anchors.fill: parent
                radius: 26
                color: buscador.cPanel
                border.color: buscador.cBorde; border.width: 1
                clip: true
                // brillo de cristal arriba
                Forma {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: 60; radio: 26
                    colores: [Qt.rgba(1, 1, 1, buscador.o ? 0.06 : 0.5), Qt.rgba(1, 1, 1, 0)]
                }
                MouseArea { anchors.fill: parent }   // que los clics dentro no cierren
            }

            // ---- cabecera: lupa, texto y las 4 pestañas
            Item {
                id: cabecera
                width: parent.width; height: 64
                Trazo { id: lupaB; que: "lupa"; lado: 22; grosor: 2.2; tinta: buscador.cSuave
                    x: 22; anchors.verticalCenter: parent.verticalCenter }
                // pestaña elegida como «etiqueta» delante del texto (como en el Mac)
                Rectangle {
                    id: etiquetaP
                    visible: buscador.pestana > 0
                    anchors.left: lupaB.right; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    height: 28; radius: 9; width: visible ? etP.implicitWidth + 20 : 0
                    color: buscador.cSel
                    Text { id: etP; anchors.centerIn: parent; text: buscador.nombresPestana[buscador.pestana]
                        color: buscador.cAcento; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold }
                }
                Text {
                    anchors.left: entrada.left; anchors.verticalCenter: parent.verticalCenter
                    visible: !entrada.text.length
                    text: buscador.pestana === 3 ? "Escribe un atajo (p. ej. «co» + texto)…"
                          : buscador.pestana === 4 ? "Buscar en lo copiado…"
                          : buscador.pestana === 2 ? "Buscar archivos…"
                          : buscador.pestana === 1 ? "Buscar apps…" : "Buscar o preguntar a Auraxia"
                    color: buscador.cSuave; font.family: "Inter"; font.pixelSize: 21; font.weight: Font.Light
                }
                TextInput {
                    id: entrada
                    anchors.left: buscador.pestana > 0 ? etiquetaP.right : lupaB.right
                    anchors.leftMargin: 12
                    anchors.right: pestanas.left; anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    color: buscador.cTexto; selectionColor: buscador.cAcento; selectedTextColor: "white"
                    font.family: "Inter"; font.pixelSize: 21; font.weight: Font.Light
                    clip: true
                    onTextChanged: buscador.texto = text
                    Keys.onPressed: (e) => {
                        if (e.modifiers & Qt.ControlModifier) {
                            var n = e.key - Qt.Key_0
                            if (n >= 0 && n <= 4) { buscador.ponerPestana(n); e.accepted = true }
                        }
                    }
                    Keys.onEscapePressed: {
                        if (text.length) text = ""
                        else if (buscador.pestana) buscador.ponerPestana(0)
                        else raiz.cerrar()
                    }
                    Keys.onReturnPressed: buscador.ejecutarActual()
                    Keys.onEnterPressed: buscador.ejecutarActual()
                    Keys.onDownPressed: buscador.mover(buscador.pestana === 1 ? buscador.columnasApps : 1)
                    Keys.onUpPressed: buscador.mover(buscador.pestana === 1 ? -buscador.columnasApps : -1)
                    Keys.onTabPressed: buscador.ponerPestana((buscador.pestana + 1) % 5)
                    Keys.onBacktabPressed: buscador.ponerPestana((buscador.pestana + 4) % 5)
                    Keys.onRightPressed: (e) => { if (buscador.pestana !== 1 || cursorPosition < text.length) { e.accepted = false; return } buscador.mover(1) }
                    Keys.onLeftPressed: (e) => { if (buscador.pestana !== 1 || cursorPosition > 0) { e.accepted = false; return } buscador.mover(-1) }
                    Keys.onBackPressed: {}
                }
                Row {
                    id: pestanas
                    anchors.right: parent.right; anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Repeater {
                        model: [["apps", "Aplicaciones (Ctrl+1)"], ["archivo", "Archivos (Ctrl+2)"],
                                ["rayo", "Acciones (Ctrl+3)"], ["clip", "Portapapeles (Ctrl+4)"]]
                        delegate: Rectangle {
                            id: bp
                            required property var modelData
                            required property int index
                            readonly property bool activa: buscador.pestana === index + 1
                            width: 38; height: 38; radius: 12
                            color: activa ? buscador.cSel : (zonaP.containsMouse ? buscador.cRaya : "transparent")
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Trazo { anchors.centerIn: parent; que: bp.modelData[0]; lado: 19; grosor: 1.8
                                tinta: bp.activa ? buscador.cAcento : buscador.cSuave }
                            MouseArea { id: zonaP; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: buscador.ponerPestana(bp.index + 1) }
                            // pista (atajo) al pasar el ratón
                            Rectangle {
                                visible: zonaP.containsMouse
                                anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.bottom; anchors.topMargin: 6
                                width: pista.implicitWidth + 16; height: 24; radius: 8
                                color: buscador.o ? "#2A2A3A" : "#FFFFFF"; border.color: buscador.cBorde
                                z: 10
                                Text { id: pista; anchors.centerIn: parent; text: bp.modelData[1]
                                    color: buscador.cTexto; font.family: "Inter"; font.pixelSize: 11 }
                            }
                        }
                    }
                }
            }

            // ---- cuerpo: resultados
            Item {
                id: cuerpo
                anchors.top: cabecera.bottom
                width: parent.width
                visible: buscador.pestana > 0 || buscador.texto.trim().length > 0 || lanzador.frecuentes.length > 0
                height: Math.min(raiz.height * 0.56,
                                 buscador.pestana === 1 ? vistaB1.altoDeseado
                                 : (buscador.pestana === 0 && !buscador.texto.trim()) ? 150
                                 : Math.max(listaB.contentHeight + 16 + (filtrosB.visible ? filtrosB.height + 10 : 0), 90))
                Rectangle { width: parent.width; height: 1; color: buscador.cRaya }

                // sugerencias (sin escribir nada): las apps que más usas
                Item {
                    anchors.fill: parent
                    visible: buscador.pestana === 0 && !buscador.texto.trim()
                    Text { x: 22; y: 14; text: "Sugerencias"; color: buscador.cSuave
                        font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Row {
                        x: 14; y: 38; spacing: 4
                        Repeater {
                            model: lanzador.frecuentes
                            delegate: Item {
                                id: sug
                                required property var modelData
                                required property int index
                                width: 88; height: 96
                                Rectangle { anchors.fill: parent; radius: 14
                                    color: (zonaS.containsMouse || buscador.seleccion === sug.index) ? buscador.cSel : "transparent" }
                                Image { anchors.horizontalCenter: parent.horizontalCenter; y: 8; width: 52; height: 52
                                    source: raiz.icono(sug.modelData.icono); sourceSize: Qt.size(104, 104); asynchronous: true; mipmap: true
                                    scale: zonaS.pressed ? 0.9 : 1; Behavior on scale { Suave { duration: 120 } } }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; y: 66; width: parent.width - 8
                                    horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                    text: sug.modelData.nombre; color: buscador.cTexto; font.family: "Inter"; font.pixelSize: 12 }
                                MouseArea { id: zonaS; anchors.fill: parent; hoverEnabled: true
                                    onClicked: { lanzador.lanzar(sug.modelData.archivo, sug.modelData.id); raiz.cerrar() } }
                            }
                        }
                    }
                }

                // pestaña Aplicaciones: categorías + rejilla
                Item {
                    id: vistaB1
                    anchors.fill: parent
                    visible: buscador.pestana === 1
                    readonly property real altoDeseado: 62 + Math.ceil(buscador.appsPestana.length / buscador.columnasApps) * 104 + 12
                    Flickable {
                        id: chipsB; x: 14; y: 12; width: parent.width - 28; height: 32
                        contentWidth: filaChipsB.width; clip: true; boundsBehavior: Flickable.StopAtBounds
                        A.GotaSelector {
                            id: gotaChipsB
                            readonly property Item meta: repChipsB.count, repChipsB.itemAt(Math.max(0, ["Todas"].concat(lanzador.categorias).indexOf(buscador.catApps)))
                            y: 0; alto: 30; relleno: buscador.cAcento
                            ox: meta ? meta.x : 0; ow: meta ? meta.width : 0
                        }
                        Row {
                            id: filaChipsB; spacing: 6
                            Repeater {
                                id: repChipsB
                                model: ["Todas"].concat(lanzador.categorias)
                                delegate: Rectangle {
                                    id: cb
                                    required property string modelData
                                    readonly property bool activo: buscador.catApps === modelData && gotaChipsB.vidrio < 0.4
                                    height: 30; radius: 15; width: tcb.implicitWidth + 24
                                    color: activo ? "transparent" : (zcb.containsMouse ? buscador.cSel : buscador.cRaya)
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Text { id: tcb; anchors.centerIn: parent; text: cb.modelData
                                        color: cb.activo ? "white" : buscador.cTexto
                                        font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
                                    MouseArea { id: zcb; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { buscador.catApps = cb.modelData; buscador.seleccion = 0; entrada.forceActiveFocus() } }
                                }
                            }
                        }
                    }
                    Flickable {
                        x: 14; y: 56; width: parent.width - 28; height: parent.height - 62
                        contentHeight: rejillaB.height; clip: true; boundsBehavior: Flickable.StopAtBounds
                        Grid {
                            id: rejillaB
                            columns: buscador.columnasApps
                            Repeater {
                                model: buscador.appsPestana
                                delegate: Item {
                                    id: ca
                                    required property var modelData
                                    required property int index
                                    width: (vistaB1.width - 28) / buscador.columnasApps; height: 104
                                    Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 14
                                        color: (zca.containsMouse || buscador.seleccion === ca.index) ? buscador.cSel : "transparent"
                                        Behavior on color { ColorAnimation { duration: 110 } } }
                                    Image { anchors.horizontalCenter: parent.horizontalCenter; y: 10; width: 56; height: 56
                                        source: raiz.icono(ca.modelData.icono); sourceSize: Qt.size(112, 112); asynchronous: true; mipmap: true
                                        scale: zca.pressed ? 0.9 : 1; Behavior on scale { Suave { duration: 120 } } }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 72; width: parent.width - 10
                                        horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                        text: ca.modelData.nombre; color: buscador.cTexto; font.family: "Inter"; font.pixelSize: 12 }
                                    MouseArea { id: zca; anchors.fill: parent; hoverEnabled: true
                                        onClicked: { lanzador.lanzar(ca.modelData.archivo, ca.modelData.id); raiz.cerrar() } }
                                }
                            }
                        }
                    }
                }

                // filtros de Archivos / botón de borrar el Portapapeles
                Row {
                    id: filtrosB
                    visible: buscador.pestana === 2 || buscador.pestana === 4
                    x: 14; y: 12; height: 30; spacing: 6
                    Repeater {
                        model: buscador.pestana === 2 ? [["todo", "Todo"], ["doc", "Documentos"], ["pdf", "PDF"], ["img", "Imágenes"],
                                                         ["carpeta", "Carpetas"], ["cod", "Código"], ["media", "Música y vídeo"]] : []
                        delegate: Rectangle {
                            id: fa
                            required property var modelData
                            readonly property bool activo: buscador.tipoArchivos === modelData[0]
                            height: 30; radius: 15; width: tfa.implicitWidth + 24
                            color: activo ? buscador.cAcento : (zfa.containsMouse ? buscador.cSel : buscador.cRaya)
                            Text { id: tfa; anchors.centerIn: parent; text: fa.modelData[1]
                                color: fa.activo ? "white" : buscador.cTexto; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
                            MouseArea { id: zfa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { buscador.tipoArchivos = fa.modelData[0]; buscador.seleccion = 0; entrada.forceActiveFocus() } }
                        }
                    }
                    Text {
                        visible: buscador.pestana === 4
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 8
                        text: "Lo que copias se guarda 8 horas (nunca contraseñas). Enter = copiar otra vez."
                        color: buscador.cSuave; font.family: "Inter"; font.pixelSize: 12
                    }
                }
                Rectangle {
                    visible: buscador.pestana === 4 && lanzador.portapapeles.length > 0
                    anchors.right: parent.right; anchors.rightMargin: 14; y: 12
                    height: 30; radius: 15; width: tbo.implicitWidth + 40
                    color: zbo.containsMouse ? Qt.rgba(1, 0.3, 0.35, 0.18) : buscador.cRaya
                    Row { anchors.centerIn: parent; spacing: 6
                        Trazo { que: "papelera"; lado: 14; tinta: buscador.cSuave; anchors.verticalCenter: parent.verticalCenter }
                        Text { id: tbo; text: "Borrar todo"; color: buscador.cTexto; font.family: "Inter"; font.pixelSize: 12 } }
                    MouseArea { id: zbo; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: lanzador.borrarPortapapeles() }
                }

                // lista de resultados (Todo, Archivos, Acciones, Portapapeles)
                ListView {
                    id: listaB
                    visible: buscador.pestana !== 1 && !(buscador.pestana === 0 && !buscador.texto.trim())
                    x: 8; width: parent.width - 16
                    y: filtrosB.visible ? filtrosB.height + 20 : 8
                    height: parent.height - y - 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: buscador.filas
                    currentIndex: buscador.elegibles.length ? buscador.elegibles[Math.min(buscador.seleccion, buscador.elegibles.length - 1)] : -1
                    highlightMoveDuration: 120
                    highlightFollowsCurrentItem: true
                    highlight: Rectangle { radius: 12; color: buscador.cSel }
                    delegate: Item {
                        id: fila
                        required property var modelData
                        required property int index
                        width: listaB.width
                        height: modelData.clase === "titulo" ? 30 : 48
                        Text {
                            visible: fila.modelData.clase === "titulo"
                            x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                            text: fila.modelData.titulo || ""
                            color: buscador.cSuave; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold
                        }
                        Row {
                            visible: fila.modelData.clase !== "titulo"
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 24; spacing: 12
                            Item {
                                width: 32; height: 32; anchors.verticalCenter: parent.verticalCenter
                                Image { anchors.fill: parent; visible: !!fila.modelData.icono
                                    source: fila.modelData.icono ? raiz.icono(fila.modelData.icono) : ""
                                    sourceSize: Qt.size(64, 64); asynchronous: true; mipmap: true }
                                // portapapeles: insignia del tipo de contenido
                                Rectangle { anchors.fill: parent; radius: 9; visible: fila.modelData.clase === "clip"
                                    color: buscador.cSel
                                    // un color copiado se ve tal cual
                                    Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8
                                        visible: !!fila.modelData.dato && fila.modelData.dato.tipo === "color"
                                        color: visible ? fila.modelData.dato.texto.trim() : "transparent"
                                        border.color: Qt.rgba(0, 0, 0, 0.15) }
                                    Text { anchors.centerIn: parent; color: buscador.cAcento; font.family: "Inter"; font.pixelSize: 15; font.weight: Font.Bold
                                        visible: !(fila.modelData.dato && fila.modelData.dato.tipo === "color")
                                        text: { var t = fila.modelData.dato ? fila.modelData.dato.tipo : ""
                                                return ({ "enlace": "↗", "correo": "@", "color": "●", "número": "#", "ruta": "/", "código": "{}" })[t] || "T" } } }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 44 - (insignia.visible ? insignia.width + 12 : 0)
                                Text { width: parent.width; elide: Text.ElideRight; text: fila.modelData.titulo || ""
                                    color: buscador.cTexto; font.family: "Inter"; font.pixelSize: 15
                                    font.weight: fila.modelData.clase === "calc" ? Font.DemiBold : Font.Normal }
                                Text { width: parent.width; elide: Text.ElideMiddle; visible: !!fila.modelData.sub; text: fila.modelData.sub || ""
                                    color: buscador.cSuave; font.family: "Inter"; font.pixelSize: 12 }
                            }
                            Rectangle {
                                id: insignia
                                visible: !!fila.modelData.insignia
                                anchors.verticalCenter: parent.verticalCenter
                                height: 24; radius: 7; width: tIns.implicitWidth + 14
                                color: buscador.cRaya; border.color: buscador.cBorde
                                Text { id: tIns; anchors.centerIn: parent; text: fila.modelData.insignia || ""
                                    color: buscador.cSuave; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: fila.modelData.clase !== "titulo"
                            hoverEnabled: true
                            // solo si el ratón se mueve (si ya estaba ahí al abrir, no «roba» la selección)
                            onPositionChanged: (m) => {
                                // Qt también avisa cuando es la lista la que se mueve bajo el ratón quieto: eso no cuenta
                                var p = mapToItem(null, m.x, m.y)
                                if (Math.abs(p.x - buscador.ratonX) < 1 && Math.abs(p.y - buscador.ratonY) < 1) return
                                buscador.ratonX = p.x; buscador.ratonY = p.y
                                var k = buscador.elegibles.indexOf(fila.index); if (k >= 0) buscador.seleccion = k
                            }
                            onEntered: { var p = mapToItem(null, mouseX, mouseY); if (buscador.ratonX < 0) { buscador.ratonX = p.x; buscador.ratonY = p.y } }
                            onClicked: buscador.ejecutar(fila.modelData)
                        }
                    }
                }
                Text {
                    anchors.centerIn: listaB
                    visible: listaB.visible && buscador.filas.length === 0
                    text: buscador.pestana === 4 ? "Aún no has copiado nada (Ctrl+C)."
                          : buscador.pestana === 2 ? (buscador.texto.trim() ? "No hay archivos con ese nombre." : "Aquí salen tus archivos recientes.")
                          : "Sin resultados"
                    color: buscador.cSuave; font.family: "Inter"; font.pixelSize: 14
                }
            }
        }
        // ayuda bajo el panel
        Text {
            anchors.top: panelB.bottom; anchors.topMargin: 14
            anchors.horizontalCenter: panelB.horizontalCenter
            opacity: raiz.aLaVista ? 0.9 : 0
            Behavior on opacity { Suave {} }
            text: "Ctrl+1 Apps   ·   Ctrl+2 Archivos   ·   Ctrl+3 Acciones   ·   Ctrl+4 Portapapeles   ·   Esc cerrar"
            color: "white"; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.35)
            font.family: "Inter"; font.pixelSize: 12
        }
    }
}
