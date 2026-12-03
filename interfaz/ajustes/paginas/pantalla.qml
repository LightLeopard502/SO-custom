import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "pantalla"
    readonly property var pantallas: d.pantallas || []
    property int elegida: 0
    readonly property var pa: pantallas.length ? pantallas[Math.min(elegida, pantallas.length - 1)] : null

    // dibujo de las pantallas, centrado
    Tarjeta {
        width: parent.width
        visible: p.pantallas.length > 0
        Item {
            width: parent.width; height: 196
            Row {
                anchors.centerIn: parent; spacing: 26
                Repeater {
                    model: p.pantallas
                    Column {
                        required property var modelData
                        required property int index
                        spacing: 10
                        Rectangle {
                            width: 240; height: 135; radius: 10
                            color: Estilo.oscuro ? "#0E0D1C" : "#DCDDF0"
                            border.width: p.elegida === index ? 3 : 1
                            border.color: p.elegida === index ? "#8B5CFF" : Estilo.borde
                            Image {
                                anchors.fill: parent; anchors.margins: 3
                                source: { var f = aj.datos.fondo || {}; var m = f.momentos || []; return Estilo.oscuro ? (m[3] || "") : (m[1] || "") }
                                fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true
                                layer.enabled: false
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: p.elegida = index }
                        }
                        Texto { anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.titulo + (modelData.principal && p.pantallas.length > 1 ? " · principal" : "") }
                    }
                }
            }
        }
    }
    Grupo {
        visible: !!p.pa
        titulo: "Pantalla"
        Fila {
            titulo: "Resolución"
            Selector { actual: p.pa ? p.pa.resolucion : ""; opciones: p.pa ? p.pa.resoluciones : []
                onElegir: (c) => aj.hacer("resolucion", [p.pa.nombre, c]) }
        }
        Fila {
            titulo: "Frecuencia de refresco"
            subtitulo: "Más hercios = movimiento más fluido"
            Selector { actual: p.pa ? String(p.pa.hz) : ""; opciones: p.pa ? p.pa.frecuencias : []
                onElegir: (c) => aj.hacer("frecuencia", [p.pa.nombre, p.pa.resolucion, c]) }
        }
        Fila {
            titulo: "Tamaño de textos e iconos"
            Selector {
                actual: p.pa ? String(p.pa.escala) : "100"
                opciones: [{ clave: "100", texto: "Normal (100 %)" }, { clave: "125", texto: "Un poco más grande (125 %)" },
                           { clave: "150", texto: "Grande (150 %)" }, { clave: "175", texto: "Muy grande (175 %)" }, { clave: "200", texto: "Enorme (200 %)" }]
                onElegir: (c) => aj.hacer("escala", [p.pa.nombre, parseInt(c)])
            }
        }
        Fila {
            visible: (p.d.brillo || -1) >= 0
            titulo: "Brillo"
            Desliza { width: 340; iconoIzq: "sol"; valor: Math.max(0, p.d.brillo || 0)
                onMover: (v) => aj.hacer("brillo", [v]); onSoltar: (v) => aj.hacer("brillo", [v]) }
        }
    }
    Grupo {
        titulo: "Descanso visual"
        Fila {
            titulo: "Luz nocturna"
            subtitulo: "Colores más cálidos por la noche, cansan menos la vista"
            Interruptor { activo: !!p.d.luzNocturna; onCambiar: (v) => aj.hacer("luz", [v]) }
        }
        Fila {
            visible: !!p.d.luzNocturna
            titulo: "Cuándo"
            Selector {
                actual: p.d.luzModo || "auto"
                opciones: [{ clave: "auto", texto: "Del atardecer al amanecer" }, { clave: "horario", texto: "De 20:00 a 7:00" },
                           { clave: "siempre", texto: "Siempre" }]
                onElegir: (c) => aj.hacer("luz-modo", [c])
            }
        }
        Fila {
            visible: !!p.d.luzNocturna
            titulo: "Calidez"
            Desliza { width: 340; valor: p.d.calidez || 0; onSoltar: (v) => aj.hacer("calidez", [v]) }
        }
    }
    Grupo {
        visible: !!p.pa && p.pa.vrr !== null && p.pa.vrr !== undefined
        titulo: "Juegos"
        Fila {
            titulo: "Sincronización adaptativa (G-SYNC / FreeSync)"
            subtitulo: "Evita tirones y cortes de imagen en los juegos"
            Interruptor { activo: !!p.pa && p.pa.vrr === 2; onCambiar: (v) => aj.hacer("vrr", [p.pa.nombre, v]) }
        }
    }
    Grupo {
        titulo: "Opciones"
        Fila { titulo: "Colocar varias pantallas, girarlas…"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_kscreen"]) }
    }
    Component.onCompleted: aj.precargar("fondo")
}
