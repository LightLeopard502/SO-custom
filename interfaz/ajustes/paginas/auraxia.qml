import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "auraxia"
    Tarjeta {
        width: parent.width
        Item {
            width: parent.width; height: 150
            Column {
                anchors.centerIn: parent; spacing: 10
                IconoCuadro { anchors.horizontalCenter: parent.horizontalCenter; nombre: "auraxia"; lado: 56
                    colores: ventana.degradadoAuraxia }
                Texto { anchors.horizontalCenter: parent.horizontalCenter; text: "Auraxia"; font.family: "Sora"; font.weight: Font.DemiBold; font.pixelSize: 18 }
                Texto { anchors.horizontalCenter: parent.horizontalCenter; text: "Tu asistente, funcionando en este equipo. Gratis y sin enviar nada fuera."
                    color: Estilo.suave; font.pixelSize: 13 }
            }
        }
    }
    Grupo {
        titulo: "Modelo"
        nota: p.d.ollama ? "Los modelos más grandes responden mejor y gastan más memoria de la gráfica." : "Falta Ollama: instálalo con ./instalar.sh --solo ia"
        Fila {
            titulo: "Modelo de IA"
            Selector { actual: p.d.modelo || ""; opciones: p.d.modelos || []; onElegir: (c) => aj.hacer("auraxia-modelo", [c]) }
        }
    }
    Grupo {
        titulo: "Control del PC"
        nota: "Lo que solo mira, abre o ajusta lo hace al momento. Borrar, instalar, usar la contraseña o enviar algo fuera siempre te lo pregunta antes."
        Fila {
            titulo: "Empezar con «Control del PC» activado"
            subtitulo: "Auraxia puede abrir apps, cambiar ajustes y hacer tareas por ti"
            Interruptor { activo: !!p.d.control; onCambiar: (v) => aj.hacer("auraxia-control", [v]) }
        }
    }
    Grupo {
        titulo: "Atajos"
        Fila { titulo: "Abrir Auraxia"; Tecla { texto: "Super + A" } }
        Fila { titulo: "Dictar por voz"; Tecla { texto: "Super + D" } }
        Fila { titulo: "Captura inteligente"; Tecla { texto: "Super + Mayús + S" } }
    }
    Row {
        anchors.right: parent.right
        Boton { texto: "Abrir Auraxia"; principal: true; onPulsado: aj.hacer("auraxia-abrir", []) }
    }
}
