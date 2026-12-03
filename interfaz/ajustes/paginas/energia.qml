import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "energia"
    function minutos(lista) { var o = []; for (var i = 0; i < lista.length; i++) o.push({ clave: String(lista[i]), texto: lista[i] === 0 ? "Nunca" : lista[i] + " minutos" }); return o }
    Grupo {
        visible: p.d.perfil !== ""
        titulo: "Modo de energía"
        Item {
            width: parent.width; height: 120
            Eleccion {
                x: 16; y: 12; width: parent.width - 32
                actual: p.d.perfil || "balanced"
                opciones: {
                    var o = [{ clave: "power-saver", texto: "Ahorro", icono: "hoja", nota: "Gasta y calienta menos" },
                             { clave: "balanced", texto: "Equilibrado", icono: "equilibrio", nota: "Lo normal" }]
                    if (p.d.rendimiento) o.push({ clave: "performance", texto: "Máximo rendimiento", icono: "cohete", nota: "Para jugar y la IA" })
                    return o
                }
                onElegir: (c) => aj.hacer("perfil", [c])
            }
        }
    }
    Grupo {
        titulo: "Cuando no lo usas"
        Fila {
            titulo: "Apagar la pantalla tras"
            Selector { actual: String(p.d.pantalla || 0); opciones: p.minutos([0, 5, 10, 15, 30, 60])
                onElegir: (c) => aj.hacer("energia-tiempo", ["pantalla", c]) }
        }
        Fila {
            titulo: "Suspender el equipo tras"
            subtitulo: "Al suspender, se apaga casi del todo y vuelve en segundos"
            Selector { actual: String(p.d.suspender || 0); opciones: p.minutos([0, 15, 30, 60, 120])
                onElegir: (c) => aj.hacer("energia-tiempo", ["suspender", c]) }
        }
    }
    Grupo {
        titulo: "Opciones"
        Fila { titulo: "Botón de encendido, tapa del portátil y más"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kcm", ["kcm_powerdevilprofilesconfig"]) }
    }
}
