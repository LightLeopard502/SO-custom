import QtQuick
import Aurora
import ".."

Pagina {
    id: p
    pagina: "privacidad"
    Permisos { datos: p.d.permisos || ({}); onCambiar: (que, app, si) => aj.hacer("permiso", [que, app, si]) }
    Grupo {
        titulo: "Bloqueo de pantalla"
        Fila {
            titulo: "Bloquear la pantalla sola"
            Interruptor { activo: !!p.d.bloqueo; onCambiar: (v) => aj.hacer("bloqueo", [v]) }
        }
        Fila {
            visible: !!p.d.bloqueo
            titulo: "Tras"
            Selector { actual: String(p.d.minutos || 5)
                opciones: [{ clave: "1", texto: "1 minuto" }, { clave: "5", texto: "5 minutos" }, { clave: "10", texto: "10 minutos" },
                           { clave: "15", texto: "15 minutos" }, { clave: "30", texto: "30 minutos" }]
                onElegir: (c) => aj.hacer("bloqueo-minutos", [c]) }
        }
        Fila {
            titulo: "Pedir la contraseña al volver de la suspensión"
            Interruptor { activo: !!p.d.alDespertar; onCambiar: (v) => aj.hacer("bloqueo-despertar", [v]) }
        }
    }
    Grupo {
        titulo: "Tus datos"
        Fila {
            titulo: "Archivos recientes"
            subtitulo: "Lo que has abierto últimamente (sale en el buscador y en las apps)"
            Boton { texto: "Borrar"; ocupado: aj.ocupado.indexOf("borrar-recientes") >= 0; onPulsado: aj.hacer("borrar-recientes", []) }
        }
        Fila { titulo: "Auraxia"; subtitulo: "Funciona en este equipo: lo que le dices no sale de aquí"; pulsable: true; flecha: true
            onPulsado: ventana.ir("auraxia") }
    }
    Grupo {
        titulo: "Opciones"
        Fila { titulo: "Contraseñas guardadas (KWallet)"; pulsable: true; flecha: true; onPulsado: aj.hacer("abrir", ["kwalletmanager5"]) }
    }
}
