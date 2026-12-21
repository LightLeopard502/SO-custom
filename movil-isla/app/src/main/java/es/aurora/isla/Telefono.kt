package es.aurora.isla

import android.Manifest
import android.app.PendingIntent
import android.content.Context
import android.content.pm.PackageManager
import android.telecom.TelecomManager

/**
 * Coger y colgar. Con el permiso «Teléfono» se le pide directamente al sistema (lo más fiable);
 * si no, se pulsa el botón del aviso del Teléfono.
 */
object Telefono {
    fun hayPermiso(c: Context) =
        c.checkSelfPermission(Manifest.permission.ANSWER_PHONE_CALLS) == PackageManager.PERMISSION_GRANTED

    @Suppress("DEPRECATION", "MissingPermission")
    fun coger(c: Context, pi: PendingIntent?) {
        if (hayPermiso(c)) try { c.getSystemService(TelecomManager::class.java).acceptRingingCall(); return } catch (_: Exception) {}
        enviar(c, pi)
    }

    @Suppress("DEPRECATION", "MissingPermission")
    fun colgar(c: Context, pi: PendingIntent?) {
        if (hayPermiso(c)) try { if (c.getSystemService(TelecomManager::class.java).endCall()) { Centro.quitar("llamada"); return } } catch (_: Exception) {}
        enviar(c, pi)
    }

    private fun enviar(c: Context, pi: PendingIntent?) {
        if (pi == null) return
        try {
            val op = android.app.ActivityOptions.makeBasic()
            if (android.os.Build.VERSION.SDK_INT >= 34)
                op.setPendingIntentBackgroundActivityStartMode(android.app.ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED)
            pi.send(c, 0, null, null, null, null, op.toBundle())
        } catch (_: Exception) { try { pi.send() } catch (_: Exception) {} }
    }
}
