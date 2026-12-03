import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "notificaciones"
    Grupo {
        nota: "Con «No molestar» no sale ningún aviso (salvo los muy importantes). Los puedes ver luego en la campana de la barra."
        Fila {
            iconoCuadro: "luna"; colorCuadro: "#8B5CFF"; titulo: "No molestar"; negrita: true
            Interruptor { activo: !!p.d.noMolestar; onCambiar: aj.hacer("no-molestar", []) }
        }
    }
    Grupo {
        titulo: "Avisos"
        Fila {
            titulo: "Dónde salen"
            Selector {
                actual: p.d.posicion || "CloseToWidget"
                opciones: [{ clave: "CloseToWidget", texto: "Arriba a la derecha" }, { clave: "TopCenter", texto: "Arriba en el centro" },
                           { clave: "BottomRight", texto: "Abajo a la derecha" }]
                onElegir: (c) => aj.hacer("notif-posicion", [c])
            }
        }
        Fila {
            titulo: "Avisos importantes en pantalla completa"
            subtitulo: "Por ejemplo, batería muy baja mientras juegas o ves un vídeo"
            Interruptor { activo: !!p.d.criticas; onCambiar: (v) => aj.hacer("notif-criticas", [v]) }
        }
        Fila { titulo: "Avisos en la isla"; subtitulo: "WhatsApp, descargas, Auraxia, música…"; pulsable: true; flecha: true
            onPulsado: ventana.ir("isla") }
        Fila { titulo: "Avisos de cada aplicación"; subtitulo: "Elige qué apps pueden avisarte y con qué sonido"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_notifications"]) }
    }
}
