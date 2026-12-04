import QtQuick
import QtQuick.Shapes
import "catalogo.js" as Cat

// Lo que va dentro de cada ventanita de cristal del dock (maquetas 3 a 6): equipo, accesos rápidos,
// aviso de agua, calendario, portapapeles, proyectos y el panel de widgets. Solo QtQuick.
Item {
    id: p
    property string que
    property var datos: ({})
    property bool oscuro: false
    property var enDock: []              // widgets que ya están en el dock (panel de widgets)
    property bool aviso: false           // agua: ha saltado el aviso (no lo has abierto tú)
    signal accion(string que, string valor)
    signal cerrar()

    readonly property color tx: oscuro ? "#F3F2FB" : "#16152B"
    readonly property color tx2: oscuro ? Qt.rgba(235 / 255, 233 / 255, 1, 0.58) : "#6B6A80"
    readonly property color ac: oscuro ? "#9A7BFF" : "#7B4DFF"
    readonly property color pista: oscuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(22 / 255, 21 / 255, 43 / 255, 0.10)
    readonly property color til: oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.46)
    readonly property color tilBorde: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.55)

    readonly property var tam: ({ equipo: [304, 282], rapidos: [344, 404], agua: [290, 150], reloj: [270, 262],
                                  portapapeles: [320, 236], proyectos: [320, 236], galeria: [880, 470] })
    implicitWidth: (tam[que] || [300, 200])[0]
    implicitHeight: (tam[que] || [300, 200])[1]

    component Txt: Text { color: p.tx; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight }
    component Txt2: Txt { color: p.tx2; font.pixelSize: 12; font.weight: Font.Medium }
    component Til: Rectangle { radius: 14; color: p.til; border.width: 1; border.color: p.tilBorde }
    component Circ: Rectangle { property string g; property bool on: false; width: 30; height: 30; radius: 15
        color: on ? p.ac : p.pista; Behavior on color { ColorAnimation { duration: 160 } }
        Glifo { anchors.centerIn: parent; width: 15; height: 15; grosor: 1.6; nombre: parent.g; color: parent.on ? "white" : p.tx } }
    component Barra: Rectangle {
        property real valor: 0; property color tinte: p.ac
        height: 5; radius: 2.5; color: p.pista
        Rectangle { height: parent.height; radius: 2.5; color: parent.tinte
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, parent.valor)))
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } } }
    }
    component Boton: Rectangle {
        property string texto; property bool fuerte: false; property color tinte: p.ac
        signal pulsado()
        height: 30; radius: 15
        color: fuerte ? tinte : p.til; border.width: fuerte ? 0 : 1; border.color: p.tilBorde
        opacity: zona.pressed ? 0.75 : 1
        Txt { anchors.centerIn: parent; text: parent.texto; font.pixelSize: 13; color: parent.fuerte ? "white" : p.tx }
        MouseArea { id: zona; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.pulsado() }
    }
    function num(x, d) { return (x || 0).toFixed(d === undefined ? 1 : d).replace(".", ",") }

    Loader {
        anchors.fill: parent
        sourceComponent: ({ equipo: cEquipo, rapidos: cRapidos, agua: cAgua, reloj: cReloj, portapapeles: cPorta,
                            proyectos: cProyectos, galeria: cGaleria })[p.que] || null
    }

    // ---------------------------------------------------------------- Equipo (maqueta 3)
    Component { id: cEquipo
        Item {
            readonly property var q: p.datos.equipo || {}
            readonly property var hist: p.datos.historiaCpu || []
            Row { x: 16; y: 16; spacing: 8
                Circ { g: "chip"; on: true }
                Column { anchors.verticalCenter: parent.verticalCenter
                    Txt { text: "Equipo" }
                    Txt2 { text: q.gpu ? "Procesador · " + q.gpu : "Procesador y memoria" } } }
            // gráfica del procesador (últimos 2 minutos)
            Shape {
                id: graf
                x: 16; y: 62; width: 272; height: 50
                preferredRendererType: Shape.CurveRenderer
                readonly property string linea: {
                    var h = hist, n = h.length
                    if (n < 2) return "M0 49 L272 49"
                    // escala que se adapta (con poco uso, la línea no se queda pegada abajo)
                    var tope = Math.max(25, Math.min(100, Math.max.apply(null, h) * 1.25))
                    var s = ""
                    for (var i = 0; i < n; ++i) s += (i ? " L" : "M") + (i * 272 / (n - 1)).toFixed(1) + " " + (49 - 44 * Math.min(tope, h[i]) / tope).toFixed(1)
                    return s
                }
                ShapePath { strokeColor: "transparent"
                    fillGradient: LinearGradient { x1: 0; y1: 0; x2: 0; y2: 50
                        GradientStop { position: 0; color: Qt.rgba(48 / 255, 209 / 255, 88 / 255, 0.35) }
                        GradientStop { position: 1; color: Qt.rgba(48 / 255, 209 / 255, 88 / 255, 0) } }
                    PathSvg { path: graf.linea + " L272 50 L0 50 Z" } }
                ShapePath { strokeColor: "#30D158"; strokeWidth: 1.8; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: graf.linea } }
            }
            Column { x: 16; y: 124; width: 272; spacing: 12
                Repeater {
                    model: [
                        ["Procesador", (q.cpu || 0) + " %", (q.cpu || 0) / 100, "#30D158"],
                        ["Gráfica", q.gpu ? (q.gpu_uso || 0) + " %" + (q.temp !== null && q.temp !== undefined ? " · " + q.temp + " °C" : "")
                                     + " · " + p.num(q.vram_usada) + " de " + Math.round(q.vram_total || 0) + " GB" : "Sin datos",
                         q.gpu ? (q.gpu_uso || 0) / 100 : 0, p.ac],
                        ["Memoria", p.num(q.ram_usada) + " de " + Math.round(q.ram_total || 0) + " GB", (q.ram_usada || 0) / (q.ram_total || 1), "#32B4FF"],
                        ["Disco", Math.round(q.disco_usado || 0) + " de " + Math.round(q.disco_total || 0) + " GB", (q.disco_usado || 0) / (q.disco_total || 1), "#FF9F0A"]
                    ]
                    Column { width: 272; spacing: 6
                        Item { width: parent.width; height: 16
                            Txt { text: modelData[0] }
                            Txt2 { anchors.right: parent.right; text: modelData[1]; font.pixelSize: 12 } }
                        Barra { width: parent.width; valor: modelData[2]; tinte: modelData[3] } }
                }
            }
        }
    }

    // ---------------------------------------------------------------- Accesos rápidos (maqueta 6)
    Component { id: cRapidos
        Item {
            readonly property var c: p.datos.control || {}
            readonly property var m: p.datos.movil || {}
            Txt { x: 16; y: 16; text: "Accesos rápidos"; font.pixelSize: 14 }
            Grid { x: 16; y: 46; columns: 2; spacing: 8
                Repeater {
                    model: [
                        ["wifi", "Wi-Fi", c.red ? (c.red.wifi ? (c.red.nombre || "Conectado") : (c.red.tipo === "cable" ? "Por cable" : "Desactivado")) : "", c.red ? !!c.red.wifi : false, "wifi"],
                        ["bt", "Bluetooth", c.bt ? (c.bt.on ? "Activado" : "Desactivado") : "", c.bt ? !!c.bt.on : false, "bluetooth"],
                        ["luna", "No molestar", c.nm ? "Activado" : "Desactivado", !!c.nm, "no-molestar"],
                        ["mando", "Modo juego", p.datos.juego ? "Activo" : "Abre Steam", !!p.datos.juego, "juego"],
                        ["tema", "Tema oscuro", c.oscuro ? "Activado" : "Desactivado", !!c.oscuro, "tema"],
                        ["micro", "Dictado", "Super+D", false, "dictado"],
                        ["captura", "Captura", "Super+Mayús+S", false, "captura"],
                        ["movil", "Mi móvil", m.hay ? m.nombre + (m.bateria >= 0 ? " · " + m.bateria + " %" : "") : "Sin conectar", !!m.hay, "movil"]
                    ]
                    Til { width: 152; height: 50
                        color: modelData[3] ? (p.oscuro ? Qt.rgba(154 / 255, 123 / 255, 1, 0.22) : Qt.rgba(123 / 255, 77 / 255, 1, 0.12)) : p.til
                        Circ { x: 10; anchors.verticalCenter: parent.verticalCenter; g: modelData[0]; on: modelData[3] }
                        Column { x: 49; width: 96; anchors.verticalCenter: parent.verticalCenter
                            Txt { width: parent.width; text: modelData[1]; font.pixelSize: 13 }
                            Txt2 { width: parent.width; text: modelData[2]; font.pixelSize: 11 } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: p.accion("control", modelData[4]) } }
                }
            }
            Column { x: 16; y: 286; spacing: 10
                Repeater {
                    model: [["sol", "brillo", c.brillo], ["altavoz", "volumen", c.mudo ? 0 : c.vol]]
                    Rectangle {
                        id: des
                        visible: modelData[2] !== undefined && modelData[2] >= 0
                        width: 312; height: 40; radius: 20; color: p.til; border.width: 1; border.color: p.tilBorde; clip: true
                        property real valor: (modelData[2] || 0) / 100
                        Rectangle { width: Math.max(40, parent.width * des.valor); height: 40; radius: 20
                            color: p.oscuro ? Qt.rgba(1, 1, 1, 0.85) : "white" }
                        Glifo { x: 13; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; grosor: 1.6; nombre: modelData[0]; color: "#16152B" }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            function poner(x) { des.valor = Math.max(0, Math.min(1, x / width)) }
                            onPressed: (e) => poner(e.x)
                            onPositionChanged: (e) => { if (pressed) poner(e.x) }
                            onReleased: p.accion(modelData[1], String(Math.round(des.valor * 100)))
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- Beber agua (maqueta 5)
    Component { id: cAgua
        Item {
            readonly property var a: p.datos.agua || { vasos: 0, meta: 8 }
            Rectangle { x: 16; y: 16; width: 44; height: 44; radius: 12
                gradient: Gradient { GradientStop { position: 0; color: "#6FD0FF" } GradientStop { position: 1; color: "#1A7CF0" } }
                Glifo { anchors.centerIn: parent; width: 26; height: 26; nombre: "vaso"; color: "white"; grosor: 1.4 } }
            Column { x: 72; y: 20; spacing: 3
                Txt { text: p.aviso ? "Hora de beber agua" : "Beber agua"; font.pixelSize: 14 }
                Txt2 { text: a.vasos >= a.meta ? "¡Objetivo cumplido! " + a.vasos + " vasos hoy"
                                               : "Llevas " + a.vasos + " de " + a.meta + " vasos hoy" } }
            Row { x: 16; y: 74; spacing: 4
                Repeater { model: a.meta
                    Rectangle { width: (258 - 4 * (a.meta - 1)) / a.meta; height: 5; radius: 2.5
                        color: index < a.vasos ? "#32B4FF" : p.pista
                        Behavior on color { ColorAnimation { duration: 250 } } } } }
            Row { x: 16; y: 98; spacing: 8
                Boton { width: 125; texto: "Ya he bebido"; fuerte: true; tinte: "#32B4FF"; onPulsado: p.accion("agua", "mas") }
                Boton { width: 125; texto: p.aviso ? "En 15 min" : "Quitar uno"
                    onPulsado: p.accion("agua", p.aviso ? "posponer" : "menos") }
            }
        }
    }

    // ---------------------------------------------------------------- Calendario del mes (al pulsar la hora)
    Component { id: cReloj
        Item {
            id: cal
            property int desfase: 0
            readonly property date hoy: p.datos.hora || new Date()
            readonly property date mes: new Date(hoy.getFullYear(), hoy.getMonth() + desfase, 1)
            readonly property var nombres: ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"]
            Txt { x: 16; y: 16; text: cal.nombres[cal.mes.getMonth()]; color: "#FF453A"; font.pixelSize: 14 }
            Txt2 { x: 16 + 110; y: 17; text: cal.mes.getFullYear() }
            Row { x: 270 - 16 - 56; y: 12; spacing: 6
                Repeater { model: [-1, 1]
                    Rectangle { width: 25; height: 25; radius: 12.5; color: zm.containsMouse ? p.pista : "transparent"
                        Glifo { anchors.centerIn: parent; width: 13; height: 13; nombre: "flecha"; color: p.tx; rotation: modelData < 0 ? 180 : 0 }
                        MouseArea { id: zm; anchors.fill: parent; hoverEnabled: true; onClicked: cal.desfase += modelData } } } }
            Grid { x: 12; y: 46; columns: 7
                Repeater { model: ["L", "M", "X", "J", "V", "S", "D"]
                    Txt2 { width: 35; height: 22; horizontalAlignment: Text.AlignHCenter; text: modelData; font.pixelSize: 11 } }
                Repeater { model: 42
                    Item {
                        readonly property int primero: (cal.mes.getDay() + 6) % 7
                        readonly property int dia: index - primero + 1
                        readonly property int diasMes: new Date(cal.mes.getFullYear(), cal.mes.getMonth() + 1, 0).getDate()
                        readonly property bool valido: dia >= 1 && dia <= diasMes
                        readonly property bool esHoy: valido && cal.desfase === 0 && dia === cal.hoy.getDate()
                        visible: index < 35 || primero + diasMes > 35
                        width: 35; height: 31
                        Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: p.ac; visible: parent.esHoy }
                        Text { anchors.centerIn: parent; text: parent.valido ? parent.dia : ""
                            color: parent.esHoy ? "white" : p.tx; font.family: "Inter"; font.pixelSize: 12
                            font.weight: parent.esHoy ? Font.DemiBold : Font.Medium } }
                }
            }
        }
    }

    // ---------------------------------------------------------------- Portapapeles
    Component { id: cPorta
        Item {
            readonly property var it: (p.datos.portapapeles || {}).items || []
            Txt { x: 16; y: 16; text: "Portapapeles"; font.pixelSize: 14 }
            Txt2 { x: 16; y: 36; text: "Pulsa para volver a copiarlo" }
            Column { x: 16; y: 62; spacing: 7
                Repeater { model: it
                    Til { width: 288; height: 46; radius: 12
                        Text { x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter
                            text: modelData.replace(/\s+/g, " "); elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WrapAnywhere
                            color: p.tx; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: p.accion("copiar", modelData) } } }
                Txt2 { visible: it.length === 0; text: "Todavía no has copiado nada." }
            }
        }
    }

    // ---------------------------------------------------------------- Proyectos
    Component { id: cProyectos
        Item {
            readonly property var lista: (p.datos.proyectos || {}).proyectos || []
            Txt { x: 16; y: 16; text: "Proyectos"; font.pixelSize: 14 }
            Txt2 { x: 16; y: 36; text: "Se abren en Visual Studio Code" }
            Column { x: 16; y: 62; spacing: 6
                Repeater { model: lista.slice(0, 4)
                    Til { width: 288; height: 36; radius: 11
                        Txt { x: 12; width: 170; anchors.verticalCenter: parent.verticalCenter; text: modelData.nombre; font.weight: Font.Medium; font.pixelSize: 13 }
                        Txt2 { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                            text: (modelData.cambios ? modelData.cambios + " cambios · " : "") + modelData.cuando }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: p.accion("proyecto", modelData.ruta) } } }
                Txt2 { visible: lista.length === 0; text: "Crea tus proyectos en la carpeta Proyectos." }
            }
        }
    }

    // ---------------------------------------------------------------- Panel de widgets (maqueta 4)
    Component { id: cGaleria
        Item {
            id: gal
            property string cat: "Todos"
            property string busca: ""
            readonly property var visibles: Cat.ORDEN.filter(function (w) {
                var d = Cat.W[w]
                if (gal.cat !== "Todos" && d.cat !== gal.cat) return false
                if (!gal.busca) return true
                var b = gal.busca.toLowerCase()
                return (d.nombre + " " + d.desc).toLowerCase().indexOf(b) >= 0
            })
            Txt { x: 22; y: 22; text: "Widgets"; font.pixelSize: 19 }
            Rectangle { x: 120; y: 18; width: 300; height: 32; radius: 16; color: p.til; border.width: 1; border.color: p.tilBorde
                Glifo { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; grosor: 1.7; nombre: "lupa"; color: p.tx2 }
                TextInput { id: campo; x: 34; width: parent.width - 46; anchors.verticalCenter: parent.verticalCenter
                    color: p.tx; font.family: "Inter"; font.pixelSize: 13; selectByMouse: true; clip: true
                    onTextChanged: gal.busca = text
                    Txt2 { visible: !campo.text; text: "Buscar widgets"; font.pixelSize: 13 } } }
            Boton { x: 880 - 22 - 120; y: 19; width: 120; texto: "Editar dock"; onPulsado: p.accion("editar", "") }
            Row { x: 22; y: 64; spacing: 6
                Repeater { model: Cat.CATS
                    Rectangle { readonly property bool sel: gal.cat === modelData
                        width: tc.implicitWidth + 28; height: 28; radius: 14
                        color: sel ? (p.oscuro ? Qt.rgba(1, 1, 1, 0.9) : "white") : "transparent"
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Text { id: tc; anchors.centerIn: parent; text: modelData; font.family: "Inter"; font.pixelSize: 13
                            font.weight: sel ? Font.DemiBold : Font.Medium; color: sel ? "#16152B" : p.tx }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: gal.cat = modelData } } }
            }
            Flickable {
                x: 12; y: 104; width: 856; height: 470 - 104 - 8
                contentHeight: rej.height + 20; clip: true
                boundsBehavior: Flickable.StopAtBounds
                Flow {
                    id: rej
                    x: 10; y: 10; width: 836; spacing: 14
                    Repeater { model: gal.visibles
                        Til {
                            readonly property bool puesto: p.enDock.indexOf(modelData) >= 0
                            width: 196; height: 160; radius: 18
                            Txt { x: 14; y: 12; width: 150; text: Cat.W[modelData].nombre }
                            Txt2 { x: 14; y: 31; width: 168; text: Cat.W[modelData].desc; wrapMode: Text.WordWrap; maximumLineCount: 2; font.pixelSize: 11 }
                            // vista previa: el widget de verdad, en pequeño
                            Item { x: 14; y: 68; width: 168; height: 80; clip: false
                                Tarjeta { wid: modelData; datos: p.datos; oscuro: p.oscuro; vista: true
                                    scale: Math.min(1, 168 / width); transformOrigin: Item.TopLeft } }
                            Rectangle { x: parent.width - 15; y: -7; width: 22; height: 22; radius: 11
                                color: parent.puesto ? "#30D158" : p.ac
                                Behavior on color { ColorAnimation { duration: 160 } }
                                Glifo { anchors.centerIn: parent; width: 13; height: 13; grosor: 2.2; color: "white"
                                    nombre: parent.parent.puesto ? "visto" : "mas" } }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: p.accion(parent.puesto ? "quitar" : "poner", modelData) }
                        }
                    }
                }
            }
        }
    }
}
