# Instalar Aurora desde la ISO (paso a paso)

Esta guía es para instalar Aurora en tu PC **en un disco aparte** (el externo de 1 TB o uno interno vacío) **sin tocar tu Windows**.

> ⏱ Tiempo total: unos 45 minutos (más la descarga).
> 🧰 Necesitas: un **pendrive de 16 GB o más** (se borrará entero), el disco donde vas a instalar Aurora, y conexión a Internet (mejor por cable).

> 💽 **Si tu disco es un disco duro de los de siempre (HDD, no SSD):** funciona, pero todo irá más lento: la instalación puede tardar el doble, el arranque y la primera vez que abras cada programa tardarán bastante más, y la fluidez de Aurora se notará menos. Para probar está bien; para el día a día te conviene un SSD. Si es un disco **externo**, conéctalo a un puerto **USB 3** (suele ser azul o poner «SS»): por USB 2 iría muy lento.

---

## ⚠️ Antes de empezar (importante)

1. **Haz copia de seguridad** de lo importante del disco donde vas a instalar Aurora y del pendrive: **se borrarán por completo**.
2. **Apunta el tamaño de cada disco** de tu PC (en Windows: clic derecho en Inicio → *Administración de discos*). Así reconocerás cuál es cuál en el instalador. El de Windows suele ser el que tiene la partición `C:`.
3. **Lo más seguro de todo:** si vas a usar el disco **externo**, no hace falta abrir el PC. Si vas a usar un disco **interno**, comprueba dos veces que no es el de Windows.
4. **BitLocker:** si tu Windows tiene BitLocker activado, ten a mano la **clave de recuperación** (está en tu cuenta de Microsoft: <https://account.microsoft.com/devices/recoverykey>). Cambiar cosas del arranque a veces hace que Windows la pida una vez.
5. **Secure Boot** puede quedarse **activado**: Aurora trae el driver de NVIDIA firmado. Solo si el pendrive no arranca, desactívalo un momento en la BIOS.

---

## 1. Descargar la ISO

1. Entra en la página de descargas: **<https://github.com/LightLeopard502/SO-custom/releases>**
2. En la versión más nueva, descarga **todos** estos archivos en **una misma carpeta**:
   - `aurora-26.04-amd64.iso.parte00`, `parte01`, `parte02`... (todas las partes)
   - `aurora-26.04-amd64.iso.sha256`
   - `unir-partes.bat`
3. Haz **doble clic en `unir-partes.bat`**. Une las partes y comprueba que la ISO está perfecta. Tiene que decir **«LISTO»**. Si dice «ERROR», vuelve a descargar las partes.
   (Si Windows avisa de que es un archivo descargado, pulsa *Más información → Ejecutar de todas formas*.)

> ¿Por qué en partes? GitHub no deja subir archivos de más de 2 GB, y la ISO ocupa más porque lo lleva todo.

---

## 2. Grabarla en el pendrive

**Opción recomendada: balenaEtcher** (la más sencilla)

1. Descárgalo de <https://etcher.balena.io> e instálalo.
2. **Flash from file** → elige `aurora-26.04-amd64.iso`.
3. **Select target** → elige **tu pendrive** (fíjate en el tamaño, que no sea el disco externo).
4. **Flash!** y espera a que termine y lo verifique.

**Opción B: Rufus** (<https://rufus.ie>)

1. Dispositivo: **tu pendrive**. Elección de arranque: la ISO de Aurora.
2. Esquema de partición: **GPT**. Sistema destino: **UEFI**.
3. Pulsa **Empezar**. Cuando pregunte el modo, elige **«Escribir en modo Imagen DD»** (importante: con el otro modo no arranca, porque la ISO tiene un archivo de más de 4 GB).

---

## 3. Arrancar desde el pendrive

1. Con el pendrive puesto (y el disco externo conectado, si vas a usar ese), **reinicia** el PC.
2. Nada más encender, pulsa varias veces la tecla del **menú de arranque**:
   - MSI: **F11** · ASUS: **F8** · Gigabyte/Aorus: **F12** · ASRock: **F11** · HP: **F9** · Lenovo: **F12** · Acer/Dell: **F12**
3. Elige la opción que empieza por **«UEFI:»** con el nombre de tu pendrive.
4. Sale el menú de Aurora: elige **«Probar o instalar Aurora»**.
   (Si la pantalla se queda negra, reinicia y elige **«Aurora (gráficos básicos)»**.)

Tarda un poco y sale una pantalla para elegir el idioma: pon **Español** y elige **«Probar Kubuntu»** (para mirarla sin instalar nada) o **«Instalar Kubuntu»** (para ir directo al instalador). Aurora usa por dentro el instalador de Kubuntu, por eso pone ese nombre.

En modo prueba («live») Aurora va más lenta que instalada; es normal.

---

## 4. Instalar

1. Si elegiste «Probar», abre **«Instalar Kubuntu»** desde el escritorio.
2. **Idioma:** Español. **Ubicación:** Madrid. **Teclado:** Español.
3. **Tipo de instalación:** elige **«Instalación normal»** (NO la mínima: borraría LibreOffice y otras apps).
   - *Instalar software de terceros*: puedes marcarlo.
4. **Particiones — el paso más importante:**
   - Arriba, en **«Seleccione dispositivo de almacenamiento»**, elige el disco donde va Aurora. **Míralo por el tamaño** (el externo de 1 TB, o el interno vacío). **Nunca el que tiene Windows.**
   - Elige **«Borrar disco»**.
   - Abajo verás «Antes» y «Después»: comprueba que **solo cambia ese disco**.
5. **Usuario:** tu nombre, nombre de usuario y contraseña (mínimo 8 caracteres).
6. **Resumen:** léelo con calma. Si sale el disco de Windows en algún sitio, **vuelve atrás**. Si todo está bien, **Instalar**.
7. Tarda unos 15-30 minutos. Al terminar, marca **Reiniciar ahora** y **quita el pendrive** cuando lo pida.

---

## 5. El primer arranque

- Si el PC arranca Windows directamente, pulsa la tecla del menú de arranque (paso 3) y elige el disco de Aurora (sale como **«ubuntu»** o con el nombre del disco). Si quieres que arranque Aurora siempre, ponlo el primero en la BIOS (*Boot → Boot Option #1*).
- Entra con tu usuario. Verás el escritorio Aurora y se abrirá **«Bienvenida a Aurora»**: te pide tu nombre y correo de Git, si quieres descargar un modelo de IA (unos 5 GB) y crea tu llave SSH. Necesita Internet.
- **Conecta Internet en el primer arranque:** si Spotify no venía dentro de la ISO, Aurora lo instala sola en segundo plano en unos minutos (no tienes que hacer nada).

**Comprobar que todo funciona:** abre la terminal (Konsole) y escribe:

```bash
/opt/so-custom/comprobar.sh
```

Todo tiene que salir en verde ✔. En tu PC también debe salir «Driver NVIDIA funcionando» y «PyTorch ve la RTX (CUDA)».

---

## Tener Windows y Aurora en el mismo PC (cada uno en su disco)

Es la forma más segura de tener los dos: **Windows se queda en su disco y Aurora va en otro** (por ejemplo, el SSD de 512 GB). Ninguno toca al otro.

**Al instalar:**
- Lo más seguro: **desconecta el disco de Windows** (cable SATA o quitar el M.2) mientras instalas Aurora, y vuélvelo a conectar después. Así es imposible borrarlo por error.
- Si no quieres abrir el PC: en el paso de **Particiones** elige **solo el disco de Aurora** (por el tamaño) y **«Borrar disco»**. Nunca elijas «Instalar junto a» ni «Reemplazar una partición» en el disco de Windows, y no toques su partición «EFI» ni ninguna otra suya.
- El instalador crea su propia partición de arranque en el disco de Aurora: **no usa ni cambia la de Windows**.

**Elegir con qué sistema arrancar:**
- **Siempre funciona:** al encender, pulsa la tecla del menú de arranque (paso 3) y elige **«ubuntu»** (Aurora) o **«Windows Boot Manager»**.
- **Para no tener que pulsar nada:** en la BIOS, pon primero el que más uses (*Boot → Boot Option #1*).
- Si arrancas Aurora y quieres que su menú también ofrezca Windows, abre la terminal y escribe `sudo update-grub` (con el disco de Windows conectado). A partir de ahí, al encender verás un menú con los dos.

**Secure Boot y BitLocker:** puedes dejar Secure Boot activado: Aurora arranca con él y su driver de NVIDIA está firmado. Si Windows usa BitLocker y algún día te pide la clave al cambiar el orden de arranque, ponla una vez (está en tu cuenta de Microsoft) y no vuelve a pedirla.

---

## Si algo va mal

| Problema | Qué hacer |
|---|---|
| El pendrive no sale en el menú de arranque | Grábalo otra vez (con Rufus, modo **Imagen DD**). Prueba otro puerto USB. |
| Sale un error de «Secure Boot» o «Verification failed» | Entra en la BIOS y desactiva Secure Boot solo para instalar. Luego puedes volver a activarlo. |
| Pantalla negra al arrancar el pendrive | Elige «Aurora (gráficos básicos)» en el menú. |
| Windows pide la clave de BitLocker | Ponla (la tienes en tu cuenta de Microsoft). Solo pasa una vez. |
| Quiero volver a Windows | Menú de arranque (paso 3) → «Windows Boot Manager». Aurora no lo ha tocado. |

¿Dudas? Pregúntale a Claude con una foto de la pantalla.
