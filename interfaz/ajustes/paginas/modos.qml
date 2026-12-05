import QtQuick
import Aurora
import ".."

// Ajustes › Modos: qué bloquea el examen, cómo es el cine y qué apps quedan en concentración.
// Encender un modo se hace desde el Centro de control (o Super+M); aquí se prepara una vez.
Pagina {
    id: p
    pagina: "modos"
    readonly property var c: p.d.config || ({})
    readonly property var ex: c.examen || ({})
    readonly property var ci: c.cine || ({})
    readonly property var co: c.concentracion || ({})
    property string eligiendo: ""             // "examen" | "concentracion": lista de apps abierta
    property string filtro: ""

    function poner(clave, valor) { aj.hacer("modo-poner", [clave, valor]) }
    function alternarApp(modo, id) {
        var l = ((c[modo] || {}).apps || []).slice()
        var i = l.indexOf(id)
        if (i >= 0) l.splice(i, 1); else l.push(id)
        poner(modo + ".apps", l.join(","))
    }

    component Iconos: Row {
        id: filaIc
        property var apps: []
        property string modo
        spacing: 5
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        Repeater {
            model: parent.apps.slice(0, 8)
            Image { required property var modelData
                width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                source: modelData.icono ? "file://" + modelData.icono : ""
                sourceSize: Qt.size(48, 48); smooth: true; mipmap: true; asynchronous: true }
        }
        Rectangle {
            width: 24; height: 24; radius: 12; anchors.verticalCenter: parent.verticalCenter
            color: Estilo.oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0.08, 0.08, 0.16, 0.08)
            Icono { anchors.centerIn: parent; nombre: "anadir"; lado: 12; color: Estilo.texto }
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                onClicked: p.eligiendo = p.eligiendo === filaIc.modo ? "" : filaIc.modo }
        }
    }
    // lista para elegir apps (se abre con el «+»)
    component Elegir: Column {
        id: el
        property string modo
        width: parent ? parent.width : 400
        visible: p.eligiendo === el.modo
        Item {
            width: parent.width; height: 52
            Campo { x: 16; y: 8; width: parent.width - 32; pista: "Buscar app…"; icono: "buscar"
                onTextoChanged: p.filtro = texto }
        }
        Repeater {
            model: (p.d.todas || []).filter(function (a) {
                var f = p.filtro.toLowerCase()
                return !f || a.nombre.toLowerCase().indexOf(f) >= 0 || a.id.toLowerCase().indexOf(f) >= 0
            })
            Fila {
                required property var modelData
                titulo: modelData.nombre
                Image { source: modelData.icono ? "file://" + modelData.icono : ""; width: 22; height: 22
                        sourceSize: Qt.size(44, 44); asynchronous: true; smooth: true }
                Interruptor { activo: ((p.c[el.modo] || {}).apps || []).indexOf(modelData.id) >= 0
                    onCambiar: p.alternarApp(el.modo, modelData.id) }
            }
        }
    }

    Grupo {
        titulo: "Examen"
        nota: "Durante el examen no sale ningún aviso (se guardan en la campana) y lo bloqueado no se abre: la isla te dice hasta cuándo."
        Fila {
            iconoCuadro: "examen"; colorCuadro: "#FF9F0A"
            titulo: "Apps bloqueadas"; subtitulo: "Avisan en la isla en vez de abrirse"
            Iconos { apps: p.d.examenApps || []; modo: "examen" }
        }
        Elegir { modo: "examen" }
        Fila {
            titulo: "Webs bloqueadas"; subtitulo: "Separadas por comas. En Chrome y en el resto del sistema"
            Campo {
                width: 300; pista: "youtube.com, instagram.com"
                texto: (p.ex.webs || []).join(", ")
                onAceptar: p.poner("examen.webs", texto)
                entrada.onActiveFocusChanged: if (!entrada.activeFocus) p.poner("examen.webs", texto)
            }
        }
        Fila {
            titulo: "Duración normal"
            Segmentos {
                actual: String(p.ex.minutos || 90)
                opciones: [{ clave: "60", texto: "1 h" }, { clave: "90", texto: "1 h 30" }, { clave: "120", texto: "2 h" }]
                onElegir: (k) => p.poner("examen.minutos", k)
            }
        }
        Fila {
            titulo: "Avisarme 5 minutos antes del final"
            Interruptor { activo: p.ex.aviso5 !== false; onCambiar: (v) => p.poner("examen.aviso5", v ? "1" : "0") }
        }
        Fila {
            titulo: "No se puede quitar antes de tiempo"; subtitulo: "Para terminarlo antes hará falta tu contraseña"
            Interruptor { activo: !!p.ex.sinSalida; onCambiar: (v) => p.poner("examen.sinSalida", v ? "1" : "0") }
        }
    }

    Grupo {
        titulo: "Cine"
        nota: "Para salir: Super+M y «Terminar», o desde el menú de la isla."
        Fila {
            iconoCuadro: "cine"; colorCuadro: "#FF453A"
            titulo: "Oscurecer alrededor de la ventana"
            Desliza { width: 220; iconoIzq: "sol"; iconoDer: "luna"; valor: p.ci.oscuro || 80
                onSoltar: (v) => p.poner("cine.oscuro", Math.max(30, v)) }
        }
        Fila {
            titulo: "Tono de la pantalla"; subtitulo: "Más cálido descansa la vista"
            Desliza { width: 220; valor: p.ci.calidez || 65
                onSoltar: (v) => p.poner("cine.calidez", Math.max(1, v)) }
        }
        Fila {
            titulo: "Esconder la barra y el dock"
            Interruptor { activo: p.ci.esconder !== false; onCambiar: (v) => p.poner("cine.esconder", v ? "1" : "0") }
        }
    }

    Grupo {
        titulo: "Concentración"
        nota: "El fondo pierde el color y la isla lleva la cuenta atrás. Los avisos te esperan hasta el final."
        Fila {
            iconoCuadro: "modos"; colorCuadro: "#30B0FF"
            titulo: "Apps permitidas"; subtitulo: "El dock solo enseña estas"
            Iconos { apps: p.d.concentracionApps || []; modo: "concentracion" }
        }
        Elegir { modo: "concentracion" }
        Fila {
            titulo: "Fondo sin color y difuminado"; subtitulo: "Tapa también los widgets del escritorio"
            Interruptor { activo: p.co.fondo !== false; onCambiar: (v) => p.poner("concentracion.fondo", v ? "1" : "0") }
        }
        Fila {
            titulo: "Duración normal"
            Segmentos {
                actual: String(p.co.minutos || 60)
                opciones: [{ clave: "25", texto: "25 min" }, { clave: "45", texto: "45 min" }, { clave: "60", texto: "1 h" }, { clave: "120", texto: "2 h" }]
                onElegir: (k) => p.poner("concentracion.minutos", k)
            }
        }
    }
}
