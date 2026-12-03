import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "bluetooth"
    function icono(t) { return t === "Auriculares" ? "auriculares" : t === "Mando" ? "mando" : t === "Móvil" ? "movil"
                             : t === "Ratón" ? "raton" : t === "Teclado" ? "teclado" : "bluetooth" }
    Grupo {
        Fila {
            iconoCuadro: "bluetooth"; titulo: "Bluetooth"; negrita: true
            subtitulo: !p.d.hay ? "Este equipo no tiene Bluetooth" : (p.d.on ? "Visible como «" + ((aj.datos.general || {}).equipo || "este equipo") + "»" : "Apagado")
            Interruptor { visible: !!p.d.hay; activo: !!p.d.on; onCambiar: (v) => aj.hacer("bt-on", [v]) }
        }
    }
    Grupo {
        visible: !!p.d.on
        titulo: "Mis dispositivos"
        Repeater {
            model: p.d.dispositivos || []
            Fila {
                required property var modelData
                icono: p.icono(modelData.tipo)
                titulo: modelData.nombre
                subtitulo: (modelData.conectado ? "Conectado" : "No conectado") + (modelData.bateria >= 0 ? " · batería " + modelData.bateria + " %" : "")
                Boton {
                    texto: modelData.conectado ? "Desconectar" : "Conectar"
                    principal: !modelData.conectado
                    ocupado: aj.ocupado.indexOf("bt-conectar") >= 0 && !modelData.conectado
                    onPulsado: aj.hacer(modelData.conectado ? "bt-desconectar" : "bt-conectar", [modelData.mac])
                }
            }
        }
        Fila { visible: (p.d.dispositivos || []).length === 0; titulo: "Aún no has emparejado nada"; subtitulo: "Pon el aparato en modo emparejar y pulsa «Añadir dispositivo»" }
    }
    Row {
        visible: !!p.d.on
        anchors.right: parent.right
        Boton { texto: "Añadir dispositivo…"; icono: "bluetooth"; onPulsado: aj.hacer("bt-nuevo", []) }
    }
}
