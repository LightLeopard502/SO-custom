package es.aurora.isla

import android.app.PendingIntent
import android.content.Context
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.os.SystemClock

/** Lo que puede salir en la isla. */
sealed class Cosa(val clave: String) {
    /** Música sonando (o en pausa) en cualquier reproductor. */
    data class Musica(
        val titulo: String, val artista: String, val app: String,
        val portada: Bitmap?, val colores: IntArray,
        val sonando: Boolean, val posicionMs: Long, val duracionMs: Long, val actualizadoEn: Long,
        val salida: String?,
    ) : Cosa("musica") {
        fun posicionAhora(): Long =
            if (!sonando) posicionMs
            else (posicionMs + (SystemClock.elapsedRealtime() - actualizadoEn)).coerceAtMost(if (duracionMs > 0) duracionMs else Long.MAX_VALUE)
    }

    data class Llamada(
        val nombre: String, val entrante: Boolean, val desde: Long,
        val coger: PendingIntent?, val colgar: PendingIntent?, val abrir: PendingIntent?,
    ) : Cosa("llamada")

    data class Temporizador(
        val etiqueta: String, val terminaEn: Long, val restanteMs: Long, val enPausa: Boolean,
        val pausar: PendingIntent?, val cancelar: PendingIntent?, val abrir: PendingIntent?,
        /** Cronómetro (cuenta hacia arriba): terminaEn es cuándo empezó y restanteMs lo que lleva si está en pausa. */
        val cronometro: Boolean = false,
        /** El Reloj no dice cuánto queda (Samsung a veces): se enseña «En marcha» en vez de un 0:00 falso. */
        val sinTiempo: Boolean = false,
    ) : Cosa("temporizador") {
        fun restante(): Long = when {
            enPausa -> restanteMs
            cronometro -> (System.currentTimeMillis() - terminaEn).coerceAtLeast(0)
            else -> (terminaEn - System.currentTimeMillis()).coerceAtLeast(0)
        }
    }

    data class Navegacion(
        val distancia: String, val calle: String, val llegada: String?, val flecha: Bitmap?,
        val abrir: PendingIntent?,
    ) : Cosa("nav")

    /** Avisos que salen un momento y se van. */
    data class Mensaje(
        val quien: String, val texto: String, val app: String, val paquete: String,
        val icono: Bitmap?, val abrir: PendingIntent?, val leido: PendingIntent?,
    ) : Cosa("mensaje")

    data class Carga(val porcentaje: Int, val rapida: Boolean) : Cosa("carga")
    data class Sonido(val modo: Int) : Cosa("sonido")   // AudioManager.RINGER_MODE_*
}

/**
 * El centro: guarda lo que está pasando y decide qué va en la isla (y qué va en la gota).
 * Todo ocurre en el hilo principal.
 */
object Centro {
    private val main = Handler(Looper.getMainLooper())
    private val activas = LinkedHashMap<String, Cosa>()   // música, llamada, temporizador, navegación
    var momento: Cosa? = null                              // mensaje, carga, sonido (dura unos segundos)
        private set
    private var finMomento: Runnable? = null
    private val oyentes = mutableListOf<() -> Unit>()
    lateinit var app: Context

    fun escuchar(f: () -> Unit) { oyentes += f }
    fun dejar(f: () -> Unit) { oyentes -= f }
    private fun avisar() = oyentes.toList().forEach { it() }

    fun poner(c: Cosa) {
        if (!Preferencias.activo(c.clave)) return
        activas[c.clave] = c; avisar()
    }
    fun quitar(clave: String) { if (activas.remove(clave) != null) avisar() }
    fun activa(clave: String): Cosa? = activas[clave]

    fun momento(c: Cosa, ms: Long) {
        if (!Preferencias.activo(c.clave)) return
        momento = c
        finMomento?.let { main.removeCallbacks(it) }
        finMomento = Runnable { momento = null; avisar() }.also { main.postDelayed(it, ms) }
        avisar()
    }
    fun cerrarMomento() { finMomento?.let { main.removeCallbacks(it) }; momento = null; avisar() }
    fun alargarMomento(ms: Long) {
        val m = momento ?: return
        finMomento?.let { main.removeCallbacks(it) }
        finMomento = Runnable { if (momento === m) { momento = null; avisar() } }.also { main.postDelayed(it, ms) }
    }

    /** Orden de importancia: llamada > navegación > temporizador > música. */
    private val orden = listOf("llamada", "nav", "temporizador", "musica")

    /** Lo principal (va alrededor de la cámara) y lo segundo (va en la gota). */
    fun principalYGota(): Pair<Cosa?, Cosa?> {
        val lista = orden.mapNotNull { activas[it] }
        return Pair(lista.getOrNull(0), lista.getOrNull(1))
    }

    fun refrescar() = avisar()
}
