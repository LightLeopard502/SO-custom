package es.aurora.isla

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.view.Gravity
import android.view.View
import android.view.ViewOutlineProvider
import android.widget.FrameLayout
import android.widget.TextView
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapLibreMapOptions
import org.maplibre.android.maps.MapView
import org.maplibre.android.maps.Style
import org.maplibre.android.style.layers.BackgroundLayer
import org.maplibre.android.style.layers.FillExtrusionLayer
import org.maplibre.android.style.layers.FillLayer
import org.maplibre.android.style.layers.LineLayer
import org.maplibre.android.style.layers.PropertyFactory
import org.maplibre.android.style.layers.SymbolLayer

/**
 * La calle en 3D de la navegación: mapa propio (MapLibre + OpenStreetMap, gratis y sin cuenta), inclinado,
 * que sigue tu posición y gira hacia donde vas. Google Maps no deja usar su mapa fuera de su app, así que
 * de Maps solo se cogen las indicaciones (flecha, metros, calle) y el mapa lo pinta la isla.
 */
@SuppressLint("ViewConstructor")
class Mapa3D(ctx: Context) : FrameLayout(ctx) {
    private val d = resources.displayMetrics.density
    private var mapa: MapLibreMap? = null
    private var vista: MapView? = null
    private var radio = 22f * d
    private var siguiendo = false
    private var ultima: Location? = null
    private var rumbo = 0.0

    init {
        visibility = View.GONE
        alpha = 0f
        clipToOutline = true
        outlineProvider = object : ViewOutlineProvider() {
            override fun getOutline(v: View, o: Outline) { o.setRoundRect(0, 0, v.width, v.height, radio) }
        }
        setBackgroundColor(0xFF0B1330.toInt())
    }

    private fun crear() {
        if (vista != null) return
        MapLibre.getInstance(context)
        val op = MapLibreMapOptions.createFromAttributes(context).textureMode(true)
            .attributionEnabled(false).logoEnabled(false).compassEnabled(false)
            .rotateGesturesEnabled(false).scrollGesturesEnabled(false).tiltGesturesEnabled(false).zoomGesturesEnabled(false)
        val mv = MapView(context, op)
        mv.onCreate(null); mv.onStart(); mv.onResume()
        addView(mv, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT))
        addView(Flecha(context), LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT))
        addView(TextView(context).apply {
            text = "© OpenStreetMap"; textSize = 8f; setTextColor(0x66FFFFFF)
            setPadding((8 * d).toInt(), 0, (10 * d).toInt(), (5 * d).toInt())
        }, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT, Gravity.BOTTOM or Gravity.END))
        vista = mv
        mv.getMapAsync { m ->
            mapa = m
            m.uiSettings.setAllGesturesEnabled(false)
            m.setStyle(Style.Builder().fromUri("https://tiles.openfreemap.org/styles/liberty")) { st -> oscurecer(st) }
            ultima?.let { mover(it, false) }
        }
    }

    /** El estilo de OpenFreeMap es claro: lo pasamos a azul noche como en las maquetas, con los edificios en 3D. */
    private fun oscurecer(st: Style) {
        for (l in st.layers) {
            val id = l.id.lowercase()
            try {
                when (l) {
                    is BackgroundLayer -> l.setProperties(PropertyFactory.backgroundColor("#0B1330"))
                    is FillLayer -> l.setProperties(PropertyFactory.fillColor(when {
                        "water" in id -> "#081029"
                        "park" in id || "wood" in id || "grass" in id || "landcover" in id -> "#0F1C3E"
                        "building" in id -> "#1A2550"
                        else -> "#101A40"
                    }), PropertyFactory.fillOutlineColor("#101A40"))
                    is LineLayer -> when {
                        "road" in id || "highway" in id || "street" in id || "bridge" in id || "tunnel" in id ->
                            l.setProperties(PropertyFactory.lineColor(if ("casing" in id) "#0B1330" else "#2E3D72"))
                        "water" in id || "river" in id -> l.setProperties(PropertyFactory.lineColor("#081029"))
                        else -> l.setProperties(PropertyFactory.lineOpacity(0.25f), PropertyFactory.lineColor("#24305C"))
                    }
                    is FillExtrusionLayer -> l.setProperties(PropertyFactory.fillExtrusionColor("#2A3767"), PropertyFactory.fillExtrusionOpacity(0.9f))
                    is SymbolLayer -> {
                        if ("poi" in id || "transit" in id || "airport" in id || "shield" in id) l.setProperties(PropertyFactory.visibility("none"))
                        else l.setProperties(PropertyFactory.textColor("#AEB8D8"), PropertyFactory.textHaloColor("#0B1330"), PropertyFactory.textHaloWidth(1.4f))
                    }
                }
            } catch (_: Exception) {}
        }
    }

    // ------------------------------------------------------------------ dónde estás
    private val lm get() = context.getSystemService(LocationManager::class.java)
    private val oyente = LocationListener { l -> mover(l, true) }

    private fun hayPermiso() =
        context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            context.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    @SuppressLint("MissingPermission")
    private fun seguir(si: Boolean) {
        if (si == siguiendo) return
        siguiendo = si
        if (!hayPermiso()) return
        try {
            if (si) {
                listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER).forEach { p ->
                    try { lm.requestLocationUpdates(p, 1000L, 2f, oyente, context.mainLooper) } catch (_: Exception) {}
                }
                listOf("fused", LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
                    .mapNotNull { try { lm.getLastKnownLocation(it) } catch (_: Exception) { null } }
                    .maxByOrNull { it.time }?.let { mover(it, false) }
            } else lm.removeUpdates(oyente)
        } catch (_: Exception) {}
    }

    private fun mover(l: Location, animar: Boolean) {
        val antes = ultima
        ultima = l
        rumbo = when {
            l.hasBearing() && l.hasSpeed() && l.speed > 1.2f -> l.bearing.toDouble()
            antes != null && antes.distanceTo(l) > 4f -> antes.bearingTo(l).toDouble()
            else -> rumbo
        }
        val m = mapa ?: return
        val cam = CameraPosition.Builder().target(LatLng(l.latitude, l.longitude)).zoom(17.4).tilt(60.0).bearing(rumbo)
            .padding(0.0, height * 0.42, 0.0, 0.0).build()
        if (animar) m.animateCamera(CameraUpdateFactory.newCameraPosition(cam), 950) else m.moveCamera(CameraUpdateFactory.newCameraPosition(cam))
    }

    // ------------------------------------------------------------------ la isla lo coloca
    /** r en coordenadas de la ventana (null = esconder); a = transparencia (0..1). */
    fun colocar(r: RectF?, a: Float, radioPx: Float) {
        if (r == null || a <= 0.01f) {
            if (visibility != View.GONE) { alpha = 0f; visibility = View.GONE; seguir(false) }
            return
        }
        if (vista == null) try { crear() } catch (_: Throwable) { return }
        radio = radioPx
        val lp = layoutParams as LayoutParams
        val x = r.left.toInt(); val y = r.top.toInt(); val w = r.width().toInt(); val h = r.height().toInt()
        if (lp.leftMargin != x || lp.topMargin != y || lp.width != w || lp.height != h) {
            lp.leftMargin = x; lp.topMargin = y; lp.width = w; lp.height = h; layoutParams = lp
            invalidateOutline()
        }
        if (visibility != View.VISIBLE) { visibility = View.VISIBLE; seguir(true) }
        alpha = a
    }

    fun cerrar() {
        seguir(false)
        vista?.let { try { it.onPause(); it.onStop(); it.onDestroy() } catch (_: Exception) {} }
        vista = null; mapa = null
    }

    /** Tu posición: flecha azul con borde blanco, como en las maquetas. */
    private class Flecha(c: Context) : View(c) {
        private val dd = resources.displayMetrics.density
        private val p = Paint(Paint.ANTI_ALIAS_FLAG)
        private val f = Path()
        override fun onDraw(c: Canvas) {
            val cx = width / 2f; val cy = height * 0.71f; val s = 11f * dd
            p.style = Paint.Style.FILL; p.color = 0x334C9BFF; c.drawCircle(cx, cy, s * 2.1f, p)
            f.reset(); f.moveTo(cx, cy - s); f.lineTo(cx + s * 0.8f, cy + s * 0.8f); f.lineTo(cx, cy + s * 0.35f); f.lineTo(cx - s * 0.8f, cy + s * 0.8f); f.close()
            p.color = 0xFF4C9BFF.toInt(); c.drawPath(f, p)
            p.style = Paint.Style.STROKE; p.strokeWidth = 2f * dd; p.strokeJoin = Paint.Join.ROUND; p.color = Color.WHITE; c.drawPath(f, p)
        }
    }
}
