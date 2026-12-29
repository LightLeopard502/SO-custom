#version 440
// Vidrio líquido de Aurora (dock, widgets y ventanitas). Una sola pasada: el centro queda esmerilado
// y el canto, redondo como el de una lente, dobla el fondo hacia dentro, separa un poco los colores y brilla.
// Es el mismo cálculo que usa kwin/shaders/vidrio_core.frag para los paneles.
// Tras cambiarlo: interfaz/herramientas/generar-vidrio.sh (compila y reparte VidrioLiquido.qml + vidrio.frag.qsb)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radio;        // esquinas
    float bisel;        // ancho del canto que hace de lente
    float lente;        // cuánto dobla en el borde (px)
    float aber;         // separación de colores
    float brillo;       // luz del borde
    float oscuro;       // 1 = tema oscuro
    float luz;          // luz que sigue al ratón
    float pico;         // centro del piquito (px); menos de 0 = sin piquito
    vec2 tam;           // tamaño de la pieza dibujada
    vec2 caja;          // tamaño del rectángulo redondeado (sin el piquito)
    vec2 origen;        // esquina de la pieza en la pantalla
    vec2 pantalla;
    vec2 imagen;        // tamaño de la imagen del fondo (solo cuenta su proporción)
    vec2 raton;
    vec4 velo;
};
layout(binding = 1) uniform sampler2D esmerilado;   // el fondo muy desenfocado
layout(binding = 2) uniform sampler2D nitido;       // el fondo casi nítido, para el canto

float redondo(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
float forma(vec2 f) {
    vec2 b = caja * 0.5;
    float d = redondo(f - b, b, min(radio, min(b.x, b.y)));
    if (pico >= 0.0) {                               // un cuadradito girado 45 grados, unido con suavidad
        vec2 g = (f - vec2(pico, caja.y - 1.5));
        g = vec2(g.x + g.y, g.x - g.y) * 0.70711;
        float e = redondo(g, vec2(7.5), 1.5);
        float h = clamp(0.5 + 0.5 * (e - d) / 4.0, 0.0, 1.0);
        d = mix(e, d, h) - 4.0 * h * (1.0 - h);
    }
    return d;
}
vec2 dedonde(vec2 f) {                               // como Image.PreserveAspectCrop
    float s = max(pantalla.x / imagen.x, pantalla.y / imagen.y);
    return clamp((origen + f - pantalla * 0.5) / (s * imagen) + 0.5, 0.001, 0.999);
}
vec3 mira(vec2 f, float borroso) {
    vec2 u = dedonde(f);
    return mix(texture(nitido, u).rgb, texture(esmerilado, u).rgb, borroso);
}
void main() {
    vec2 f = qt_TexCoord0 * tam;
    float d = forma(f);
    float aa = max(length(vec2(dFdx(f.x), dFdy(f.y))) * 0.70711, 0.001);
    float dentro = clamp(0.5 - d / aa, 0.0, 1.0);
    if (dentro <= 0.0) { fragColor = vec4(0.0); return; }

    vec2 e = vec2(0.6, 0.0);
    vec2 n = vec2(forma(f + e.xy) - forma(f - e.xy), forma(f + e.yx) - forma(f - e.yx));
    n /= max(length(n), 0.0001);

    float h = max(-d, 0.0);
    float ancho = max(min(bisel, min(caja.x, caja.y) * 0.45), 0.01);
    float fuerza = lente * ancho / max(bisel, 0.01);
    float t = clamp(1.0 - h / ancho, 0.0, 1.0);
    float s = smoothstep(0.0, 1.0, clamp(1.0 - h / (ancho * 1.9), 0.0, 1.0));
    float dobla = fuerza * (1.0 - sqrt(max(1.0 - t * t, 0.0)));

    float borroso = 1.0 - 0.9 * s;
    vec3 c = mira(f - n * dobla, borroso);
    if (dobla > 0.5) {
        c.r = mira(f - n * dobla * (1.0 - aber), borroso).r;
        c.b = mira(f - n * dobla * (1.0 + aber), borroso).b;
    }
    // de noche, lo que brille detrás se apaga un poco: el texto blanco se lee siempre
    float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c *= mix(1.0, mix(1.0, 0.5, smoothstep(0.3, 0.9, y)), oscuro);
    // velo: más fino en el canto (con el cristal en «Sólido», igual en todas partes)
    float v = velo.a * (1.0 - 0.62 * s * clamp((1.0 - velo.a) * 2.2, 0.0, 1.0));
    c = mix(c, velo.rgb / max(velo.a, 0.001), v);  // Qt pasa los colores ya multiplicados por su opacidad

    float q = dot(n, vec2(-0.5478, -0.8366));        // la luz viene de arriba a la izquierda
    float dir = 0.16 + 0.84 * pow(max(q, 0.0), 1.6) + 0.55 * pow(max(-q, 0.0), 2.2);
    float linea = smoothstep(1.55, 0.35, abs(h - 0.55) + 0.2);
    vec2 m = f - raton;
    float cerca = luz * exp(-dot(m, m) / 22500.0);
    c += linea * brillo * (dir + 0.9 * cerca) + brillo * 0.20 * pow(t, 2.6) * (dir * 0.8 + cerca * 1.3);
    c *= 1.0 - 0.13 * pow(t, 5.0) * (1.0 - min(dir, 1.0)) * (1.0 - linea);
    c += luz * 0.05 * exp(-dot(m, m) / 12100.0);

    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * dentro * qt_Opacity;
}
