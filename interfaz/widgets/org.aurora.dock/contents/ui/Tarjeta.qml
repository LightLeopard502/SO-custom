import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "catalogo.js" as Cat

// Un widget pequeño del dock (modo widgets). Solo QtQuick: se puede probar fuera de Plasma.
// «datos» lo rellena main.qml; los clics salen por accion(que, valor) y abrir() (ventanita de cristal).
Rectangle {
    id: t
    property string wid
    property var datos: ({})
    property bool oscuro: false
    property bool vista: false          // en el panel de widgets: solo se enseña, no se pulsa
    signal accion(string que, string valor)
    signal abrir()
    signal mantener()                    // pulsación larga: modo edición

    // colores (iguales que la maqueta aprobada)
    readonly property color tx: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color tx2: oscuro ? Qt.rgba(235 / 255, 233 / 255, 1, 0.58) : "#6B6A80"
    readonly property color ac: oscuro ? "#9A7BFF" : "#7B4DFF"
    readonly property color pista: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.10)
    property bool resaltar: false

    width: wid === "volver" ? 52 : (Cat.W[wid] ? Cat.W[wid].ancho : 100)
    height: 76
    radius: 16
    color: resaltar ? (oscuro ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.66))
                    : (oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.46))
    border.width: 1
    border.color: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.55)
    Behavior on color { ColorAnimation { duration: 120 } }

    component Txt: Text {
        color: t.tx; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
        elide: Text.ElideRight; renderType: Text.QtRendering
    }
    component Txt2: Txt { color: t.tx2; font.pixelSize: 12; font.weight: Font.Medium }
    component Barra: Rectangle {
        property real valor: 0
        property color tinte: t.ac
        height: 5; radius: 2.5; color: t.pista
        Rectangle { height: parent.height; radius: 2.5; color: parent.tinte
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, parent.valor)))
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } } }
    }
    component Aro: Item {
        property real valor: 0
        property color tinte: t.ac
        property real r: 19
        width: 2 * r + 4; height: width
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: t.pista; strokeWidth: 4; fillColor: "transparent"
                PathAngleArc { centerX: 21; centerY: 21; radiusX: 19; radiusY: 19; startAngle: 0; sweepAngle: 360 } }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: tinte; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 21; centerY: 21; radiusX: 19; radiusY: 19; startAngle: -90
                    sweepAngle: Math.max(0.5, 360 * Math.max(0, Math.min(1, valor))) } }
        }
    }

    function hora2(d) { return Qt.formatTime(d, "HH:mm") }
    readonly property var dias: ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"]
    readonly property var meses: ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
    function mmss(s) { s = Math.max(0, Math.round(s)); var m = Math.floor(s / 60), x = s % 60; return m + ":" + (x < 10 ? "0" : "") + x }

    // pulsar en la tarjeta (los botones de dentro tienen su propio MouseArea, encima)
    MouseArea {
        anchors.fill: parent
        enabled: !t.vista
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        pressAndHoldInterval: 550
        onPressAndHold: t.mantener()
        onClicked: (e) => { if (e.button === Qt.RightButton) t.mantener(); else t.pulsar() }
        onWheel: (w) => { if (t.wid === "foco") t.accion("foco-minutos", w.angleDelta.y > 0 ? "5" : "-5"); else w.accepted = false }
    }
    function pulsar() {
        switch (wid) {
        case "volver": accion("volver", ""); break
        case "evento": accion("evento", ""); break
        case "foco": accion("foco", ""); break
        case "auraxia": accion("auraxia", ""); break
        case "movil": accion("movil", ""); break
        case "vista": accion("vista", ""); break
        case "musica": accion("musica", "abrir"); break
        case "red": break
        default: abrir()
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: ({ volver: cVolver, reloj: cReloj, evento: cEvento, musica: cMusica, equipo: cEquipo, foco: cFoco,
                            agua: cAgua, rapidos: cRapidos, auraxia: cAuraxia, movil: cMovil, portapapeles: cPorta,
                            proyectos: cProyectos, red: cRed, vista: cVista })[t.wid] || null
    }

    Component { id: cVolver
        Item {
            // las apps (el mismo icono del lanzador, en pequeño)
            Image { id: icApps; anchors.centerIn: parent; width: 34; height: 34; sourceSize: Qt.size(68, 68)
                source: (t.datos.iconos || "file:///usr/local/share/icons/Aurora/scalable/apps/") + "aurora-apps.svg" }
            Grid { anchors.centerIn: parent; columns: 3; spacing: 3; visible: icApps.status !== Image.Ready
                Repeater { model: 9
                    Rectangle { width: 6; height: 6; radius: 2
                        color: ["#3FD8FF", "#5AA8FF", "#7B5CFF", "#5AA8FF", "#7B5CFF", "#A24BFF", "#7B5CFF", "#A24BFF", "#D946EF"][index] } } }
        }
    }
    Component { id: cReloj
        Item {
            Text { x: 13; y: 12; text: t.hora2(t.datos.hora || new Date()); color: t.tx
                font.family: "Inter Display"; font.pixelSize: 27; font.weight: Font.DemiBold; font.letterSpacing: -0.6
                font.features: { "tnum": 1 } }
            Txt2 { x: 13; y: 46; text: { var d = t.datos.hora || new Date(); return t.dias[d.getDay()] + " " + d.getDate() + " " + t.meses[d.getMonth()] } }
        }
    }
    Component { id: cEvento
        Item {
            readonly property var e: t.datos.evento || {}
            Rectangle { x: 13; y: 11; width: 4; height: 54; radius: 2; color: e.hay ? "#FF9F0A" : t.pista }
            Column { x: 27; y: 11; width: t.width - 40; spacing: 3
                Txt2 { width: parent.width; text: e.hay ? e.hora : (e.conectado ? "Calendario" : "Calendario") }
                Txt { width: parent.width; text: e.hay ? e.titulo : (e.conectado ? "Nada pendiente" : "Conectar calendario") }
                Txt2 { width: parent.width; text: e.hay ? e.cuando : (e.conectado ? "en 3 días" : "pulsa para conectarlo") }
            }
        }
    }
    Component { id: cMusica
        Item {
            id: cm
            readonly property var m: t.datos.musica || {}
            // Onda de cristal al compás (la isla mide el tempo; aquí se lleva el compás con un
            // reloj propio, así el widget no tiene que escuchar el audio). Sin música, nada.
            readonly property real ppm: (m.sonando && m.ritmo && !t.vista) ? (m.ritmo.ppm || 0) : 0
            property int compas: 0
            Timer {
                id: pulso
                running: cm.ppm > 0
                repeat: true
                interval: cm.ppm > 0 ? 60000 / cm.ppm : 1000
                onRunningChanged: if (running) cm.ajustar()
                onTriggered: {
                    var g = repBotones.itemAt(1)
                    var p = g.mapToItem(ondaW, g.width / 2, g.height / 2)
                    var bombo = cm.compas % 2 === 0
                    ondaW.lanzar(bombo ? "bombo" : "palma", bombo ? 0.9 : 0.6, p.x, p.y)
                    cm.compas++
                }
            }
            // en fase con el último golpe que midió la isla
            function ajustar() {
                if (!(ppm > 0) || !m.ritmo) return
                var iv = 60000 / ppm
                var falta = iv - ((Date.now() - (m.ritmo.golpe || 0)) % iv)
                fase.interval = Math.max(1, Math.round(falta)); fase.restart()
            }
            onPpmChanged: ajustar()
            Timer { id: fase; onTriggered: { pulso.restart(); pulso.triggered() } }
            OndaCristal {
                id: ondaW
                anchors.fill: parent
                tinte: cm.m.color || "#1ED760"
                claro: !t.oscuro
                activa: cm.ppm > 0
                intensidad: 0.9
                layer.enabled: activa
                layer.effect: MultiEffect { maskEnabled: true; maskSource: mascaraW; maskThresholdMin: 0.5; maskSpreadAtMin: 0.5 }
            }
            Rectangle { id: mascaraW; anchors.fill: parent; radius: t.radius; visible: false; layer.enabled: true }
            Rectangle { id: portada; x: 13; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 46; radius: 10
                clip: true
                gradient: Gradient { GradientStop { position: 0; color: "#1ED760" } GradientStop { position: 1; color: "#0B6B33" } }
                Image { anchors.fill: parent; source: m.arte || ""; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready
                    sourceSize.width: 92; layer.enabled: true }
                Glifo { anchors.centerIn: parent; width: 20; height: 20; nombre: "play"; color: "white"; visible: !m.arte }
            }
            Column { x: 69; width: t.width - 80; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Txt { width: parent.width; text: m.hay ? m.titulo : "Spotify" }
                Txt2 { width: parent.width; text: m.hay ? m.artista : "No suena nada" }
                Row { id: botonesM; spacing: 12; topPadding: 5
                    Repeater { id: repBotones; model: [["ant", "anterior", 13], [m.sonando ? "pausa" : "play", "play", 15], ["sig", "siguiente", 13]]
                        Glifo { width: modelData[2]; height: width; anchors.verticalCenter: parent.verticalCenter
                            nombre: modelData[0]; color: t.tx
                            MouseArea { anchors.fill: parent; anchors.margins: -5; enabled: !t.vista
                                cursorShape: Qt.PointingHandCursor; onClicked: t.accion("musica", modelData[1]) } } }
                }
            }
        }
    }
    Component { id: cEquipo
        Item {
            readonly property var q: t.datos.equipo || {}
            Txt { x: 13; y: 11; text: "Equipo" }
            Glifo { x: t.width - 28; y: 12; width: 15; height: 15; nombre: "chip"; color: t.tx2 }
            Grid { x: 13; y: 34; columns: 3; rowSpacing: 5; columnSpacing: 6; verticalItemAlignment: Grid.AlignVCenter
                Txt2 { text: "CPU"; width: 30 }
                Barra { width: t.width - 26 - 30 - 40 - 12; valor: (q.cpu || 0) / 100; tinte: "#30D158" }
                Txt2 { text: (q.cpu || 0) + " %"; width: 40; horizontalAlignment: Text.AlignRight }
                Txt2 { text: q.gpu ? "GPU" : "RAM"; width: 30 }
                Barra { width: t.width - 26 - 30 - 40 - 12
                    valor: q.gpu ? (q.gpu_uso || 0) / 100 : (q.ram_usada || 0) / (q.ram_total || 1) }
                Txt2 { width: 40; horizontalAlignment: Text.AlignRight
                    text: q.gpu ? (q.temp !== null && q.temp !== undefined ? q.temp + " °C" : (q.gpu_uso || 0) + " %")
                                : Math.round(100 * (q.ram_usada || 0) / (q.ram_total || 1)) + " %" }
            }
        }
    }
    Component { id: cFoco
        Item {
            readonly property var f: t.datos.foco || { quedan: 1500, total: 1500 }
            Aro { id: aroF; anchors.horizontalCenter: parent.horizontalCenter; y: 6; tinte: "#FF6B3D"
                valor: 1 - f.quedan / Math.max(1, f.total)
                Text { anchors.centerIn: parent; text: t.mmss(f.quedan); color: t.tx; font.family: "Inter"
                    font.pixelSize: 12; font.weight: Font.DemiBold; font.features: { "tnum": 1 } } }
            Txt2 { anchors.horizontalCenter: parent.horizontalCenter; y: 52; text: f.enMarcha ? "Foco" : (f.quedan < f.total ? "En pausa" : "Foco") }
        }
    }
    Component { id: cAgua
        Item {
            readonly property var a: t.datos.agua || { vasos: 0, meta: 8 }
            Aro { anchors.horizontalCenter: parent.horizontalCenter; y: 6; tinte: "#32B4FF"; valor: a.vasos / Math.max(1, a.meta)
                Glifo { anchors.centerIn: parent; width: 16; height: 16; nombre: "vaso"; color: "#32B4FF"; grosor: 1.6 } }
            Txt2 { anchors.horizontalCenter: parent.horizontalCenter; y: 52; text: a.vasos + " de " + a.meta + " vasos" }
        }
    }
    Component { id: cRapidos
        Item {
            readonly property var c: t.datos.control || {}
            Grid { anchors.centerIn: parent; columns: 3; rowSpacing: 6; columnSpacing: 16
                Repeater {
                    model: [["wifi", "wifi", c.red ? !!c.red.wifi : false], ["bt", "bluetooth", c.bt ? !!c.bt.on : false],
                            ["luna", "no-molestar", !!c.nm], ["mando", "juego", !!t.datos.juego],
                            ["tema", "tema", !!c.oscuro], ["micro", "dictado", false]]
                    Rectangle { width: 28; height: 28; radius: 14; color: modelData[2] ? t.ac : t.pista
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Glifo { anchors.centerIn: parent; width: 15; height: 15; grosor: 1.6; nombre: modelData[0]; color: modelData[2] ? "white" : t.tx }
                        MouseArea { anchors.fill: parent; enabled: !t.vista; cursorShape: Qt.PointingHandCursor
                            onClicked: t.accion("control", modelData[1]) } }
                }
            }
        }
    }
    Component { id: cAuraxia
        Item {
            Row { x: 13; y: 11; spacing: 8
                Image { width: 22; height: 22; source: (t.datos.iconos || "file:///usr/local/share/icons/Aurora/scalable/apps/") + "aurora-auraxia.svg"; sourceSize: Qt.size(44, 44)
                    Rectangle { anchors.fill: parent; radius: 6; visible: parent.status !== Image.Ready
                        gradient: Gradient { orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#3FE0FF" } GradientStop { position: 0.5; color: "#8B5CFF" } GradientStop { position: 1; color: "#E040FB" } } } }
                Txt { text: "Auraxia"; anchors.verticalCenter: parent.verticalCenter }
            }
            Rectangle { x: 13; y: 40; width: t.width - 26; height: 26; radius: 13; color: t.pista
                Txt2 { x: 11; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 20; text: "Pregúntale algo…" } }
        }
    }
    Component { id: cMovil
        Item {
            readonly property var m: t.datos.movil || {}
            Aro { x: 11; anchors.verticalCenter: parent.verticalCenter; tinte: (m.bateria || 0) <= 20 ? "#FF453A" : "#30D158"
                valor: m.hay && m.bateria >= 0 ? m.bateria / 100 : 0
                Glifo { anchors.centerIn: parent; width: 16; height: 16; nombre: "movil"; color: t.tx; visible: !(m.hay && m.bateria >= 0) }
                Text { anchors.centerIn: parent; visible: m.hay && m.bateria >= 0; text: (m.bateria || 0) + "%"; color: t.tx
                    font.family: "Inter"; font.pixelSize: 11; font.weight: Font.DemiBold } }
            Column { x: 62; width: t.width - 72; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Txt { width: parent.width; text: "Mi móvil" }
                Txt2 { width: parent.width; text: m.hay ? (m.cargando ? "Cargando" : m.nombre) : "Sin conectar" } }
        }
    }
    Component { id: cPorta
        Item {
            readonly property var it: (t.datos.portapapeles || {}).items || []
            Txt { x: 13; y: 11; text: "Portapapeles" }
            Glifo { x: t.width - 28; y: 12; width: 15; height: 15; nombre: "clip"; color: t.tx2 }
            Rectangle { x: 13; y: 38; width: t.width - 26; height: 26; radius: 8; color: t.pista
                Text { x: 9; width: parent.width - 18; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                    text: it.length ? it[0].replace(/\s+/g, " ") : "Nada copiado"; color: it.length ? t.tx : t.tx2
                    font.family: it.length && /^[\w./~-]+(\s[\w./~-]+)*$/.test(it[0]) && it[0].indexOf(" ") > 0 ? "JetBrains Mono" : "Inter"
                    font.pixelSize: 11; font.weight: Font.Medium } }
        }
    }
    Component { id: cProyectos
        Item {
            readonly property var p: (t.datos.proyectos || {}).proyectos || []
            Txt { x: 13; y: 11; text: "Proyectos" }
            Glifo { x: t.width - 28; y: 12; width: 15; height: 15; nombre: "carpeta"; color: t.tx2 }
            Column { x: 13; y: 34; width: t.width - 26; spacing: 3
                Repeater { model: Math.min(2, p.length)
                    Item { width: parent.width; height: 15
                        Text { width: parent.width - 40; elide: Text.ElideRight; text: p[index].nombre; color: t.tx; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                        Txt2 { anchors.right: parent.right; text: p[index].cuando.replace("hace ", "") } } }
                Txt2 { visible: p.length === 0; text: "En ~/Proyectos" }
            }
        }
    }
    Component { id: cRed
        Item {
            readonly property var r: t.datos.red || {}
            Txt { x: 13; y: 11; text: "Red" }
            Glifo { x: t.width - 28; y: 12; width: 15; height: 15; nombre: "wifi"; color: t.tx2 }
            Row { x: 13; y: 36; spacing: 14
                Repeater { model: [["abajo", r.bajada], ["arriba", r.subida]]
                    Row { spacing: 4
                        Glifo { width: 13; height: 13; nombre: modelData[0]; color: t.tx2; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: t.velocidad(modelData[1]); color: t.tx; font.family: "Inter"; font.pixelSize: 15; font.weight: Font.DemiBold
                            font.features: { "tnum": 1 } }
                        Txt2 { text: t.unidad(modelData[1]); anchors.baseline: parent.children[1].baseline } } }
            }
        }
    }
    function velocidad(mbps) { mbps = mbps || 0; return mbps >= 10 ? Math.round(mbps) : mbps.toFixed(1).replace(".", ",") }
    function unidad(mbps) { return "Mb/s" }
    Component { id: cVista
        Item {
            readonly property var v: t.datos.vista || { quedan: 1200, total: 1200 }
            Aro { anchors.horizontalCenter: parent.horizontalCenter; y: 6; tinte: "#30D158"; valor: 1 - v.quedan / Math.max(1, v.total)
                Glifo { anchors.centerIn: parent; width: 16; height: 16; nombre: "ojo"; color: "#30D158"; grosor: 1.6 } }
            Txt2 { anchors.horizontalCenter: parent.horizontalCenter; y: 52; text: "En " + Math.max(1, Math.ceil(v.quedan / 60)) + " min" }
        }
    }
}
