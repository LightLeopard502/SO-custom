package es.aurora.isla

import android.app.Notification
import android.content.Context
import android.os.SystemClock
import android.view.View
import android.view.ViewGroup
import android.widget.Chronometer
import android.widget.FrameLayout
import android.widget.TextView

/**
 * Algunos relojes (el de Samsung) no ponen el tiempo en el texto del aviso: lo pintan en una vista
 * propia con un cronómetro dentro. Aquí se «abre» esa vista en memoria (sin enseñarla) y se lee.
 */
object VistaReloj {
    data class Lectura(val finMs: Long?, val inicioMs: Long?, val textoMs: Long?) {
        override fun toString() = "fin=${finMs?.let { (it - System.currentTimeMillis()) / 1000 }}s inicio=${inicioMs?.let { (System.currentTimeMillis() - it) / 1000 }}s texto=${textoMs?.div(1000)}s"
    }

    fun leer(c: Context, n: Notification): Lectura? {
        val vistas = listOfNotNull(n.bigContentView, n.contentView, n.headsUpContentView,
            n.publicVersion?.contentView, n.publicVersion?.bigContentView) + vistasEn(n.extras, 0)
        for (rv in vistas) {
            try {
                val v = rv.apply(c, FrameLayout(c))
                var fin: Long? = null; var inicio: Long? = null; var texto: Long? = null
                recorrer(v) { hijo ->
                    if (hijo is Chronometer) {
                        // base va en tiempo desde el arranque: se pasa a hora normal
                        val enHora = System.currentTimeMillis() + (hijo.base - SystemClock.elapsedRealtime())
                        if (hijo.isCountDown) fin = enHora else inicio = enHora
                    } else if (hijo is TextView && texto == null) {
                        val t = hijo.text?.toString().orEmpty()
                        val m = Regex("""^\s*(?:(\d+):)?(\d{1,2}):(\d\d)\s*$""").find(t)
                        if (m != null) {
                            val h = m.groupValues[1].toLongOrNull() ?: 0
                            texto = ((h * 60 + m.groupValues[2].toLong()) * 60 + m.groupValues[3].toLong()) * 1000
                        }
                    }
                }
                if (fin != null || inicio != null || texto != null) return Lectura(fin, inicio, texto)
            } catch (_: Throwable) {}
        }
        return null
    }

    @Suppress("DEPRECATION")
    private fun vistasEn(b: android.os.Bundle, nivel: Int): List<android.widget.RemoteViews> {
        val r = mutableListOf<android.widget.RemoteViews>()
        for (k in b.keySet()) {
            when (val v = try { b.get(k) } catch (_: Exception) { null }) {
                is android.widget.RemoteViews -> r += v
                is android.os.Bundle -> if (nivel < 3) r += vistasEn(v, nivel + 1)
            }
        }
        return r
    }

    private fun recorrer(v: View, f: (View) -> Unit) {
        f(v)
        if (v is ViewGroup) for (i in 0 until v.childCount) recorrer(v.getChildAt(i), f)
    }
}
