# Cómo probar el script de forma segura (en una máquina virtual)

Una **máquina virtual** (VM) es un "ordenador de mentira" que funciona dentro de tu PC, en una ventana. Si algo sale mal, **tu PC real no se entera**: borras la VM o la devuelves a como estaba y listo.

Tiempo aproximado: **1 hora** (la mayor parte es esperar a que se descarguen cosas).

---

## 1. Lo que necesitas

1. **VirtualBox** (gratis): descárgalo de <https://www.virtualbox.org/wiki/Downloads> y elige la versión para el sistema que usas ahora (Windows o Linux). Instálalo con las opciones por defecto.
2. **Kubuntu 24.04 LTS** (gratis): descarga la imagen `.iso` desde <https://kubuntu.org/download/>. Pesa unos 4 GB.
3. Unos **80 GB libres** en el disco de tu PC.

## 2. Crear la máquina virtual

En VirtualBox pulsa **Nueva** y rellena:

| Opción | Qué poner |
|---|---|
| Nombre | `SO-custom-prueba` |
| Imagen ISO | la `.iso` de Kubuntu que has descargado |
| Marcar "Omitir instalación desatendida" | ✅ sí (así lo instalas tú, como en un PC de verdad) |
| Memoria (RAM) | **8192 MB** (8 GB; tu PC tiene 16, así le dejas la mitad) |
| Procesadores | **4** |
| Disco duro | **80 GB** |

Antes de arrancarla: **Configuración > Pantalla > Memoria de vídeo: 128 MB**.

## 3. Instalar Kubuntu dentro de la VM

1. Pulsa **Iniciar**. Arranca el instalador de Kubuntu.
2. Elige **Español**, tu teclado, y **Instalación normal**.
3. Cuando pregunte por el disco, elige **Borrar disco e instalar** (tranquilo: es el disco *virtual*, no el de tu PC).
4. Crea tu usuario y contraseña. Apúntate la contraseña: el script te la pedirá.
5. Al terminar, reinicia la VM y entra con tu usuario.

## 4. Hacer una "foto" de la VM (muy importante)

Esto te permite volver atrás en un clic si algo sale mal.

1. Apaga la VM.
2. En VirtualBox, selecciónala y ve a **Instantáneas** (*Snapshots*) > **Tomar**.
3. Llámala `Kubuntu limpio`.
4. Vuelve a encender la VM.

## 5. Descargar el script

Dentro de la VM, abre **Konsole** (busca "Konsole" en el menú) y escribe, línea a línea:

```bash
sudo apt install -y git
git clone https://github.com/LightLeopard502/SO-custom.git
cd SO-custom
```

> **Mientras el cambio esté en revisión** (antes de aceptarlo en GitHub), el script aún no está en la rama principal. Para probarlo, añade esta línea:
> ```bash
> git checkout claude/project-thread-x6ll5l
> ```
> Cuando el cambio esté aceptado, ya no hace falta.

## 6. Primera prueba: modo simulación

```bash
./instalar.sh --simular
```

No instala nada. Solo enseña, paso a paso, lo que haría. Lee por encima: verás líneas como `[simulación] sudo apt-get install ...`. Si aparece algún `✖` en rojo, cópialo y pásaselo a Claude.

## 7. Instalación de verdad

```bash
./instalar.sh
```

- Te pide tu contraseña una vez.
- Va preguntando antes de cada cosa importante. Pulsa **Intro** para la opción recomendada.
- En la VM verás `↷ No se ha detectado ninguna tarjeta NVIDIA`: **es normal**, la VM no tiene tu RTX 4060. Esa parte solo se prueba en el PC real.
- Tarda bastante (PyTorch pesa unos 3 GB). Puedes dejarlo trabajando.

Al terminar, reinicia la VM y ejecuta:

```bash
cd SO-custom
./comprobar.sh
```

Te saldrá una lista con `✔` (bien) y `✖` (falta). En la VM es normal que falle "PyTorch ve la RTX" o cosas que hayas decidido saltarte.

## 8. Comprobar que se puede ejecutar dos veces

```bash
./instalar.sh
```

Esta segunda vez casi todo debería salir como `✔ ... ya estaba instalado` y terminar mucho más rápido. Eso confirma que el script **no rompe nada si se repite**.

## 9. Si algo sale mal

- Mira el registro: el script te dice dónde está (en `~/.local/state/so-custom/`). Pásaselo a Claude.
- Para volver a empezar de cero: apaga la VM, ve a **Instantáneas**, elige `Kubuntu limpio` y pulsa **Restaurar**.

---

## ¿Y en el PC real?

Cuando la prueba en la VM salga bien:

1. **Haz copia de seguridad** de tus archivos importantes.
2. Instala Kubuntu 24.04 en el PC (o úsalo si ya lo tienes recién instalado).
3. Repite los pasos 5 a 8. Esta vez sí se instalará el driver de NVIDIA: **reinicia** cuando te lo pida y luego `./comprobar.sh` debería mostrar `✔ Driver NVIDIA funcionando` y `✔ PyTorch ve la RTX (CUDA)`.
