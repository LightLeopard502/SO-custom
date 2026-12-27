import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "dock"
    Grupo {
        titulo: "Cuándo se ve el dock"
        Item {
            width: parent.width; height: 120
            Eleccion {
                x: 16; y: 12; width: parent.width - 32
                actual: p.d.modo || "inteligente"
                opciones: [{ clave: "inteligente", texto: "Inteligente", icono: "dock", nota: "Se aparta si una ventana lo tapa" },
                           { clave: "ocultar", texto: "Escondido", icono: "abajo", nota: "Sale al bajar el ratón" },
                           { clave: "fijo", texto: "Siempre", icono: "pantalla", nota: "Siempre a la vista" }]
                onElegir: (c) => aj.hacer("dock", [c])
            }
        }
    }
    Grupo {
        titulo: "Estilo"
        Fila {
            titulo: "Lupa al pasar el ratón"
            subtitulo: "Los iconos crecen, con el nombre encima y rebote al abrir"
            Interruptor { activo: p.d.estilo !== "clasico"; onCambiar: (v) => aj.hacer("dock", [v ? "lupa" : "clasico"]) }
        }
    }
    Grupo {
        titulo: "Iconos de la barra"
        nota: "Enciende los que quieras y arrástralos para cambiar el orden."
        ListaOrden {
            elementos: p.d.iconos || []
            iconos: ({ avisos: "notificaciones", energia: "energia", movil: "movil", apps: "apps", portapapeles: "portapapeles",
                       wifi: "wifi", sonido: "sonido", buscar: "buscar", auraxia: "auraxia", control: "control" })
            onOrdenar: (claves) => aj.hacer("barra-orden", [claves.join(",")])
            onEncender: (clave, activo) => aj.hacer("barra-icono", [clave, activo])
        }
    }
    Grupo {
        titulo: "Apps del dock"
        nota: "Para añadir una app, arrástrala desde Aplicaciones al dock. Para quitarla, sácala del dock arrastrando."
        Fila { titulo: "Barra de arriba y widgets"; subtitulo: "Mover, añadir o quitar widgets del escritorio"; pulsable: true; flecha: true
            onPulsado: aj.hacer("abrir", ["qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.toggleWidgetExplorer"]) }
    }
}
