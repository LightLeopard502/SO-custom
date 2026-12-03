import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "teclado"
    Grupo {
        titulo: "Teclado"
        Fila {
            titulo: "Idioma del teclado"
            Texto { text: (p.d.distribuciones || []).join(", "); color: Estilo.suave }
            Boton { texto: "Cambiar…"; onPulsado: aj.hacer("kcm", ["kcm_keyboard"]) }
        }
    }
    Grupo {
        titulo: "Atajos de Aurora"
        nota: "«Super» es la tecla de Windows."
        Repeater {
            model: p.d.atajos || []
            Fila {
                required property var modelData
                titulo: modelData.que
                Tecla { texto: modelData.tecla }
            }
        }
    }
    Row {
        anchors.right: parent.right
        Boton { texto: "Cambiar atajos…"; onPulsado: aj.hacer("kcm", ["kcm_keys"]) }
    }
}
