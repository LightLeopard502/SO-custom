package es.aurora.isla

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale
import kotlin.concurrent.thread

/**
 * El tiempo para la isla. Usa Open-Meteo (gratis, sin cuenta ni clave) con tu ubicación aproximada
 * (redondeada a ~1 km). Se pide como mucho cada 20 minutos y solo cuando abres la isla.
 */
object Tiempo {
    data class Dato(val grados: Int, val max: Int, val min: Int, val codigo: Int, val dia: Boolean) {
        val texto: String get() = when (codigo) {
            0 -> if (dia) "Despejado" else "Noche despejada"
            1, 2 -> "Poco nuboso"
            3 -> "Nublado"
            45, 48 -> "Niebla"
            51, 53, 55, 56, 57 -> "Llovizna"
            61, 63, 65, 66, 67, 80, 81, 82 -> "Lluvia"
            71, 73, 75, 77, 85, 86 -> "Nieve"
            95, 96, 99 -> "Tormenta"
            else -> ""
        }
        /** Nombre del icono de línea (en Dibujo). */
        val icono: String get() = when (codigo) {
            0 -> if (dia) "sol" else "luna"
            1, 2 -> if (dia) "solNube" else "nube"
            3 -> "nube"
            45, 48 -> "niebla"
            51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82 -> "lluvia"
            71, 73, 75, 77, 85, 86 -> "nieve"
            95, 96, 99 -> "tormenta"
            else -> "nube"
        }
    }

    @Volatile var dato: Dato? = null
        private set
    @Volatile private var pedidoEn = 0L
    @Volatile private var pidiendo = false
    private val main = Handler(Looper.getMainLooper())

    fun hayPermiso(c: Context) =
        c.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    /** Pide el tiempo si hace falta; cuando llega, refresca la isla. */
    fun actualizar(c: Context) {
        if (!hayPermiso(c) || pidiendo) return
        if (dato != null && SystemClock.elapsedRealtime() - pedidoEn < 20 * 60_000) return
        val loc = ubicacion(c) ?: return
        pidiendo = true
        val lat = String.format(Locale.US, "%.2f", loc.latitude)
        val lon = String.format(Locale.US, "%.2f", loc.longitude)
        thread(name = "tiempo") {
            try {
                val url = URL("https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon" +
                    "&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min" +
                    "&timezone=auto&forecast_days=1")
                val con = url.openConnection() as HttpURLConnection
                con.connectTimeout = 6000; con.readTimeout = 6000
                val j = JSONObject(con.inputStream.bufferedReader().use { it.readText() })
                con.disconnect()
                val cur = j.getJSONObject("current"); val dia = j.getJSONObject("daily")
                val d = Dato(
                    grados = Math.round(cur.getDouble("temperature_2m")).toInt(),
                    max = Math.round(dia.getJSONArray("temperature_2m_max").getDouble(0)).toInt(),
                    min = Math.round(dia.getJSONArray("temperature_2m_min").getDouble(0)).toInt(),
                    codigo = cur.getInt("weather_code"), dia = cur.optInt("is_day", 1) == 1)
                dato = d; pedidoEn = SystemClock.elapsedRealtime()
                main.post { Centro.refrescar() }
            } catch (_: Exception) {
            } finally { pidiendo = false }
        }
    }

    @Suppress("MissingPermission")
    private fun ubicacion(c: Context): Location? {
        val lm = c.getSystemService(LocationManager::class.java) ?: return null
        return listOf("fused", LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER, LocationManager.GPS_PROVIDER)
            .mapNotNull { try { lm.getLastKnownLocation(it) } catch (_: Exception) { null } }
            .maxByOrNull { it.time }
            ?: run {
                // sin ubicación guardada: pedir una ahora (red, rápida) y volver a intentarlo
                try {
                    lm.getCurrentLocation(LocationManager.NETWORK_PROVIDER, null, c.mainExecutor) { l ->
                        if (l != null) { ultima = l; actualizar(c) }
                    }
                } catch (_: Exception) {}
                ultima
            }
    }
    private var ultima: Location? = null
}
