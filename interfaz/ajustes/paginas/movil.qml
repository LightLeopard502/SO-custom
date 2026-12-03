import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "movil"
    Grupo {
        titulo: "Ver y manejar el móvil en el PC"
        Fila {
            iconoCuadro: "movil"; colorCuadro: "#34C759"
            titulo: "Mi móvil"; negrita: true
            subtitulo: "La pantalla del móvil en una ventana, sin cables"
            Boton { texto: "Abrir"; principal: true; onPulsado: aj.hacer("movil-abrir", []) }
        }
    }
    Grupo {
        titulo: "Móvil conectado (KDE Connect)"
        nota: p.d.kdeconnect ? "Instala «KDE Connect» en el móvil y empareja los dos estando en la misma red Wi-Fi."
                             : "Falta KDE Connect: instálalo con ./instalar.sh --solo movil"
        Repeater {
            model: p.d.dispositivos || []
            Fila {
                required property var modelData
                icono: "movil"; titulo: modelData.nombre
                Estado { bien: modelData.conectado; texto: modelData.conectado ? "Conectado" : "Fuera de alcance" }
            }
        }
        Fila {
            visible: (p.d.dispositivos || []).length === 0
            titulo: "Ningún móvil emparejado"
            subtitulo: "Recibe sus avisos, comparte archivos y el portapapeles"
            Boton { texto: "Emparejar…"; onPulsado: aj.hacer("kdeconnect", []) }
        }
        Fila {
            visible: (p.d.dispositivos || []).length > 0
            titulo: "Opciones de KDE Connect"; pulsable: true; flecha: true
            onPulsado: aj.hacer("kdeconnect", [])
        }
    }
}
