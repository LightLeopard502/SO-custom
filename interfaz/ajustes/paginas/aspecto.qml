import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "aspecto"
    function horas() { var o = []; for (var h = 0; h < 24; h++) o.push({ clave: String(h), texto: (h < 10 ? "0" : "") + h + ":00" }); return o }
    Grupo {
        titulo: "Modo"
        Item {
            width: parent.width; height: 120
            Eleccion {
                x: 16; y: 12; width: parent.width - 32
                actual: p.d.modo || "auto"
                opciones: [{ clave: "claro", texto: "Claro", icono: "sol", nota: "Siempre claro" }, { clave: "oscuro", texto: "Oscuro", icono: "luna", nota: "Siempre oscuro" },
                           { clave: "auto", texto: "Automático", icono: "auto", nota: "Claro de día, oscuro de noche" }]
                onElegir: (c) => aj.hacer("tema", [c])
            }
        }
        Fila {
            visible: p.d.modo === "auto"
            titulo: "Claro desde"
            Selector { actual: String(p.d.claroDesde); opciones: p.horas(); onElegir: (c) => aj.hacer("horas", [c, p.d.oscuroDesde]) }
        }
        Fila {
            visible: p.d.modo === "auto"
            titulo: "Oscuro desde"
            Selector { actual: String(p.d.oscuroDesde); opciones: p.horas(); onElegir: (c) => aj.hacer("horas", [p.d.claroDesde, c]) }
        }
    }
    Grupo {
        titulo: "Iconos"
        Item {
            width: parent.width; height: 120
            Eleccion {
                x: 16; y: 12; width: parent.width - 32
                actual: p.d.estilo || "normal"
                opciones: [{ clave: "normal", texto: "De color", icono: "aspecto", nota: "Cada uno con su color" }, { clave: "tintado", texto: "Tintados", icono: "fondo", nota: "Todos de un color" },
                           { clave: "cristal", texto: "Cristal", icono: "auto", nota: "Transparentes" }]
                onElegir: (c) => aj.hacer("iconos", [c])
            }
        }
        Fila {
            titulo: "Color"
            subtitulo: p.d.estilo === "tintado" ? "" : "Se usa al elegir «Tintados»"
            Row {
                spacing: 8
                Repeater {
                    model: p.d.colores || []
                    Item {
                        required property var modelData
                        width: 24; height: 24
                        anchors.verticalCenter: parent.verticalCenter
                        Forma { anchors.fill: parent; relleno: modelData.hex }
                        Forma { anchors.centerIn: parent; width: 30; height: 30; relleno: "transparent"
                            borde: modelData.hex; grosorBorde: 2
                            visible: String(modelData.hex).toUpperCase() === String(p.d.color).toUpperCase() }
                        MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor
                            onClicked: aj.hacer("color-iconos", [modelData.hex]) }
                    }
                }
            }
        }
    }
    Grupo {
        titulo: "Cristal"
        nota: "Cuánto se ve el fondo a través de la barra, el dock, los paneles y los menús."
        Item {
            width: parent.width; height: 60
            ReguladorCristal {
                x: 16; width: parent.width - 32; anchors.verticalCenter: parent.verticalCenter
                valor: p.d.cristal ?? 50
                onSoltar: (v) => aj.hacer("cristal", [v])
            }
        }
    }
    Grupo {
        titulo: "Opciones"
        Fila { titulo: "Letras, colores y cursor"; subtitulo: "Para cambiarlo a fondo"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_fonts"]) }
    }
}
