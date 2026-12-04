import QtQuick
import QtQuick.Effects
import QtQuick.Window

// Dock de Aurora: lupa suave al pasar el ratón (como el del Mac), etiqueta de cristal con el nombre,
// rebote al abrir una app, punto bajo las apps abiertas y raya antes de Descargas y Papelera.
// Solo usa QtQuick (se puede probar fuera de Plasma). main.qml le da las apps (el TasksModel de
// Plasma), el dibujo de cada icono y recoge los clics.
Item {
    id: dock

    property var tareas                    // modelo con: decoration, display, AppName, IsLauncher, IsWindow, IsActive, IsStartup, IsDemandingAttention, IsMinimized
    property Component icono               // cómo se dibuja un icono: recibe «fuente»
    property var extras: []
    // apps abiertas que Plasma no sabe unir a su icono fijado (Claude, Spotify...): la ventana se
    // esconde y su icono fijado hace de ella. oculto[fila] = true; gemelo[fila del fijado] = fila de la ventana
    property var oculto: []
    property var gemelo: ({})
    function vis(i) { return i >= n || !oculto[i] }                // tras la raya: [{ nombre, fuente, id }]
    property bool oscuro: false
    property url fondo: ""                 // fondo de pantalla de ahora (para el cristal esmerilado)
    // sin gráfica (máquina virtual sin 3D) los efectos no se dibujan: entonces, cristal liso
    readonly property bool conEfectos: GraphicsInfo.api !== GraphicsInfo.Software
    property real base: 52                 // tamaño normal de los iconos
    property real aumento: 1.9             // cuánto crece el icono bajo el ratón (1 = sin lupa). Medido en el vídeo: ~1,9
    property real alcance: 3.6             // a cuántos iconos alrededor llega la lupa (medido: ~3,6)
    readonly property real hueco: 6
    readonly property real relleno: 9      // margen dentro del cristal
    readonly property real abajo: 6        // separación del borde de la pantalla
    readonly property real anchoRaya: 13

    signal clic(int indice, int boton, var item)
    signal clicExtra(string id)
    signal mover(int desde, int hasta)
    signal publicar(int indice, var item)  // para que la animación de minimizar vaya al icono

    readonly property int n: repe.count
    Timer { interval: 3000; running: true
        onTriggered: console.warn("aurora-dock: iconos=" + repe.count + " modelo=" + (dock.tareas ? dock.tareas.count : "nulo")) }
    readonly property int nExtras: extras.length
    readonly property int nTotal: n + (nExtras > 0 ? nExtras + 1 : 0)
    readonly property int nVis: { var c = 0; for (var i = 0; i < n; ++i) if (!oculto[i]) c++; return c }
    readonly property int nTotalVis: nVis + (nExtras > 0 ? nExtras + 1 : 0)
    readonly property real anchoBase: relleno * 2 + nVis * base + (nExtras > 0 ? anchoRaya + nExtras * base : 0)
                                      + Math.max(0, nTotalVis - 1) * hueco
    readonly property real alturaCristal: base + relleno * 2
    readonly property real maximo: base * aumento
    // ancho que pide a la barra: el normal + lo que puede crecer con la lupa (así la barra no cambia de tamaño)
    // (con la lupa el dock crece unos (aumento-1)·base·alcance·base/(base+hueco) px en total; se deja ese
    //  sitio más margen para la etiqueta del primer y el último icono, que sobresale por los lados)
    readonly property real crecimiento: (aumento - 1) * base * alcance * base / (base + hueco)
    implicitWidth: Math.ceil(anchoBase + crecimiento + 2 * 60)
    // alto: cristal + lo que sube el icono con la lupa + la etiqueta (30) + el salto del rebote
    implicitHeight: Math.ceil(alturaCristal + abajo + (maximo - base) + 30 + 6 + base * 0.42 + 8)

    // --- la lupa ---
    property real ratonX: -1000
    property real h: 0                       // 0 = sin lupa, 1 = lupa del todo (con muelle)
    property bool dentro: false
    // Medido fotograma a fotograma en el vídeo del Mac: la lupa entra en ~80 ms y sale en ~110 ms,
    // las dos con curva «ease-in-out» (arranca suave, acelera y frena al final)
    property bool sinAnimacion: false     // para las pruebas fotograma a fotograma
    Behavior on h { enabled: !dock.sinAnimacion; NumberAnimation { duration: dock.dentro ? 80 : 110; easing.type: Easing.InOutQuad } }
    readonly property real izquierdaBase: (width - anchoBase) / 2
    readonly property real ratonBase: ratonX - izquierdaBase   // ratón medido sobre el dock sin lupa

    // centro (sin lupa) del elemento k: 0..n-1 apps, n = raya, n+1.. = extras
    function centroBase(k) {
        var x = relleno
        for (var i = 0; i < k; ++i)
            if (vis(i)) x += (i === n ? anchoRaya : base) + hueco
        return x + (k === n ? anchoRaya : base) / 2
    }
    function tam(k) {
        if (h <= 0.001 || aumento <= 1.001) return base
        var d = Math.abs(ratonBase - centroBase(k))
        var r = base * alcance
        if (d >= r) return base
        var f = (Math.cos(Math.PI * d / r) + 1) / 2
        return base * (1 + (aumento - 1) * f * h)
    }
    // el que está debajo del ratón (para la etiqueta)
    readonly property int cercano: {
        if (!dentro) return -1
        var mejor = -1, md = 1e9
        for (var k = 0; k < nTotal; ++k) {
            if ((k === n && nExtras > 0) || !vis(k)) continue
            var d = Math.abs(ratonBase - centroBase(k))
            if (d < md) { md = d; mejor = k }
        }
        return md < base * 0.75 ? mejor : -1
    }

    // Con el fondo desenfocado detrás, el cristal es un velo suave (deja ver los colores del fondo);
    // sin él, un cristal más tapado. En oscuro, algo más claro y con borde: así no se pierde en negro.
    readonly property bool esmerilado: vidrio.visible
    readonly property color cCristal: esmerilado
        ? (oscuro ? Qt.rgba(0.08, 0.07, 0.16, 0.08) : Qt.rgba(1, 1, 1, 0.05))     // «más cristal» (4-dic)
        : (oscuro ? Qt.rgba(0.22, 0.22, 0.30, 0.50) : Qt.rgba(1, 1, 1, 0.34))
    readonly property color cBorde: oscuro ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.80)
    readonly property color cPunto: oscuro ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.62)

    // sombra suave (debajo de todo: no oscurece el cristal)
    Rectangle {
        x: cristal.x + 4; y: cristal.y + 6; width: cristal.width - 8; height: cristal.height
        radius: cristal.radius; color: Qt.rgba(0, 0, 0, dock.oscuro ? 0.30 : 0.10)
    }

    // --- cristal esmerilado: el fondo de pantalla, desenfocado, recortado con la forma del dock ---
    // (KWin no puede desenfocar detrás del dock porque su barra es transparente para dejar crecer
    //  los iconos; como el dock está sobre el escritorio, se pinta aquí el mismo fondo desenfocado)
    Item {
        id: vidrio
        visible: dock.fondo != "" && dock.conEfectos && imgFondo.status === Image.Ready
        x: cristal.x; y: cristal.y; width: cristal.width; height: cristal.height
        clip: true
        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true; maskSource: mascaraVidrio
            maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
        }
        Image {
            id: imgFondo
            source: dock.fondo
            cache: false; asynchronous: true
            sourceSize.width: 1280
            fillMode: Image.PreserveAspectCrop
            width: Screen.width; height: Screen.height
            // se coloca donde está en la pantalla, para que coincida con el fondo de verdad
            x: { cristal.x; cristal.width; dock.width; return Screen.virtualX - vidrio.mapToGlobal(0, 0).x }
            y: { cristal.y; cristal.height; dock.height; return Screen.virtualY - vidrio.mapToGlobal(0, 0).y }
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 40; saturation: 0.6; brightness: 0.03 }
        }
        // el fondo cambia poco a poco durante el día (aurora-fondo, cada 10 min)
        Timer {
            interval: 600000; repeat: true; running: true
            onTriggered: { imgFondo.source = ""; imgFondo.source = dock.fondo }
        }
    }
    Item {
        id: mascaraVidrio
        visible: false; layer.enabled: true
        width: cristal.width; height: cristal.height
        Rectangle { anchors.fill: parent; radius: cristal.radius; color: "black" }
    }

    // --- cristal ---
    Rectangle {
        id: cristal
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: dock.abajo
        width: fila.width + dock.relleno * 2
        height: dock.alturaCristal
        radius: 22
        color: dock.cCristal
        border.color: dock.cBorde; border.width: 1
        // brillo de arriba (como el cristal líquido)
        Forma {
            anchors.fill: parent; anchors.margins: 1; radio: parent.radius - 1
            // brillo arriba, transparente en medio y un reflejo suave abajo (como un vidrio)
            colores: [Qt.rgba(1, 1, 1, dock.oscuro ? 0.20 : 0.32), Qt.rgba(1, 1, 1, dock.oscuro ? 0.02 : 0.04), Qt.rgba(1, 1, 1, dock.oscuro ? 0.06 : 0.10)]
            posiciones: [0, 0.42, 1]
        }
        // filo de luz arriba (el canto del cristal)
        Rectangle {
            x: parent.radius * 0.5; y: 1; width: parent.width - parent.radius; height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.15; color: Qt.rgba(1, 1, 1, dock.oscuro ? 0.45 : 0.75) }
                GradientStop { position: 0.85; color: Qt.rgba(1, 1, 1, dock.oscuro ? 0.45 : 0.75) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
    }

    // --- iconos ---
    Row {
        id: fila
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        spacing: dock.hueco
        height: parent.height

        Repeater {
            id: repe
            model: dock.tareas
            delegate: Item {
                id: elem
                readonly property int k: index
                width: dock.tam(k); height: fila.height
                visible: !dock.oculto[index]
                property real salto: 0
                readonly property bool abierta: model.IsWindow === true || dock.gemelo[index] !== undefined
                readonly property bool lanzando: model.IsStartup === true
                property bool apretado: false

                // dónde está el icono en pantalla (la animación de minimizar va hacia él). Se vuelve a
                // mandar cuando el dock se recoloca y la lupa está en reposo.
                Timer { id: publicarLuego; interval: 300; onTriggered: if (dock.h < 0.01) dock.publicar(index, dibujo) }
                Component.onCompleted: publicarLuego.restart()
                onAbiertaChanged: if (abierta) publicarLuego.restart()
                onXChanged: publicarLuego.restart()
                Connections { target: dock; function onHChanged() { if (dock.h < 0.01) publicarLuego.restart() } }

                // rebote al abrir (como el Mac) y mientras pide atención
                SequentialAnimation {
                    id: rebote
                    loops: 2
                    NumberAnimation { target: elem; property: "salto"; to: -dock.base * 0.42; duration: 260; easing.type: Easing.OutQuad }
                    NumberAnimation { target: elem; property: "salto"; to: 0; duration: 300; easing.type: Easing.OutBounce }
                }
                SequentialAnimation {
                    running: model.IsDemandingAttention === true
                    loops: Animation.Infinite
                    NumberAnimation { target: elem; property: "salto"; to: -dock.base * 0.42; duration: 260; easing.type: Easing.OutQuad }
                    NumberAnimation { target: elem; property: "salto"; to: 0; duration: 300; easing.type: Easing.OutBounce }
                    PauseAnimation { duration: 700 }
                    onStopped: elem.salto = 0
                }
                onLanzandoChanged: if (lanzando && !rebote.running) rebote.start()
                function rebotar() { if (!rebote.running) rebote.start() }

                Loader {
                    id: dibujo
                    width: parent.width; height: width
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: dock.abajo + dock.relleno - elem.salto
                    sourceComponent: dock.icono
                    property var fuente: model.decoration
                    opacity: elem.apretado ? 0.7 : 1
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                }
                // punto de app abierta
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom; anchors.bottomMargin: dock.abajo + 2.5
                    width: 4.5; height: 4.5; radius: 2.25
                    color: dock.cPunto
                    opacity: elem.abierta ? 1 : 0
                    scale: elem.abierta ? 1 : 0.2
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                }
                Etiqueta {
                    texto: model.AppName || model.display || ""
                    mostrar: dock.cercano === elem.k && !arrastre.activo
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: dibujo.y - height - 6
                }
            }
        }

        // raya antes de Descargas y Papelera
        Item {
            visible: dock.nExtras > 0
            width: dock.anchoRaya; height: fila.height
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: dock.abajo + dock.relleno + 4
                width: 1; height: dock.base - 8
                color: dock.oscuro ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(0, 0, 0, 0.18)
            }
        }

        Repeater {
            model: dock.extras
            delegate: Item {
                id: ex
                required property var modelData
                required property int index
                readonly property int k: dock.n + 1 + index
                width: dock.tam(k); height: fila.height
                property bool apretado: false
                Loader {
                    id: dibujoEx
                    width: parent.width; height: width
                    anchors.bottom: parent.bottom; anchors.bottomMargin: dock.abajo + dock.relleno
                    sourceComponent: dock.icono
                    property var fuente: ex.modelData.fuente
                    opacity: ex.apretado ? 0.7 : 1
                }
                Etiqueta {
                    texto: ex.modelData.nombre
                    mostrar: dock.cercano === ex.k
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: dibujoEx.y - height - 6
                }
            }
        }
    }

    // etiqueta de cristal con el nombre y su piquito. Medido en el vídeo: aparece de golpe al entrar
    // y, al salir, espera ~90 ms (lo que tarda la lupa en bajar) y se desvanece en ~100 ms.
    component Etiqueta: Item {
        id: et
        property string texto
        property bool mostrar: false
        width: caja.width; height: caja.height + 6
        visible: opacity > 0
        opacity: 0
        states: State { name: "si"; when: et.mostrar; PropertyChanges { et.opacity: 1 } }
        transitions: [
            Transition { to: "si"; NumberAnimation { property: "opacity"; duration: 0 } },
            Transition { from: "si"; SequentialAnimation { PauseAnimation { duration: 90 } NumberAnimation { property: "opacity"; duration: 100; easing.type: Easing.OutQuad } } }
        ]
        Rectangle {
            id: caja
            width: t.implicitWidth + 22; height: 24; radius: 12
            color: dock.oscuro ? Qt.rgba(0.30, 0.30, 0.40, 0.96) : Qt.rgba(0.93, 0.93, 0.98, 0.92)
            border.color: dock.oscuro ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(0, 0, 0, 0.06)
            Text {
                id: t; anchors.centerIn: parent
                text: et.texto
                color: dock.oscuro ? "#F2F2FA" : "#2A2A3A"
                font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium
            }
        }
        Rectangle {   // piquito hacia el icono
            anchors.horizontalCenter: caja.horizontalCenter; y: caja.height - 5
            width: 9; height: 9; rotation: 45
            color: caja.color
        }
    }

    // --- ratón: lupa, clics y arrastrar para reordenar ---
    MouseArea {
        id: raton
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        // la lupa funciona sobre el cristal y, ya crecida, sobre los iconos grandes
        function encima(y) { return y >= cristal.y - (dock.maximo - dock.base) * dock.h - 4 }
        onPositionChanged: (e) => {
            dock.ratonX = e.x
            dock.dentro = encima(e.y)
            dock.h = dock.dentro ? 1 : 0
            if (pressed && arrastre.indice >= 0) arrastre.seguir(e.x)
        }
        onExited: { dock.dentro = false; dock.h = 0; arrastre.soltar() }
        function quien(x) {
            var xb = x - dock.izquierdaBase
            for (var k = 0; k < dock.nTotal; ++k) {
                if ((k === dock.n && dock.nExtras > 0) || !dock.vis(k)) continue
                var c = dock.centroBase(k)
                if (Math.abs(xb - c) <= (dock.base + dock.hueco) / 2) return k
            }
            return -1
        }
        property int apretado: -1
        property real xInicio: 0
        onPressed: (e) => {
            if (!encima(e.y)) { e.accepted = false; return }
            apretado = quien(e.x); xInicio = e.x
            var it = elemento(apretado); if (it) it.apretado = true
            if (e.button === Qt.LeftButton && apretado >= 0 && apretado < dock.n) arrastre.indice = apretado
        }
        onReleased: (e) => {
            var it = elemento(apretado); if (it) it.apretado = false
            var fueArrastre = arrastre.activo
            arrastre.soltar()
            if (fueArrastre || apretado < 0 || quien(e.x) !== apretado) { apretado = -1; return }
            if (apretado < dock.n) {
                var el = repe.itemAt(apretado)
                dock.clic(apretado, e.button, el)
            } else if (apretado > dock.n) {
                dock.clicExtra(dock.extras[apretado - dock.n - 1].id)
            }
            apretado = -1
        }
        function elemento(k) {
            if (k < 0) return null
            if (k < dock.n) return repe.itemAt(k)
            return null
        }
    }

    QtObject {
        id: arrastre
        property int indice: -1
        property bool activo: false
        function seguir(x) {
            if (!activo && Math.abs(x - raton.xInicio) > 12) activo = true
            if (!activo) return
            var k = raton.quien(x)
            if (k >= 0 && k < dock.n && k !== indice) {
                dock.mover(indice, k)
                indice = k
                raton.apretado = k
            }
        }
        function soltar() { indice = -1; activo = false }
    }

    function rebotar(i) { var el = repe.itemAt(i); if (el) el.rebotar() }
}
