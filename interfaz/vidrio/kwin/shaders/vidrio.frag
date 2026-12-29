// Versión para OpenGL antiguo (generada de vidrio_core.frag)
// Vidrio líquido de Aurora para lo que desenfoca KWin (paneles de la barra, avisos, bocadillos).
// Mismo cálculo que interfaz/vidrio/vidrio.frag; el velo y el borde fino los pinta encima el tema.

uniform sampler2D texUnit;   // lo de detrás, desenfocado
uniform sampler2D nitido;    // lo de detrás, tal cual
uniform mat4 colorMatrix;
uniform float offset;
uniform vec2 halfpixel;
uniform float opacity;
uniform vec2 tam;            // tamaño de la pieza, en píxeles lógicos
uniform float radio;
uniform float escala;
uniform float oscuro;

varying vec2 uv;


float forma(vec2 p)
{
    vec2 q = abs(p) - tam * 0.5 + radio;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radio;
}

vec3 borroso(vec2 u)
{
    vec2 o = halfpixel * offset;
    vec3 s = texture2D(texUnit, u + vec2(-o.x * 2.0, 0.0)).rgb;
    s += texture2D(texUnit, u + vec2(-o.x, o.y)).rgb * 2.0;
    s += texture2D(texUnit, u + vec2(0.0, o.y * 2.0)).rgb;
    s += texture2D(texUnit, u + vec2(o.x, o.y)).rgb * 2.0;
    s += texture2D(texUnit, u + vec2(o.x * 2.0, 0.0)).rgb;
    s += texture2D(texUnit, u + vec2(o.x, -o.y)).rgb * 2.0;
    s += texture2D(texUnit, u + vec2(0.0, -o.y * 2.0)).rgb;
    s += texture2D(texUnit, u + vec2(-o.x, -o.y)).rgb * 2.0;
    return s / 12.0;
}

vec3 casiNitido(vec2 u)      // un pelín suavizado: que no baile el texto que pase por debajo
{
    vec2 o = 1.1 / tam;
    return (texture2D(nitido, u).rgb * 2.0
            + texture2D(nitido, u + vec2(o.x, o.y)).rgb + texture2D(nitido, u + vec2(-o.x, o.y)).rgb
            + texture2D(nitido, u + vec2(o.x, -o.y)).rgb + texture2D(nitido, u + vec2(-o.x, -o.y)).rgb) / 6.0;
}

void main(void)
{
    // p: desde el centro, con la y hacia abajo (la textura va al revés)
    vec2 p = vec2(uv.x - 0.5, 0.5 - uv.y) * tam;
    float d = forma(p);
    float dentro = clamp(0.5 - d * escala, 0.0, 1.0);
    if (dentro <= 0.0) {
        gl_FragColor = vec4(0.0);
        return;
    }
    vec2 e = vec2(0.6, 0.0);
    vec2 n = vec2(forma(p + e.xy) - forma(p - e.xy), forma(p + e.yx) - forma(p - e.yx));
    n /= max(length(n), 0.0001);

    float h = max(-d, 0.0);
    float ancho = min(17.0, min(tam.x, tam.y) * 0.45);
    float t = clamp(1.0 - h / ancho, 0.0, 1.0);
    float s = smoothstep(0.0, 1.0, clamp(1.0 - h / (ancho * 1.9), 0.0, 1.0));
    float dobla = 30.0 * ancho / 17.0 * (1.0 - sqrt(max(1.0 - t * t, 0.0)));

    vec3 c = borroso(uv);
    if (s > 0.0) {
        vec2 paso = n * dobla / tam * vec2(1.0, -1.0);
        vec3 k;
        k.r = casiNitido(clamp(uv - paso * 0.95, 0.001, 0.999)).r;
        k.g = casiNitido(clamp(uv - paso, 0.001, 0.999)).g;
        k.b = casiNitido(clamp(uv - paso * 1.05, 0.001, 0.999)).b;
        c = mix(c, k, 0.9 * s);
    }
    c = clamp((vec4(c, 1.0) * colorMatrix).rgb, 0.0, 1.0);

    // de noche, lo que brille detrás se apaga un poco: el texto blanco se lee siempre
    float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c *= mix(1.0, mix(1.0, 0.5, smoothstep(0.3, 0.9, y)), oscuro);

    float brillo = mix(0.80, 0.50, oscuro);
    float q = dot(n, vec2(-0.5478, -0.8366));        // la luz viene de arriba a la izquierda
    float dir = 0.16 + 0.84 * pow(max(q, 0.0), 1.6) + 0.55 * pow(max(-q, 0.0), 2.2);
    float linea = smoothstep(1.55, 0.35, abs(h - 0.55) + 0.2);
    c += brillo * dir * (linea * 1.4 + 0.16 * pow(t, 2.6));
    c *= 1.0 - 0.13 * pow(t, 5.0) * (1.0 - min(dir, 1.0)) * (1.0 - linea);

    gl_FragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * dentro * opacity;
}
