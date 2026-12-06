package es.aurora.isla

import android.app.Notification
import android.service.notification.StatusBarNotification
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Guarda (solo en memoria) cómo es el último aviso del Reloj, para poder ver desde Ajustes por qué
 * la isla no lo entiende. No se guarda en ningún archivo ni sale del móvil.
 */
object Diagnostico {
    @Volatile var reloj: String = "Aún no ha llegado ningún aviso del Reloj. Pon un temporizador o el cronómetro y vuelve aquí."
        private set

    fun apuntar(sbn: StatusBarNotification) {
        val n = sbn.notification; val ex = n.extras
        val f = SimpleDateFormat("HH:mm:ss", Locale.getDefault())
        val sb = StringBuilder()
        sb.append("Hora: ").append(f.format(Date())).append('\n')
        sb.append("Canal: ").append(n.channelId).append('\n')
        sb.append("Categoría: ").append(n.category).append('\n')
        sb.append("Continuo: ").append(n.flags and Notification.FLAG_ONGOING_EVENT != 0).append('\n')
        sb.append("when: ").append(if (n.`when` > 0) f.format(Date(n.`when`)) else "0").append('\n')
        sb.append("Vista propia: ").append(n.contentView != null || n.bigContentView != null).append('\n')
        sb.append("Botones: ").append(n.actions?.joinToString { "«${it.title}»" } ?: "ninguno").append('\n')
        for (k in ex.keySet().sorted()) {
            val v = try { @Suppress("DEPRECATION") ex.get(k) } catch (_: Exception) { "?" }
            if (v is CharSequence || v is Number || v is Boolean) sb.append(k).append(" = ").append(v.toString().take(80)).append('\n')
        }
        reloj = sb.toString()
    }
    fun anotar(linea: String) { reloj += linea + "\n" }
}
