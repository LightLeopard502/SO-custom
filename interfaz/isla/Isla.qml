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
    // avisos: negro, blanco y dos grises; el color solo cuando significa algo
    readonly property color gris1: Qt.rgba(1, 1, 1, 0.7)     // texto
    readonly property color gris2: Qt.rgba(1, 1, 1, 0.45)    // hora, datos
    readonly property color rojo: "#ff453a"
    readonly property color verde: "#30d158"
    readonly property string vista: menuAbierto ? "menu" : vistaBase
    readonly property string vistaBase: (isla.estado === "musica" && abierta) ? "musicaGrande"
                                  // mensajes: los botones solo salen con el ratón encima
                                  : (isla.estado === "avisoBotones" && isla.aviso.alPasar && !encima) ? "aviso"
                                  : (isla.estado === "iaLista" && encima) ? "iaListaBotones"
                                  : (isla.estado === "descarga" && abierta) ? "descargaGrande"
                                  : (isla.estado === "progreso" && abierta) ? "progresoGrande"
                                  // imagen que se está creando: grande si se pidió por voz o con el ratón encima
                                  : (isla.estado === "imagen" && (abierta || isla.imagen.grande)) ? "imagenGrande"
                                  : (isla.estado === "reposo" && verPrivacidad && usoPrivado) ? "privacidad"
                                  : (isla.estado === "reposo" && encima && isla.mostrarEnReposo) ? "reposoEncima"
                                  : isla.estado
    // quién está usando el micro, la cámara o la pantalla: al entrar con el ratón por la mitad del icono
    property bool verPrivacidad: false
    readonly property var usoPrivado: (isla.privacidad.apps || [])[0]
    // el contenido nuevo aparece cuando la pastilla ya ha empezado a cambiar de forma
    // Auraxia (órdenes por voz, pensando, usando el PC...) conserva sus animaciones de siempre;
    // el estilo nuevo de entrada (desenfoque, muelle sin rebote) es solo para los avisos
    readonly property bool esAuraxia: ["orden", "ordenHecha", "ia", "control", "reposoEncima"].indexOf(vista) >= 0
    property string capa: vista
    onVistaChanged: { capa = ""; capaTimer.restart() }
    Timer { id: capaTimer; interval: raiz.esAuraxia ? 190 : 90; onTriggered: raiz.capa = raiz.vista }

    onEncimaChanged: {
        if (encima) { cierre.stop(); cierreMenu.stop()
                      if (!verPrivacidad) verPrivacidad = !!usoPrivado && zonaRaton.point.position.x > pastilla.width / 2
                      if (["musica", "descarga", "progreso", "imagen"].indexOf(isla.estado) >= 0 && !menuAbierto) abierta = true }
        else { cierre.restart(); if (menuAbierto) cierreMenu.restart() }   // sin el ratón, el menú se cierra solo
    }
    Timer { id: cierre; interval: 450; onTriggered: { raiz.abierta = false; raiz.verPrivacidad = false } }

    // Muesca colgada del borde de arriba (como la de un portátil): arriba recta y pegada a la
    // pantalla, abajo redondeada. Pequeña (30 px) asoma un poco bajo la barra; al abrirse cuelga
    // hacia abajo como una tarjeta.
    readonly property var tam: ({
        "reposo":        [180, 32, 16],
        "reposoEncima":  [290, 32, 16],
        "musica":        [300, 32, 16],
        "musicaGrande":  [470, 170, 36],
        "aviso":         [400, 74, 26],
        "volumen":       [310, 32, 16],
        "descarga":      [340, 32, 16],
        "descargaLista": [280, 32, 16],
        // al pasar el ratón por una descarga o una tarea larga: tarjeta con la barra viva grande
        "descargaGrande": [520, 128, 30],
        "progresoGrande": [520, 128, 30],
        "imagen":        [350, 32, 16],
        "imagenGrande":  [560, 154, 30],
        "ia":            [310, 30, 15],
        "iaLista":       [420, 92, 26],
        "iaListaBotones": [420, 136, 26],
        "avisoBotones":  [400, 118, 26],
        "copiado":       [372, 32, 16],
        "llamada":       [262, 32, 16],
        "progreso":      [350, 32, 16],
        "foco":          [240, 32, 16],
        "grabando":      [194, 36, 18],
        "privacidad":    [370, 74, 28],
        "dictado":       [312, 32, 16],
        "dictadoHecho":  [260, 32, 16],
        "control":       [400, 30, 15],
        "orden":         [420, 36, 18],
        "ordenHecha":    [300, 30, 15],
        "ordenConfirmar": [470, 128, 32],
        // tu móvil (puente_movil.py)
        "movilCopiado":  [440, 78, 26],
        "movilLlamada":  [440, 84, 28],
        "movilSms":      [440, 132, 26],
        "movilCodigo":   [392, 78, 26],
        "resumen":       [780, 372, 30],
        "subtitulos":    [310, 32, 16],
        "colocar":       [560, 112, 26],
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
    // iconos de privacidad (micro, cámara, pantalla)
    // + puntito cian: «Oye Auraxia» está atenta a su nombre (el micro se escucha solo en el PC)
    readonly property int nPuntos: (isla.privacidad.micro ? 1 : 0) + (isla.privacidad.camara ? 1 : 0) + (isla.privacidad.pantalla ? 1 : 0)
                                   + (isla.oyente.estado === "activo" ? 1 : 0)
    readonly property bool soloOyente: nPuntos === 1 && isla.oyente.estado === "activo"
    // sin nada que enseñar, la isla se encoge y desaparece (y nace de ese punto al volver)
    // el menú de la app (Archivo, Editar...) llega hasta la isla: en reposo se estrecha (solo la
    // mariposa) para dejarle sitio
    readonly property bool menuTapa: isla.menuFin * Screen.width > (Screen.width - tam["reposo"][0]) / 2 - 8
    readonly property bool oculta: (vista === "reposo" && !isla.mostrarEnReposo && nPuntos === 0)
                                   || (isla.escondida && !menuAbierto && vista !== "colocar")
    readonly property var t: oculta ? tam["oculta"]
                           : vista === "menu" ? [300, 22 + opciones.length * 32, 22]
                           : vista === "reposoEncima" && hayEntorno ? [420, 70, 26]
                           : vista === "reposo" && soloOyente ? [menuTapa ? 56 : 76, 32, 16]
                           : vista === "reposo" && nPuntos ? [(menuTapa ? 60 : 138) + nPuntos * 21, 32, 16]
                           : vista === "reposo" && menuTapa ? [64, 32, 16]
                           // órdenes por voz: el ancho se ajusta a lo que dice
                           : vista === "orden" && isla.orden.estado === "pensando"
                             ? [Math.max(260, Math.min(480, medidaOrden.width + 84)), 30, 15]
                           : vista === "orden" && isla.orden.estado === "trabajando"
                             ? [Math.max(380, Math.min(520, medidaOrden.width + 130)), 30, 15]
                           : vista === "ordenHecha" ? [Math.max(220, Math.min(540, medidaHecha.width + 76)), 30, 15]
                           : vista === "movilSms" && !isla.movil.puedeResponder ? [440, 92, 26]
                           // avisos pequeños: el ancho se ajusta a la frase y al dato
                           : vista === "hecho" ? [Math.max(200, Math.min(480, medidaAviso.width + medidaDato.width + 64)), 32, 16]
                           : vista === "resumenMini" ? [Math.max(200, Math.min(440, medidaMini.width + 84)), 32, 16]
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
    TextMetrics { id: medidaAviso; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium; text: isla.aviso.titulo || "" }
    TextMetrics { id: medidaDato; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium; text: isla.aviso.dato || "" }
    TextMetrics { id: medidaHecha; font.family: "Inter"; font.pixelSize: 14; font.weight: Font.DemiBold
        text: isla.orden.texto || "" }

    // muelle con un rebote muy ligero (cambia de forma rápido y se asienta sin bailar)
    // muelle casi sin rebote (como un resorte bien amortiguado): llega rápido y se asienta
    component Muelle: NumberAnimation { duration: raiz.esAuraxia ? 400 : 440; easing.type: Easing.OutBack
        easing.overshoot: raiz.esAuraxia ? 0.7 : 0.3 }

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
        // sep: 0 = dentro de la isla, 1 = separada. Se ve cómo se separa (1,5 s): se hincha,
        // se estira despacio con el puente afinándose, y se rompe con un pequeño temblor.
        // Al volver (1,1 s): se acerca, el puente vuelve a salir y se funde con la isla.
        property real sep: 0
        property real temblor: 0          // 0..1 al romperse el puente (la burbuja tiembla un poco)
        property real retroceso: 0        // la isla se recoge un pelo al soltarla o al tragársela
        onAparteChanged: {
            if (aparte) { volver.stop(); separar.restart() } else { separar.stop(); volver.restart() }
            // la zona de la ventana cubre la burbuja (si no, en X11 se recortaría al volver)
            if (aparte) pastilla.ponerZona(raiz.t[0], raiz.t[1])
        }
        Component.onCompleted: if (aparte) sep = 1
        SequentialAnimation {
            id: separar
            NumberAnimation { target: gotaMusica; property: "sep"; to: 0.35; duration: 350; easing.type: Easing.OutQuad }
            NumberAnimation { target: gotaMusica; property: "sep"; to: 0.85; duration: 900; easing.type: Easing.InOutSine }
            ParallelAnimation {
                NumberAnimation { target: gotaMusica; property: "sep"; to: 1; duration: 250; easing.type: Easing.OutQuad }
                NumberAnimation { target: gotaMusica; property: "temblor"; from: 1; to: 0; duration: 700; easing.type: Easing.Linear }
                NumberAnimation { target: gotaMusica; property: "retroceso"; from: 1; to: 0; duration: 600; easing.type: Easing.Linear }
            }
        }
        SequentialAnimation {
            id: volver
            NumberAnimation { target: gotaMusica; property: "sep"; to: 0.85; duration: 500; easing.type: Easing.InOutSine }
            NumberAnimation { target: gotaMusica; property: "sep"; to: 0.35; duration: 350; easing.type: Easing.InOutSine }
            NumberAnimation { target: gotaMusica; property: "sep"; to: 0; duration: 250; easing.type: Easing.OutQuad }
            ScriptAction { script: pastilla.ponerZona(raiz.t[0], raiz.t[1]) }   // ya fundida: zona normal
            NumberAnimation { target: gotaMusica; property: "retroceso"; from: 1; to: 0; duration: 600; easing.type: Easing.Linear }
        }
        // oscilaciones amortiguadas (como un muelle): la burbuja crece y encoge un 9 %, la isla 4 px
        readonly property real escalaTemblor: 1 + 0.09 * temblor * temblor * Math.sin((1 - temblor) * 0.7 * 24)
        readonly property real empuje: 4 * retroceso * retroceso * Math.sin((1 - retroceso) * 0.6 * 20)
        readonly property real lado: 32
        readonly property real borde: pastilla.x + pastilla.width      // borde derecho de la isla
        readonly property real hueco: 14
        visible: sep > 0.005
        anchors.fill: parent
        // puente líquido: une la isla y la burbuja por el medio; se adelgaza hasta romperse
        Shape {
            id: cuello
            readonly property real a: gotaMusica.borde - 10
            readonly property real b: gotaRect.x + 10
            readonly property real medio: gotaMusica.lado / 2
            // el puente se afina mientras se estira y se rompe al llegar a 0,85
            readonly property real grueso: gotaMusica.lado * 0.84 * Math.pow(Math.max(0, 1 - gotaMusica.sep / 0.85), 1.3)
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
            // al principio asoma más pequeña (70 %) desde dentro de la isla y crece mientras sale
            readonly property real crece: 0.7 + 0.3 * Math.min(1, gotaMusica.sep / 0.3)
            x: gotaMusica.borde - gotaMusica.lado / 2 + (gotaMusica.lado + gotaMusica.hueco) * gotaMusica.sep - width / 2
            y: (gotaMusica.lado - height) / 2
            width: gotaMusica.lado * crece; height: width
            scale: gotaMusica.escalaTemblor
            radius: width / 2
            color: "#000000"
            opacity: pastilla.opacity
            Item {   // lo que lleva dentro (aparece cuando ya se ha separado)
                anchors.fill: parent
                opacity: Math.max(0, Math.min(1, (gotaMusica.sep - 0.88) * 8.3))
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
                        strokeColor: "white"; strokeWidth: 2.2; fillColor: "transparent"; capStyle: ShapePath.RoundCap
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
                    Rectangle { anchors.fill: parent; radius: 7; color: "#ff9f0a" }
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

    Oreja { x: pastilla.x - 8 + (1 - pastilla.scale) * pastilla.width / 2 - gotaMusica.empuje / 2 }
    Oreja { derecha: true; x: pastilla.x + pastilla.width - (1 - pastilla.scale) * pastilla.width / 2 + gotaMusica.empuje / 2 }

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
        // al soltar la gota (o tragársela) la isla se estira y se recoge un pelo, como un líquido
        transform: Scale { origin.x: pastilla.width / 2; xScale: 1 + gotaMusica.empuje / Math.max(1, pastilla.width) }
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
            isla.zona((raiz.width - w) / 2 - 5, 0, w + 10 + (gotaMusica.aparte || gotaMusica.sep > 0.005 ? gotaMusica.lado + gotaMusica.hueco + 8 : 0), h + pastilla.y + 8)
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
                if (vista === "privacidad") { raiz.verPrivacidad = false; isla.accion("ver-permisos"); return }
                if (vista === "reposo" || vista === "reposoEncima") isla.accion("abrir-auraxia")
                else if (vista === "descargaLista") isla.accion("abrir-descarga")
                else if (vista === "iaLista" || vista === "iaListaBotones" || vista === "ia") isla.accion("abrir-auraxia")
                else if (vista === "aviso" || vista === "avisoBotones" || vista === "hecho" || vista === "copiado") isla.accion("cerrar")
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
            id: capaC
            property string nombre
            readonly property bool activa: raiz.capa === nombre
            // capas de Auraxia: fundido y zoom de siempre, sin desenfoque ni desplazamiento
            readonly property bool clasica: ["orden", "ordenHecha", "ia", "control", "reposoEncima"].indexOf(nombre) >= 0
            anchors.fill: parent
            visible: opacity > 0
            opacity: activa ? 1 : 0
            scale: activa ? 1 : (clasica ? 0.96 : 0.965)
            transform: Translate { y: capaC.activa || capaC.clasica ? 0 : 4
                Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
            // el contenido nuevo entra cuando la cápsula ya ha empezado a cambiar; el viejo se va enseguida
            Behavior on opacity { NumberAnimation { duration: capaC.clasica ? (capaC.activa ? 200 : 110) : (capaC.activa ? 260 : 120)
                easing.type: Easing.InOutQuad } }
            Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            // desenfoque solo mientras entra o sale (luego no gasta nada)
            layer.enabled: !clasica && opacity > 0.01 && opacity < 0.99
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 14; blur: 1 - capaC.opacity }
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
                    "okCirculo": "M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12 Z M8 12.3 L10.7 15 L16 9.6",
                    "teclado": "M4.5 6.5 H19.5 A1.5 1.5 0 0 1 21 8 V16 A1.5 1.5 0 0 1 19.5 17.5 H4.5 A1.5 1.5 0 0 1 3 16 V8 A1.5 1.5 0 0 1 4.5 6.5 Z M7 10 H7.1 M10.3 10 H10.4 M13.6 10 H13.7 M16.9 10 H17 M8 14 H16",
                    "ondasVol": "M15.5 9 a4.5 4.5 0 0 1 0 6 M18 6.5 a8 8 0 0 1 0 11",
                    "alerta":  "M12 7 v6 M12 17 v0.5",
                    "rayo":    "M13 2 L4 14 h7 l-1 8 l9 -12 h-7 Z",
                    "whatsapp": "M12 3.5 A8.5 8.5 0 0 0 4.6 16.2 L3.5 20.5 L7.9 19.4 A8.5 8.5 0 1 0 12 3.5 Z M9.3 8.2 C8.8 8.2 8.4 8.7 8.4 9.3 C8.4 12 11.9 15.6 14.7 15.6 C15.3 15.6 15.8 15.2 15.8 14.7 L15.7 14.1 L14.1 13.3 L13.3 14.1 C12.1 13.6 11 12.5 10.5 11.3 L11.3 10.5 L10.5 8.9 Z",
                    "telefono": "M6.6 3.5 H9.2 L10.6 7.5 L8.6 9.1 A11 11 0 0 0 14.9 15.4 L16.5 13.4 L20.5 14.8 V17.4 A2 2 0 0 1 18.3 19.4 A16.5 16.5 0 0 1 4.6 5.7 A2 2 0 0 1 6.6 3.5 Z",
                    "calendario": "M5 6 H19 A1.5 1.5 0 0 1 20.5 7.5 V18.5 A1.5 1.5 0 0 1 19 20 H5 A1.5 1.5 0 0 1 3.5 18.5 V7.5 A1.5 1.5 0 0 1 5 6 Z M3.5 10.5 H20.5 M8 3.5 V7.5 M16 3.5 V7.5",
                    "imagen":  "M7 4.5 H17 A2.5 2.5 0 0 1 19.5 7 V17 A2.5 2.5 0 0 1 17 19.5 H7 A2.5 2.5 0 0 1 4.5 17 V7 A2.5 2.5 0 0 1 7 4.5 Z M5 17 L9.5 12 L12.7 15.4 L14.8 13.2 L19 17 M15 8.8 V8.9",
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
                    "documento": "M7 3.5 H14 L18.5 8 V19 A1.5 1.5 0 0 1 17 20.5 H7 A1.5 1.5 0 0 1 5.5 19 V5 A1.5 1.5 0 0 1 7 3.5 Z M14 3.5 V8 H18.5",
                    "video":   "M4.5 6.5 H13.5 A2 2 0 0 1 15.5 8.5 V15.5 A2 2 0 0 1 13.5 17.5 H4.5 A2 2 0 0 1 2.5 15.5 V8.5 A2 2 0 0 1 4.5 6.5 Z M15.5 10.8 L21.5 7.5 V16.5 L15.5 13.2",
                    "pantalla": "M4.5 4.5 H19.5 A2 2 0 0 1 21.5 6.5 V14.5 A2 2 0 0 1 19.500 16.500 H4.5 A2 2 0 0 1 2.5 14.5 V6.5 A2 2 0 0 1 4.5 4.5 Z M8.5 20 H15.5 M12 16.5 V20",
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
        // privacidad: micro en naranja, cámara en verde, pantalla en rojo (y el puntito cian de «Oye Auraxia»)
        component Puntos: Row {
            spacing: 6
            Repeater {
                model: [isla.oyente.estado === "activo" ? "oyente" : "",
                        isla.privacidad.micro ? "micro" : "", isla.privacidad.camara ? "video" : "",
                        isla.privacidad.pantalla ? "pantalla" : ""].filter(c => c !== "")
                Item { width: modelData === "oyente" ? 6 : 15; height: 15
                    Rectangle { visible: modelData === "oyente"; anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: "#3FE0FF" }
                    Icono { visible: modelData !== "oyente"; que: modelData === "oyente" ? "" : modelData; lado: 15; grosor: 1.6
                        tinta: ({ "micro": "#ff9f0a", "video": "#30d158", "pantalla": "#ff453a" })[modelData] || "white" }
                }
            }
        }

        Capa { nombre: "reposo"
            Image {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: raiz.soloOyente ? -7 : (raiz.nPuntos && raiz.menuTapa ? -raiz.nPuntos * 9 : 0)
                source: raiz.mariposa; width: 15; height: 15; sourceSize: Qt.size(60, 60); smooth: true; mipmap: true
                opacity: 0.9
            }
            // solo «Oye Auraxia»: el puntito cian pegado a la mariposa; con los de privacidad, a la derecha
            Puntos { id: puntosReposo; anchors.right: parent.right; anchors.rightMargin: raiz.soloOyente ? parent.width / 2 - 19 : 16
                anchors.verticalCenter: parent.verticalCenter }
        }
        // quién lo está usando, y el botón para quitárselo
        Capa { nombre: "privacidad"
            Item {
                id: tarjetaPriv
                // al cerrarse, sigue enseñando lo último
                property var uso: ({})
                readonly property var ahora: raiz.usoPrivado
                onAhoraChanged: if (ahora) uso = ahora
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; anchors.topMargin: 4
                Image { id: icoPriv; width: 40; height: 40; anchors.verticalCenter: parent.verticalCenter; smooth: true; mipmap: true
                    source: tarjetaPriv.uso.icono ? "image://icono/" + tarjetaPriv.uso.icono : ""; sourceSize: Qt.size(128, 128) }
                Losa { visible: icoPriv.status !== Image.Ready; anchors.verticalCenter: parent.verticalCenter
                    icono: ({ "micro": "micro", "camara": "video", "pantalla": "pantalla" })[tarjetaPriv.uso.que] || "" }
                Column {
                    x: 53; width: parent.width - x - (cortar.visible ? cortar.width + 12 : 0); anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Texto { width: parent.width; text: tarjetaPriv.uso.nombre || ""; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Texto { width: parent.width; color: raiz.gris1
                        text: ({ "micro": "Está usando el micrófono", "camara": "Está usando la cámara", "pantalla": "Está viendo la pantalla" })[tarjetaPriv.uso.que] || "" }
                }
                Forma {
                    id: cortar
                    visible: !!tarjetaPriv.uso.sePuede
                    width: cortarT.implicitWidth + 30; height: 32; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    relleno: hoverCortar.hovered ? "#45454d" : "#2b2b31"
                    scale: pulsaCortar.pressed ? 0.95 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    Texto { id: cortarT; anchors.centerIn: parent; text: "Cortar"; font.weight: Font.DemiBold }
                    HoverHandler { id: hoverCortar }
                    TapHandler { id: pulsaCortar; gesturePolicy: TapHandler.WithinBounds
                        onTapped: isla.accion("cortar:" + tarjetaPriv.uso.que + ":" + tarjetaPriv.uso.id) }
                }
            }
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
                    Texto { id: atajo; anchors.verticalCenter: parent.verticalCenter; text: "Super+A"; color: Qt.rgba(1, 1, 1, 0.6); font.pixelSize: 12 }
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
                        Texto { text: modelData.nombre + "  " + modelData.hora; font.pixelSize: 12; color: Qt.rgba(1, 1, 1, 0.6)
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
                        Texto { width: parent.width; text: isla.musica.artista || ""; font.pixelSize: 14; color: Qt.rgba(1, 1, 1, 0.6); font.weight: Font.Normal }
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
                    Texto { width: 36; horizontalAlignment: Text.AlignLeft; text: progreso.mmss(progreso.pos); font.pixelSize: 11; color: Qt.rgba(1, 1, 1, 0.5); anchors.verticalCenter: parent.verticalCenter
                        font.features: { "tnum": 1 } }
                    Rectangle {
                        width: parent.width - 2 * 36 - 2 * parent.spacing; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.18)
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { height: parent.height; radius: 2.5; color: Qt.tint("white", Qt.rgba(raiz.tinteClaro.r, raiz.tinteClaro.g, raiz.tinteClaro.b, 0.35))
                            width: progreso.dur > 0 ? parent.width * Math.min(1, progreso.pos / progreso.dur) : 0
                            Behavior on width { NumberAnimation { duration: 900 } } }
                    }
                    Texto { width: 36; horizontalAlignment: Text.AlignRight; text: progreso.dur > 0 ? "-" + progreso.mmss(progreso.dur - progreso.pos) : ""; font.pixelSize: 11; color: Qt.rgba(1, 1, 1, 0.5); anchors.verticalCenter: parent.verticalCenter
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

        // ---------- avisos: negro, blanco y dos grises; el color solo cuando significa algo
        // persona sin foto: círculo gris con sus iniciales (como un contacto) + icono pequeño de la app
        component Avatar: Item {
            property string iniciales: ""
            property string app: ""
            property real lado: 40
            width: lado; height: lado
            Rectangle {
                anchors.fill: parent; radius: width / 2
                gradient: Gradient { GradientStop { position: 0; color: "#a3a8b5" } GradientStop { position: 1; color: "#7c818f" } }
                Text { anchors.centerIn: parent; text: parent.parent.iniciales || "?"; color: "white"
                    font.family: "Inter"; font.pixelSize: parent.parent.lado * 0.4; font.weight: Font.DemiBold }
            }
            Rectangle {   // insignia de la app, con un filo negro que la separa del círculo
                visible: !!parent.app && insignia.status === Image.Ready
                width: 21; height: 21; radius: 7; color: "#000000"
                x: parent.width - 16; y: parent.height - 16
                Image { id: insignia; anchors.centerIn: parent; width: 17; height: 17
                    source: parent.parent.app ? "image://icono/" + parent.parent.app : ""; sourceSize: Qt.size(64, 64)
                    smooth: true; mipmap: true }
            }
        }
        // cuadrito gris con un icono de línea fina (o la fecha, en el calendario)
        component Losa: Rectangle {
            property string icono: ""
            property color tinta: "white"
            width: 40; height: 40; radius: 11; color: Qt.rgba(1, 1, 1, 0.1)
            Icono { anchors.centerIn: parent; visible: parent.icono !== "calendario"; que: parent.icono; lado: 20; grosor: 1.7
                tinta: parent.tinta }
            Column {
                visible: parent.icono === "calendario"; anchors.centerIn: parent; spacing: 0
                Text { anchors.horizontalCenter: parent.horizontalCenter; color: "#ff6961"; font.family: "Inter"
                    font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 0.6
                    text: ["DOM", "LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB"][new Date(raiz.ahoraMin).getDay()] }
                Text { anchors.horizontalCenter: parent.horizontalCenter; color: "white"; font.family: "Inter"
                    font.pixelSize: 17; font.weight: Font.DemiBold; text: new Date(raiz.ahoraMin).getDate() }
            }
        }
        component CabeceraAviso: Row {
            spacing: 12
            readonly property bool persona: !!isla.aviso.persona
            readonly property bool imagen: !!isla.aviso.imagen
            Item {
                id: delante
                width: parent.imagen ? 64 : 40; height: 40
                Avatar { visible: parent.parent.persona; iniciales: isla.aviso.iniciales || ""; app: isla.aviso.app || "" }
                Rectangle {
                    visible: parent.parent.imagen && !parent.parent.persona
                    anchors.fill: parent; radius: 8; color: Qt.rgba(1, 1, 1, 0.08)
                    Image { id: fotoA; anchors.fill: parent; source: isla.aviso.imagen || ""; fillMode: Image.PreserveAspectCrop
                        asynchronous: true; sourceSize.width: 256; smooth: true; mipmap: true; visible: false }
                    Rectangle { id: mascaraA; anchors.fill: parent; radius: 8; visible: false; layer.enabled: true; antialiasing: true }
                    MultiEffect { anchors.fill: parent; source: fotoA; visible: fotoA.status === Image.Ready; autoPaddingEnabled: false
                        maskEnabled: true; maskSource: mascaraA; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                    Rectangle { anchors.fill: parent; radius: 8; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.15) }
                }
                Losa {
                    visible: !parent.parent.persona && !parent.parent.imagen
                    icono: ({"ok": "okCirculo", "alerta": "alerta", "bolt": "rayo"})[isla.aviso.icono] || isla.aviso.icono || "rayo"
                    // rojo solo para lo urgente (batería baja, llamada perdida)
                    tinta: ["#ef4444", "#ff3b30", "#ff453a"].indexOf(String(isla.aviso.color || "").toLowerCase()) >= 0 ? raiz.rojo : "white"
                }
            }
            Column {
                width: parent.width - delante.width - 12; spacing: 2; topPadding: 1
                Item {
                    width: parent.width; height: tituloA.implicitHeight
                    Texto { id: tituloA; width: parent.width - (cuandoA.visible ? cuandoA.implicitWidth + 8 : 0)
                        text: isla.aviso.titulo || ""; font.pixelSize: 15; font.weight: Font.DemiBold; font.letterSpacing: -0.15 }
                    Texto { id: cuandoA; anchors.right: parent.right; anchors.baseline: tituloA.baseline
                        visible: text !== ""; text: isla.aviso.cuando || ""; font.pixelSize: 12; color: raiz.gris2 }
                }
                Text { width: parent.width; text: isla.aviso.texto || ""; visible: text !== ""
                    color: raiz.gris1; font.family: "Inter"; font.pixelSize: 14; lineHeight: 1.08
                    wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
            }
        }
        // botones: grises y del mismo ancho; como mucho uno en blanco (lo que vas a hacer)
        component BotonPastilla: Rectangle {
            property string texto
            property bool principal: false
            signal pulsado()
            height: 32; radius: 16
            width: Math.max(84, et.implicitWidth + 30)
            color: principal ? (sobreB.hovered ? "#e8e8ec" : "white")
                             : (sobreB.hovered ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.12))
            scale: pulsaB.pressed ? 0.96 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            Behavior on color { ColorAnimation { duration: 120 } }
            Texto { id: et; anchors.centerIn: parent; text: parent.texto; font.pixelSize: 13; font.weight: Font.DemiBold
                color: parent.principal ? "black" : "white" }
            HoverHandler { id: sobreB; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: pulsaB; onTapped: parent.pulsado() }
        }
        component FilaBotones: Row {
            id: filaB
            property var botones: []
            property bool conPrincipal: false
            signal pulsado(var boton)
            spacing: 8
            Repeater {
                model: filaB.botones
                BotonPastilla { texto: modelData.texto; principal: filaB.conPrincipal && index === 0
                    width: (filaB.width - filaB.spacing * (filaB.botones.length - 1)) / Math.max(1, filaB.botones.length)
                    onPulsado: filaB.pulsado(modelData) }
            }
        }

        Capa { nombre: "aviso"
            CabeceraAviso { anchors.fill: parent; anchors.topMargin: 14; anchors.leftMargin: 14; anchors.rightMargin: 16 }
        }

        Capa { nombre: "avisoBotones"
            Item {
                anchors.fill: parent; anchors.topMargin: 14; anchors.leftMargin: 14; anchors.rightMargin: 14; anchors.bottomMargin: 14
                CabeceraAviso { width: parent.width - 2; height: 48 }
                FilaBotones {
                    anchors.bottom: parent.bottom; width: parent.width
                    botones: isla.aviso.botones || []; conPrincipal: !!isla.aviso.principal
                    onPulsado: (b) => isla.accion("boton:" + b.id)
                }
            }
        }

        // aviso pequeño (sin botones): icono · frase · dato a la derecha (14 s, 80 %, 1:23...)
        Capa { nombre: "hecho"
            Row {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 13; spacing: 9
                Icono { id: icoHecho; anchors.verticalCenter: parent.verticalCenter; lado: 16; grosor: 1.7
                    que: ({"ok": "okCirculo", "bolt": "rayo", "whatsapp": "telefono"})[isla.aviso.icono] || isla.aviso.icono || "okCirculo"
                    tinta: ["#ef4444", "#ff3b30", "#ff453a"].indexOf(String(isla.aviso.color || "").toLowerCase()) >= 0 ? raiz.rojo : "white" }
                Texto { width: parent.width - 16 - datoHecho.implicitWidth - 18; anchors.verticalCenter: parent.verticalCenter
                    text: isla.aviso.titulo || ""; font.weight: Font.DemiBold }
                Texto { id: datoHecho; anchors.verticalCenter: parent.verticalCenter; text: isla.aviso.dato || ""
                    color: raiz.gris2; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
            }
        }

        // «Copiado»: lo copiado manda (en letra de código si lo parece); «Copiado» va a un lado
        Capa { nombre: "copiado"
            Row {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 13; spacing: 9
                Icono { que: "copiar"; lado: 16; grosor: 1.7; tinta: Qt.rgba(1, 1, 1, 0.6); anchors.verticalCenter: parent.verticalCenter }
                Text { width: parent.width - 16 - copiadoT.implicitWidth - 18; anchors.verticalCenter: parent.verticalCenter
                    readonly property bool codigo: /[\/@$=_{}<>|\\]|^\S+\.\S+$|^(ssh|git|sudo|cd|npm|pip|docker) /.test(isla.aviso.texto || "")
                    text: isla.aviso.texto || ""; color: "white"; elide: Text.ElideRight; maximumLineCount: 1
                    font.family: codigo ? "JetBrains Mono" : "Inter"; font.pixelSize: codigo ? 12 : 13
                    font.weight: codigo ? Font.Normal : Font.DemiBold }
                Texto { id: copiadoT; anchors.verticalCenter: parent.verticalCenter; text: "Copiado"; color: raiz.gris2; font.weight: Font.DemiBold }
            }
        }

        // llamada en curso (WhatsApp o tu móvil): quién, y el tiempo en verde; al tocar, vuelve a la llamada
        Capa { nombre: "llamada"
            Row {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 13; spacing: 9
                Icono { anchors.verticalCenter: parent.verticalCenter; que: "telefono"; lado: 16; grosor: 1.7; tinta: raiz.verde }
                Texto { id: llamadaT; anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold
                    text: isla.llamada.nombre || isla.llamada.app || "WhatsApp"
                    width: parent.width - 16 - ondasL.width - reloj.width - 9 * 3 - 4 }
                Ondas { id: ondasL; alto: 11; barras: 4; activas: raiz.vista === "llamada"; tinta: raiz.verde; anchors.verticalCenter: parent.verticalCenter }
                Texto { id: reloj; anchors.verticalCenter: parent.verticalCenter; font.features: { "tnum": 1 }; color: raiz.verde
                    font.weight: Font.DemiBold
                    property int seg: 0
                    text: Math.floor(seg / 60) + ":" + ("0" + (seg % 60)).slice(-2)
                    Timer { interval: 500; repeat: true; triggeredOnStart: true; running: raiz.vista === "llamada"
                        onTriggered: reloj.seg = Math.max(0, Math.floor(Date.now() / 1000 - (isla.llamada.desde || 0))) } }
            }
        }

        // ---------- tu móvil (puente_movil.py) ----------
        component CuadroMovil: Rectangle {
            property string que: "movil"
            property real lado: 40
            width: lado; height: lado; radius: lado * 0.275
            color: Qt.rgba(1, 1, 1, 0.1)
            Icono { anchors.centerIn: parent; que: parent.que; lado: parent.lado * 0.5; grosor: 1.7; tinta: "white" }
        }
        component Tecla: Rectangle {
            property string texto
            height: 22; width: Math.max(24, tt.implicitWidth + 12); radius: 6
            color: Qt.rgba(1, 1, 1, 0.14); border.color: Qt.rgba(1, 1, 1, 0.10)
            Texto { id: tt; anchors.centerIn: parent; text: parent.texto; font.pixelSize: 12; font.weight: Font.DemiBold }
        }
        component BotonRedondo: Item {
            property string icono
            property string ayuda
            property color fondo: Qt.rgba(1, 1, 1, 0.12)
            property real giro: 0
            property bool apagado: false
            property real lado: 44
            signal pulsado()
            width: lado; height: lado
            opacity: apagado ? 0.4 : 1
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            Rectangle {
                anchors.fill: parent; radius: width / 2; color: parent.fondo
                scale: pulsaR.pressed ? 0.9 : (sobreR.hovered ? 1.05 : 1)
                Behavior on scale { NumberAnimation { duration: 120 } }
                Icono { anchors.centerIn: parent; que: parent.parent.icono; lado: parent.width * 0.44; grosor: 1.8; tinta: "white"
                    rotation: parent.parent.giro }
                HoverHandler { id: sobreR; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: pulsaR; onTapped: if (!parent.parent.apagado) parent.parent.pulsado() }
            }
        }

        // «Copiado en tu S24 Ultra»: lo copiaste en el móvil y ya está en el PC
        Capa { nombre: "movilCopiado"
            Row {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 18
                spacing: 12
                CuadroMovil { anchors.verticalCenter: parent.verticalCenter }
                Column {
                    width: parent.width - 40 - teclas.width - 24; anchors.verticalCenter: parent.verticalCenter; spacing: 3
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

        // te están llamando al móvil: silenciar, colgar y coger (color solo en colgar y coger)
        Capa { nombre: "movilLlamada"
            Row {
                anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18
                spacing: 13
                Item {
                    width: 48; height: 48; anchors.verticalCenter: parent.verticalCenter
                    // halo blanco muy suave que respira mientras suena
                    Rectangle { id: haloL; anchors.centerIn: parent; width: 48; height: 48; radius: 24; color: "transparent"
                        border.color: "white"; property real f: 0
                        border.width: 2 + f * 7; opacity: 0.16 * (1 - f); scale: 1 + f * 0.15
                        NumberAnimation on f { running: raiz.vista === "movilLlamada" && !isla.movil.silenciada
                            from: 0; to: 1; duration: 1600; loops: Animation.Infinite; easing.type: Easing.OutCubic } }
                    Avatar { lado: 48; iniciales: isla.movil.iniciales || "?" }
                }
                Column {
                    width: parent.width - 48 - botonesL.width - 26; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Texto { width: parent.width; text: isla.movil.nombre || ""; font.pixelSize: 17; font.weight: Font.DemiBold; font.letterSpacing: -0.2 }
                    Texto { width: parent.width; font.pixelSize: 13; color: raiz.gris1; font.weight: Font.Normal
                        text: isla.movil.botones === false ? "Abre «Mi móvil» para contestar desde el PC"
                            : isla.movil.silenciada ? "Sin timbre, sigue sonando en tu móvil" : "Llamada en tu móvil" }
                }
                Row {
                    id: botonesL; spacing: 10; anchors.verticalCenter: parent.verticalCenter
                    BotonRedondo { lado: 36; icono: "sinTimbre"; ayuda: "Silenciar"; apagado: !!isla.movil.silenciada || isla.movil.botones === false
                        onPulsado: isla.accion("movil:silenciar") }
                    BotonRedondo { icono: "telefono"; giro: 135; ayuda: "Colgar"; fondo: raiz.rojo; apagado: isla.movil.botones === false
                        onPulsado: isla.accion("movil:rechazar") }
                    BotonRedondo { icono: "telefono"; ayuda: "Coger"; fondo: raiz.verde; apagado: isla.movil.botones === false
                        onPulsado: isla.accion("movil:responder") }
                }
            }
        }

        // SMS del móvil: se lee y se contesta aquí (Intro envía, Esc lo deja)
        Capa { nombre: "movilSms"
            Item {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 16; anchors.topMargin: 14
                Row {
                    id: cabSms; width: parent.width; spacing: 12
                    Avatar { iniciales: isla.movil.iniciales || (isla.movil.titulo || "?").charAt(0).toUpperCase(); app: "aurora-movil" }
                    Column {
                        width: parent.width - 52; spacing: 2
                        Item { width: parent.width; height: tituloSms.implicitHeight
                            Texto { id: tituloSms; width: parent.width - horaSms.implicitWidth - 8; text: isla.movil.titulo || ""; font.pixelSize: 15; font.weight: Font.DemiBold }
                            Texto { id: horaSms; anchors.right: parent.right; anchors.baseline: tituloSms.baseline; text: "ahora"; font.pixelSize: 12; color: raiz.gris2 } }
                        Text { width: parent.width; text: isla.movil.texto || ""; color: raiz.gris1
                            font.family: "Inter"; font.pixelSize: 14; wrapMode: Text.Wrap; maximumLineCount: 2
                            elide: Text.ElideRight; lineHeight: 1.1 }
                    }
                }
                Row {
                    visible: !!isla.movil.puedeResponder
                    anchors.left: parent.left; anchors.leftMargin: 52; anchors.right: parent.right
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 14; spacing: 8
                    Rectangle {
                        width: parent.width - 48; height: 38; radius: 19
                        color: Qt.rgba(1, 1, 1, 0.10); border.color: campoSms.activeFocus ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(1, 1, 1, 0.14)
                        TextInput {
                            id: campoSms
                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter; clip: true
                            color: "white"; font.family: "Inter"; font.pixelSize: 13; selectionColor: "#5a5a66"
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
                        width: 38; height: 38; radius: 19; color: campoSms.text.trim() ? "white" : Qt.rgba(1, 1, 1, 0.14)
                        Icono { anchors.centerIn: parent; que: "subir"; lado: 18; grosor: 2; tinta: campoSms.text.trim() ? "black" : "white" }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: campoSms.accepted() }
                    }
                }
            }
        }

        // código de verificación de un SMS: el número grande y fácil de leer
        Capa { nombre: "movilCodigo"
            Row {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; anchors.topMargin: 2
                spacing: 12
                CuadroMovil { que: "sms"; anchors.verticalCenter: parent.verticalCenter }
                Column {
                    width: parent.width - 40 - botonCod.width - 24; anchors.verticalCenter: parent.verticalCenter; spacing: 0
                    Texto { width: parent.width; text: isla.movil.origen || "Código"; font.pixelSize: 12; color: Qt.rgba(1, 1, 1, 0.55); font.weight: Font.Normal }
                    Text { text: isla.movil.codigo || ""; color: "white"; font.family: "Inter"; font.pixelSize: 22
                        font.weight: Font.DemiBold; font.letterSpacing: 1.5; font.features: { "tnum": 1 } }
                }
                BotonPastilla { id: botonCod; texto: "Copiar"; anchors.verticalCenter: parent.verticalCenter
                    onPulsado: isla.accion("movil:copiar-codigo") }
            }
        }

        // tareas largas: git, instalaciones, Docker, GPU...
        Capa { nombre: "progreso"
            Row {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 9
                Icono { que: isla.progreso.icono || "rayo"; lado: 16; grosor: 1.7; tinta: "white"
                    anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 16 - derecha.width - 18; anchors.verticalCenter: parent.verticalCenter
                    text: isla.progreso.texto || ""; font.weight: Font.DemiBold }
                Row {
                    id: derecha; spacing: 8; anchors.verticalCenter: parent.verticalCenter
                    // con porcentaje (GPU): barra; sin él: tiempo que lleva + anillo que gira
                    Texto { id: tiempoP; anchors.verticalCenter: parent.verticalCenter; color: isla.progreso.porcentaje >= 0 ? "white" : raiz.gris2
                        font.weight: Font.DemiBold; font.features: { "tnum": 1 }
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

        // dictado por voz (Super+D): micro en rojo + onda blanca con la voz real + tiempo
        Capa { nombre: "dictado"
            Row {
                id: filaDict
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 9
                readonly property bool escucha: isla.dictado.estado === "escuchando"
                Item {
                    width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
                    Icono { anchors.centerIn: parent; visible: filaDict.escucha; que: "micro"; lado: 16; grosor: 1.7; tinta: raiz.rojo }
                    // escribiendo: anillo fino que gira
                    Shape {
                        visible: !filaDict.escucha
                        anchors.centerIn: parent; width: 16; height: 16
                        preferredRendererType: Shape.CurveRenderer
                        RotationAnimation on rotation { running: raiz.vista === "dictado" && !filaDict.escucha; from: 0; to: 360; duration: 1000; loops: Animation.Infinite }
                        ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.2); strokeWidth: 2; fillColor: "transparent"
                            PathAngleArc { centerX: 8; centerY: 8; radiusX: 6.5; radiusY: 6.5; startAngle: 0; sweepAngle: 360 } }
                        ShapePath { strokeColor: "white"; strokeWidth: 2; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                            PathAngleArc { centerX: 8; centerY: 8; radiusX: 6.5; radiusY: 6.5; startAngle: -90; sweepAngle: 110 } }
                    }
                }
                Texto { id: dictT; visible: !filaDict.escucha; anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold
                    text: "Escribiendo…" }
                // onda: cada barra es el volumen real del micro
                Item {
                    width: parent.width - 16 - (dictT.visible ? dictT.implicitWidth + 9 : 0) - dictS.implicitWidth - 18; height: 18
                    anchors.verticalCenter: parent.verticalCenter
                    visible: filaDict.escucha
                    Row {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Repeater {
                            model: 26
                            Rectangle {
                                required property int index
                                readonly property var nv: isla.dictado.niveles || []
                                width: 2.4; radius: 1.2; antialiasing: true; anchors.verticalCenter: parent.verticalCenter
                                color: "white"
                                height: 3 + 13 * Math.min(1, nv.length ? (nv[index % nv.length] || 0) : 0)
                                Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                            }
                        }
                    }
                }
                Item { visible: !filaDict.escucha; width: parent.width - 16 - dictT.implicitWidth - dictS.implicitWidth - 27; height: 1 }
                Texto { id: dictS; anchors.verticalCenter: parent.verticalCenter; color: raiz.gris2; font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                    text: { const s = isla.dictado.seg || 0; return Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2) } }
            }
        }
        Capa { nombre: "dictadoHecho"
            Row {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 13; spacing: 9
                Icono { anchors.verticalCenter: parent.verticalCenter; que: "okCirculo"; lado: 16; grosor: 1.7 }
                Texto { anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; width: parent.width - 25
                    text: (isla.dictado.palabras || 0) === 0 ? "No he oído nada"
                          : isla.dictado.palabras === 1 ? "1 palabra escrita" : isla.dictado.palabras + " palabras escritas" }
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
                    Losa { id: cuadroC; icono: isla.confirmar.icono || "alerta"; tinta: conf.rojo ? raiz.rojo : "white" }
                    Column {
                        width: parent.width - 40 - 13; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Texto { width: parent.width; elide: Text.ElideRight; text: isla.confirmar.pregunta || "¿Lo hago?"
                            font.pixelSize: 15; font.weight: Font.DemiBold }
                        Row {
                            spacing: 6
                            Icono { que: "micro"; lado: 13; grosor: 1.8; tinta: "#FF453A"; anchors.verticalCenter: parent.verticalCenter
                                SequentialAnimation on opacity { running: raiz.vista === "ordenConfirmar"; loops: Animation.Infinite
                                    NumberAnimation { to: 0.4; duration: 650; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine } } }
                            Texto { text: "Di «sí» o pulsa un botón"; font.pixelSize: 13; font.weight: Font.Normal; color: raiz.gris1 }
                        }
                    }
                }
                // cuenta atrás: si no respondes, no se hace
                Column {
                    anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.bottomMargin: 2; spacing: 5
                    Texto { text: "Se cancela en " + Math.ceil(conf.quedan) + " s"; font.pixelSize: 11; color: raiz.gris2
                        font.features: { "tnum": 1 } }
                    Forma { width: 150; height: 4; radio: 2; relleno: Qt.rgba(1, 1, 1, 0.14)
                        Forma { width: Math.max(4, 150 * conf.quedan / conf.total); height: 4; radio: 2; relleno: raiz.gris1 } }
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
            readonly property bool peligro: (["apagar", "reiniciar", "borrar"].indexOf(isla.confirmar.icono || "") >= 0)
            relleno: principal ? (peligro ? "#FF453A" : "white")
                               : (sobreC.hovered ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.12))
            scale: pulsaC.pressed ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            Texto { id: etC; anchors.centerIn: parent; text: parent.texto; font.pixelSize: 13; font.weight: Font.DemiBold
                color: parent.principal && !parent.peligro ? "black" : "white" }
            HoverHandler { id: sobreC; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: pulsaC; onTapped: parent.pulsado() }
        }

        // colocar ventanas: los cinco repartos. Los huecos miden y están donde dice el script de KWin
        // «aurora_colocar» (bandeja de 560 px, uno cada 100 px, de 78 × 50); si cambian aquí, también allí.
        Capa { id: capaColocar; nombre: "colocar"
            Repeater {
                model: [[[0, 0, 1, 1]], [[0, 0, 0.5, 1], [0.5, 0, 0.5, 1]], [[0, 0, 0.66, 1], [0.66, 0, 0.34, 1]],
                        [[0, 0, 1 / 3, 1], [1 / 3, 0, 1 / 3, 1], [2 / 3, 0, 1 / 3, 1]],
                        [[0, 0, 0.5, 0.5], [0.5, 0, 0.5, 0.5], [0, 0.5, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]]]
                delegate: Item {
                    id: reparto
                    required property var modelData
                    required property int index
                    x: (capaColocar.width - 560) / 2 + 41 + index * 100; y: 38
                    width: 78; height: 50
                    Repeater {
                        model: reparto.modelData
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool elegido: isla.colocar.zona === "" + reparto.index + index
                            x: modelData[0] * 78 + 1.5; y: modelData[1] * 50 + 1.5
                            width: modelData[2] * 78 - 3; height: modelData[3] * 50 - 3
                            radius: 5; antialiasing: true
                            color: elegido ? "#ffffff" : Qt.rgba(1, 1, 1, 0.2)
                            Behavior on color { ColorAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }

        // temporizador Foco
        Capa { nombre: "foco"
            Row {
                id: filaFoco
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 9
                property int quedan: 0
                // el Foco es naranja; los modos de Aurora traen su nombre y su color (examen, concentración)
                readonly property color color: isla.foco.color || "#ff9f0a"
                Timer { interval: 500; repeat: true; triggeredOnStart: true; running: raiz.vista === "foco"
                    onTriggered: parent.quedan = Math.max(0, Math.round((isla.foco.fin || 0) - Date.now() / 1000)) }
                Shape {
                    width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeColor: Qt.rgba(filaFoco.color.r, filaFoco.color.g, filaFoco.color.b, 0.25); strokeWidth: 2; fillColor: "transparent"
                        PathAngleArc { centerX: 8; centerY: 8; radiusX: 6.5; radiusY: 6.5; startAngle: 0; sweepAngle: 360 } }
                    ShapePath { strokeColor: filaFoco.color; strokeWidth: 2; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 8; centerY: 8; radiusX: 6.5; radiusY: 6.5; startAngle: -90
                            sweepAngle: -360 * filaFoco.quedan / Math.max(1, isla.foco.total || 1500) } }
                }
                Texto { id: focoT; text: isla.foco.nombre || "Foco"; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                Item { width: parent.width - 16 - focoT.implicitWidth - focoR.width - 26; height: 1 }
                Texto { id: focoR; anchors.verticalCenter: parent.verticalCenter; font.features: { "tnum": 1 }
                    color: filaFoco.color; font.weight: Font.DemiBold
                    text: {
                        var s = parent.quedan, h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
                        return (h > 0 ? h + ":" + ("0" + m).slice(-2) : m) + ":" + ("0" + (s % 60)).slice(-2)
                    } }
            }
        }

        // grabando la pantalla: el tiempo que llevas y el botón de parar
        Capa { nombre: "grabando"
            Item {
                id: filaGraba
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 6
                property int van: 0
                Timer { interval: 250; repeat: true; triggeredOnStart: true; running: raiz.vista === "grabando"
                    onTriggered: filaGraba.van = Math.max(0, Math.floor(Date.now() / 1000 - (isla.grabacion.desde || 0))) }
                Rectangle { id: rojoGraba; width: 9; height: 9; radius: 4.5; color: "#ff453a"; anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity { loops: Animation.Infinite; running: raiz.vista === "grabando"
                        NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } } }
                Texto { anchors.left: rojoGraba.right; anchors.leftMargin: 9; anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: 14; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                    text: {
                        var s = filaGraba.van, h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
                        return (h > 0 ? h + ":" + ("0" + m).slice(-2) : m) + ":" + ("0" + (s % 60)).slice(-2)
                    } }
                Forma {
                    width: 24; height: 24; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    relleno: hoverGraba.hovered ? "#45454d" : "#2b2b31"
                    scale: pulsaGraba.pressed ? 0.92 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 2.5; color: "white" }
                    HoverHandler { id: hoverGraba }
                    TapHandler { id: pulsaGraba; onTapped: isla.accion("parar-grabacion") }
                }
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
                Icono { que: "bajar"; lado: 16; grosor: 1.7; tinta: "white"; anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 16 - 9 - 64 - 9 - tamD.width - 9; font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Descargando " + (isla.descarga.nombre || "") }
                // barra viva (con el % si el navegador lo dice; si no, un trozo que va y viene)
                A.BarraViva { width: 64; height: 5; anchors.verticalCenter: parent.verticalCenter
                    visible: raiz.capa === "descarga"
                    estilo: raiz.estiloBarra; vivo: raiz.barraViva
                    valor: raiz.pctDescarga >= 0 ? raiz.pctDescarga / 100 : -1 }
                Item { id: tamD; width: raiz.pctDescarga >= 0 ? pctD.implicitWidth : tamDT.implicitWidth; height: parent.height
                    Texto { id: tamDT; visible: raiz.pctDescarga < 0; text: isla.descarga.tam || ""; color: Qt.rgba(1, 1, 1, 0.5); anchors.verticalCenter: parent.verticalCenter }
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
            property color tinta: "white"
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
                    Texto { width: parent.width; text: tp.detalle; font.pixelSize: 13; color: Qt.rgba(1, 1, 1, 0.5) }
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
                icono: isla.progreso.icono || "rayo"; tinta: "white"
                titulo: isla.progreso.texto || ""
                property int seg: 0
                Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: raiz.vista === "progresoGrande"
                    onTriggered: tarjP.seg = Math.max(0, Math.floor(Date.now() / 1000 - (isla.progreso.desde || 0))) }
                detalle: "Lleva " + Math.floor(seg / 60) + ":" + ("0" + (seg % 60)).slice(-2)
                pct: raiz.pctProgreso
                boton: "Ocultar"; accionBoton: "quitar-progreso"
            }
        }

        // imagen que se está creando en el PC: la vista previa se va aclarando según avanza
        Capa { nombre: "imagen"
            Row {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 14; spacing: 9
                Icono { que: "imagen"; lado: 16; grosor: 1.7; tinta: "white"; anchors.verticalCenter: parent.verticalCenter }
                Texto { width: parent.width - 16 - pctImg.implicitWidth - 64 - 27; anchors.verticalCenter: parent.verticalCenter
                    text: isla.imagen.texto || ""; font.weight: Font.DemiBold }
                Texto { id: pctImg; anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold
                    text: Math.round(isla.imagen.porcentaje || 0) + " %"; font.features: { "tnum": 1 } }
                A.BarraViva { width: 64; height: 5; anchors.verticalCenter: parent.verticalCenter
                    visible: raiz.capa === "imagen"; estilo: raiz.estiloBarra; vivo: raiz.barraViva
                    valor: isla.imagen.porcentaje > 0 ? isla.imagen.porcentaje / 100 : -1 }
            }
        }
        Capa { nombre: "imagenGrande"
            Item {
                anchors.fill: parent; anchors.margins: 18
                Rectangle {
                    id: marcoImg; width: 118; height: 118; radius: 14; color: Qt.rgba(1, 1, 1, 0.08)
                    Icono { anchors.centerIn: parent; que: "imagen"; lado: 30; grosor: 1.5; tinta: Qt.rgba(1, 1, 1, 0.35)
                        visible: !isla.imagen.vista }
                    Image { id: vistaImg; anchors.fill: parent; source: isla.imagen.vista || ""; visible: false
                        fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true; asynchronous: false; cache: false }
                    Rectangle { id: mascaraImg; anchors.fill: parent; radius: 14; visible: false; layer.enabled: true; antialiasing: true }
                    MultiEffect { anchors.fill: parent; source: vistaImg; visible: !!isla.imagen.vista
                        maskEnabled: true; maskSource: mascaraImg; maskThresholdMin: 0.5; maskSpreadAtMin: 1
                        blurEnabled: true; blurMax: 24; autoPaddingEnabled: false
                        blur: Math.max(0.12, 0.9 * (1 - (isla.imagen.porcentaje || 0) / 100)) }
                }
                Column {
                    anchors.left: marcoImg.right; anchors.leftMargin: 18; anchors.right: parent.right; spacing: 0
                    Item { width: parent.width; height: 20
                        Texto { width: parent.width - pctImgG.width - 8; text: isla.imagen.texto || ""; font.pixelSize: 13
                            color: raiz.gris1; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                        Texto { id: pctImgG; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(isla.imagen.porcentaje || 0) + " %"; font.pixelSize: 13; color: raiz.gris2
                            font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                    }
                    Item { width: 1; height: 5 }
                    Text { width: parent.width; height: 42; text: isla.imagen.frase || ""; color: "white"; font.family: "Inter"
                        font.pixelSize: 16; font.weight: Font.DemiBold; font.letterSpacing: -0.15; wrapMode: Text.WordWrap
                        maximumLineCount: 2; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                    Item { width: 1; height: 7 }
                    A.BarraViva { width: parent.width; height: 6; visible: raiz.capa === "imagenGrande"
                        estilo: raiz.estiloBarra; vivo: raiz.barraViva
                        valor: isla.imagen.porcentaje > 0 ? isla.imagen.porcentaje / 100 : -1 }
                    Item { width: 1; height: 6 }
                    Item { width: parent.width; height: 32
                        Texto { width: parent.width - cancelarImg.width - 8; anchors.verticalCenter: parent.verticalCenter
                            text: isla.imagen.detalle || "Preparando…"; font.pixelSize: 13; color: raiz.gris2; font.features: { "tnum": 1 } }
                        BotonPastilla { id: cancelarImg; anchors.right: parent.right; texto: "Cancelar"
                            onPulsado: isla.accion("cancelar-imagen") }
                    }
                }
            }
        }

        Capa { nombre: "descargaLista"
            Row {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 9
                // el círculo aparece con un rebote y el visto se dibuja de izquierda a derecha
                Rectangle { id: bolaOk; width: 16; height: 16; radius: 8; color: "transparent"; border.width: 1.6; border.color: "white"
                    anchors.verticalCenter: parent.verticalCenter
                    A.Visto { id: vistoOk; anchors.centerIn: parent; lado: 10; tinta: "white"; grosor: 1.7 }
                    Connections { target: raiz
                        function onVistaChanged() { if (raiz.vista === "descargaLista") { aparecerOk.restart(); vistoOk.dibujar() } } }
                    NumberAnimation { id: aparecerOk; target: bolaOk; property: "scale"; from: 0.7; to: 1; duration: 320
                        easing.type: Easing.OutCubic } }
                Texto { width: parent.width - 16 - 9 - 9 - abrirT.width; anchors.verticalCenter: parent.verticalCenter
                    text: "Descarga completa"; font.weight: Font.DemiBold }
                Texto { id: abrirT; text: "Abrir"; color: raiz.gris2; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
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

        // respuesta de Auraxia: se lee como un mensaje; con el ratón encima, Copiar y Seguir en Auraxia
        component TarjetaIA: Item {
            property bool botones: false
            anchors.fill: parent; anchors.topMargin: 14; anchors.leftMargin: 14; anchors.rightMargin: 16; anchors.bottomMargin: 14
            Row {
                width: parent.width; spacing: 12
                Item { width: 40; height: 40
                    Image { anchors.centerIn: parent; source: raiz.mariposa; width: 28; height: 28; sourceSize: Qt.size(112, 112)
                        smooth: true; mipmap: true; fillMode: Image.PreserveAspectFit } }
                Column {
                    width: parent.width - 52; spacing: 2; topPadding: 1
                    Item { width: parent.width; height: tituloIA.implicitHeight
                        Texto { id: tituloIA; text: "Auraxia"; font.pixelSize: 15; font.weight: Font.DemiBold; font.letterSpacing: -0.15 }
                        Texto { anchors.right: parent.right; anchors.baseline: tituloIA.baseline; text: "ahora"; font.pixelSize: 12; color: raiz.gris2 } }
                    Text { width: parent.width; text: isla.ia.texto || "Respuesta lista. Pulsa para verla."
                        color: raiz.gris1; font.family: "Inter"; font.pixelSize: 14; lineHeight: 1.08
                        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                }
            }
            FilaBotones {
                visible: parent.botones
                anchors.bottom: parent.bottom; width: parent.width + 2
                botones: [{ "texto": "Copiar", "id": "copiar-ia" }, { "texto": "Seguir en Auraxia", "id": "abrir-auraxia" }]
                onPulsado: (b) => isla.accion(b.id)
            }
        }
        Capa { nombre: "iaLista"; TarjetaIA {} }
        Capa { nombre: "iaListaBotones"; TarjetaIA { botones: true } }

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
                            color: "white"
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
                                    font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, 0.7) }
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
