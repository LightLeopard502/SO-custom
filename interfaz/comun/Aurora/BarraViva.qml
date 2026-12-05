import QtQuick

// Barra de progreso con «textura viva» (isla y Ajustes). Seis estilos:
//   aurora (de serie, sutil) · brasas · hierba · electrica · brillo · pixel
// Todo se dibuja con formas (degradados, círculos, trazos) en un Canvas: nítido a cualquier
// escala. Solo se repinta ~30 veces por segundo mientras se ve y «vivo» está a true.
//   valor:  0..1  ·  menor que 0 = no se sabe cuánto falta (un trozo de barra va y viene)
//   muelle: el relleno sigue al valor real con un pequeño rebote
Item {
    id: b
    property string estilo: "aurora"
    property real valor: 0
    property bool vivo: true
    property bool muelle: true
    implicitWidth: 120; implicitHeight: 8

    readonly property bool indeterminado: valor < 0
    // lo que se ve: sigue al valor real con un muelle (o igual, si el muelle está apagado)
    property real mostrado: Math.max(0, Math.min(1, valor))
    Behavior on mostrado { enabled: b.muelle; SpringAnimation { spring: 3.2; damping: 0.26; epsilon: 0.002 } }
    onMostradoChanged: lienzo.requestPaint()
    onEstiloChanged: lienzo.requestPaint()
    onWidthChanged: lienzo.requestPaint()

    property real t: 0
    Timer {
        interval: 33; repeat: true
        running: b.visible && b.vivo && b.width > 0
        onTriggered: { b.t += 0.033; lienzo.requestPaint() }
    }
    // sin movimiento, la barra indeterminada sigue yendo y viniendo (si no, no se sabría que trabaja)
    Timer {
        interval: 33; repeat: true
        running: b.visible && !b.vivo && b.indeterminado
        onTriggered: { b.ti += 0.033; lienzo.requestPaint() }
    }
    property real ti: 0

    readonly property real pad: Math.min(16, Math.max(6, height))
    Canvas {
        id: lienzo
        x: -b.pad; y: -b.pad
        width: b.width + 2 * b.pad; height: b.height + 2 * b.pad
        renderStrategy: Canvas.Cooperative
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            ctx.translate(b.pad, b.pad)
            const w = b.width, h = b.height
            const E = b.dib[b.estilo] || b.dib.aurora
            const tt = b.vivo ? b.t : 1.3
            ctx.fillStyle = E.pista
            b.rr(ctx, 0, 0, w, h, E.radio ? h * E.radio : h / 2); ctx.fill()
            if (b.indeterminado) {
                // un trozo del 32 % que va y viene con suavidad
                const sw = Math.max(h * 3, w * 0.32)
                const tm = b.vivo ? b.t : b.ti
                const x0 = (w - sw) * (0.5 - 0.5 * Math.cos(tm * 2.1))
                ctx.save(); b.rr(ctx, 0, 0, w, h, h / 2); ctx.clip()
                ctx.translate(x0, 0); E.dibujar(ctx, sw, h, sw, tt); ctx.restore()
            } else {
                E.dibujar(ctx, w, h, b.mostrado * w, tt)
            }
        }
    }

    // --- utilidades de dibujo
    function hash(n) { n = Math.sin(n * 127.1 + 311.7) * 43758.5453; return n - Math.floor(n) }
    function ruido(x) { const i = Math.floor(x), f = x - i, u = f * f * (3 - 2 * f); return hash(i) * (1 - u) + hash(i + 1) * u }
    function ruido2(x, y) {
        const ix = Math.floor(x), iy = Math.floor(y), fx = x - ix, fy = y - iy
        const ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy)
        const a = hash(ix + iy * 57), c1 = hash(ix + 1 + iy * 57), c = hash(ix + (iy + 1) * 57), d = hash(ix + 1 + (iy + 1) * 57)
        return (a * (1 - ux) + c1 * ux) * (1 - uy) + (c * (1 - ux) + d * ux) * uy
    }
    function rr(ctx, x, y, w, h, r) {
        r = Math.max(0, Math.min(r, h / 2, w / 2))
        ctx.beginPath(); ctx.moveTo(x + r, y)
        ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r)
        ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath()
    }
    function lin(ctx, x0, x1, cs) {
        const g = ctx.createLinearGradient(x0, 0, x1, 0)
        for (let i = 0; i < cs.length; i++) g.addColorStop(i / (cs.length - 1), cs[i])
        return g
    }

    readonly property var dib: ({
        aurora: { pista: "rgba(255,255,255,0.13)", dibujar: function (ctx, w, h, fw, t) {
            if (fw < 0.5) return
            ctx.save(); b.rr(ctx, 0, 0, fw, h, h / 2); ctx.clip()
            ctx.fillStyle = b.lin(ctx, 0, Math.max(fw, 1), ["#3FE0FF", "#8B5CFF", "#E040FB"]); ctx.fillRect(0, 0, fw, h)
            const c = ((t * 0.32) % 1.5 - 0.25) * fw
            const g = ctx.createLinearGradient(c - fw * 0.18, 0, c + fw * 0.18, 0)
            g.addColorStop(0, "rgba(255,255,255,0)"); g.addColorStop(0.5, "rgba(255,255,255,0.32)"); g.addColorStop(1, "rgba(255,255,255,0)")
            ctx.fillStyle = g; ctx.fillRect(0, 0, fw, h)
            ctx.fillStyle = "rgba(255,255,255,0.18)"; ctx.fillRect(0, 0, fw, h * 0.42)
            ctx.restore()
        } },
        brasas: { pista: "rgba(255,160,90,0.12)", dibujar: function (ctx, w, h, fw, t) {
            ctx.save(); b.rr(ctx, 0, 0, w, h, h / 2); ctx.clip()
            ctx.fillStyle = b.lin(ctx, 0, Math.max(fw, 1), ["#3d0a02", "#9a2a07", "#e8590c", "#fb923c", "#ffd166"]); ctx.fillRect(0, 0, fw, h)
            for (let x = 0; x < fw; x += h * 0.55) {
                const n = b.ruido(x * 0.09 + t * 1.7), a = 0.15 + 0.45 * n * (x / fw)
                const g = ctx.createRadialGradient(x, h * (0.3 + 0.4 * b.ruido(x * 0.2 + t)), 0, x, h / 2, h * 0.9)
                g.addColorStop(0, "rgba(255," + Math.round(180 + 60 * n) + ",90," + a + ")"); g.addColorStop(1, "rgba(255,120,40,0)")
                ctx.fillStyle = g; ctx.fillRect(x - h, 0, h * 2, h)
            }
            ctx.restore()
            if (fw < 2) return
            const fl = 0.85 + 0.15 * b.ruido(t * 9)
            const g2 = ctx.createRadialGradient(fw, h / 2, 0, fw, h / 2, h * 1.7 * fl)
            g2.addColorStop(0, "rgba(255,240,190,0.95)"); g2.addColorStop(0.35, "rgba(255,150,40,0.55)"); g2.addColorStop(1, "rgba(255,90,20,0)")
            ctx.fillStyle = g2; ctx.fillRect(fw - h * 2, -b.pad, h * 4, h + b.pad * 2)
            ctx.fillStyle = "#fff6dd"; b.rr(ctx, fw - 1.6, h * 0.12, 2.4, h * 0.76, 1.2); ctx.fill()
            // chispas que suben
            for (let k = 0; k < 24; k++) {
                const sp = 0.55 + b.hash(k) * 0.6, ph = (t * sp + b.hash(k * 3.1)) % 1
                const x = fw - b.hash(k * 7.7) * h * 2.2 + ph * h * (b.hash(k * 2.3) - 0.3) * 1.6
                const y = h * 0.5 - ph * (h * 0.5 + b.pad * 0.9) + Math.sin(ph * 9 + k) * 1.2
                const r = Math.max(0.5, (1 - ph) * (0.8 + b.hash(k * 5) * 1.1) * h / 8)
                ctx.fillStyle = "rgba(255," + Math.round(200 + 55 * (1 - ph)) + "," + Math.round(120 * (1 - ph)) + "," + ((1 - ph) * 0.95) + ")"
                ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill()
            }
        } },
        hierba: { pista: "rgba(120,255,160,0.10)", dibujar: function (ctx, w, h, fw, t) {
            if (fw < 0.5) return
            ctx.save(); b.rr(ctx, 0, 0, w, h, h / 2); ctx.clip()
            ctx.beginPath(); ctx.moveTo(0, 0)
            for (let i = 0; i <= 12; i++) { const y = h * i / 12
                ctx.lineTo(Math.max(0, fw + Math.sin(y * 0.7 + t * 5) * h * 0.16 + (b.ruido(y * 0.5 + t * 3) - 0.5) * h * 0.15), y) }
            ctx.lineTo(0, h); ctx.closePath(); ctx.clip()
            ctx.fillStyle = b.lin(ctx, 0, Math.max(fw, 1), ["#0f3d22", "#15803d", "#22c55e", "#86efac"]); ctx.fillRect(0, 0, fw + h, h)
            const s = Math.max(2, h / 5)
            for (let y = s / 2; y < h; y += s) for (let x = s / 2; x < fw + h; x += s) {
                const ox = Math.sin(y * 0.5 + x * 0.04 - t * 3) * s * 0.45
                const n = b.ruido2((x + ox) * 0.12 - t * 0.6, y * 0.35 + Math.sin(x * 0.05 + t * 2) * 0.6)
                if (n < 0.42) continue
                ctx.fillStyle = n > 0.7 ? "rgba(220,255,200," + ((n - 0.6) * 1.6) + ")" : "rgba(10,60,25," + ((n - 0.42) * 1.4) + ")"
                ctx.beginPath(); ctx.arc(x + ox, y, s * 0.32, 0, Math.PI * 2); ctx.fill()
            }
            ctx.restore()
        } },
        electrica: { pista: "rgba(120,190,255,0.12)", dibujar: function (ctx, w, h, fw, t) {
            const f = Math.floor(t * 14), pts = [], n = 7
            for (let i = 0; i <= n; i++) pts.push([fw + (i === 0 || i === n ? 0 : (b.hash(f * 13 + i) - 0.5) * h * 1.2), h * i / n])
            ctx.save(); b.rr(ctx, 0, 0, w, h, h / 2); ctx.clip()
            ctx.beginPath(); ctx.moveTo(0, 0); for (const p of pts) ctx.lineTo(Math.max(0, p[0]), p[1]); ctx.lineTo(0, h); ctx.closePath(); ctx.clip()
            ctx.fillStyle = b.lin(ctx, 0, Math.max(fw, 1), ["#0b1f5c", "#1d4ed8", "#3b82f6", "#7dd3fc"]); ctx.fillRect(0, 0, fw + h, h)
            ctx.lineWidth = Math.max(0.6, h / 14)
            for (let k = 0; k < 6; k++) {
                const y = h * (0.15 + 0.7 * b.hash(k * 4.4)), x = ((t * (60 + b.hash(k) * 80) + b.hash(k * 9) * 400) % (fw + 80)) - 40
                const g = ctx.createLinearGradient(x - 40, 0, x, 0); g.addColorStop(0, "rgba(190,230,255,0)"); g.addColorStop(1, "rgba(190,230,255,0.55)")
                ctx.strokeStyle = g; ctx.beginPath(); ctx.moveTo(x - 40, y); ctx.lineTo(x, y); ctx.stroke()
            }
            ctx.restore()
            if (fw < 2) return
            const fl = 0.8 + 0.2 * b.hash(f * 2.2)
            const g2 = ctx.createRadialGradient(fw, h / 2, 0, fw, h / 2, h * 1.6 * fl)
            g2.addColorStop(0, "rgba(170,225,255,0.75)"); g2.addColorStop(0.4, "rgba(60,140,255,0.35)"); g2.addColorStop(1, "rgba(40,100,255,0)")
            ctx.fillStyle = g2; ctx.fillRect(fw - h * 2, -b.pad, h * 4, h + b.pad * 2)
            ctx.save(); ctx.shadowColor = "#5ac8ff"; ctx.shadowBlur = h * 0.9
            ctx.strokeStyle = "#ebfaff"; ctx.lineWidth = Math.max(1.2, h / 5.5); ctx.lineJoin = "miter"
            ctx.beginPath(); for (let i = 0; i < pts.length; i++) { if (i) ctx.lineTo(pts[i][0], pts[i][1]); else ctx.moveTo(pts[i][0], pts[i][1]) } ctx.stroke()
            if (b.hash(f * 3.3) > 0.35) {   // ramita que salta hacia delante
                const p = pts[1 + Math.floor(b.hash(f * 5) * (n - 1))]
                ctx.lineWidth = Math.max(0.7, h / 14); ctx.beginPath(); ctx.moveTo(p[0], p[1])
                ctx.lineTo(p[0] + h * 0.45, p[1] + (b.hash(f * 7) - 0.5) * h * 0.8)
                ctx.lineTo(p[0] + h * 0.8, p[1] + (b.hash(f * 8) - 0.5) * h * 1.2); ctx.stroke()
            }
            ctx.restore()
        } },
        brillo: { pista: "rgba(255,170,230,0.12)", dibujar: function (ctx, w, h, fw, t) {
            if (fw < 1) return
            ctx.save(); const k = 0.75 + 0.25 * Math.sin(t * 2.4)
            ctx.shadowColor = "rgba(240,120,255," + (0.85 * k) + ")"; ctx.shadowBlur = Math.min(h * 1.5, b.pad * 0.7)
            ctx.fillStyle = b.lin(ctx, 0, fw, ["#ff8fc7", "#e879f9", "#a78bfa"]); b.rr(ctx, 0, 0, fw, h, h / 2); ctx.fill(); ctx.restore()
            ctx.save(); b.rr(ctx, 0, 0, fw, h, h / 2); ctx.clip()
            ctx.fillStyle = b.lin(ctx, 0, Math.max(fw, 1), ["#ff8fc7", "#f472b6", "#e879f9", "#a78bfa"]); ctx.fillRect(0, 0, fw, h)
            for (let i = 0; i < 10; i++) {
                const x = ((b.hash(i) * fw + t * (10 + b.hash(i * 2) * 18)) % (fw + h)) - h / 2, y = h * (0.2 + 0.6 * b.hash(i * 6)), r = h * (0.35 + 0.5 * b.hash(i * 3))
                const g = ctx.createRadialGradient(x, y, 0, x, y, r); g.addColorStop(0, "rgba(255,255,255,0.45)"); g.addColorStop(1, "rgba(255,255,255,0)")
                ctx.fillStyle = g; ctx.fillRect(x - r, y - r, r * 2, r * 2)
            }
            const g3 = ctx.createLinearGradient(0, 0, 0, h); g3.addColorStop(0, "rgba(255,255,255,0.35)"); g3.addColorStop(0.5, "rgba(255,255,255,0)")
            ctx.fillStyle = g3; ctx.fillRect(0, 0, fw, h)
            ctx.restore()
        } },
        pixel: { pista: "rgba(255,255,255,0.08)", radio: 0.22, dibujar: function (ctx, w, h, fw, t) {
            const filas = h >= 10 ? 3 : 2, c = h / filas, cols = Math.floor(fw / c), f = Math.floor(t * 7)
            const pal = ["#3FE0FF", "#5aa8ff", "#8B5CFF", "#b45cff", "#E040FB"]
            ctx.save(); b.rr(ctx, 0, 0, w, h, h * 0.22); ctx.clip()
            ctx.fillStyle = "rgba(255,255,255,0.05)"
            for (let x = cols + 1; x < w / c; x++) for (let y = 0; y < filas; y++) ctx.fillRect(x * c + c * 0.2, y * c + c * 0.2, c * 0.6, c * 0.6)
            for (let x = 0; x < cols; x++) for (let y = 0; y < filas; y++) {
                const base = Math.min(4, Math.floor(x / Math.max(1, cols) * 5)), r = b.hash(x * 17 + y * 31 + f * 7)
                ctx.fillStyle = pal[Math.max(0, Math.min(4, base + (r > 0.86 ? 1 : r < 0.1 ? -1 : 0)))]
                ctx.fillRect(x * c, y * c, c + 0.5, c + 0.5)
                if (r > 0.93) { ctx.fillStyle = "rgba(255,255,255,0.55)"; ctx.fillRect(x * c, y * c, c, c) }
            }
            if (fw > 0) for (let y = 0; y < filas; y++) {   // la cabeza parpadea
                ctx.fillStyle = f % 2 === 0 ? "#ffffff" : "rgba(255,255,255,0.5)"
                if (b.hash(y + f * 3) > 0.25) ctx.fillRect(cols * c, y * c, c, c)
            }
            ctx.restore()
        } }
    })
}
