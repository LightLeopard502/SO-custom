#!/usr/bin/env bash
# =============================================================================
#  iso/pruebas/instalar-en-disco.sh ISO DISCO.img
# =============================================================================
#  SOLO PARA PRUEBAS AUTOMÁTICAS. Hace en un disco virtual lo mismo que hace el
#  instalador (Calamares) al elegir «Borrar disco»: particiones EFI + sistema,
#  copia el sistema de la ISO, crea el usuario (con /etc/skel, como Calamares),
#  quita los paquetes de la sesión live, instala el arranque UEFI con shim
#  (Secure Boot) y regenera el initramfs. Además deja, solo para la prueba:
#    - inicio de sesión automático del usuario «prueba» (contraseña «aurora2026»),
#    - una consola por el puerto serie para poder lanzar comprobar.sh.
# =============================================================================
set -Eeuo pipefail
ISO="$1"; DISCO="$2"
R=/mnt/aurora-raiz
USUARIO=prueba; CLAVE=aurora2026

truncate -s 64G "$DISCO"
sgdisk -Z "$DISCO" >/dev/null
sgdisk -n1:0:+1G -t1:ef00 -c1:EFI -n2:0:0 -t2:8304 -c2:Aurora "$DISCO" >/dev/null
LOOP="$(losetup -fP --show "$DISCO")"
trap 'umount -l "$R/cdrom" 2>/dev/null; umount -R "$R" 2>/dev/null || true; losetup -d "$LOOP" 2>/dev/null || true' EXIT
mkfs.vfat -F32 -n EFI "${LOOP}p1" >/dev/null
mkfs.ext4 -q -L Aurora "${LOOP}p2"
mkdir -p "$R"; mount "${LOOP}p2" "$R"

echo "== Copiando el sistema de la ISO al disco"
mkdir -p /mnt/aurora-iso; mount -o loop,ro "$ISO" /mnt/aurora-iso
unsquashfs -q -f -d "$R" /mnt/aurora-iso/casper/filesystem.squashfs
NUCLEO="$(ls "$R"/boot/vmlinuz-* | sed "s|.*/vmlinuz-||" | sort -V | tail -1)"
cp /mnt/aurora-iso/casper/vmlinuz "$R/boot/vmlinuz-$NUCLEO"     # igual que el paso «kerncopy» de Calamares
umount /mnt/aurora-iso

mkdir -p "$R/boot/efi" "$R/cdrom"; mount "${LOOP}p1" "$R/boot/efi"
mount -o loop,ro "$ISO" "$R/cdrom"      # Calamares usa el propio pendrive para instalar el arranque
for m in dev dev/pts proc sys run; do mkdir -p "$R/$m"; done
mount --bind /dev "$R/dev"; mount --bind /dev/pts "$R/dev/pts"
mount -t proc proc "$R/proc"; mount -t sysfs sys "$R/sys"; mount -t tmpfs tmpfs "$R/run"
mount -t efivarfs efivarfs "$R/sys/firmware/efi/efivars" 2>/dev/null || true
cat >"$R/etc/fstab" <<FIN
UUID=$(blkid -s UUID -o value "${LOOP}p2") /         ext4 defaults 0 1
UUID=$(blkid -s UUID -o value "${LOOP}p1") /boot/efi vfat umask=0077 0 1
/swapfile none swap sw 0 0
FIN
fallocate -l 2G "$R/swapfile"; chmod 600 "$R/swapfile"; mkswap -q "$R/swapfile"
echo aurora-prueba >"$R/etc/hostname"

if [[ -n "${ARREGLOS_REPO:-}" ]]; then
    # SOLO PRUEBA: aplica al disco los arreglos del repositorio que aún no están en la ISO,
    # para comprobarlos sin construir otra ISO.
    echo "== Aplicando arreglos pendientes del repositorio (vista previa)"
    install -m 0755 "$ARREGLOS_REPO/interfaz/bin/aurora-disposicion" "$R/usr/local/bin/aurora-disposicion"
    printf '[Desktop Entry]\nType=Application\nName=Aurora: primera configuración\nExec=/usr/local/bin/aurora-disposicion\nX-KDE-autostart-phase=2\nNoDisplay=true\n' \
        >"$R/etc/skel/.config/autostart/aurora-disposicion.desktop"
    ln -sf /etc/systemd/system/ollama.service "$R/etc/systemd/system/multi-user.target.wants/ollama.service"
fi

echo "== Usuario, idioma y paquetes (como Calamares)"
cat >"$R/root/paso.sh" <<FIN
set -e
export DEBIAN_FRONTEND=noninteractive
systemd-machine-id-setup >/dev/null
# Usuario como lo crea Calamares (users.conf: defaultGroups)
grupos=\$(sed -n '/^defaultGroups:/,/^[a-zA-Z]/p' /etc/calamares/modules/users.conf | grep -oE '(- |name: )[a-z_-]+' | awk '{print \$NF}' | sort -u | while read g; do getent group "\$g" >/dev/null && echo -n "\$g,"; done)
echo "Grupos: \$grupos"
useradd -m -U -s /bin/bash -c "Prueba Aurora" -G "\${grupos%,}" $USUARIO
echo "$USUARIO:$CLAVE" | chpasswd
echo 'LANG=es_ES.UTF-8' >/etc/default/locale
# Quitar lo de la sesión live (packages.conf de Calamares)
for p in 'live-*' calamares-settings-kubuntu calamares-settings-ubuntu-common calamares-settings-ubuntu-common-data calamares calamares-data 'libcalamaresui*' kubuntu-installer-prompt casper; do
    apt-get -y -q purge "\$p" >/dev/null 2>&1 || true
done
dpkg --add-architecture i386
# Arranque UEFI con shim firmado (Secure Boot): igual que before_bootloader_context.conf de Calamares
mkdir -p /tmp/cd && cp /etc/apt/sources.list.d/cdrom.sources /tmp/cd/
apt-get -q -o Dir::Etc::sourceparts=/tmp/cd -o Dir::Etc::sourcelist=/dev/null update
apt-get install -y -q --no-upgrade -o Dir::Etc::sourceparts=/tmp/cd -o Dir::Etc::sourcelist=/dev/null grub-efi-amd64-signed shim-signed
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=ubuntu --uefi-secure-boot --no-nvram
# Copia de respaldo en EFI/BOOT (installEFIFallback: true de Calamares): sin entrada en la NVRAM, el firmware arranca esta
mkdir -p /boot/efi/EFI/BOOT
cp /boot/efi/EFI/ubuntu/shimx64.efi /boot/efi/EFI/BOOT/BOOTX64.EFI
cp /boot/efi/EFI/ubuntu/grubx64.efi /boot/efi/EFI/ubuntu/mmx64.efi /boot/efi/EFI/BOOT/ 2>/dev/null || cp /boot/efi/EFI/ubuntu/grubx64.efi /boot/efi/EFI/BOOT/
ls -la /boot/efi/EFI/*
update-grub
update-initramfs -c -k $NUCLEO 2>/dev/null || update-initramfs -u -k $NUCLEO
# --- Solo para la prueba ---
mkdir -p /etc/sddm.conf.d
printf '[Autologin]\nUser=$USUARIO\nSession=plasma\n' >/etc/sddm.conf.d/zz-prueba.conf
systemctl enable serial-getty@ttyS0.service
sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"/GRUB_CMDLINE_LINUX_DEFAULT="\1 console=tty0 console=ttyS0,115200"/' /etc/default/grub
update-grub
FIN
chroot "$R" bash /root/paso.sh
rm -f "$R/root/paso.sh"
sync
echo "== Disco listo"
