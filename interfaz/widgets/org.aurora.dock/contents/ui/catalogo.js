.pragma library
// Widgets que se pueden poner en el dock (modo widgets). ancho = ancho de la tarjeta en el dock.
var W = {
    reloj:        { nombre: "Hora y fecha",      ancho: 118, cat: "Productividad", desc: "La hora en grande. Pulsa para ver el mes." },
    evento:       { nombre: "Próximo evento",    ancho: 184, cat: "Productividad", desc: "Lo siguiente de tu Google Calendar." },
    musica:       { nombre: "Música",            ancho: 206, cat: "Música",        desc: "Lo que suena en Spotify, con sus botones." },
    equipo:       { nombre: "Equipo",            ancho: 168, cat: "Sistema",       desc: "Procesador y gráfica. Pulsa para ver más." },
    foco:         { nombre: "Foco",              ancho: 98,  cat: "Productividad", desc: "Temporizador para concentrarte. Rueda: minutos." },
    agua:         { nombre: "Beber agua",        ancho: 98,  cat: "Salud",         desc: "Te avisa cada hora y cuenta los vasos." },
    rapidos:      { nombre: "Accesos rápidos",   ancho: 150, cat: "Sistema",       desc: "Wi-Fi, Bluetooth, No molestar, modo juego…" },
    auraxia:      { nombre: "Pregunta rápida",   ancho: 168, cat: "Auraxia",       desc: "Abre Auraxia para preguntarle algo." },
    movil:        { nombre: "Mi móvil",          ancho: 150, cat: "Mi móvil",      desc: "Batería de tu móvil y acceso a Mi móvil." },
    portapapeles: { nombre: "Portapapeles",      ancho: 190, cat: "Productividad", desc: "Lo último que copiaste. Pulsa para la lista." },
    proyectos:    { nombre: "Proyectos",         ancho: 176, cat: "Productividad", desc: "Tus proyectos recientes, a un clic." },
    red:          { nombre: "Red",               ancho: 150, cat: "Sistema",       desc: "Velocidad de bajada y subida ahora mismo." },
    vista:        { nombre: "Descanso de vista", ancho: 98,  cat: "Salud",         desc: "Cada 20 min, mira lejos 20 segundos." }
}
var ORDEN = ["reloj", "evento", "musica", "equipo", "foco", "agua", "rapidos", "auraxia", "movil", "portapapeles", "proyectos", "red", "vista"]
var CATS = ["Todos", "Productividad", "Sistema", "Música", "Salud", "Auraxia", "Mi móvil"]
var DE_SERIE = ["reloj", "evento", "musica", "equipo", "foco", "agua", "rapidos"]
