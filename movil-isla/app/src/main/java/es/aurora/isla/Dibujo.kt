package es.aurora.isla

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import androidx.core.graphics.PathParser
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sqrt

/** Muelle como el del iPhone: se pasa un poco y vuelve. respuesta en segundos, amortiguación < 1 = rebote. */
class Muelle(var valor: Float, var respuesta: Float = 0.5f, var amortiguacion: Float = 0.68f) {
    var objetivo = valor
    var velocidad = 0f
    fun ir(a: Float) { objetivo = a }
    fun saltar(a: Float) { objetivo = a; valor = a; velocidad = 0f }
    /** Devuelve true mientras se mueve. */
    fun paso(dt: Float): Boolean {
        val w = (2 * PI / respuesta).toFloat()
        val k = w * w; val c = 2 * amortiguacion * w
        var t = dt
        while (t > 0f) {
            val h = minOf(t, 1f / 240f)
            val a = k * (objetivo - valor) - c * velocidad
            velocidad += a * h; valor += velocidad * h; t -= h
        }
        val quieto = kotlin.math.abs(objetivo - valor) < 0.05f && kotlin.math.abs(velocidad) < 0.5f
        if (quieto) { valor = objetivo; velocidad = 0f }
        return !quieto
    }
}

object Dibujo {
    /** Iconos de línea en una cuadrícula de 24 (los mismos de las maquetas). */
    val iconos = mapOf(
        "tel" to "M6.6 3.8h2.6l1.4 4-2 1.3a11 11 0 0 0 6.3 6.3l1.3-2 4 1.4v2.6a2 2 0 0 1-2.2 2A16.6 16.6 0 0 1 4.6 6a2 2 0 0 1 2-2.2z",
        "colgar" to "M3.2 13.6c4.9-4.2 12.7-4.2 17.6 0l-1.6 2.9-3.7-1.2V12.4a12 12 0 0 0-7 0v2.9l-3.7 1.2z",
        "crono" to "M12 13.5m-7.5 0a7.5 7.5 0 1 0 15 0a7.5 7.5 0 1 0 -15 0M12 9.5v4l2.5 1.6M9.5 3h5",
        "rayo" to "M13 2.8L5.5 13.5h6l-1 7.7L18.5 10.5h-6z",
        "campanaNo" to "M9.5 19a2.5 2.5 0 0 0 5 0M6.3 6.3A6 6 0 0 0 6 8.2c0 4.8-2 6.3-2 6.3h12.5M18 13.5c-.2-1.1-.3-2.5-.3-4.3a5.7 5.7 0 0 0-8.4-5M3 3l18 18",
        "vibrar" to "M8 4h8a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1H8a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1zM4 9v6M20 9v6",
        "campana" to "M9.5 19a2.5 2.5 0 0 0 5 0M6 8.2a6 6 0 0 1 12 0c0 4.8 2 6.3 2 6.3H4s2-1.5 2-6.3",
        "flecha" to "M7 20v-7a4 4 0 0 1 4-4h8M15 5l4 4-4 4",
        "cascos" to "M4 15v-3a8 8 0 0 1 16 0v3M3.5 14h4v6h-4zM16.5 14h4v6h-4z",
        "x" to "M6 6l12 12M18 6L6 18",
        "sol" to "M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8M12 2.5v2M12 19.5v2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M2.5 12h2M19.5 12h2M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4",
        "luna" to "M19.5 14.5A7.5 7.5 0 0 1 9.5 4.5a7.5 7.5 0 1 0 10 10z",
        "nube" to "M7 18.5h10a4 4 0 0 0 .5-7.97A6 6 0 0 0 6.1 11.6A3.5 3.5 0 0 0 7 18.5z",
        "solNube" to "M8.5 4.5v1.2M3.6 9H4.8M4.9 5.4l.9.9M12.1 5.4l-.9.9M6.2 11.2a3 3 0 1 1 5.1-3.1M8.5 20h9a3.5 3.5 0 0 0 .4-6.98A5 5 0 0 0 8.4 13.6A3.2 3.2 0 0 0 8.5 20z",
        "lluvia" to "M7 14.5h10a4 4 0 0 0 .5-7.97A6 6 0 0 0 6.1 7.6A3.5 3.5 0 0 0 7 14.5zM8.5 17.5l-1 3M12.5 17.5l-1 3M16.5 17.5l-1 3",
        "nieve" to "M7 14.5h10a4 4 0 0 0 .5-7.97A6 6 0 0 0 6.1 7.6A3.5 3.5 0 0 0 7 14.5zM8 18.2v.1M12 18.2v.1M16 18.2v.1M10 21v.1M14 21v.1",
        "tormenta" to "M7 14.5h10a4 4 0 0 0 .5-7.97A6 6 0 0 0 6.1 7.6A3.5 3.5 0 0 0 7 14.5zM13 16l-2.2 3.2h3L11.6 22.5",
        "niebla" to "M4 8h16M6 12h12M4 16h16M8 20h8",
        "mensaje" to "M20 12a8 8 0 0 1-11.6 7.1L4 20l1-4A8 8 0 1 1 20 12z",
    )
    private val cache = HashMap<String, Path>()
    fun icono(nombre: String): Path = cache.getOrPut(nombre) { PathParser.createPathFromPathData(iconos.getValue(nombre)) }

    private val m = Matrix()
    private val tmp = Path()
    /** Dibuja un icono de línea de tamaño s con su esquina en (x, y). */
    fun linea(c: Canvas, nombre: String, x: Float, y: Float, s: Float, p: Paint) {
        m.setScale(s / 24f, s / 24f); m.postTranslate(x, y)
        icono(nombre).transform(m, tmp)
        c.drawPath(tmp, p)
    }

    fun aBitmap(d: Drawable, tam: Int): Bitmap {
        if (d is BitmapDrawable && d.bitmap != null) return d.bitmap
        val w = if (d.intrinsicWidth > 0) d.intrinsicWidth.coerceAtMost(tam) else tam
        val h = if (d.intrinsicHeight > 0) d.intrinsicHeight.coerceAtMost(tam) else tam
        val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(b); d.setBounds(0, 0, w, h); d.draw(c)
        return b
    }

    /** Sube saturación y luz para que el color se vea sobre negro. */
    fun avivar(c: Int): Int {
        val hsv = FloatArray(3); Color.colorToHSV(c, hsv)
        hsv[1] = (hsv[1] * 1.15f).coerceIn(0.35f, 0.95f)
        hsv[2] = hsv[2].coerceIn(0.72f, 1f)
        return Color.HSVToColor(hsv)
    }

    fun conAlfa(c: Int, a: Float): Int = Color.argb((a.coerceIn(0f, 1f) * 255).toInt(), Color.red(c), Color.green(c), Color.blue(c))

    fun mezcla(a: Float, b: Float, k: Float) = a + (b - a) * k
    fun suave(x: Float): Float { val t = x.coerceIn(0f, 1f); return t * t * (3 - 2 * t) }
    fun salida(x: Float): Float { val t = 1 - x.coerceIn(0f, 1f); return 1 - t * t * t }

    @Suppress("unused") fun muelleAnalitico(t: Float, resp: Float = .5f, z: Float = .68f): Float {
        if (t <= 0) return 0f
        val w = 2 * PI / resp; val wd = w * sqrt(1.0 - z * z)
        return (1 - exp(-z * w * t) * (kotlin.math.cos(wd * t) + z * w / wd * kotlin.math.sin(wd * t))).toFloat()
    }

    /** Iniciales para la «foto» gris de un contacto sin foto. */
    fun iniciales(nombre: String): String {
        val partes = nombre.trim().split(Regex("\\s+")).filter { it.isNotEmpty() && it.first().isLetter() }
        return when {
            partes.isEmpty() -> nombre.trim().take(1).uppercase()
            partes.size == 1 -> partes[0].take(1).uppercase()
            else -> (partes[0].take(1) + partes[1].take(1)).uppercase()
        }
    }
}
