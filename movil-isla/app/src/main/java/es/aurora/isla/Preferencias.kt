package es.aurora.isla

import android.content.Context
import android.content.SharedPreferences

object Preferencias {
    private lateinit var p: SharedPreferences
    fun iniciar(c: Context) { if (!::p.isInitialized) p = c.getSharedPreferences("isla", Context.MODE_PRIVATE) }

    /** Interruptores de «Qué sale en la isla» (todo encendido de serie). */
    val opciones = listOf(
        "musica" to "Música",
        "llamada" to "Llamadas",
        "temporizador" to "Temporizadores",
        "nav" to "Navegación (Google Maps, Waze)",
        "mensaje" to "Avisos de mensajes",
        "carga" to "Carga",
        "sonido" to "Silencio y vibración",
    )
    fun activo(clave: String) = !::p.isInitialized || p.getBoolean("ver_$clave", true)
    fun poner(clave: String, v: Boolean) = p.edit().putBoolean("ver_$clave", v).apply()

    var esconderEnPantallaCompleta: Boolean
        get() = !::p.isInitialized || p.getBoolean("esconder_completa", true)
        set(v) { p.edit().putBoolean("esconder_completa", v).apply() }

    /** Como en el PC: la isla se ve siempre (una pastilla negra alrededor de la cámara). */
    var siempreVisible: Boolean
        get() = !::p.isInitialized || p.getBoolean("siempre_visible", true)
        set(v) { p.edit().putBoolean("siempre_visible", v).apply() }

    /** Al tocar la isla sin nada: hora, fecha, tiempo y batería. */
    var tiempoEnIsla: Boolean
        get() = !::p.isInitialized || p.getBoolean("tiempo", true)
        set(v) { p.edit().putBoolean("tiempo", v).apply() }

    /** Pausar/quitar el temporizador de Samsung pulsando en el Reloj (apagado hasta que él diga que sí). */
    var pulsarEnReloj: Boolean
        get() = ::p.isInitialized && p.getBoolean("pulsar_reloj", false)
        set(v) { p.edit().putBoolean("pulsar_reloj", v).apply() }

    var ondaCristal: Boolean
        get() = !::p.isInitialized || p.getBoolean("onda_cristal", true)
        set(v) { p.edit().putBoolean("onda_cristal", v).apply() }

    /** Apps cuyos avisos salen en la isla como mensaje (vacío = las de mensajería conocidas). */
    val appsMensajes = setOf(
        "com.whatsapp", "com.whatsapp.w4b", "org.telegram.messenger", "com.google.android.gm",
        "com.samsung.android.messaging", "com.google.android.apps.messaging", "com.instagram.android",
        "com.facebook.orca", "com.discord", "com.microsoft.teams", "com.slack", "com.twitter.android",
        "com.google.android.apps.dynamite", "org.thoughtcrime.securesms",
    )
}
