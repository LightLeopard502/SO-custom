import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "actualizaciones"
    readonly property bool mirando: aj.ocupado.indexOf("actualizaciones") >= 0
    function texto(n, cosa) { return n < 0 ? "Sin comprobar" : n === 0 ? "Todo al día" : n + " " + cosa + (n === 1 ? "" : "s") }
    Grupo {
        titulo: "Aurora"
        nota: "Trae lo nuevo de Aurora (interfaz, Auraxia, arreglos) sin reinstalar nada."
        Fila {
            iconoCuadro: "auraxia"; colorCuadro: "#8B5CFF"
            titulo: "Aurora"; negrita: true
            subtitulo: !p.d.repo ? "No encuentro la carpeta ~/SO-custom" : p.texto(p.d.aurora, "novedad").replace("novedads", "novedades")
            Boton { visible: !!p.d.repo; texto: "Actualizar"; principal: p.d.aurora > 0; onPulsado: aj.hacer("actualizar-aurora", []) }
        }
    }
    Grupo {
        titulo: "Sistema y aplicaciones"
        Fila {
            icono: "actualizaciones"; titulo: "Programas del sistema"
            subtitulo: p.texto(p.d.sistema, "actualización").replace("actualizacións", "actualizaciones")
        }
        Fila {
            icono: "carpeta"; titulo: "Apps de Flathub (Spotify, OBS…)"
            subtitulo: p.texto(p.d.flatpak, "actualización").replace("actualizacións", "actualizaciones")
        }
    }
    Row {
        anchors.right: parent.right; spacing: 10
        Boton { texto: "Comprobar ahora"; ocupado: p.mirando; onPulsado: aj.mirarActualizaciones("") }
        Boton { texto: "Actualizar todo"; principal: true; onPulsado: aj.hacer("actualizar-sistema", []) }
    }
    Component.onCompleted: aj.mirarActualizaciones("")
}
