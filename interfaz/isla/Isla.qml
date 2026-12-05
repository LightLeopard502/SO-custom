import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import QtQuick.Window
import Aurora as A      // piezas animadas comunes (play/pausa, altavoz, anillo, visto)

// La isla: una pastilla negra que cambia de tamaño con rebote según lo que pasa.
Item {
    id: raiz

    // estado visible: el que manda la isla, salvo la música, que se abre al pasar el ratón
    // la mariposa en vectorial (nítida a cualquier tamaño)
    readonly property string mariposa: "mariposa.svg"
    property bool encima: zonaRaton.hovered
    property bool abierta: false
    // menú del clic derecho (acciones según lo que enseña la isla en ese momento)
    property bool menuAbierto: false
    property var opciones: []
    function abrirMenu() {
        opciones = isla.menu(vistaBase)
        menuAbierto = opciones.length > 0
        cierreMenu.stop()
    }
    Timer { id: cierreMenu; interval: 700; onTriggered: raiz.menuAbierto = false }
    // color de la portada de la canción (la tarjeta de música se tiñe con él)
    property color tinte: isla.musica.color || "#8b5cff"
    Behavior on tinte { ColorAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    readonly property color tinteClaro: Qt.lighter(tinte, 1.45)
    readonly property string vista: menuAbierto ? "menu" : vistaBase
    readonly property string vistaBase: (isla.estado === "musica" && abierta) ? "musicaGrande"
                                  : (isla.estado === "descarga" && abierta) ? "descargaGrande"
                                  : (isla.estado === "progreso" && abierta) ? "progresoGrande"
                                  : (isla.estado === "reposo" && encima && isla.mostrarEnReposo) ? "reposoEncima"
                                  : isla.estado
    // el contenido nuevo aparece cuando la pastilla ya ha empezado a cambiar de forma
    property string capa: vista
    onVistaChanged: { capa = ""; capaTimer.restart() }
    Timer { id: capaTimer; interval: 190; onTriggered: raiz.capa = raiz.vista }

    onEncimaChanged: {
        if (encima) { cierre.stop(); cierreMenu.stop()
                      if (["musica", "descarga", "progreso"].indexOf(isla.estado) >= 0 && !menuAbierto) abierta = true }
        else { cierre.restart(); if (menuAbierto) cierreMenu.restart() }   // sin el ratón, el menú se cierra solo
    }
    Timer { id: cierre; interval: 450; onTriggered: raiz.abierta = false }

    // Muesca colgada del borde de arriba (como la de un portátil): arriba recta y pegada a la
    // pantalla, abajo redondeada. Pequeña (30 px) asoma un poco bajo la barra; al abrirse cuelga
    // hacia abajo como una tarjeta.
    readonly property var tam: ({
        "reposo":        [190, 30, 15],
        "reposoEncima":  [290, 30, 15],
        "musica":        [300, 30, 15],
        "musicaGrande":  [470, 170, 36],
        "aviso":         [440, 76, 30],
        "volumen":       [310, 30, 15],
        "descarga":      [340, 30, 15],
        "descargaLista": [280, 30, 15],
        // al pasar el ratón por una descarga o una tarea larga: tarjeta con la barra viva grande
        "descargaGrande": [520, 128, 30],
        "progresoGrande": [520, 128, 30],
        "ia":            [310, 30, 15],
        "iaLista":       [460, 80, 30],
        "avisoBotones":  [470, 124, 32],
        "copiado":       [330, 30, 15],
        "llamada":       [250, 30, 15],
        "progreso":      [350, 30, 15],
        "foco":          [240, 30, 15],
        "dictado":       [400, 36, 18],
        "dictadoHecho":  [300, 30, 15],
        "control":       [400, 30, 15],
        "orden":         [420, 36, 18],
        "ordenHecha":    [300, 30, 15],
        "ordenConfirmar": [470, 128, 32],
        // tu móvil (puente_movil.py)
        "movilCopiado":  [500, 86, 30],
        "movilLlamada":  [600, 118, 36],
        "movilSms":      [580, 138, 34],
        "movilCodigo":   [470, 80, 30],
        "resumen":       [780, 372, 30],
        "subtitulos":    [310, 30, 15],
        "oculta":        [50, 10, 5]
    })
    // barras de progreso con textura viva (Ajustes › Isla): estilo, movimiento, números que ruedan
    // y «quieta» (modo juego, cine o poca batería: la textura no se mueve)
    readonly property string estiloBarra: isla.barra.estilo || "aurora"
    readonly property bool barraViva: isla.barra.mover !== false && !isla.barra.quieta
    readonly property bool barraRueda: isla.barra.rodar !== false
    readonly property real pctDescarga: isla.descarga.porcentaje >= 0 ? isla.descarga.porcentaje : -1
    readonly property real pctProgreso: isla.progreso.porcentaje >= 0 ? isla.progreso.porcentaje : -1
    // con el ratón encima en reposo: Auraxia + tiempo y hora de otras ciudades (si están)
    readonly property bool hayEntorno: !!(isla.entorno.temp || (isla.entorno.ciudades && isla.entorno.ciudades.length))
    // puntitos de privacidad (micro, cámara, pantalla), como en el Mac
    // + puntito cian: «Oye Auraxia» está atenta a su nombre (el micro se escucha solo en el PC)
    readonly property int nPuntos: (isla.privacidad.micro ? 1 : 0) + (isla.privacidad.camara ? 1 : 0) + (isla.privacidad.pantalla ? 1 : 0)
                                   + (isla.oyente.estado === "activo" ? 1 : 0)
    readonly property bool soloOyente: nPuntos === 1 && isla.oyente.estado === "activo"
    // sin nada que enseñar, la isla se encoge y desaparece (y nace de ese punto al volver)
    // el menú de la app (Archivo, Editar...) llega hasta la isla: en reposo se estrecha (solo la
    // mariposa) para dejarle sitio
    readonly property bool menuTapa: isla.menuFin * Screen.width > (Screen.width - tam["reposo"][0]) / 2 - 8
    readonly property bool oculta: (vista === "reposo" && !isla.mostrarEnReposo && nPuntos === 0)
                                   || (isla.escondida && !menuAbierto)
    readonly property var t: oculta ? tam["oculta"]
                           : vista === "menu" ? [300, 22 + opciones.length * 32, 22]
                           : vista === "reposoEncima" && hayEntorno ? [420, 70, 26]
                           : vista === "reposo" && soloOyente ? [menuTapa ? 56 : 76, 30, 15]
                           : vista === "reposo" && nPuntos ? [(menuTapa ? 56 : 112) + nPuntos * 12, 30, 15]
                           : vista === "reposo" && menuTapa ? [64, 30, 15]
                           // órdenes por voz: el ancho se ajusta a lo que dice
                           : vista === "orden" && isla.orden.estado === "pensando"
                             ? [Math.max(260, Math.min(480, medidaOrden.width + 84)), 30, 15]
                           : vista === "orden" && isla.orden.estado === "trabajando"
                             ? [Math.max(380, Math.min(520, medidaOrden.width + 130)), 30, 15]
                           : vista === "ordenHecha" ? [Math.max(220, Math.min(540, medidaHecha.width + 76)), 30, 15]
                           : vista === "movilSms" && !isla.movil.puedeResponder ? [580, 96, 32]
                           : vista === "resumenMini" ? [Math.max(200, Math.min(440, medidaMini.width + 84)), 30, 15]
                           : (tam[vista] || tam["reposo"])

    TextMetrics { id: medidaOrden; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.Medium
        text: isla.orden.estado === "pensando" ? "«" + (isla.orden.texto || "Pensando…") + "»" : (isla.orden.texto || "") }
    TextMetrics { id: medidaMini; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold; text: raiz.textoMini }
    // pastilla del resumen del día: «14° · Redes en 38 min»
    property real ahoraMin: Date.now()
    Timer { interval: 30000; repeat: true; running: raiz.vista === "resumenMini"; triggeredOnStart: true; onTriggered: raiz.ahoraMin = Date.now() }
    readonly property string textoMini: {
        const r = isla.resumen || {}
        const partes = []
        if (r.tiempo && r.tiempo.temp) partes.push((r.noche ? r.tiempo.max : r.tiempo.temp) + "°")
        const ev = (r.eventos || []).filter(e => r.noche || e.inicio * 1000 > raiz.ahoraMin)
        if (ev.length) {
            const min = Math.round((ev[0].inicio * 1000 - raiz.ahoraMin) / 60000)
            partes.push(r.noche ? "Mañana: " + ev[0].titulo + " " + ev[0].hora
                        : ev[0].titulo + (min <= 60 ? " en " + Math.max(1, min) + " min" : " a las " + ev[0].hora))
        } else {
            const ta = (r.tareas || []).filter(t => !t.hecha)
            if (ta.length) partes.push(ta.length === 1 ? "1 tarea pendiente" : ta.length + " tareas pendientes")
        }
        return partes.join(" · ") || (r.noche ? "Mañana sin planes" : "Día libre")
    }
    TextMetrics { id: medidaHecha; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold
        text: isla.orden.texto || "" }

    // muelle con un rebote muy ligero (cambia de forma rápido y se asienta sin bailar)
    component Muelle: NumberAnimation { duration: 400; easing.type: Easing.OutBack; easing.overshoot: 0.7 }

    // brillo violeta del borde mientras Auraxia piensa
    Item { id: brillo; property real v: 0
        SequentialAnimation on v { running: raiz.vista === "ia"; loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: 900; easing.type: Easing.InOutSine } } }

    // sombra suave debajo de la cápsula (flota sobre el escritorio)
    RectangularShadow {
        anchors.fill: pastilla
        radius: pastilla.radius
        offset.y: 3
        blur: 18
        spread: 0
        color: Qt.rgba(0, 0, 0, 0.32)
        // dentro de la barra, casi sin sombra; abierta, flota con su sombra
        opacity: pastilla.opacity * (pastilla.height > 40 ? 1 : 0.25)
        scale: pastilla.scale
    }

    // «orejas»: dos curvas hacia dentro que unen la muesca con el borde de la pantalla
    component Oreja: Shape {
        property bool derecha: false
        width: 8; height: 8
        y: 0
        opacity: pastilla.opacity
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "#000000"; strokeWidth: -1
            startX: derecha ? 0 : 8; startY: 0
            PathLine { x: derecha ? 0 : 8; y: 8 }
            PathQuad { x: derecha ? 8 : 0; y: 0; controlX: derecha ? 0 : 8; controlY: 0 }
        }
    }
    // La isla se divide como una gota (maqueta 5): con la música en la isla y otra cosa a la vez
    // (una descarga, una tarea, Auraxia pensando o Foco), esa otra cosa se separa en una burbuja
    // con un puente líquido que se estira y se rompe; al acabar, vuelve a fundirse con la isla.
    Item {
        id: gotaMusica
        readonly property string tipo: isla.burbuja || ""
        property string ultimo: ""
        onTipoChanged: if (tipo !== "") ultimo = tipo     // al fundirse sigue enseñando lo último
        readonly property bool aparte: tipo !== "" && raiz.vista === "musica" && !raiz.oculta
        property real sep: aparte ? 1 : 0
        Behavior on sep { NumberAnimation { duration: gotaMusica.aparte ? 720 : 420
            easing.type: gotaMusica.aparte ? Easing.OutBack : Easing.InOutCubic; easing.overshoot: 1.25 } }
        readonly property real lado: 30
        readonly property real borde: pastilla.x + pastilla.width      // borde derecho de la isla
        readonly property real hueco: 12
        visible: sep > 0.005
        anchors.fill: parent
        // la zona del ratón también cubre la burbuja
        onAparteChanged: pastilla.ponerZona(raiz.t[0], raiz.t[1])
        // puente líquido: une la isla y la burbuja por el medio; se adelgaza hasta romperse
        Shape {
            id: cuello
            readonly property real a: gotaMusica.borde - 10
            readonly property real b: gotaRect.x + 10
            readonly property real medio: gotaMusica.lado / 2
            readonly property real grueso: gotaMusica.lado * 0.62 * Math.max(0, 1 - gotaMusica.sep / 0.7)
            visible: grueso > 0.6 && b > a
            preferredRendererType: Shape.CurveRenderer
            opacity: pastilla.opacity
            ShapePath {
                fillColor: "#000000"; strokeWidth: -1
                startX: cuello.a; startY: cuello.medio - gotaMusica.lado * 0.42
                PathQuad { x: cuello.b; y: cuello.medio - gotaMusica.lado * 0.42
                    controlX: (cuello.a + cuello.b) / 2; controlY: cuello.medio - cuello.grueso / 2 }
                PathLine { x: cuello.b; y: cuello.medio + gotaMusica.lado * 0.42 }
                PathQuad { x: cuello.a; y: cuello.medio + gotaMusica.lado * 0.42
                    controlX: (cuello.a + cuello.b) / 2; controlY: cuello.medio + cuello.grueso / 2 }
            }
        }
        Rectangle {
            id: gotaRect
            y: 0
            x: gotaMusica.borde - width + (width + gotaMusica.hueco) * gotaMusica.sep
            width: gotaMusica.lado; height: gotaMusica.lado
            radius: width / 2
            color: "#000000"
            opacity: pastilla.opacity
            Item {   // lo que lleva dentro (aparece cuando ya se ha separado)
                anchors.fill: parent
                opacity: Math.max(0, (gotaMusica.sep - 0.45) * 2)
                readonly property string t: gotaMusica.tipo || gotaMusica.ultimo
                // anillo (descarga y tareas): pista gris y arco de color
                Shape {
                    id: anillo
                    visible: parent.t === "descarga" || parent.t === "progreso"
                    anchors.centerIn: parent; width: 22; height: 22
                    preferredRendererType: Shape.CurveRenderer
                    readonly property real pct: parent.t === "progreso" && isla.progreso.porcentaje >= 0 ? isla.progreso.porcentaje / 100 : -1
                    ShapePath {
                        strokeColor: Qt.rgba(1, 1, 1, 0.22); strokeWidth: 2.2; fillColor: "transparent"
                        PathAngleArc { centerX: 11; centerY: 11; radiusX: 9.5; radiusY: 9.5; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {
                        strokeColor: "#4fd3ff"; strokeWidth: 2.2; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 11; centerY: 11; radiusX: 9.5; radiusY: 9.5; startAngle: -90
                            sweepAngle: anillo.pct >= 0 ? Math.max(8, 360 * anillo.pct) : 100 }
                    }
                    RotationAnimation on rotation { running: anillo.visible && anillo.pct < 0 && gotaMusica.visible
                        from: 0; to: 360; duration: 1100; loops: Animation.Infinite }
                }
                Shape {   // flecha de descarga
                    visible: parent.t === "descarga"
                    anchors.centerIn: parent; width: 10; height: 11
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: "white"; strokeWidth: 1.8; fillColor: "transparent"
                        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        startX: 5; startY: 0.5
                        PathLine { x: 5; y: 10 }
                        PathMove { x: 1; y: 6 }
                        PathLine { x: 5; y: 10 }
                        PathLine { x: 9; y: 6 }
                    }
                }
                Text {   // porcentaje de la tarea
                    visible: parent.t === "progreso" && anillo.pct >= 0
                    anchors.centerIn: parent; color: "white"; font.pixelSize: 8; font.weight: Font.DemiBold
                    text: Math.round(anillo.pct * 100)
                }
                Row {   // Auraxia pensando: tres puntos violetas
                    visible: parent.t === "ia"
                    anchors.centerIn: parent; spacing: 2.5
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            width: 4; height: 4; radius: 2; color: "#b69cff"
                            SequentialAnimation on opacity {
                                running: gotaMusica.visible; loops: Animation.Infinite
                                PauseAnimation { duration: index * 160 }
                                NumberAnimation { to: 0.25; duration: 360; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1; duration: 360; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
                Item {   // Foco: luna
                    visible: parent.t === "foco"
                    anchors.centerIn: parent; width: 14; height: 14
                    Rectangle { anchors.fill: parent; radius: 7; color: "#b69cff" }
                    Rectangle { x: 4.5; y: -2; width: 13; height: 13; radius: 6.5; color: "#000000" }
                }
            }
            TapHandler {
                onTapped: {
                    var t = gotaMusica.tipo
                    if (t === "ia") isla.accion("abrir-auraxia")
                    else if (t === "descarga") isla.accion("carpeta-descargas")
                }
            }
        }
    }

    Oreja { x: pastilla.x - 8 + (1 - pastilla.scale) * pastilla.width / 2 }
    Oreja { derecha: true; x: pastilla.x + pastilla.width - (1 - pastilla.scale) * pastilla.width / 2 }

    Rectangle {
        id: pastilla
        y: 0          // pegada al borde de arriba de la pantalla
        x: (parent.width - width) / 2
        width: raiz.t[0]; height: raiz.t[1]; radius: raiz.t[2]
        topLeftRadius: 0; topRightRadius: 0
        color: "#000000"
        // sin borde (es una muesca); solo el brillo violeta mientras Auraxia piensa
        border.width: vista === "ia" ? 1.5 : 0
        border.color: Qt.rgba(0.66, 0.55, 1, 0.45 + 0.5 * brillo.v)
        transformOrigin: Item.Top     // al crecer con el ratón sigue pegada arriba
        clip: true
        opacity: raiz.oculta ? 0 : 1
        scale: zonaRaton.hovered && vista !== "musicaGrande" ? 1.03 : 1
        Behavior on width { Muelle {} }
        Behavior on height { Muelle {} }
        Behavior on radius { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: raiz.oculta ? 260 : 140; easing.type: Easing.InOutQuad } }
        // como la lupa del dock: entra en 80 ms y sale en 110 ms, curva suave en los dos extremos
        Behavior on scale { NumberAnimation { duration: pastilla.scale < 1.02 ? 80 : 110; easing.type: Easing.InOutQuad } }

        // Zona que recibe el ratón: al cambiar, se agranda al momento a lo que va a ocupar
        // y se ajusta al tamaño final cuando acaba la animación.
        function ponerZona(w, h) {
            if (raiz.oculta) { isla.zona(0, 0, 1, 1); return }      // escondida: no estorba al ratón
            isla.zona((raiz.width - w) / 2 - 5, 0, w + 10 + (gotaMusica.aparte ? gotaMusica.lado + gotaMusica.hueco : 0), h + pastilla.y + 8)
        }
        Connections {
            target: raiz
            function onVistaChanged() {
                pastilla.ponerZona(Math.max(pastilla.width, raiz.t[0]), Math.max(pastilla.height, raiz.t[1]))
                zonaFinal.restart()
            }
        }
        Timer { id: zonaFinal; interval: 450; onTriggered: pastilla.ponerZona(raiz.t[0], raiz.t[1]) }
        Component.onCompleted: zonaFinal.start()

        HoverHandler { id: zonaRaton }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: raiz.menuAbierto ? (raiz.menuAbierto = false) : raiz.abrirMenu()
        }
        TapHandler {
            id: toqueIsla
            onTapped: {
                if (vista === "menu") return
                if (vista === "reposo" || vista === "reposoEncima") isla.accion("abrir-auraxia")
                else if (vista === "descargaLista") isla.accion("abrir-descarga")
                else if (vista === "iaLista" || vista === "ia") isla.accion("abrir-auraxia")
                else if (vista === "aviso" || vista === "avisoBotones" || vista === "copiado") isla.accion("cerrar")
                else if (vista === "llamada") isla.accion("volver-llamada")
                else if (vista === "dictado") isla.accion("parar-dictado")
                else if (vista === "orden" && isla.orden.estado === "escuchando") isla.accion("parar-dictado")
                else if (vista === "ordenHecha") isla.accion("cerrar")
                else if (vista === "movilCopiado") isla.accion("movil:cerrar")
                else if (vista === "resumenMini") isla.accion("resumen")
                else if (vista === "musica") raiz.abierta = true
                else if (vista === "musicaGrande") ondaGrande.lanzar("toque", 1, toqueIsla.point.position.x, toqueIsla.point.position.y)
            }
        }

        // ---------- capas de contenido (aparecen con fundido y un poco de zoom)
        component Capa: Item {
            property string nombre
            anchors.fill: parent
            visible: opacity > 0
            opacity: raiz.capa === nombre ? 1 : 0
            scale: raiz.capa === nombre ? 1 : 0.96
            // el contenido nuevo entra cuando la cápsula ya va por la mitad; el viejo se va enseguida
            Behavior on opacity { NumberAnimation { duration: raiz.capa === nombre ? 200 : 110; easing.type: Easing.InOutQuad } }
            Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        }
        // Pastilla o círculo vectorial con suavizado (nítido en la RTX y también sin gráfica)
        component Texto: Text {
            color: "white"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
            elide: Text.ElideRight; maximumLineCount: 1
        }
        component Portada: Rectangle {
            property real lado: 17
            width: lado; height: lado; radius: lado * 0.28; clip: true
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0; color: "#e9a26b" }
                GradientStop { position: 0.5; color: "#8b5cff" }
                GradientStop { position: 1; color: "#2a1660" }
            }
            Image {
                anchors.fill: parent; fillMode: Image.PreserveAspectCrop
                source: isla.musica.arte || ""; asynchronous: true; smooth: true
                sourceSize.width: 128; sourceSize.height: 128; mipmap: true
            }
        }
        component Ondas: Row {
            property real alto: 13
            property int barras: 5
            property bool activas: !!isla.musica.sonando
            property color tinta: raiz.tinteClaro
            spacing: 2.5
            Repeater {
                model: barras
                Rectangle {
                    width: 3; radius: 1.5; color: tinta
                    anchors.verticalCenter: parent.verticalCenter
                    property real f: 0.3
                    height: Math.max(3, alto * f)
                    SequentialAnimation on f {
                        running: activas; loops: Animation.Infinite
                        NumberAnimation { to: 1; duration: 320 + index * 90; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.22; duration: 380 + (index % 3) * 110; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
        component Icono: Shape {
            // iconos dibujados (no dependen del tema de iconos)
            property string que
            property color tinta: "white"
            property real lado: 16
            property real grosor: 2
            width: lado; height: lado
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: que === "play" || que === "pausa" || que === "sig" || que === "ant" || que === "rayo" ? "transparent" : tinta
                fillColor: que === "play" || que === "pausa" || que === "sig" || que === "ant" || que === "rayo" || que === "volumen" ? tinta : "transparent"
                strokeWidth: grosor; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                scale: Qt.size(lado / 24, lado / 24)
                PathSvg { path: ({
                    "play":    "M7 5 L19 12 L7 19 Z",
                    "pausa":   "M6.5 5 h3.5 v14 h-3.5 Z M14 5 h3.5 v14 h-3.5 Z",
                    "sig":     "M4 6 L12 12 L4 18 Z M12 6 L20 12 L12 18 Z",
                    "ant":     "M20 6 L12 12 L20 18 Z M12 6 L4 12 L12 18 Z",
                    "volumen": "M4 9.5 h3.5 L12 6 v12 L7.5 14.5 H4 Z",
                    "bajar":   "M12 4 v12 M7 11 l5 5 l5 -5 M5 20 h14",
                    "ok":      "M5 12.5 l4.5 4.5 L19 7.5",
                    "ondasVol": "M15.5 9 a4.5 4.5 0 0 1 0 6 M18 6.5 a8 8 0 0 1 0 11",
                    "alerta":  "M12 7 v6 M12 17 v0.5",
                    "rayo":    "M13 2 L4 14 h7 l-1 8 l9 -12 h-7 Z",
                    "whatsapp": "M12 3.5 A8.5 8.5 0 0 0 4.6 16.2 L3.5 20.5 L7.9 19.4 A8.5 8.5 0 1 0 12 3.5 Z M9.3 8.2 C8.8 8.2 8.4 8.7 8.4 9.3 C8.4 12 11.9 15.6 14.7 15.6 C15.3 15.6 15.8 15.2 15.8 14.7 L15.7 14.1 L14.1 13.3 L13.3 14.1 C12.1 13.6 11 12.5 10.5 11.3 L11.3 10.5 L10.5 8.9 Z",
                    "telefono": "M6.6 3.5 H9.2 L10.6 7.5 L8.6 9.1 A11 11 0 0 0 14.9 15.4 L16.5 13.4 L20.5 14.8 V17.4 A2 2 0 0 1 18.3 19.4 A16.5 16.5 0 0 1 4.6 5.7 A2 2 0 0 1 6.6 3.5 Z",
                    "calendario": "M5 6 H19 A1.5 1.5 0 0 1 20.5 7.5 V18.5 A1.5 1.5 0 0 1 19 20 H5 A1.5 1.5 0 0 1 3.5 18.5 V7.5 A1.5 1.5 0 0 1 5 6 Z M3.5 10.5 H20.5 M8 3.5 V7.5 M16 3.5 V7.5",
                    "foto":    "M4 7.5 H7 L8.6 5 H15.4 L17 7.5 H20 V19 H4 Z M15.5 13 A3.5 3.5 0 1 1 8.5 13 A3.5 3.5 0 1 1 15.5 13 Z",
                    "copiar":  "M8.5 8.5 H18.5 V19.5 H8.5 Z M5.5 15.5 V4.5 H15.5",
                    "caja":    "M12 3 L20 7.5 V16.5 L12 21 L4 16.5 V7.5 Z M4 7.5 L12 12 L20 7.5 M12 12 V21",
                    "git":     "M6.5 4.5 V19.5 M6.5 14 C6.5 10.5 9 9.5 14.5 9.5 M20 9.5 A2.5 2.5 0 1 1 15 9.5 A2.5 2.5 0 1 1 20 9.5 Z",
                    "gpu":     "M7 7 H17 V17 H7 Z M10 10 H14 V14 H10 Z M9.5 4 V7 M14.5 4 V7 M9.5 17 V20 M14.5 17 V20 M4 9.5 H7 M4 14.5 H7 M17 9.5 H20 M17 14.5 H20",
                    "bateria": "M3.5 8 H17.5 V16 H3.5 Z M20 10.5 V13.5 M6 10.5 V13.5",
                    "auriculares": "M4.5 15 V12 A7.5 7.5 0 0 1 19.5 12 V15 M4.5 14 H7.5 V19.5 H4.5 Z M16.5 14 H19.5 V19.5 H16.5 Z",
                    "sol":     "M16 12 A4 4 0 1 1 8 12 A4 4 0 1 1 16 12 Z M12 2.5 V4.5 M12 19.5 V21.5 M2.5 12 H4.5 M19.5 12 H21.5 M5.3 5.3 L6.7 6.7 M17.3 17.3 L18.7 18.7 M5.3 18.7 L6.7 17.3 M17.3 6.7 L18.7 5.3",
                    "solNube": "M9 6 A3.5 3.5 0 0 1 14.6 8 M9 2.5 V3.5 M4.6 4.6 L5.3 5.3 M3 9 H4 M8 19 H17 A3.5 3.5 0 0 0 17 12 A4.8 4.8 0 0 0 7.8 13.3 A2.9 2.9 0 0 0 8 19 Z",
                    "nube":    "M7 18.5 H17 A4 4 0 0 0 17 10.5 A5.5 5.5 0 0 0 6.4 12.1 A3.3 3.3 0 0 0 7 18.5 Z",
                    "lluvia":  "M7 14.5 H17 A3.6 3.6 0 0 0 17 7.3 A5 5 0 0 0 7.4 8.7 A3 3 0 0 0 7 14.5 Z M9 17.5 L8 20 M13 17.5 L12 20 M17 17.5 L16 20",
                    "nieve":   "M7 14.5 H17 A3.6 3.6 0 0 0 17 7.3 A5 5 0 0 0 7.4 8.7 A3 3 0 0 0 7 14.5 Z M9 18.5 V18.6 M12 20.5 V20.6 M15 18.5 V18.6",
                    "tormenta": "M7 14.5 H17 A3.6 3.6 0 0 0 17 7.3 A5 5 0 0 0 7.4 8.7 A3 3 0 0 0 7 14.5 Z M12.5 15.5 L10.5 19 H13.5 L11.5 22.5",
                    "niebla":  "M4 9 H20 M6 13 H18 M4 17 H20",
                    "musica":  "M9 17.5 V5.5 L19 3.5 V15.5 M9 17.5 A2.5 2.5 0 1 1 4 17.5 A2.5 2.5 0 1 1 9 17.5 Z M19 15.5 A2.5 2.5 0 1 1 14 15.5 A2.5 2.5 0 1 1 19 15.5 Z",
                    "abrir":   "M13.5 4.5 H19.5 V10.5 M19.5 4.5 L11 13 M17.5 14 V19.5 H4.5 V6.5 H10",
                    "carpeta": "M3.5 7 A1.5 1.5 0 0 1 5 5.5 H9.5 L11.5 7.5 H19 A1.5 1.5 0 0 1 20.5 9 V17.5 A1.5 1.5 0 0 1 19 19 H5 A1.5 1.5 0 0 1 3.5 17.5 Z",
                    "cerrar":  "M7 7 L17 17 M17 7 L7 17",
                    "apagar":  "M7.6 7.4 A6.6 6.6 0 1 0 16.4 7.4 M12 3.8 V11.6",
                    "reiniciar": "M19 12 A7 7 0 1 1 16.9 7 M17.6 3.4 V7.6 H13.4",
                    "enviar":  "M4 11.5 L20 4.5 L14.8 20 L11.4 13 Z M11.4 13 L20 4.5",
                    "borrar":  "M5 7 H19 M9.5 7 V4.5 H14.5 V7 M7 7 L8 20 H16 L17 7 M10.5 10.5 V16.5 M13.5 10.5 V16.5",
                    "candado": "M7 11 H17 V19.5 H7 Z M9 11 V8 A3 3 0 0 1 15 8 V11",
                    "movil":   "M8.5 3 H15.5 A1.8 1.8 0 0 1 17.3 4.8 V19.2 A1.8 1.8 0 0 1 15.5 21 H8.5 A1.8 1.8 0 0 1 6.7 19.2 V4.8 A1.8 1.8 0 0 1 8.5 3 Z M10.8 18 H13.2",
                    "sms":     "M5 4.5 H19 A2 2 0 0 1 21 6.5 V14.5 A2 2 0 0 1 19 16.5 H11 L6.5 20 V16.5 H5 A2 2 0 0 1 3 14.5 V6.5 A2 2 0 0 1 5 4.5 Z M7.5 9 H16.5 M7.5 12 H13",
                    "sinTimbre": "M6.5 16.5 V11 A5.5 5.5 0 0 1 15.4 6.7 M17.5 10.5 V16.5 H8.5 M10 19.5 A2 2 0 0 0 14 19.5 M4 4 L20 20",
                    "subir":   "M12 19 V5.5 M6.5 11 L12 5.5 L17.5 11",
                    "wifi":    "M3.5 9.5 A12 12 0 0 1 20.5 9.5 M6.5 12.8 A7.6 7.6 0 0 1 17.5 12.8 M9.4 16 A3.4 3.4 0 0 1 14.6 16 M12 19 V19.1",
                    "bluetooth": "M7 7.5 L17 16.5 L12 20.5 V3.5 L17 7.5 L7 16.5",
                    "web":     "M20.5 12 A8.5 8.5 0 1 1 3.5 12 A8.5 8.5 0 1 1 20.5 12 Z M3.5 12 H20.5 M12 3.5 C9.3 6.3 9.3 17.7 12 20.5 C14.7 17.7 14.7 6.3 12 3.5 Z",
                    "escribir": "M4 20 L5 15.5 L15.5 5 L19 8.5 L8.5 19 Z M13.5 7 L17 10.5",
                    "reloj":   "M20.5 12 A8.5 8.5 0 1 1 3.5 12 A8.5 8.5 0 1 1 20.5 12 Z M12 7 V12 L15 14",
                    "micro":   "M9 6.5 A3 3 0 0 1 15 6.5 V11.5 A3 3 0 0 1 9 11.5 Z M5.5 11 A6.5 6.5 0 0 0 18.5 11 M12 17.5 V20.5",
                    "mudo":    "M4 9.5 h3.5 L12 6 v12 L7.5 14.5 H4 Z M16 9.5 L21 14.5 M21 9.5 L16 14.5",
                    "luna":    "M19.5 14.5 A8 8 0 1 1 9.5 4.5 A6.5 6.5 0 0 0 19.5 14.5 Z",
                    "tema":    "M12 3.5 A8.5 8.5 0 1 0 12 20.5 Z M12 3.5 A8.5 8.5 0 1 1 12 20.5",
                    "globo":   "M12 3 A9 9 0 1 0 12 21 A9 9 0 1 0 12 3 Z M3 12 H21 M12 3 C8.5 6.5 8.5 17.5 12 21 M12 3 C15.5 6.5 15.5 17.5 12 21",
                    "cc":      "M6 5 H18 A3.5 3.5 0 0 1 21.5 8.5 V15.5 A3.5 3.5 0 0 1 18 19 H6 A3.5 3.5 0 0 1 2.5 15.5 V8.5 A3.5 3.5 0 0 1 6 5 Z M10.5 10.2 A2.4 2.4 0 1 0 10.5 13.8 M17 10.2 A2.4 2.4 0 1 0 17 13.8",
                    "ojo":     "M2.5 12 C5 7 8.5 5 12 5 C15.5 5 19 7 21.5 12 C19 17 15.5 19 12 19 C8.5 19 5 17 2.5 12 Z M14.5 12 A2.5 2.5 0 1 1 9.5 12 A2.5 2.5 0 1 1 14.5 12 Z M4 20 L20 4",
                    "ajustes": "M12 8.8 A3.2 3.2 0 1 1 12 15.2 A3.2 3.2 0 1 1 12 8.8 Z M12 3 V5.5 M12 18.5 V21 M3 12 H5.5 M18.5 12 H21 M5.6 5.6 L7.4 7.4 M16.6 16.6 L18.4 18.4 M5.6 18.4 L7.4 16.6 M16.6 7.4 L18.4 5.6"
                })[que] || "" }
            }
        }

        // (sin brillo arriba: es una muesca y se funde con el borde negro de la pantalla)
        Rectangle {
            visible: false
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        // reposo: la mariposa de Auraxia, discreta
        // puntitos de privacidad: naranja = micro, verde = cámara, rojo = grabando la pantalla
        component Puntos: Row {
            spacing: 4
            Repeater {
                model: [isla.oyente.estado === "activo" ? "#3FE0FF" : "",
                        isla.privacidad.micro ? "#ff9f0a" : "", isla.privacidad.camara ? "#30d158" : "",
                        isla.privacidad.pantalla ? "#ff453a" : ""].filter(c => c !== "")
                Rectangle { width: 6; height: 6; radius: 3; color: modelData
                    // el cian (atenta a «Auraxia») se queda quieto; los de privacidad laten
                    SequentialAnimation on opacity { loops: Animation.Infinite; running: modelData !== "#3FE0FF"
                        NumberAnimation { to: 0.55; duration: 1100; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 1100; easing.type: Easing.InOutSine } } }
            }
        }

        Capa { nombre: "reposo"
            Image {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: raiz.soloOyente ? -7 : (raiz.nPuntos ? -raiz.nPuntos * 5 : 0)
                source: raiz.mariposa; width: 15; height: 15; sourceSize: Qt.size(60, 60); smooth: true; mipmap: true
                opacity: 0.9
            }
            // solo «Oye Auraxia»: el puntito cian pegado a la mariposa; con los de privacidad, a la derecha
            Puntos { anchors.right: parent.right; anchors.rightMargin: raiz.soloOyente ? parent.width / 2 - 19 : 16
                anchors.verticalCenter: parent.verticalCenter }
        }
        // reposo con el ratón encima: acceso rápido a Auraxia (+ tiempo y hora de otras ciudades)
        Capa { nombre: "reposoEncima"
            Item {
                anchors.fill: parent
                Row {
                    id: filaAuraxia
                    x: 16; width: parent.width - 32; height: 30
                    y: raiz.hayEntorno ? 6 : 0
                    spacing: 8
                    Image { source: raiz.mariposa; width: 16; height: 16; sourceSize: Qt.size(64, 64); smooth: true; anchors.verticalCenter: parent.verticalCenter; mipmap: true }
                    Texto { id: preg; anchors.verticalCenter: parent.verticalCenter; text: "Pregúntale a Auraxia" }
                    Item { width: parent.width - 16 - preg.implicitWidth - atajo.implicitWidth - 16 - 1; height: 1 }
                    Texto { id: atajo; anchors.verticalCenter: parent.verticalCenter; text: "Super+A"; color: "#a9a9c8"; font.pixelSize: 12 }
                }
                Row {
                    visible: raiz.hayEntorno
                    x: 14; y: 40; spacing: 14
                    Row {
                        spacing: 6; visible: !!isla.entorno.temp
                        Icono { que: isla.entorno.icono || "sol"; lado: 16; grosor: 1.8; tinta: "#ffd166"; anchors.verticalCenter: parent.verticalCenter }
                        Texto { text: (isla.entorno.temp || "") + "°  " + (isla.entorno.ciudad || ""); font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Repeater {
                        model: isla.entorno.ciudades || []
                        Texto { text: modelData.nombre + "  " + modelData.hora; font.pixelSize: 12; color: "#b9b9d6"
                            anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
                    }
                }
            }
        }

        // Onda de cristal (recreación propia de «Beat Glass»): cada golpe de la música lanza un
        // anillo de luz por el cristal de la isla. Solo con la música sonando y a la vista.
        component OndaIsla: A.OndaCristal {
            anchors.fill: parent
            tinte: raiz.tinteClaro
            activa: isla.musica.sonando === true && raiz.capa === nombreCapa
            property string nombreCapa
            // recorte con la forma de la muesca (arriba recta, abajo redonda); sin ondas, sin capa
            layer.enabled: raiz.capa === nombreCapa
            layer.effect: MultiEffect { maskEnabled: true; maskSource: mascaraIsla
                maskThresholdMin: 0.5; maskSpreadAtMin: 0.5 }
        }
        Rectangle { id: mascaraIsla; anchors.fill: parent; visible: false; layer.enabled: true
            radius: pastilla.radius; topLeftRadius: 0; topRightRadius: 0 }
        Connections {
            target: isla
            function onGolpe(tipo, fuerza) {
                // solo con la isla abierta: en pequeña (30 px) apenas se vería y gastaría igual
                if (raiz.capa === "musicaGrande") ondaGrande.lanzar(tipo, fuerza)
            }
        }

        Capa { nombre: "musica"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 9
                Portada { lado: 17; anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 17 - ondasP.width - 18; anchors.verticalCenter: parent.verticalCenter
                    text: isla.musica.titulo || ""; opacity: 0.88 }
                Ondas { id: ondasP; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Capa { nombre: "musicaGrande"
            // tinte suave del color de la portada, de arriba (más fuerte) a abajo (nada)
            Rectangle {
                anchors.fill: parent
                topLeftRadius: 0; topRightRadius: 0; bottomLeftRadius: pastilla.radius; bottomRightRadius: pastilla.radius
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(raiz.tinte.r, raiz.tinte.g, raiz.tinte.b, 0.42) }
                    GradientStop { position: 0.55; color: Qt.rgba(raiz.tinte.r, raiz.tinte.g, raiz.tinte.b, 0.14) }
                    GradientStop { position: 1; color: Qt.rgba(raiz.tinte.r, raiz.tinte.g, raiz.tinte.b, 0.0) }
                }
            }
            // encima del tinte y debajo del texto: la onda pasa por el cristal sin tapar nada
            OndaIsla { id: ondaGrande; nombreCapa: "musicaGrande"
                origenX: width / 2; origenY: height - 31 }       // desde el botón de play
            Item {
                anchors.fill: parent
                // el cristal «late» un pelín con cada bombo
                scale: 1 + 0.006 * ondaGrande.pulso; transformOrigin: Item.Bottom
            Item {
                anchors.fill: parent; anchors.margins: 18; anchors.leftMargin: 22; anchors.rightMargin: 22
                Row {
                    id: cabecera; width: parent.width; spacing: 16
                    Portada { lado: 66 }
                    Column {
                        width: parent.width - 66 - 16 - ondasG.width - 16
                        anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Texto { width: parent.width; text: isla.musica.titulo || ""; font.pixelSize: 16; font.weight: Font.DemiBold }
                        Texto { width: parent.width; text: isla.musica.artista || ""; font.pixelSize: 14; color: "#a9a9c8"; font.weight: Font.Normal }
                    }
                    Ondas { id: ondasG; alto: 24; barras: 6; anchors.verticalCenter: parent.verticalCenter }
                }
                // progreso
                Row {
                    id: progreso; anchors.top: cabecera.bottom; anchors.topMargin: 13; width: parent.width; spacing: 10
                    property int pos: 0
                    property int dur: isla.musica.duracion || 0
                    function mmss(s) { s = Math.max(0, s); return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2) }
                    Timer { interval: 1000; repeat: true; triggeredOnStart: true
                        running: raiz.vista === "musicaGrande"
                        onTriggered: progreso.pos = isla.posicion() }
                    // los dos tiempos con el mismo ancho fijo: así la barra queda centrada y alineada
                    // con la portada (izquierda) y con las ondas (derecha)
                    Texto { width: 36; horizontalAlignment: Text.AlignLeft; text: progreso.mmss(progreso.pos); font.pixelSize: 11; color: "#8c8cab"; anchors.verticalCenter: parent.verticalCenter
                        font.features: { "tnum": 1 } }
                    Rectangle {
                        width: parent.width - 2 * 36 - 2 * parent.spacing; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.18)
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { height: parent.height; radius: 2.5; color: Qt.tint("white", Qt.rgba(raiz.tinteClaro.r, raiz.tinteClaro.g, raiz.tinteClaro.b, 0.35))
                            width: progreso.dur > 0 ? parent.width * Math.min(1, progreso.pos / progreso.dur) : 0
                            Behavior on width { NumberAnimation { duration: 900 } } }
                    }
                    Texto { width: 36; horizontalAlignment: Text.AlignRight; text: progreso.dur > 0 ? "-" + progreso.mmss(progreso.dur - progreso.pos) : ""; font.pixelSize: 11; color: "#8c8cab"; anchors.verticalCenter: parent.verticalCenter
                        font.features: { "tnum": 1 } }
                }
                Row {
                    // botones pegados abajo con el mismo margen que arriba, centrados en la isla
                    anchors.bottom: parent.bottom; anchors.bottomMargin: -6; anchors.horizontalCenter: parent.horizontalCenter; spacing: 38
                    component Boton: Item {
                        property string icono; property string orden; property real lado: 22
                        width: lado + 12; height: lado + 12
                        Icono { anchors.centerIn: parent; que: parent.icono; lado: parent.lado
                            scale: pulsa.pressed ? 0.82 : (sobre.hovered ? 1.12 : 1)
                            Behavior on scale { NumberAnimation { duration: 140 } } }
                        HoverHandler { id: sobre }
                        TapHandler { id: pulsa; onTapped: isla.accion(parent.orden) }
                    }
                    Boton { icono: "ant"; orden: "previous" }
                    // play/pausa que se transforma (barras <-> triángulo, 0,3 s)
                    Item {
                        width: 26 + 12; height: 26 + 12
                        A.PlayPausa { anchors.centerIn: parent; lado: 26; sonando: isla.musica.sonando === true
                            scale: pulsaPP.pressed ? 0.82 : (sobrePP.hovered ? 1.12 : 1)
                            Behavior on scale { NumberAnimation { duration: 140 } } }
                        HoverHandler { id: sobrePP }
                        TapHandler { id: pulsaPP; onTapped: isla.accion("play-pause") }
                    }
                    Boton { icono: "sig"; orden: "next" }
                }
            }
            }
        }

        component CabeceraAviso: Row {
            spacing: 13
            Rectangle {
                id: cuadro
                width: isla.aviso.imagen ? 66 : 42; height: 42; radius: 12
                anchors.verticalCenter: parent.verticalCenter
                color: isla.aviso.color || "#8b5cff"
                clip: true
                Icono { anchors.centerIn: parent; lado: 22; visible: !isla.aviso.imagen
                    que: ({"ok": "ok", "alerta": "alerta", "bolt": "rayo"})[isla.aviso.icono] || isla.aviso.icono || "rayo" }
                Image { anchors.fill: parent; visible: !!isla.aviso.imagen; source: isla.aviso.imagen || ""
                    fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 200 }
            }
            Column {
                width: parent.width - cuadro.width - 13; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Texto { width: parent.width; text: isla.aviso.titulo || ""; font.pixelSize: 14; font.weight: Font.DemiBold }
                Texto { width: parent.width; text: isla.aviso.texto || ""; font.pixelSize: 13; color: "#c5c5df"; font.weight: Font.Normal
                    visible: text !== "" }
            }
        }
        component BotonPastilla: Rectangle {
            property string texto
            property bool principal: false
            signal pulsado()
            height: 30; radius: 15
            width: Math.max(84, et.implicitWidth + 30)
            color: principal ? (isla.aviso.color || "#8b5cff") : (sobreB.hovered ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.13))
            scale: pulsaB.pressed ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            Texto { id: et; anchors.centerIn: parent; text: parent.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
            HoverHandler { id: sobreB; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: pulsaB; onTapped: parent.pulsado() }
        }

        Capa { nombre: "aviso"
            CabeceraAviso { anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 18 }
        }

        Capa { nombre: "avisoBotones"
            Item {
                anchors.fill: parent; anchors.margins: 16; anchors.leftMargin: 18; anchors.rightMargin: 18
                CabeceraAviso { width: parent.width; height: 48 }
                Row {
                    anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 8
                    Repeater {
                        model: isla.aviso.botones || []
                        BotonPastilla { texto: modelData.texto; principal: index === 0
                            onPulsado: isla.accion("boton:" + modelData.id) }
                    }
                }
            }
        }

        // «Copiado: ...» un momento
        Capa { nombre: "copiado"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 8
                Icono { que: "copiar"; lado: 14; grosor: 2; tinta: "#c9b8ff"; anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 22; anchors.verticalCenter: parent.verticalCenter
                    text: "Copiado: " + (isla.aviso.texto || "") }
            }
        }

        // llamada en curso (WhatsApp o tu móvil): tiempo y, al tocar, vuelve a la llamada
        Capa { nombre: "llamada"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 8
                Rectangle { width: 18; height: 18; radius: 9; color: isla.llamada.app === "WhatsApp" || !isla.llamada.app ? "#25d366" : "#30c85a"; anchors.verticalCenter: parent.verticalCenter
                    Icono { anchors.centerIn: parent; que: "telefono"; lado: 11; grosor: 2.2; tinta: "white" } }
                Texto { id: llamadaT; anchors.verticalCenter: parent.verticalCenter; text: isla.llamada.app || "WhatsApp"; color: "#7ef0a8"
                    elide: Text.ElideRight; width: Math.min(implicitWidth, 150) }
                Item { width: parent.width - 18 - llamadaT.width - reloj.width - ondasL.width - 32; height: 1 }
                Ondas { id: ondasL; alto: 11; barras: 4; activas: raiz.vista === "llamada"; tinta: "#7ef0a8"; anchors.verticalCenter: parent.verticalCenter }
                Texto { id: reloj; anchors.verticalCenter: parent.verticalCenter; font.features: { "tnum": 1 }
                    property int seg: 0
                    text: Math.floor(seg / 60) + ":" + ("0" + (seg % 60)).slice(-2)
                    Timer { interval: 500; repeat: true; triggeredOnStart: true; running: raiz.vista === "llamada"
                        onTriggered: reloj.seg = Math.max(0, Math.floor(Date.now() / 1000 - (isla.llamada.desde || 0))) } }
            }
        }

        // ---------- tu móvil (puente_movil.py) ----------
        component CuadroMovil: Rectangle {
            property string que: "movil"
            property real lado: 46
            width: lado; height: lado; radius: lado * 0.27
            gradient: Gradient {
                GradientStop { position: 0; color: "#46d97f" }
                GradientStop { position: 1; color: "#1fae55" }
            }
            Icono { anchors.centerIn: parent; que: parent.que; lado: parent.lado * 0.5; grosor: 2; tinta: "white" }
        }
        component Tecla: Rectangle {
            property string texto
            height: 22; width: Math.max(24, tt.implicitWidth + 12); radius: 6
            color: Qt.rgba(1, 1, 1, 0.14); border.color: Qt.rgba(1, 1, 1, 0.10)
            Texto { id: tt; anchors.centerIn: parent; text: parent.texto; font.pixelSize: 12; font.weight: Font.DemiBold }
        }
        component BotonRedondo: Column {
            property string icono
            property string texto
            property color fondo: Qt.rgba(1, 1, 1, 0.14)
            property real giro: 0
            property bool apagado: false
            signal pulsado()
            spacing: 5
            opacity: apagado ? 0.4 : 1
            Rectangle {
                width: 44; height: 44; radius: 22; color: parent.fondo
                anchors.horizontalCenter: parent.horizontalCenter
                scale: pulsaR.pressed ? 0.9 : (sobreR.hovered ? 1.07 : 1)
                Behavior on scale { NumberAnimation { duration: 120 } }
                Icono { anchors.centerIn: parent; que: parent.parent.icono; lado: 21; grosor: 2; tinta: "white"
                    rotation: parent.parent.giro }
                HoverHandler { id: sobreR; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: pulsaR; onTapped: if (!parent.parent.apagado) parent.parent.pulsado() }
            }
            Texto { anchors.horizontalCenter: parent.horizontalCenter; text: parent.texto; font.pixelSize: 11
                color: Qt.rgba(1, 1, 1, 0.72) }
        }

        // «Copiado en tu S24 Ultra»: lo copiaste en el móvil y ya está en el PC
        Capa { nombre: "movilCopiado"
            Row {
                anchors.fill: parent; anchors.leftMargin: 26; anchors.rightMargin: 26; anchors.topMargin: 8
                spacing: 14
                CuadroMovil { anchors.verticalCenter: parent.verticalCenter }
                Column {
                    width: parent.width - 46 - teclas.width - 28; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Texto { width: parent.width; text: isla.movil.titulo || ""; font.pixelSize: 15; font.weight: Font.DemiBold }
                    Texto { width: parent.width; text: isla.movil.texto || ""; font.family: "JetBrains Mono"
                        font.pixelSize: 12; color: Qt.rgba(1, 1, 1, 0.66) }
                }
                Column {
                    id: teclas; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Row { spacing: 4; anchors.horizontalCenter: parent.horizontalCenter
                        Tecla { texto: "Ctrl" } Tecla { texto: "V" } }
                    Texto { anchors.horizontalCenter: parent.horizontalCenter; text: "para pegar"; font.pixelSize: 11
                        color: Qt.rgba(1, 1, 1, 0.55) }
                }
            }
        }

        // te están llamando al móvil: Rechazar / Silenciar / Responder
        Capa { nombre: "movilLlamada"
            Row {
                anchors.fill: parent; anchors.leftMargin: 30; anchors.rightMargin: 28; anchors.topMargin: 6
                spacing: 16
                Item {
                    width: 62; height: 62; anchors.verticalCenter: parent.verticalCenter
                    // ondas que laten mientras suena
                    Repeater { model: 2
                        Rectangle { anchors.centerIn: parent; width: 62; height: 62; radius: 31; color: "transparent"
                            border.width: 2; border.color: "#34c759"
                            property real f: 0
                            scale: 1 + f * 0.38; opacity: (1 - f) * 0.55
                            SequentialAnimation on f { running: raiz.vista === "movilLlamada" && !isla.movil.silenciada
                                loops: Animation.Infinite
                                PauseAnimation { duration: index * 700 }
                                NumberAnimation { from: 0; to: 1; duration: 1400; easing.type: Easing.OutCubic } } } }
                    Rectangle {
                        anchors.fill: parent; radius: 31
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#ff9a6b" }
                            GradientStop { position: 1; color: "#e24c8a" }
                        }
                        Text { anchors.centerIn: parent; text: isla.movil.iniciales || "?"; color: "white"
                            font.family: "Sora"; font.pixelSize: 22; font.weight: Font.DemiBold }
                    }
                }
                Column {
                    width: parent.width - 62 - botonesL.width - 32; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Text { width: parent.width; text: isla.movil.nombre || ""; color: "white"; elide: Text.ElideRight
                        font.family: "Sora"; font.pixelSize: 19; font.weight: Font.DemiBold }
                    Row { spacing: 6
                        Icono { que: "movil"; lado: 13; grosor: 1.8; tinta: Qt.rgba(1, 1, 1, 0.62); anchors.verticalCenter: parent.verticalCenter }
                        Texto { text: isla.movil.botones === false ? "Abre «Mi móvil» para contestar desde el PC"
                                    : isla.movil.silenciada ? "Sin timbre · sigue en tu móvil" : "Llamada en tu móvil"
                            font.pixelSize: 12; color: Qt.rgba(1, 1, 1, 0.62) } }
                }
                Row {
                    id: botonesL; spacing: 16; anchors.verticalCenter: parent.verticalCenter
                    BotonRedondo { icono: "telefono"; giro: 135; texto: "Rechazar"; fondo: "#ff3b30"; apagado: isla.movil.botones === false
                        onPulsado: isla.accion("movil:rechazar") }
                    BotonRedondo { icono: "sinTimbre"; texto: "Silenciar"; apagado: !!isla.movil.silenciada || isla.movil.botones === false
                        onPulsado: isla.accion("movil:silenciar") }
                    BotonRedondo { icono: "telefono"; texto: "Responder"; fondo: "#34c759"; apagado: isla.movil.botones === false
                        onPulsado: isla.accion("movil:responder") }
                }
            }
        }

        // SMS del móvil: se lee y se contesta aquí (Intro envía, Esc lo deja)
        Capa { nombre: "movilSms"
            Item {
                anchors.fill: parent; anchors.leftMargin: 26; anchors.rightMargin: 26; anchors.topMargin: 18
                Row {
                    id: cabSms; width: parent.width; spacing: 14
                    CuadroMovil { que: "sms"; lado: 44 }
                    Column {
                        width: parent.width - 58; spacing: 4
                        Row { width: parent.width
                            Texto { width: parent.width - horaSms.width; text: isla.movil.titulo || ""; font.pixelSize: 15; font.weight: Font.DemiBold }
                            Texto { id: horaSms; text: "SMS · ahora"; font.pixelSize: 12; color: Qt.rgba(1, 1, 1, 0.5) } }
                        Text { width: parent.width; text: isla.movil.texto || ""; color: Qt.rgba(1, 1, 1, 0.78)
                            font.family: "Inter"; font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: 2
                            elide: Text.ElideRight; lineHeight: 1.1 }
                    }
                }
                Row {
                    visible: !!isla.movil.puedeResponder
                    anchors.left: parent.left; anchors.leftMargin: 58; anchors.right: parent.right
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 18; spacing: 10
                    Rectangle {
                        width: parent.width - 48; height: 38; radius: 19
                        color: Qt.rgba(1, 1, 1, 0.10); border.color: campoSms.activeFocus ? "#9a7bff" : Qt.rgba(1, 1, 1, 0.14)
                        TextInput {
                            id: campoSms
                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter; clip: true
                            color: "white"; font.family: "Inter"; font.pixelSize: 13; selectionColor: "#7b4dff"
                            property bool avisado: false
                            onActiveFocusChanged: if (activeFocus && !avisado) { avisado = true; isla.accion("movil:escribiendo") }
                            onAccepted: if (text.trim() !== "") { isla.accion("movil:responder:" + text); text = ""; avisado = false }
                            Keys.onEscapePressed: { text = ""; avisado = false; isla.accion("movil:cerrar") }
                            Text { anchors.verticalCenter: parent.verticalCenter; visible: !parent.text && !parent.activeFocus
                                text: "Responder…"; color: Qt.rgba(1, 1, 1, 0.45); font.family: "Inter"; font.pixelSize: 13 }
                            TapHandler { onTapped: campoSms.forceActiveFocus() }
                        }
                    }
                    Rectangle {
                        width: 38; height: 38; radius: 19; color: campoSms.text.trim() ? "#8b5cff" : Qt.rgba(1, 1, 1, 0.14)
                        Icono { anchors.centerIn: parent; que: "subir"; lado: 18; grosor: 2.2; tinta: "white" }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: campoSms.accepted() }
                    }
                }
            }
        }

        // código de verificación de un SMS, en grande y con «Copiar»
        Capa { nombre: "movilCodigo"
            Row {
                anchors.fill: parent; anchors.leftMargin: 22; anchors.rightMargin: 22; anchors.topMargin: 6
                spacing: 13
                CuadroMovil { que: "sms"; lado: 40; anchors.verticalCenter: parent.verticalCenter }
                Column {
                    width: parent.width - 40 - botonCod.width - 26; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Texto { width: parent.width; text: isla.movil.origen || "Código"; font.pixelSize: 12; color: Qt.rgba(1, 1, 1, 0.6) }
                    Text { text: isla.movil.codigo || ""; color: "white"; font.family: "JetBrains Mono"; font.pixelSize: 19
                        font.weight: Font.DemiBold; font.letterSpacing: 2 }
                }
                Rectangle {
                    id: botonCod; anchors.verticalCenter: parent.verticalCenter
                    height: 30; radius: 15; width: filaCod.implicitWidth + 28; color: "#8b5cff"
                    scale: pulsaCod.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Row { id: filaCod; anchors.centerIn: parent; spacing: 6
                        Icono { que: "copiar"; lado: 14; grosor: 2; tinta: "white"; anchors.verticalCenter: parent.verticalCenter }
                        Texto { text: "Copiar"; font.pixelSize: 13; font.weight: Font.DemiBold } }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { id: pulsaCod; onTapped: isla.accion("movil:copiar-codigo") }
                }
            }
        }

        // tareas largas: git, instalaciones, Docker, GPU...
        Capa { nombre: "progreso"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 9
                Icono { que: isla.progreso.icono || "rayo"; lado: 14; grosor: 2; tinta: isla.progreso.icono === "gpu" ? "#76e39b" : "#7dd3fc"
                    anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 14 - derecha.width - 18; anchors.verticalCenter: parent.verticalCenter
                    text: isla.progreso.texto || "" }
                Row {
                    id: derecha; spacing: 8; anchors.verticalCenter: parent.verticalCenter
                    // con porcentaje (GPU): barra; sin él: tiempo que lleva + anillo que gira
                    Texto { id: tiempoP; anchors.verticalCenter: parent.verticalCenter; color: "#8c8cab"; font.features: { "tnum": 1 }
                        property int seg: 0
                        text: (isla.progreso.porcentaje >= 0) ? Math.round(isla.progreso.porcentaje) + " %"
                              : Math.floor(seg / 60) + ":" + ("0" + (seg % 60)).slice(-2)
                        Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: raiz.vista === "progreso"
                            onTriggered: tiempoP.seg = Math.max(0, Math.floor(Date.now() / 1000 - (isla.progreso.desde || 0))) } }
                    // barra viva: con porcentaje se llena; sin él, un trozo va y viene
                    A.BarraViva { width: 64; height: 5; anchors.verticalCenter: parent.verticalCenter
                        visible: raiz.capa === "progreso"
                        estilo: raiz.estiloBarra; vivo: raiz.barraViva
                        valor: raiz.pctProgreso >= 0 ? raiz.pctProgreso / 100 : -1 }
                }
            }
        }

        // dictado por voz (Super+D): micro rojo + onda con la voz real + tiempo
        Capa { nombre: "dictado"
            Row {
                id: filaDict
                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 16; spacing: 10
                readonly property bool escucha: isla.dictado.estado === "escuchando"
                Forma {
                    width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                    relleno: filaDict.escucha ? "#FF453A" : "transparent"
                    Icono { anchors.centerIn: parent; visible: filaDict.escucha; que: "micro"; lado: 14; grosor: 2.2 }
                    // escribiendo: anillo que gira
                    Shape {
                        visible: !filaDict.escucha
                        anchors.centerIn: parent; width: 18; height: 18
                        preferredRendererType: Shape.CurveRenderer
                        RotationAnimation on rotation { running: raiz.vista === "dictado"; from: 0; to: 360; duration: 1000; loops: Animation.Infinite }
                        ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.2); strokeWidth: 2.4; fillColor: "transparent"
                            PathAngleArc { centerX: 9; centerY: 9; radiusX: 7.5; radiusY: 7.5; startAngle: 0; sweepAngle: 360 } }
                        ShapePath { strokeColor: "#A58BFF"; strokeWidth: 2.4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                            PathAngleArc { centerX: 9; centerY: 9; radiusX: 7.5; radiusY: 7.5; startAngle: -90; sweepAngle: 110 } }
                    }
                    SequentialAnimation on scale { running: raiz.vista === "dictado" && filaDict.escucha; loops: Animation.Infinite
                        NumberAnimation { to: 1.08; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine } }
                }
                Texto { id: dictT; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; font.weight: Font.DemiBold
                    text: filaDict.escucha ? "Escuchando…" : "Escribiendo…" }
                // onda: cada barra es el volumen real del micro (cian → violeta → magenta)
                Item {
                    width: parent.width - 24 - dictT.implicitWidth - dictS.implicitWidth - 30; height: 24
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: filaDict.escucha ? 1 : 0.25
                    Row {
                        anchors.centerIn: parent; spacing: 3
                        Repeater {
                            model: 16
                            Rectangle {
                                required property int index
                                readonly property var nv: isla.dictado.niveles || []
                                width: 3.5; radius: 1.75; antialiasing: true; anchors.verticalCenter: parent.verticalCenter
                                height: 4 + 20 * Math.min(1, nv.length ? (nv[index % nv.length] || 0) : 0)
                                Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                                gradient: Gradient {
                                    GradientStop { position: 0; color: "#3FE0FF" }
                                    GradientStop { position: 0.55; color: "#8B5CFF" }
                                    GradientStop { position: 1; color: "#E040FB" }
                                }
                            }
                        }
                    }
                }
                Texto { id: dictS; anchors.verticalCenter: parent.verticalCenter; color: "#9a9ab5"; font.pixelSize: 12
                    font.features: { "tnum": 1 }
                    text: { const s = isla.dictado.seg || 0; return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2) } }
            }
        }
        Capa { nombre: "dictadoHecho"
            Row {
                anchors.centerIn: parent; spacing: 9
                Forma { width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter
                    horizontal: true; colores: ["#3FE0FF", "#8B5CFF"]
                    Icono { anchors.centerIn: parent; que: "ok"; lado: 12; grosor: 2.6 } }
                Texto { anchors.verticalCenter: parent.verticalCenter
                    text: (isla.dictado.palabras || 0) === 0 ? "No he oído nada"
                          : "Escrito · " + isla.dictado.palabras + (isla.dictado.palabras === 1 ? " palabra" : " palabras") }
            }
        }

        // Auraxia usando el PC: mariposa que late + «Parar»
        Capa { nombre: "control"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 14; spacing: 9
                Image { source: raiz.mariposa; width: 16; height: 16; sourceSize: Qt.size(64, 64); smooth: true; mipmap: true
                    anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity { running: raiz.vista === "control"; loops: Animation.Infinite
                        NumberAnimation { to: 0.45; duration: 650; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine } } }
                Texto { width: parent.width - 16 - parar.width - 18; anchors.verticalCenter: parent.verticalCenter
                    text: isla.control.texto || "Auraxia está usando el PC" }
                Forma {
                    id: parar; width: pararT.implicitWidth + 20; height: 22
                    anchors.verticalCenter: parent.verticalCenter
                    relleno: pulsaParar.pressed ? "#5b3fc4" : (hoverParar.hovered ? "#4a3596" : Qt.rgba(165/255, 139/255, 1, 0.22))
                    Texto { id: pararT; anchors.centerIn: parent; text: "Parar"; color: "#d6caff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    HoverHandler { id: hoverParar }
                    TapHandler { id: pulsaParar; onTapped: isla.accion("parar-control") }
                }
            }
        }


        // ---------- órdenes por voz (Super+Mayús+D): te escucho → «lo que has dicho» → hecho
        Capa { nombre: "orden"
            Item {
                anchors.fill: parent
                readonly property string est: isla.orden.estado || ""
                // te escucho: mariposa que late con un halo + onda con la voz real + tiempo
                Row {
                    id: filaOrden
                    visible: parent.est === "escuchando"
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 16; spacing: 10
                    Item {
                        width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                        Forma { anchors.fill: parent; relleno: Qt.rgba(139/255, 92/255, 1, 0.35)
                            radio: 12; opacity: 0.8
                            SequentialAnimation on opacity { running: raiz.vista === "orden" && filaOrden.visible; loops: Animation.Infinite
                                NumberAnimation { to: 0.3; duration: 700; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 0.9; duration: 700; easing.type: Easing.InOutSine } } }
                        Image { anchors.centerIn: parent; source: raiz.mariposa; width: 20; height: 20; sourceSize: Qt.size(80, 80)
                            smooth: true; mipmap: true
                            SequentialAnimation on scale { running: raiz.vista === "orden" && filaOrden.visible; loops: Animation.Infinite
                                NumberAnimation { to: 1.1; duration: 700; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine } } }
                    }
                    Texto { id: ordenT; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; font.weight: Font.DemiBold
                        text: isla.orden.titulo || "Te escucho…" }
                    Item {
                        width: parent.width - 24 - ordenT.implicitWidth - ordenS.implicitWidth - 30; height: 24
                        anchors.verticalCenter: parent.verticalCenter
                        Row {
                            anchors.centerIn: parent; spacing: 3
                            Repeater {
                                model: 16
                                Rectangle {
                                    required property int index
                                    readonly property var nv: isla.orden.niveles || []
                                    width: 3.5; radius: 1.75; antialiasing: true; anchors.verticalCenter: parent.verticalCenter
                                    height: 4 + 20 * Math.min(1, nv.length ? (nv[index % nv.length] || 0) : 0)
                                    Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                                    gradient: Gradient {
                                        GradientStop { position: 0; color: "#3FE0FF" }
                                        GradientStop { position: 0.55; color: "#8B5CFF" }
                                        GradientStop { position: 1; color: "#E040FB" }
                                    }
                                }
                            }
                        }
                    }
                    Texto { id: ordenS; anchors.verticalCenter: parent.verticalCenter; color: "#9a9ab5"; font.pixelSize: 12
                        font.features: { "tnum": 1 }
                        text: { const s = isla.orden.seg || 0; return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2) } }
                }
                // te ha entendido: anillo que gira + «lo que has dicho»
                Row {
                    visible: parent.est === "pensando"
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 10
                    Shape {
                        anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18
                        preferredRendererType: Shape.CurveRenderer
                        RotationAnimation on rotation { running: raiz.vista === "orden"; from: 0; to: 360; duration: 1000; loops: Animation.Infinite }
                        ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.2); strokeWidth: 2.4; fillColor: "transparent"
                            PathAngleArc { centerX: 9; centerY: 9; radiusX: 7.5; radiusY: 7.5; startAngle: 0; sweepAngle: 360 } }
                        ShapePath { strokeColor: "#A58BFF"; strokeWidth: 2.4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                            PathAngleArc { centerX: 9; centerY: 9; radiusX: 7.5; radiusY: 7.5; startAngle: -90; sweepAngle: 110 } }
                    }
                    Texto { width: parent.width - 28; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                        font.pixelSize: 14; color: "#d8d6ee"
                        text: isla.orden.texto ? "«" + isla.orden.texto + "»" : "Pensando…" }
                }
                // órdenes largas: Auraxia hace los pasos con la IA del PC; «Parar» lo corta
                Row {
                    visible: parent.est === "trabajando"
                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 14; spacing: 9
                    Image { source: raiz.mariposa; width: 16; height: 16; sourceSize: Qt.size(64, 64); smooth: true; mipmap: true
                        anchors.verticalCenter: parent.verticalCenter
                        SequentialAnimation on opacity { running: raiz.vista === "orden"; loops: Animation.Infinite
                            NumberAnimation { to: 0.45; duration: 650; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine } } }
                    Texto { width: parent.width - 16 - pararO.width - 18; anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight; font.pixelSize: 14; font.weight: Font.DemiBold
                        text: isla.orden.texto || "Auraxia está en ello…" }
                    Forma {
                        id: pararO; width: pararOT.implicitWidth + 20; height: 22
                        anchors.verticalCenter: parent.verticalCenter
                        relleno: pulsaPararO.pressed ? "#5b3fc4" : (hoverPararO.hovered ? "#4a3596" : Qt.rgba(165/255, 139/255, 1, 0.22))
                        Texto { id: pararOT; anchors.centerIn: parent; text: "Parar"; color: "#d6caff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        HoverHandler { id: hoverPararO; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: pulsaPararO; onTapped: isla.accion("parar-orden") }
                    }
                }
            }
        }
        // hecho: icono de la app (o de lo que se ha hecho) + frase corta; si no ha podido, en naranja
        Capa { nombre: "ordenHecha"
            Row {
                anchors.centerIn: parent; spacing: 9
                readonly property string ico: isla.orden.icono || "ok"
                readonly property bool fallo: isla.orden.estado === "error"
                readonly property bool conApp: !fallo && !!isla.orden.app
                readonly property bool appVisible: conApp && icoApp.status === Image.Ready
                Image { id: icoApp; visible: parent.conApp && status === Image.Ready; width: 20; height: 20
                    anchors.verticalCenter: parent.verticalCenter
                    source: parent.conApp ? "image://icono/" + isla.orden.app : ""; sourceSize: Qt.size(64, 64)
                    smooth: true; mipmap: true }
                Image { visible: !parent.fallo && parent.ico === "auraxia"; width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter
                    source: raiz.mariposa; sourceSize: Qt.size(72, 72); smooth: true; mipmap: true }
                Forma { visible: !parent.appVisible && (parent.fallo || parent.ico !== "auraxia")
                    width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter
                    horizontal: true
                    colores: parent.fallo ? ["#FF9F0A", "#FF9F0A"] : ["#3FE0FF", "#8B5CFF"]
                    Icono { anchors.centerIn: parent; grosor: 2.4
                        readonly property string q: parent.parent.fallo ? "alerta"
                            : ({"siguiente": "sig", "anterior": "ant", "pausa": "pausa", "play": "play", "musica": "musica",
                                "mudo": "mudo", "volumen": "volumen", "brillo": "sol", "oscuro": "luna", "claro": "sol",
                                "luna": "luna", "carpeta": "carpeta", "captura": "foto", "web": "web", "app": "abrir",
                                "wifi": "wifi", "bluetooth": "bluetooth", "candado": "candado", "escribir": "escribir",
                                "reloj": "reloj", "apagar": "apagar", "reiniciar": "reiniciar", "salir": "apagar",
                                "no": "cerrar", "papelera": "borrar", "ajustes": "ajustes", "cerrar": "cerrar"})[parent.parent.ico] || "ok"
                        que: q
                        lado: (q === "sig" || q === "ant" || q === "play" || q === "pausa") ? 10 : 12 }
                }
                Texto { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; font.weight: Font.DemiBold
                    text: { const t = isla.orden.texto || ""; const i = t.indexOf(" · "); return i > 0 ? t.slice(0, i) : t } }
                // «Siguiente · Canción — Artista»: lo que suena, más suave
                Texto { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; color: "#a9a9c8"
                    readonly property string t: isla.orden.texto || ""
                    visible: t.indexOf(" · ") > 0
                    text: visible ? "· " + t.slice(t.indexOf(" · ") + 3) : "" }
            }
        }
        // antes de algo serio (apagar, borrar, enviar...): pregunta; se responde con la voz o los botones
        Capa { nombre: "ordenConfirmar"
            Item {
                id: conf
                anchors.fill: parent; anchors.margins: 16; anchors.leftMargin: 18; anchors.rightMargin: 18
                property real ahora: Date.now() / 1000
                Timer { interval: 200; repeat: true; running: raiz.vista === "ordenConfirmar"; triggeredOnStart: true
                    onTriggered: conf.ahora = Date.now() / 1000 }
                readonly property real total: isla.confirmar.segundos || 20
                readonly property real quedan: Math.max(0, total - (ahora - (isla.confirmar.desde || ahora)))
                readonly property bool rojo: ["apagar", "reiniciar", "borrar"].indexOf(isla.confirmar.icono || "") >= 0
                Row {
                    spacing: 13; width: parent.width
                    Forma {
                        id: cuadroC; width: 42; height: 42; radio: 12
                        relleno: conf.rojo ? "#FF453A" : "#8b5cff"
                        Icono { anchors.centerIn: parent; lado: 22; grosor: 2.4; que: isla.confirmar.icono || "alerta" }
                    }
                    Column {
                        width: parent.width - 42 - 13; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Texto { width: parent.width; elide: Text.ElideRight; text: isla.confirmar.pregunta || "¿Lo hago?"
                            font.pixelSize: 15; font.weight: Font.DemiBold }
                        Row {
                            spacing: 6
                            Icono { que: "micro"; lado: 13; grosor: 1.8; tinta: "#FF453A"; anchors.verticalCenter: parent.verticalCenter
                                SequentialAnimation on opacity { running: raiz.vista === "ordenConfirmar"; loops: Animation.Infinite
                                    NumberAnimation { to: 0.4; duration: 650; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine } } }
                            Texto { text: "Di «sí» o pulsa un botón"; font.pixelSize: 13; font.weight: Font.Normal; color: "#c5c5df" }
                        }
                    }
                }
                // cuenta atrás: si no respondes, no se hace
                Column {
                    anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.bottomMargin: 2; spacing: 5
                    Texto { text: "Se cancela en " + Math.ceil(conf.quedan) + " s"; font.pixelSize: 11; color: "#8c8cab"
                        font.features: { "tnum": 1 } }
                    Forma { width: 150; height: 4; radio: 2; relleno: Qt.rgba(1, 1, 1, 0.14)
                        Forma { width: Math.max(4, 150 * conf.quedan / conf.total); height: 4; radio: 2; relleno: "#c5c5df" } }
                }
                Row {
                    anchors.bottom: parent.bottom; anchors.right: parent.right; spacing: 8
                    BotonConf { texto: "Cancelar"; onPulsado: isla.accion("orden-no") }
                    BotonConf { texto: isla.confirmar.boton || "Sí"; principal: true; onPulsado: isla.accion("orden-si") }
                }
            }
        }
        component BotonConf: Forma {
            property string texto
            property bool principal: false
            signal pulsado()
            height: 30; radio: 15
            width: Math.max(96, etC.implicitWidth + 36)
            relleno: principal ? ((["apagar", "reiniciar", "borrar"].indexOf(isla.confirmar.icono || "") >= 0) ? "#FF453A" : "#8b5cff")
                               : (sobreC.hovered ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.13))
            scale: pulsaC.pressed ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            Texto { id: etC; anchors.centerIn: parent; text: parent.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
            HoverHandler { id: sobreC; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: pulsaC; onTapped: parent.pulsado() }
        }

        // temporizador Foco
        Capa { nombre: "foco"
            Row {
                id: filaFoco
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 8
                property int quedan: 0
                // el Foco es naranja; los modos de Aurora traen su nombre y su color (examen, concentración)
                readonly property color color: isla.foco.color || "#ff9f0a"
                Timer { interval: 500; repeat: true; triggeredOnStart: true; running: raiz.vista === "foco"
                    onTriggered: parent.quedan = Math.max(0, Math.round((isla.foco.fin || 0) - Date.now() / 1000)) }
                Shape {
                    width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: Qt.rgba(filaFoco.color.r, filaFoco.color.g, filaFoco.color.b, 0.25); strokeWidth: 2.6; fillColor: "transparent"
                        PathAngleArc { centerX: 8; centerY: 8; radiusX: 6.5; radiusY: 6.5; startAngle: 0; sweepAngle: 360 } }
                    ShapePath { strokeColor: filaFoco.color; strokeWidth: 2.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 8; centerY: 8; radiusX: 6.5; radiusY: 6.5; startAngle: -90
                            sweepAngle: -360 * filaFoco.quedan / Math.max(1, isla.foco.total || 1500) } }
                }
                Texto { id: focoT; text: isla.foco.nombre || "Foco"; color: Qt.lighter(filaFoco.color, 1.35); anchors.verticalCenter: parent.verticalCenter }
                Item { width: parent.width - 16 - focoT.implicitWidth - focoR.width - 26; height: 1 }
                Texto { id: focoR; anchors.verticalCenter: parent.verticalCenter; font.features: { "tnum": 1 }
                    text: {
                        var s = parent.quedan, h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
                        return (h > 0 ? h + ":" + ("0" + m).slice(-2) : m) + ":" + ("0" + (s % 60)).slice(-2)
                    } }
            }
        }

        // volumen (o brillo, si se mueve desde el Centro de control)
        Capa { nombre: "volumen"
            Row {
                id: filaNivel
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 10
                readonly property bool brillo: isla.nivel.que === "brillo"
                readonly property bool mudo: isla.nivel.que !== "brillo" && isla.volumen.silencio === true
                readonly property int valor: brillo ? (isla.nivel.valor || 0) : (isla.volumen.valor || 0)
                Item { width: 15; height: 15; anchors.verticalCenter: parent.verticalCenter
                    opacity: filaNivel.mudo ? 0.7 : 1
                    Icono { que: "sol"; lado: 15; grosor: 1.8; visible: filaNivel.brillo }
                    // las ondas se apagan y sale la X al silenciar
                    A.Altavoz { lado: 15; grosor: 2; visible: !filaNivel.brillo; mudo: filaNivel.mudo; nivel: filaNivel.valor } }
                Forma {
                    width: parent.width - 15 - 38 - 20; height: 5; radio: 2.5; relleno: Qt.rgba(1, 1, 1, 0.2)
                    anchors.verticalCenter: parent.verticalCenter
                    Forma { id: rellenoNivel; height: parent.height; radio: 2.5; relleno: filaNivel.mudo ? "#6b6b85" : "white"
                        width: Math.max(5, parent.width * Math.min(1, filaNivel.valor / 100))
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
                    // lupa de cristal en la punta: se hincha al cambiar el nivel y vuelve
                    Item {
                        id: lupaNivel
                        property real v: 0
                        width: 14 + 8 * v; height: 10 + 6 * v
                        x: Math.max(0, Math.min(parent.width - width, rellenoNivel.width - width / 2))
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.fill: parent; radius: height / 2; antialiasing: true
                            color: Qt.rgba(1, 1, 1, 0.92 - 0.8 * lupaNivel.v)
                            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.5 + 0.45 * lupaNivel.v) }
                        Rectangle { x: parent.height * 0.3; width: parent.width - 2 * x; y: 1.5; height: parent.height * 0.36
                            radius: height / 2; opacity: lupaNivel.v
                            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.85) }
                                                 GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) } } }
                        SequentialAnimation { id: animLupa
                            NumberAnimation { target: lupaNivel; property: "v"; to: 1; duration: 140; easing.type: Easing.OutQuad }
                            PauseAnimation { duration: 380 }
                            NumberAnimation { target: lupaNivel; property: "v"; to: 0; duration: 300; easing.type: Easing.OutBack } }
                        Connections { target: filaNivel; function onValorChanged() { animLupa.restart() } }
                    }
                }
                Texto { width: 28; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                    font.features: { "tnum": 1 }
                    text: filaNivel.mudo ? "—" : filaNivel.valor }
            }
        }

        Capa { nombre: "descarga"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 9
                Icono { que: "bajar"; lado: 14; tinta: "#7dd3fc"; anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 14 - 9 - 64 - 9 - tamD.width - 9
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Descargando " + (isla.descarga.nombre || "") }
                // barra viva (con el % si el navegador lo dice; si no, un trozo que va y viene)
                A.BarraViva { width: 64; height: 5; anchors.verticalCenter: parent.verticalCenter
                    visible: raiz.capa === "descarga"
                    estilo: raiz.estiloBarra; vivo: raiz.barraViva
                    valor: raiz.pctDescarga >= 0 ? raiz.pctDescarga / 100 : -1 }
                Item { id: tamD; width: raiz.pctDescarga >= 0 ? pctD.implicitWidth : tamDT.implicitWidth; height: parent.height
                    Texto { id: tamDT; visible: raiz.pctDescarga < 0; text: isla.descarga.tam || ""; color: "#8c8cab"; anchors.verticalCenter: parent.verticalCenter }
                    A.Rodillo { id: pctD; visible: raiz.pctDescarga >= 0; anchors.verticalCenter: parent.verticalCenter
                        valor: Math.max(0, raiz.pctDescarga); rueda: raiz.barraRueda
                        familia: "Inter"; tam: 13; opacidadPc: 0.55 } }
            }
        }

        // tarjeta grande al pasar el ratón: icono, nombre, tamaño o tiempo, % que rueda y la barra
        // viva; debajo, la otra tarea si hay dos a la vez (una descarga y una tarea larga)
        component TarjetaProgreso: Item {
            id: tp
            property string icono: "bajar"
            property color tinta: "#7dd3fc"
            property string titulo
            property string detalle
            property real pct: -1
            property bool hayOtra: false
            property string otraTitulo
            property real otraPct: -1
            property string boton
            property string accionBoton
            property string nombreCapa
            anchors.fill: parent; anchors.leftMargin: 22; anchors.rightMargin: 22
            Row {
                id: cabP; y: 16; width: parent.width; spacing: 12
                Rectangle { width: 34; height: 34; radius: 10; color: Qt.rgba(1, 1, 1, 0.1); anchors.verticalCenter: parent.verticalCenter
                    Icono { anchors.centerIn: parent; que: tp.icono; lado: 18; grosor: 2; tinta: tp.tinta } }
                Column {
                    width: parent.width - 34 - 24 - pctG.width; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Texto { width: parent.width; text: tp.titulo; font.pixelSize: 15; font.weight: Font.DemiBold }
                    Texto { width: parent.width; text: tp.detalle; font.pixelSize: 13; color: "#8c8cab" }
                }
                Item { width: pctG.implicitWidth; height: 30; anchors.verticalCenter: parent.verticalCenter
                    A.Rodillo { id: pctG; visible: tp.pct >= 0; anchors.verticalCenter: parent.verticalCenter
                        valor: Math.max(0, tp.pct); rueda: raiz.barraRueda; tam: 24 } }
            }
            A.BarraViva {
                id: barraG; anchors.top: cabP.bottom; anchors.topMargin: 13; width: parent.width; height: 12
                visible: raiz.capa === tp.nombreCapa
                estilo: raiz.estiloBarra; vivo: raiz.barraViva
                valor: tp.pct >= 0 ? tp.pct / 100 : -1
            }
            Row {
                anchors.top: barraG.bottom; anchors.topMargin: 13; width: parent.width; spacing: 10
                // la otra tarea, en pequeño
                Row {
                    visible: tp.hayOtra; spacing: 8; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - botonP.width - 10
                    Texto { width: Math.min(implicitWidth, parent.width - 110); text: tp.otraTitulo; font.pixelSize: 13; color: "#c9c9de"
                        anchors.verticalCenter: parent.verticalCenter }
                    A.BarraViva { width: 60; height: 5; anchors.verticalCenter: parent.verticalCenter
                        visible: tp.hayOtra && raiz.capa === tp.nombreCapa
                        estilo: raiz.estiloBarra; vivo: raiz.barraViva; valor: tp.otraPct >= 0 ? tp.otraPct / 100 : -1 }
                }
                Item { visible: !tp.hayOtra; width: parent.width - botonP.width - 10; height: 1 }
                BotonPastilla { id: botonP; texto: tp.boton; onPulsado: isla.accion(tp.accionBoton) }
            }
        }

        Capa { nombre: "descargaGrande"
            TarjetaProgreso {
                nombreCapa: "descargaGrande"; icono: "bajar"
                titulo: "Descargando " + (isla.descarga.nombre || "")
                detalle: (isla.descarga.tam || "") + ((isla.descarga.cuantas || 0) > 1 ? " · " + isla.descarga.cuantas + " descargas" : "")
                pct: raiz.pctDescarga
                hayOtra: !!isla.progreso.activo; otraTitulo: isla.progreso.texto || ""; otraPct: raiz.pctProgreso
                boton: "Abrir Descargas"; accionBoton: "carpeta-descargas"
            }
        }

        Capa { nombre: "progresoGrande"
            TarjetaProgreso {
                id: tarjP
                nombreCapa: "progresoGrande"
                icono: isla.progreso.icono || "rayo"; tinta: isla.progreso.icono === "gpu" ? "#76e39b" : "#7dd3fc"
                titulo: isla.progreso.texto || ""
                property int seg: 0
                Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: raiz.vista === "progresoGrande"
                    onTriggered: tarjP.seg = Math.max(0, Math.floor(Date.now() / 1000 - (isla.progreso.desde || 0))) }
                detalle: "Lleva " + Math.floor(seg / 60) + ":" + ("0" + (seg % 60)).slice(-2)
                pct: raiz.pctProgreso
                boton: "Ocultar"; accionBoton: "quitar-progreso"
            }
        }

        Capa { nombre: "descargaLista"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 9
                // el círculo aparece con un rebote y el visto se dibuja de izquierda a derecha
                Rectangle { id: bolaOk; width: 16; height: 16; radius: 8; color: "#34d399"; anchors.verticalCenter: parent.verticalCenter
                    A.Visto { id: vistoOk; anchors.centerIn: parent; lado: 11; tinta: "#04120c"; grosor: 2.4 }
                    Connections { target: raiz
                        function onVistaChanged() { if (raiz.vista === "descargaLista") { aparecerOk.restart(); vistoOk.dibujar() } } }
                    NumberAnimation { id: aparecerOk; target: bolaOk; property: "scale"; from: 0.4; to: 1; duration: 380
                        easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
                Texto { width: parent.width - 16 - 9 - 9 - abrirT.width; anchors.verticalCenter: parent.verticalCenter
                    text: "Descarga completa" }
                Texto { id: abrirT; text: "Abrir"; color: "#a9a9c8"; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Capa { nombre: "ia"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 9
                Image { source: raiz.mariposa; width: 17; height: 17; sourceSize: Qt.size(68, 68); smooth: true; mipmap: true
                    anchors.verticalCenter: parent.verticalCenter; fillMode: Image.PreserveAspectFit }
                Item {
                    width: parent.width - 17 - 9 - 9 - puntos.width; height: parent.height
                    Texto { id: pensandoT; anchors.verticalCenter: parent.verticalCenter; width: parent.width
                        text: isla.ia.parcial ? "…" + isla.ia.parcial : "Auraxia está pensando…"; color: "#9a9ac0"
                        horizontalAlignment: isla.ia.parcial ? Text.AlignRight : Text.AlignLeft
                        elide: isla.ia.parcial ? Text.ElideLeft : Text.ElideRight
                        SequentialAnimation on color { running: raiz.vista === "ia"; loops: Animation.Infinite
                            ColorAnimation { to: "#ffffff"; duration: 800; easing.type: Easing.InOutSine }
                            ColorAnimation { to: "#9a9ac0"; duration: 800; easing.type: Easing.InOutSine } } }
                    clip: true
                }
                // anillo de puntos que da vueltas mientras piensa
                A.AnilloPuntos { id: puntos; lado: 16; tinta: "#c9b8ff"; activo: raiz.vista === "ia"
                    anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Capa { nombre: "iaLista"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 13
                Image { source: raiz.mariposa; width: 36; height: 36; sourceSize: Qt.size(144, 144); smooth: true; mipmap: true
                    anchors.verticalCenter: parent.verticalCenter; fillMode: Image.PreserveAspectFit }
                Column {
                    width: parent.width - 49 - copiarB.width - 13; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Texto { width: parent.width; text: "Auraxia"; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Texto { width: parent.width; text: isla.ia.texto || "Respuesta lista. Pulsa para verla."; font.pixelSize: 13; color: "#c5c5df"; font.weight: Font.Normal
                        wrapMode: Text.WordWrap; maximumLineCount: 2 }
                }
                BotonPastilla { id: copiarB; texto: "Copiar"; anchors.verticalCenter: parent.verticalCenter; width: 78
                    onPulsado: isla.accion("copiar-ia") }
            }
        }

        // ---------- subtítulos en directo puestos (aurora-subtitulos): CC · EN→ES con ondas
        Capa { nombre: "subtitulos"
            Row {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 9
                Image { source: raiz.mariposa; width: 16; height: 16; sourceSize: Qt.size(64, 64); smooth: true; mipmap: true
                    anchors.verticalCenter: parent.verticalCenter }
                Icono { que: "cc"; lado: 16; grosor: 1.8; anchors.verticalCenter: parent.verticalCenter }
                Texto { id: subT; text: "Subtítulos" + (isla.subtitulos.texto ? " · " + isla.subtitulos.texto : "")
                    font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                Item { width: parent.width - 16 - 16 - subT.implicitWidth - ondasSub.width - 9 * 4; height: 1 }
                Row {
                    id: ondasSub; spacing: 2.5; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: 8
                        Rectangle {
                            width: 3; radius: 1.5; anchors.verticalCenter: parent.verticalCenter
                            property real f: 0.35
                            height: 4 + 10 * f
                            gradient: Gradient { GradientStop { position: 0; color: "#3FE0FF" } GradientStop { position: 1; color: "#B45CFF" } }
                            SequentialAnimation on f { running: raiz.vista === "subtitulos"; loops: Animation.Infinite
                                PauseAnimation { duration: index * 70 }
                                NumberAnimation { to: 1; duration: 380 + index * 23; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 0.25; duration: 420; easing.type: Easing.InOutSine } }
                        }
                    }
                }
            }
        }

        // ---------- resumen del día pequeño: «14° · Redes en 38 min» (clic = se vuelve a abrir)
        Capa { nombre: "resumenMini"
            Row {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 9
                Image { source: raiz.mariposa; width: 16; height: 16; sourceSize: Qt.size(64, 64); smooth: true; mipmap: true
                    anchors.verticalCenter: parent.verticalCenter }
                Icono { que: isla.resumen.noche ? "luna" : (isla.resumen.tiempo && isla.resumen.tiempo.icono) || "sol"; lado: 15; grosor: 1.8
                    tinta: isla.resumen.noche ? "#BFC8FF" : "#FFC233"; anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 16 - 15 - 18; text: raiz.textoMini; font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter }
            }
        }

        // ---------- resumen del día (por la mañana) o repaso de mañana (por la noche)
        Capa { nombre: "resumen"
            Item {
                id: res
                anchors.fill: parent; anchors.topMargin: 20; anchors.leftMargin: 24; anchors.rightMargin: 24; anchors.bottomMargin: 20
                readonly property var r: isla.resumen || {}
                readonly property var ti: r.tiempo || {}
                readonly property bool hayTiempo: !!ti.temp
                // cabecera: mariposa, saludo y fecha, botón de cerrar
                Row {
                    id: cabRes
                    width: parent.width; spacing: 12
                    Image { source: raiz.mariposa; width: 26; height: 26; sourceSize: Qt.size(104, 104); smooth: true; mipmap: true
                        anchors.verticalCenter: parent.verticalCenter }
                    Column {
                        width: parent.width - 26 - 32 - 24; spacing: 2; anchors.verticalCenter: parent.verticalCenter
                        Texto { width: parent.width; font.family: "Sora"; font.pixelSize: 20; font.weight: Font.DemiBold
                            text: res.r.noche ? "Mañana, " + (res.r.fecha || "")
                                : ((new Date().getHours() >= 14 ? "Buenas tardes" : "Buenos días") + (res.r.nombre ? ", " + res.r.nombre : "")) }
                        Texto { width: parent.width; font.pixelSize: 13; color: "#9c9cb8"; font.weight: Font.Normal
                            text: res.r.noche ? "Te lo vuelvo a enseñar por la mañana"
                                : (res.r.fecha || "").charAt(0).toUpperCase() + (res.r.fecha || "").slice(1) }
                    }
                    Forma { width: 32; height: 32; radio: 16; anchors.verticalCenter: parent.verticalCenter
                        relleno: cerrarRes.hovered ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.12)
                        Icono { anchors.centerIn: parent; que: "cerrar"; lado: 14; grosor: 2.2 }
                        HoverHandler { id: cerrarRes; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: isla.accion("listo-resumen") } }
                }
                // tres columnas: tiempo, calendario, tareas
                Row {
                    id: colsRes
                    y: cabRes.height + 18; width: parent.width; height: 196; spacing: 12
                    readonly property real anchoCol: (width - 24 - (res.hayTiempo ? 0 : -width * 0.27)) / 3
                    component Columna: Rectangle {
                        property string titulo
                        property string icono
                        default property alias contenido: dentro.data
                        height: parent.height; radius: 18; color: Qt.rgba(1, 1, 1, 0.07)
                        Row {
                            x: 16; y: 14; spacing: 7
                            Icono { que: parent.parent.icono; lado: 13; grosor: 1.8; tinta: "#8a8aa8"; anchors.verticalCenter: parent.verticalCenter }
                            Texto { text: parent.parent.titulo.toUpperCase(); font.pixelSize: 11; font.weight: Font.DemiBold
                                color: "#8a8aa8"; font.letterSpacing: 0.6; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Column { id: dentro; x: 16; y: 40; width: parent.width - 32; spacing: 9 }
                    }
                    Columna {
                        visible: res.hayTiempo
                        width: colsRes.width * 0.24; titulo: "Tiempo"; icono: res.r.noche ? "luna" : "sol"
                        Row {
                            spacing: 8
                            Icono { que: res.ti.icono || "sol"; lado: 40; grosor: 1.7
                                tinta: ["sol", "solNube"].indexOf(res.ti.icono) >= 0 ? "#FFC233" : "#cfe0ff"
                                anchors.verticalCenter: parent.verticalCenter }
                            Texto { text: (res.r.noche ? res.ti.max : res.ti.temp) + "°"; font.family: "Sora"; font.pixelSize: 36
                                font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Texto { width: parent.width; text: res.ti.texto || ""; font.pixelSize: 13; font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap; maximumLineCount: 2 }
                        Texto { width: parent.width; font.pixelSize: 12; color: "#8a8aa8"; font.weight: Font.Normal
                            text: "Máx. " + (res.ti.max || "?") + "° · mín. " + (res.ti.min || "?") + "°" }
                        Texto { width: parent.width; font.pixelSize: 12; font.weight: Font.Normal
                            color: (res.ti.lluvia || 0) >= 50 ? "#7cc4ff" : "#8a8aa8"
                            text: (res.ti.lluvia || 0) >= 50 ? "☂ Coge paraguas (" + res.ti.lluvia + " %)" : "Sin lluvia" }
                    }
                    Columna {
                        width: (colsRes.width - (res.hayTiempo ? colsRes.width * 0.24 + 24 : 12)) / 2
                        titulo: "Calendario · " + (res.r.eventos || []).length; icono: "calendario"
                        Repeater {
                            model: (res.r.eventos || []).slice(0, 3)
                            Row {
                                spacing: 10; width: parent.width
                                Rectangle { width: 3.5; radius: 2; height: evC.height; color: modelData.color || "#3F8CFF" }
                                Texto { width: 46; text: modelData.hora; font.family: "JetBrains Mono"; font.pixelSize: 13
                                    font.weight: Font.DemiBold; color: "#c5c5df" }
                                Column {
                                    id: evC; width: parent.width - 3.5 - 46 - 20; spacing: 2
                                    Texto { width: parent.width; text: modelData.titulo; font.pixelSize: 13; maximumLineCount: 2
                                        wrapMode: Text.WordWrap }
                                    Texto { width: parent.width; visible: text !== ""; font.pixelSize: 12; color: "#8a8aa8"
                                        font.weight: Font.Normal; text: modelData.lugar || (modelData.enlace ? "Videollamada" : "") }
                                }
                                TapHandler { onTapped: isla.accion("evento:" + index) }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                            }
                        }
                        Texto { visible: !(res.r.eventos || []).length; width: parent.width; wrapMode: Text.WordWrap
                            font.pixelSize: 13; color: "#8a8aa8"; font.weight: Font.Normal
                            text: res.r.calendario === false ? "Conecta tu Google Calendar en Ajustes › Isla" : "Nada en el calendario" }
                    }
                    Columna {
                        width: (colsRes.width - (res.hayTiempo ? colsRes.width * 0.24 + 24 : 12)) / 2
                        titulo: "Tareas · " + (res.r.tareas || []).filter(t => !t.hecha).length; icono: "ok"
                        Repeater {
                            model: (res.r.tareas || []).slice(0, 3)
                            Row {
                                spacing: 10; width: parent.width
                                opacity: modelData.hecha ? 0.45 : 1
                                Behavior on opacity { NumberAnimation { duration: 200 } }
                                Rectangle {
                                    width: 17; height: 17; radius: 9; y: 1
                                    color: modelData.hecha ? "#34C759" : "transparent"
                                    border.width: modelData.hecha ? 0 : 1.8
                                    border.color: modelData.urgente ? "#FF8A3D" : Qt.rgba(1, 1, 1, 0.4)
                                    Icono { anchors.centerIn: parent; visible: !!modelData.hecha; que: "ok"; lado: 11; grosor: 2.4 }
                                    TapHandler { onTapped: isla.accion("tarea:" + modelData.id) }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                }
                                Column {
                                    width: parent.width - 27; spacing: 2
                                    Texto { width: parent.width; text: modelData.texto; font.pixelSize: 13; wrapMode: Text.WordWrap
                                        maximumLineCount: 2; font.strikeout: !!modelData.hecha }
                                    Texto { visible: !!modelData.nota; text: modelData.nota || ""; font.pixelSize: 12; font.weight: Font.Normal
                                        color: modelData.urgente ? "#FF9F5A" : "#8a8aa8" }
                                }
                            }
                        }
                        Texto { visible: !(res.r.tareas || []).length; width: parent.width; wrapMode: Text.WordWrap
                            font.pixelSize: 13; color: "#8a8aa8"; font.weight: Font.Normal
                            text: "Nada pendiente. Dile a Auraxia «apúntame…» y saldrá aquí." }
                    }
                }
                // la frase de Auraxia y los botones
                Forma {
                    anchors.bottom: parent.bottom; width: parent.width; height: 52; radio: 16
                    horizontal: true
                    colores: [Qt.rgba(0.25, 0.88, 1, 0.13), Qt.rgba(0.55, 0.36, 1, 0.16), Qt.rgba(0.88, 0.25, 0.98, 0.13)]
                    Row {
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; spacing: 12
                        Image { source: raiz.mariposa; width: 18; height: 18; sourceSize: Qt.size(72, 72); smooth: true; mipmap: true
                            anchors.verticalCenter: parent.verticalCenter }
                        Texto { width: parent.width - 18 - 24 - botonesRes.width; anchors.verticalCenter: parent.verticalCenter
                            text: res.r.frase || (res.r.noche ? "Que descanses. Mañana te lo recuerdo." : "Que tengas un buen día.")
                            font.pixelSize: 13; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                        Row {
                            id: botonesRes; spacing: 8; anchors.verticalCenter: parent.verticalCenter
                            Forma { visible: !!res.r.test; width: tTest.implicitWidth + 28; height: 30; radio: 15; horizontal: true
                                colores: ["#3FE0FF", "#8B5CFF", "#E040FB"]
                                Texto { id: tTest; anchors.centerIn: parent; text: "Hazme un test"; font.weight: Font.DemiBold }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: isla.accion("resumen-test") } }
                            BotonPastilla { texto: "Listo"; width: 76; onPulsado: isla.accion("listo-resumen") }
                        }
                    }
                }
            }
        }

        // ---------- menú del clic derecho: acciones según lo que enseña la isla
        Capa { nombre: "menu"
            Column {
                anchors.fill: parent; anchors.margins: 11
                spacing: 0
                Repeater {
                    model: raiz.opciones
                    delegate: Rectangle {
                        id: fila
                        required property var modelData
                        required property int index
                        width: parent.width; height: 32; radius: 10
                        color: sobreF.hovered ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                        Behavior on color { ColorAnimation { duration: 110 } }
                        // rayita fina antes de las opciones de siempre (sonido, no molestar...)
                        Rectangle {
                            visible: fila.modelData.id === "silencio" && fila.index > 0
                            width: parent.width - 16; height: 1; x: 8; y: -0.5
                            color: Qt.rgba(1, 1, 1, 0.10)
                        }
                        Row {
                            anchors.fill: parent; anchors.leftMargin: 10; spacing: 11
                            Item {
                                width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
                                Icono { anchors.centerIn: parent; visible: fila.modelData.icono !== "auraxia"
                                    que: fila.modelData.icono; lado: 16; grosor: 1.7; tinta: "#e9e9f6" }
                                Image { anchors.fill: parent; visible: fila.modelData.icono === "auraxia"
                                    source: raiz.mariposa; sourceSize: Qt.size(48, 48); smooth: true; mipmap: true }
                            }
                            Texto { anchors.verticalCenter: parent.verticalCenter; text: fila.modelData.texto
                                font.pixelSize: 13; font.weight: Font.Normal; width: parent.width - 40 }
                        }
                        HoverHandler { id: sobreF; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: { raiz.menuAbierto = false; isla.accion(fila.modelData.id) }
                        }
                    }
                }
            }
        }
    }
}
