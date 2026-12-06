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
        volcar(ex, "", sb, 0)
        n.publicVersion?.let { sb.append("-- versión pública --\n"); volcar(it.extras, "  ", sb, 0) }
        reloj = sb.toString()
    }
    @Suppress("DEPRECATION")
    private fun volcar(b: android.os.Bundle, pre: String, sb: StringBuilder, nivel: Int) {
        for (k in b.keySet().sorted()) {
            val v = try { b.get(k) } catch (_: Exception) { "?" }
            when (v) {
                null -> sb.append(pre).append(k).append(" = null\n")
                is CharSequence, is Number, is Boolean -> sb.append(pre).append(k).append(" = ").append(v.toString().take(80)).append('\n')
                is android.os.Bundle -> { sb.append(pre).append(k).append(" = {\n"); if (nivel < 3) volcar(v, "$pre  ", sb, nivel + 1); sb.append(pre).append("}\n") }
                is Array<*> -> sb.append(pre).append(k).append(" = [").append(v.size).append(" × ").append(v.firstOrNull()?.javaClass?.simpleName).append("]\n")
                is LongArray -> sb.append(pre).append(k).append(" = ").append(v.joinToString(prefix = "[", postfix = "]")).append('\n')
                is IntArray -> sb.append(pre).append(k).append(" = ").append(v.joinToString(prefix = "[", postfix = "]")).append('\n')
                else -> sb.append(pre).append(k).append(" = (").append(v.javaClass.simpleName).append(") ").append(v.toString().take(60)).append('\n')
            }
        }
    }

    fun anotar(linea: String) { reloj += linea + "\n" }
}
