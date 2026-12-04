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
        titulo: "Apps del dock"
        nota: "Para añadir una app, arrástrala desde Aplicaciones al dock. Para quitarla, sácala del dock arrastrando."
        Fila { titulo: "Barra de arriba y widgets"; subtitulo: "Mover, añadir o quitar widgets del escritorio"; pulsable: true; flecha: true
            onPulsado: aj.hacer("abrir", ["qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.toggleWidgetExplorer"]) }
    }
}
