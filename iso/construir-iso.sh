#!/usr/bin/env bash
# =============================================================================
#  iso/construir-iso.sh — Construye la ISO instalable de Aurora (SO-custom)
# =============================================================================
#  Parte de la ISO oficial de Kubuntu 26.04 LTS y le mete dentro TODO lo de
#  SO-custom (los módulos de instalar.sh y la interfaz Aurora). El resultado es
#  una ISO que:
#    - arranca en modo «live» (probar sin instalar) ya con el aspecto Aurora,
#    - trae el instalador de Kubuntu (Calamares) para instalarla en un disco,
#    - deja el sistema instalado ya con Aurora y los programas puestos.
#
#  Se ejecuta en un Linux Ubuntu/Debian como root (o en GitHub Actions, ver
#  .github/workflows/construir-iso.yml). Necesita unos 60 GB libres e Internet.
#
#      sudo ./iso/construir-iso.sh                 # construye salida/aurora-26.04-amd64.iso
#      sudo ./iso/construir-iso.sh --trabajo /mnt/grande   # carpeta de trabajo en otro disco
#
#  Variables opcionales:
#      ISO_KUBUNTU=/ruta/kubuntu.iso   usar una ISO ya descargada
#      CA_EXTRA=/ruta/ca.crt           certificado extra (solo si tu red usa un proxy con su CA)
#      COMPRESION=xz|zstd              compresión del sistema (xz = ISO más pequeña; por defecto)
#      MIRROR_UBUNTU=es.archive.ubuntu.com  descargar de otro servidor de Ubuntu mientras se construye
#      CONSERVAR_SISTEMA=1             no borrar la carpeta del sistema extraído al terminar
# =============================================================================
set -Eeuo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION_KUBUNTU="${VERSION_KUBUNTU:-26.04.1}"
URL_BASE="https://cdimage.ubuntu.com/kubuntu/releases/26.04/release"
NOMBRE_ISO="kubuntu-${VERSION_KUBUNTU}-desktop-amd64.iso"
TRABAJO="${TRABAJO:-$RAIZ/iso/trabajo}"
SALIDA="${SALIDA:-$RAIZ/iso/salida}"
COMPRESION="${COMPRESION:-xz}"
NOMBRE_FINAL="aurora-26.04-amd64.iso"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --trabajo) TRABAJO="$2"; shift ;;
        --salida)  SALIDA="$2"; shift ;;
        -h|--ayuda) sed -n '3,22p' "$0" | sed 's/^#  \{0,1\}//'; exit 0 ;;
        *) echo "Opción desconocida: $1"; exit 1 ;;
    esac
    shift
done

paso()  { printf '\n\e[1;34m==> %s\e[0m\n' "$*"; }
info()  { printf '    %s\n' "$*"; }
fallo() { printf '\e[1;31m✖ %s\e[0m\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || fallo "Hay que ejecutarlo como root: sudo $0"
for c in xorriso unsquashfs mksquashfs curl sha256sum; do
    command -v "$c" >/dev/null || fallo "Falta el programa «$c» (sudo apt install xorriso squashfs-tools curl)"
done

CHROOT="$TRABAJO/sistema"
mkdir -p "$TRABAJO" "$SALIDA"

# --- Desmontar todo pase lo que pase -------------------------------------------
desmontar() {
    local m
    for m in run/aurora-construccion dev/shm dev/pts dev proc sys run tmp; do
        mountpoint -q "$CHROOT/$m" 2>/dev/null && umount -lf "$CHROOT/$m" || true
    done
}
trap desmontar EXIT

# --- 1) ISO original de Kubuntu --------------------------------------------------
paso "1/6 ISO oficial de Kubuntu $VERSION_KUBUNTU"
ISO_KUBUNTU="${ISO_KUBUNTU:-$TRABAJO/$NOMBRE_ISO}"
SUMA="$(curl -fsSL "$URL_BASE/SHA256SUMS" | grep " \*$NOMBRE_ISO\$" | cut -d' ' -f1)" \
    || fallo "No se pudo leer la suma de control de Kubuntu"
if [[ -f "$ISO_KUBUNTU" ]] && echo "$SUMA  $ISO_KUBUNTU" | sha256sum -c --status; then
    info "Ya estaba descargada y es correcta"
else
    info "Descargando $NOMBRE_ISO (unos 5 GB)..."
    curl -fL --retry 5 -o "$ISO_KUBUNTU" "$URL_BASE/$NOMBRE_ISO"
    echo "$SUMA  $ISO_KUBUNTU" | sha256sum -c --status || fallo "La ISO descargada está dañada (suma de control distinta)"
fi
info "Suma SHA256 correcta"

# --- 2) Sacar el sistema de dentro de la ISO --------------------------------------
paso "2/6 Extrayendo el sistema de Kubuntu"
SQUASH_ORIG="$(xorriso -indev "$ISO_KUBUNTU" -find /casper -name '*.squashfs' 2>/dev/null | tr -d "'" | grep -v '^$' || true)"
info "Sistemas de archivos en la ISO: $(echo "$SQUASH_ORIG" | tr '\n' ' ')"
echo "$SQUASH_ORIG" | grep -qx '/casper/filesystem.squashfs' \
    || fallo "Esta ISO no tiene casper/filesystem.squashfs: el formato de Kubuntu ha cambiado y hay que adaptar el script"
if [[ ! -d "$CHROOT/etc" ]]; then
    rm -rf "$CHROOT" "$TRABAJO/iso-orig"
    mkdir -p "$TRABAJO/iso-orig"
    xorriso -osirrox on -indev "$ISO_KUBUNTU" \
        -extract /casper/filesystem.squashfs "$TRABAJO/filesystem.squashfs" \
        -extract /boot/grub/grub.cfg "$TRABAJO/iso-orig/grub.cfg" 2>/dev/null
    unsquashfs -q -f -d "$CHROOT" "$TRABAJO/filesystem.squashfs"
    rm -f "$TRABAJO/filesystem.squashfs"
else
    info "Ya estaba extraído en $CHROOT (para empezar de cero, borra esa carpeta)"
fi

# --- 3) Preparar la «jaula» (chroot) para instalar cosas dentro -------------------
paso "3/6 Preparando el sistema para instalar dentro"
mount --bind /dev "$CHROOT/dev"; mount --make-rslave "$CHROOT/dev"
mount --bind /dev/pts "$CHROOT/dev/pts"
mkdir -p "$CHROOT/dev/shm"; mount -t tmpfs -o mode=1777 shm "$CHROOT/dev/shm"   # Flatpak lo necesita
mount -t proc proc "$CHROOT/proc"
mount -t sysfs sysfs "$CHROOT/sys"
mount -t tmpfs tmpfs "$CHROOT/run"
mount -t tmpfs tmpfs "$CHROOT/tmp"
mkdir -p "$CHROOT/run/aurora-construccion"
mount --bind "$RAIZ" "$CHROOT/run/aurora-construccion"
# DNS del equipo que construye (en la jaula /etc/resolv.conf es un enlace a /run, que está vacío)
mkdir -p "$CHROOT/run/systemd/resolve"
cp -L /etc/resolv.conf "$CHROOT/run/systemd/resolve/stub-resolv.conf"
cp -L /etc/resolv.conf "$CHROOT/run/systemd/resolve/resolv.conf"
if [[ -n "${CA_EXTRA:-}" ]]; then
    cp "$CA_EXTRA" "$CHROOT/run/aurora-ca-extra.crt"
fi

# --- 4) Instalar todo SO-custom + Aurora dentro ----------------------------------
paso "4/6 Instalando SO-custom y Aurora dentro del sistema (tarda bastante)"
env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LANG=C.UTF-8 \
    TERM="${TERM:-xterm}" \
    https_proxy="${https_proxy:-${HTTPS_PROXY:-}}" HTTPS_PROXY="${HTTPS_PROXY:-${https_proxy:-}}" \
    no_proxy="${no_proxy:-}" NO_PROXY="${NO_PROXY:-}" MIRROR_UBUNTU="${MIRROR_UBUNTU:-}" \
    chroot "$CHROOT" /bin/bash /run/aurora-construccion/iso/dentro-del-sistema.sh

# --- 5) Volver a empaquetar el sistema ----------------------------------------------
paso "5/6 Empaquetando el sistema (tarda un buen rato)"
desmontar
rm -f "$CHROOT/run/aurora-ca-extra.crt"
mkdir -p "$TRABAJO/nuevo/casper" "$TRABAJO/nuevo/boot/grub"
# Núcleo e initrd nuevos para arrancar la ISO (los mismos que lleva el sistema por dentro)
NUCLEO="$(ls "$CHROOT"/boot/vmlinuz-* | sed "s|.*/vmlinuz-||" | sort -V | tail -1)"   # por /boot: en /lib/modules hay también una carpeta «kernel»
[[ -d "$CHROOT/lib/modules/$NUCLEO" ]] || fallo "No encuentro el núcleo del sistema ($NUCLEO)"
info "Núcleo: $NUCLEO"
cp "$CHROOT/boot/vmlinuz-$NUCLEO" "$TRABAJO/nuevo/casper/vmlinuz"
cp "$CHROOT/boot/initrd.img-$NUCLEO" "$TRABAJO/nuevo/casper/initrd"
rm -f "$TRABAJO/nuevo/casper/filesystem.squashfs"
OPC_COMP=(-comp xz -Xbcj x86 -b 1M)
[[ "$COMPRESION" == "zstd" ]] && OPC_COMP=(-comp zstd -Xcompression-level 19 -b 1M)
mksquashfs "$CHROOT" "$TRABAJO/nuevo/casper/filesystem.squashfs" "${OPC_COMP[@]}" -noappend \
    -wildcards -e 'proc/*' 'sys/*' 'dev/*' 'run/*' 'tmp/*'
# Lista de programas que lleva la ISO (para consultarla)
chroot "$CHROOT" dpkg-query -W --showformat='${Package} ${Version}\n' >"$SALIDA/paquetes-incluidos.txt"
cp "$CHROOT/var/log/aurora-construccion.log" "$SALIDA/registro-construccion.log" 2>/dev/null || true
rm -f "$SALIDA/MODULOS-CON-FALLOS.txt"
cp "$CHROOT/var/log/aurora-modulos-con-fallos" "$SALIDA/MODULOS-CON-FALLOS.txt" 2>/dev/null || true
# Para ahorrar espacio, el sistema extraído se borra (pon CONSERVAR_SISTEMA=1 para guardarlo)
[[ "${CONSERVAR_SISTEMA:-0}" == "1" ]] || rm -rf "$CHROOT"

# Menú de arranque: «Aurora» en vez de «Kubuntu»
sed -e 's/Try or Install Kubuntu/Probar o instalar Aurora/' \
    -e 's/Kubuntu (safe graphics)/Aurora (gráficos básicos)/' \
    -e 's/Try or Install Kubuntu (safe graphics)/Probar o instalar Aurora (gráficos básicos)/' \
    -e 's|\(linux[[:space:]]\+/casper/vmlinuz\)\([[:space:]]\)|\1 boot=casper\2|' \
    "$TRABAJO/iso-orig/grub.cfg" >"$TRABAJO/nuevo/boot/grub/grub.cfg"
# El initrd nuevo (hecho dentro del sistema) no lleva «BOOT=casper» de serie como el
# original: sin «boot=casper» el arranque live se queda en «(initramfs)».
if grep -E '^\s*linux\s+/casper/vmlinuz' "$TRABAJO/nuevo/boot/grub/grub.cfg" | grep -vq 'boot=casper'; then
    fallo "Alguna entrada del menú de arranque no tiene boot=casper"
fi
grep -E '^\s*linux\s' "$TRABAJO/nuevo/boot/grub/grub.cfg"

# --- 6) Crear la ISO nueva (con el mismo arranque UEFI/BIOS que la original) --------
paso "6/6 Creando la ISO de Aurora"
rm -f "$SALIDA/$NOMBRE_FINAL"
# Lista de sumas de la ISO (la usa la comprobación de errores del disco al arrancar)
xorriso -osirrox on -indev "$ISO_KUBUNTU" -extract /md5sum.txt "$TRABAJO/nuevo/md5sum.txt" 2>/dev/null || true
if [[ -f "$TRABAJO/nuevo/md5sum.txt" ]]; then
    chmod u+w "$TRABAJO/nuevo/md5sum.txt"
    for f in casper/filesystem.squashfs casper/vmlinuz casper/initrd boot/grub/grub.cfg; do
        suma="$(md5sum "$TRABAJO/nuevo/$f" | cut -d' ' -f1)"
        sed -i "s|^[0-9a-f]*  \./$f\$|$suma  ./$f|" "$TRABAJO/nuevo/md5sum.txt"
    done
fi
xorriso -indev "$ISO_KUBUNTU" -outdev "$SALIDA/$NOMBRE_FINAL" \
    -compliance no_emul_toc:iso_9660_level=3 \
    -volid "AURORA_2604" \
    -map "$TRABAJO/nuevo/casper/filesystem.squashfs" /casper/filesystem.squashfs \
    -map "$TRABAJO/nuevo/casper/vmlinuz" /casper/vmlinuz \
    -map "$TRABAJO/nuevo/casper/initrd" /casper/initrd \
    -map "$TRABAJO/nuevo/boot/grub/grub.cfg" /boot/grub/grub.cfg \
    $( [[ -f "$TRABAJO/nuevo/md5sum.txt" ]] && echo -map "$TRABAJO/nuevo/md5sum.txt" /md5sum.txt ) \
    -boot_image any replay
( cd "$SALIDA" && sha256sum "$NOMBRE_FINAL" >"$NOMBRE_FINAL.sha256" )

paso "¡ISO lista!"
info "$SALIDA/$NOMBRE_FINAL ($(du -h "$SALIDA/$NOMBRE_FINAL" | cut -f1))"
info "Suma SHA256: $(cut -d' ' -f1 "$SALIDA/$NOMBRE_FINAL.sha256")"
info "Para grabarla en un pendrive: docs/INSTALAR-ISO.md"
if [[ -f "$SALIDA/MODULOS-CON-FALLOS.txt" ]]; then
    printf '\e[1;33m⚠ OJO: %s (mira registro-construccion.log)\e[0m\n' "$(cat "$SALIDA/MODULOS-CON-FALLOS.txt")"
fi
