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
        titulo: "Oye Auraxia"
        nota: p.d.oyenteModelo ? "" : "Falta el detector de su nombre: actualiza con ./instalar.sh --solo interfaz"
        Fila {
            titulo: "Responder al decir «Auraxia»"
            subtitulo: "Di «Auraxia» y lo que quieras: «Auraxia, abre Spotify»"
            sangria: 46
            izquierda: IconoCuadro { nombre: "micro"; lado: 34; colores: ventana.degradadoAuraxia }
            Row {
                spacing: 12; anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    visible: p.d.oyente === "activo" || p.d.oyente === "pausa"
                    anchors.verticalCenter: parent.verticalCenter
                    width: estadoO.implicitWidth + 24; height: 22; radius: 11
                    color: p.d.oyente === "activo" ? Qt.rgba(52/255, 199/255, 89/255, 0.14) : Qt.rgba(1, 159/255, 10/255, 0.14)
                    Row { anchors.centerIn: parent; spacing: 5
                        Rectangle { width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
                            color: p.d.oyente === "activo" ? Estilo.verde : "#FF9F0A" }
                        Texto { id: estadoO; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: p.d.oyente === "activo" ? (Estilo.oscuro ? "#5EE08E" : "#1A9E5A") : "#FF9F0A"
                            text: p.d.oyente === "activo" ? "Escuchando" : ("En pausa" + (p.d.motivo ? " · " + p.d.motivo : "")) } }
                }
                Interruptor { activo: !!p.d.activo; onCambiar: (v) => aj.hacer("oyente-poner", ["ACTIVO", v ? "1" : "0"]) }
            }
        }
        Fila {
            titulo: "Sensibilidad"
            subtitulo: "Alta: te oye de más lejos, pero salta más sin querer"
            Segmentos { actual: p.d.sensibilidad || "normal"
                opciones: [{ clave: "baja", texto: "Baja" }, { clave: "normal", texto: "Normal" }, { clave: "alta", texto: "Alta" }]
                onElegir: (c) => aj.hacer("oyente-poner", ["SENSIBILIDAD", c]) }
        }
        Fila {
            titulo: "Sonido al activarse"
            subtitulo: "Un «tin» suave cuando te oye"
            Interruptor { activo: !!p.d.tin; onCambiar: (v) => aj.hacer("oyente-poner", ["TIN", v ? "1" : "0"]) }
        }
        Fila {
            titulo: "Seguir escuchando tras responder"
            subtitulo: "5 segundos para decir otra cosa sin repetir su nombre"
            Interruptor { activo: !!p.d.seguir; onCambiar: (v) => aj.hacer("oyente-poner", ["SEGUIR", v ? "1" : "0"]) }
        }
        Fila {
            titulo: "Contestar también en voz alta"
            subtitulo: p.d.hayVoz ? "Voz en español hecha en tu PC" : "Voz en español hecha en tu PC (se instala con ./instalar.sh --solo interfaz)"
            Interruptor { activo: !!p.d.voz; onCambiar: (v) => aj.hacer("oyente-poner", ["VOZ", v ? "1" : "0"]) }
        }
    }
    Grupo {
        titulo: "Cuándo se pone en pausa sola"
        nota: "El micrófono se escucha solo en este PC: no se envía nada a internet y no se guarda ningún audio. Mientras escucha verás un puntito cian en la isla. Atajo para apagarlo y encenderlo: Super + Mayús + A."
        Fila {
            titulo: "En modo juego"
            Interruptor { activo: !!p.d.pausaJuego; onCambiar: (v) => aj.hacer("oyente-poner", ["PAUSA_JUEGO", v ? "1" : "0"]) }
        }
        Fila {
            titulo: "Con la música o un vídeo muy altos"
            Interruptor { activo: !!p.d.pausaMusica; onCambiar: (v) => aj.hacer("oyente-poner", ["PAUSA_MUSICA", v ? "1" : "0"]) }
        }
        Fila {
            titulo: "Con la pantalla bloqueada"
            Interruptor { activo: !!p.d.pausaBloqueo; onCambiar: (v) => aj.hacer("oyente-poner", ["PAUSA_BLOQUEO", v ? "1" : "0"]) }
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
        Fila { titulo: "Encender o apagar «Oye Auraxia»"; Tecla { texto: "Super + Mayús + A" } }
        Fila { titulo: "Captura inteligente"; Tecla { texto: "Super + Mayús + S" } }
    }
    Row {
        anchors.right: parent.right
        Boton { texto: "Abrir Auraxia"; principal: true; onPulsado: aj.hacer("auraxia-abrir", []) }
    }
}
