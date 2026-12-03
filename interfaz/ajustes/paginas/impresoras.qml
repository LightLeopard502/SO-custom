import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "impresoras"
    Grupo {
        titulo: "Impresoras"
        Repeater {
            model: p.d.impresoras || []
            Fila {
                required property var modelData
                icono: "impresoras"; titulo: modelData.nombre
                subtitulo: modelData.estado + (modelData.defecto ? " · la que se usa siempre" : "")
                Boton { visible: !modelData.defecto; texto: "Usar siempre esta"; onPulsado: aj.hacer("impresora-defecto", [modelData.id]) }
            }
        }
        Fila {
            visible: (p.d.impresoras || []).length === 0
            icono: "impresoras"; titulo: "No hay ninguna impresora"
            subtitulo: "Si está encendida en la misma red, suele aparecer sola"
        }
    }
    Row {
        anchors.right: parent.right; spacing: 10
        Boton { texto: "Añadir impresora…"; onPulsado: aj.hacer("kcm", ["kcm_printer_manager"]) }
    }
}
