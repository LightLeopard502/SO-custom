package es.aurora.isla

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.audiofx.Visualizer
import android.media.session.MediaController
import android.os.SystemClock
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Ritmo de la música: niveles para las ondas y golpes (bombo/palma) para la onda de cristal.
 * Con permiso de micrófono escucha la salida de audio del móvil (no graba nada ni sale del móvil);
 * sin permiso, se inventa un ritmo de 120 golpes por minuto para que las ondas no se queden quietas.
 */
object Musica {
    var controlador: MediaController? = null
    private var vis: Visualizer? = null
    @Volatile var real = false
        private set
    @Volatile private var sonando = false

    /** 9 niveles (0..1) de graves a agudos, suavizados. */
    val niveles = FloatArray(9) { 0.3f }
    private val crudo = FloatArray(9)
    private val bruto = FloatArray(9)

    data class Golpe(val t: Long, val fuerte: Boolean, val fuerza: Float)
    private val golpes = ArrayDeque<Golpe>()
    fun golpesRecientes(ahora: Long): List<Golpe> = synchronized(golpes) {
        while (golpes.isNotEmpty() && ahora - golpes.first().t > 1300) golpes.removeFirst()
        golpes.toList()
    }
    private fun golpe(fuerte: Boolean, fuerza: Float) = synchronized(golpes) { golpes.addLast(Golpe(SystemClock.uptimeMillis(), fuerte, fuerza)) }

    private var mediaGraves = 0f
    private var pico = 1f                 // el nivel más alto reciente: cada móvil da el sonido a un volumen distinto
    @Volatile private var ultimaSenal = 0L  // última vez que el Visualizer dio sonido de verdad
    /** true si el ritmo real llega; si el móvil devuelve silencio (algunos Samsung), se usa el inventado. */
    val oyendo get() = real && SystemClock.uptimeMillis() - ultimaSenal < 1500
    private var ultimoGolpe = 0L
    private var ultimoSimulado = 0L

    fun hayPermiso(c: Context) = c.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    fun empezar(c: Context) {
        sonando = true
        if (vis != null || !hayPermiso(c)) return
        try {
            val v = Visualizer(0)
            v.enabled = false
            v.captureSize = Visualizer.getCaptureSizeRange()[0].coerceAtLeast(256)
            v.setDataCaptureListener(object : Visualizer.OnDataCaptureListener {
                override fun onWaveFormDataCapture(v: Visualizer?, w: ByteArray?, r: Int) {}
                override fun onFftDataCapture(v: Visualizer?, fft: ByteArray?, r: Int) { if (fft != null) analizar(fft) }
            }, min(Visualizer.getMaxCaptureRate(), 30000), false, true)
            v.enabled = true
            vis = v; real = true
        } catch (_: Throwable) { vis = null; real = false }
    }

    fun parar() {
        sonando = false
        try { vis?.enabled = false; vis?.release() } catch (_: Throwable) {}
        vis = null; real = false
    }

    private fun analizar(fft: ByteArray) {
        val n = fft.size / 2
        // bandas logarítmicas
        var b = 1
        for (i in 0 until 9) {
            val hasta = min(n - 1, (2.0 * Math.pow(1.75, i.toDouble() + 1)).toInt().coerceAtLeast(b + 1))
            var s = 0f; var k = 0
            while (b <= hasta) { s += hypot(fft[2 * b].toFloat(), fft[2 * b + 1].toFloat()); b++; k++ }
            bruto[i] = s / max(1, k)
        }
        val maxBruto = bruto.max()
        val ahora0 = SystemClock.uptimeMillis()
        if (maxBruto > 1.5f) ultimaSenal = ahora0 else return   // silencio: no tocar nada (paso() usará el ritmo inventado)
        pico = max(pico * 0.997f, maxBruto).coerceAtLeast(6f)
        for (i in 0 until 9) crudo[i] = Math.pow((bruto[i] / pico).toDouble(), 0.75).toFloat().coerceIn(0f, 1f)
        val graves = (crudo[0] + crudo[1]) / 2
        val medios = (crudo[4] + crudo[5]) / 2
        val ahora = SystemClock.uptimeMillis()
        if (graves > mediaGraves * 1.45f && graves > 0.18f && ahora - ultimoGolpe > 260) {
            golpe(true, (graves * 1.4f).coerceIn(.4f, 1f)); ultimoGolpe = ahora
        } else if (medios > 0.32f && ahora - ultimoGolpe > 180 && medios > crudo[3] * 1.2f) {
            golpe(false, .55f); ultimoGolpe = ahora
        }
        mediaGraves = mediaGraves * 0.92f + graves * 0.08f
    }

    /** Llamar en cada fotograma: suaviza los niveles y, sin permiso, se inventa el ritmo. */
    fun paso(t: Float) {
        if (!sonando) { for (i in niveles.indices) niveles[i] += (0.18f - niveles[i]) * 0.15f; return }
        if (!oyendo) {
            for (i in crudo.indices) crudo[i] = (0.28f + 0.72f * abs(sin(t * 6.1f + i * 1.9f) * cos(t * 2.7f + i * 0.8f))).toFloat()
            val ahora = SystemClock.uptimeMillis()
            if (ahora - ultimoSimulado >= 500) { ultimoSimulado = ahora; val n = (ahora / 500) % 4; golpe(n % 2 == 0L, if (n % 2 == 0L) 1f else .6f) }
        }
        for (i in niveles.indices) {
            val obj = crudo[i]
            niveles[i] += (obj - niveles[i]) * (if (obj > niveles[i]) 0.55f else 0.18f)
        }
    }

    @Suppress("unused") private const val DOS_PI = 2 * PI
}
