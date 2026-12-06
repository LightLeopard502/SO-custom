# Isla para el móvil

Isla dinámica propia para Android (pensada para el Galaxy S24 Ultra), con el mismo diseño que la isla
de Aurora: negra alrededor de la cámara, avisos sobrios, gota que se separa y onda de cristal en la música.
Sin anuncios, sin pagos, sin cuentas; nada sale del móvil.

- Código: `app/src/main/java/es/aurora/isla/`
  - `IslaServicio.kt`: capa encima de todo (servicio de accesibilidad, no lee la pantalla).
  - `Avisos.kt`: lee avisos (mensajes, llamadas, temporizador, navegación) y la música.
  - `IslaVista.kt`: dibuja la isla, el muelle del iPhone, la gota y la onda de cristal.
  - `Musica.kt`: ritmo para las ondas (Visualizer si hay permiso; si no, ritmo inventado).
  - `Ajustes.kt`: pasos de permisos, qué sale, botones para probar.
- El APK se compila solo en GitHub Actions («APK de la isla del móvil») al cambiar esta carpeta.
- `app/isla-pruebas.keystore` es una clave de pruebas (no secreta) para que cada APK se instale encima del anterior.
- Maquetas: carpeta del proyecto `movil-isla/maquetas-v4/`.
