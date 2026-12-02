#!/usr/bin/env bash
# =============================================================================
#  iso/pruebas/probar-iso.sh ISO SALIDA   (como root, en un equipo con KVM)
# =============================================================================
#  Pruebas automáticas de la ISO de Aurora en una máquina virtual UEFI con
#  Secure Boot (claves de Microsoft, como un PC normal):
#   1. Arranca la ISO en modo live: capturas del menú, la pantalla de idioma
#      y el escritorio live.
#   2. Instala en un disco virtual (instalar-en-disco.sh hace lo mismo que el
#      instalador con «Borrar disco»).
#   3. Arranca el sistema instalado: capturas del escritorio y comprobar.sh por
#      la consola serie, más otras comprobaciones (Secure Boot, grupos, servicios).
# =============================================================================
set -Euo pipefail
ISO="$(realpath "$1")"; OUT="$(realpath -m "$2")"
DIR="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$OUT"; cd "$OUT"
VM="python3 $DIR/vm.py"
export QMP="$OUT/qmp.sock" PPM="$OUT/pantalla.ppm"
cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd vars.fd

arrancar() {   # arrancar <nombre> [opciones extra de qemu]
    local nombre="$1"; shift
    rm -f "$QMP" "$OUT/serie.sock"
    qemu-system-x86_64 -machine q35,smm=on,accel=kvm -cpu host -smp 4 -m 10240 \
      -global driver=cfi.pflash01,property=secure,value=on \
      -drive if=pflash,format=raw,unit=0,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.ms.fd \
      -drive if=pflash,format=raw,unit=1,file=vars.fd \
      -vga std -device qemu-xhci -device usb-tablet -device usb-kbd \
      -netdev user,id=n -device virtio-net-pci,netdev=n \
      -display none -qmp "unix:$QMP,server,nowait" \
      -serial "unix:$OUT/serie.sock,server,nowait" "$@" >"$OUT/qemu-$nombre.log" 2>&1 &
    QEMU_PID=$!
    for _ in $(seq 30); do [[ -S "$QMP" ]] && break; sleep 1; done
}
foto() { $VM shot "$OUT/$1.png" >/dev/null 2>&1 && echo "captura: $1"; }
parar() { kill "$QEMU_PID" 2>/dev/null; wait "$QEMU_PID" 2>/dev/null; }

echo "=== 0. Diagnóstico del arranque live (núcleo e initrd de la ISO, con consola serie)"
mkdir -p /mnt/aurora-iso-diag && mount -o loop,ro "$ISO" /mnt/aurora-iso-diag
ls -la /mnt/aurora-iso-diag/casper/ /mnt/aurora-iso-diag/.disk/ | tee "$OUT/diag-iso.txt"
grep -A3 "menuentry" /mnt/aurora-iso-diag/boot/grub/grub.cfg | head -20 | tee -a "$OUT/diag-iso.txt"
cp /mnt/aurora-iso-diag/casper/vmlinuz /mnt/aurora-iso-diag/casper/initrd "$OUT/"
umount /mnt/aurora-iso-diag
lsinitramfs "$OUT/initrd" > "$OUT/diag-initrd-lista.txt" 2>&1 || true
echo "Archivos en el initrd: $(wc -l < "$OUT/diag-initrd-lista.txt")"
grep -E "scripts/casper|conf/uuid|casper-helpers|bin/casper|squashfs.ko|overlay.ko|isofs.ko|sr_mod|ahci" "$OUT/diag-initrd-lista.txt" | head -30
rm -f "$QMP" "$OUT/serie.sock"
qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 8192 -display none \
  -kernel "$OUT/vmlinuz" -initrd "$OUT/initrd" -vga std -device qemu-xhci -device usb-tablet -append "boot=casper console=ttyS0,115200 --- quiet splash" \
  -drive "file=$ISO,media=cdrom,if=none,id=cd,readonly=on" -device ide-cd,drive=cd \
  -serial "unix:$OUT/serie.sock,server,nowait" -qmp "unix:$QMP,server,nowait" >"$OUT/qemu-diag.log" 2>&1 &
QEMU_PID=$!
python3 "$DIR/leer-serie.py" "$OUT/serie.sock" "$OUT/diag-serie-live.log" 250 &
LECTOR=$!
sleep 140; foto 00a-live-con-boot-casper
sleep 100; foto 00b-live-con-boot-casper-2
wait "$LECTOR"
parar
echo "--- consola serie del arranque live (lo último) ---"
sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$OUT/diag-serie-live.log" | grep -aiE "casper|squash|cdrom|mount|panic|error|fail|unable|not found|initramfs|sr0|overlay|Reached target|login" | tail -60
echo "--- últimas 50 líneas tal cual ---"; tail -50 "$OUT/diag-serie-live.log" | tr -d "\r" | cut -c1-200
rm -f "$OUT/vmlinuz" "$OUT/initrd"

echo "=== 1. Modo live"
arrancar live -drive "file=$ISO,media=cdrom,if=none,id=cd,readonly=on" -device ide-cd,drive=cd,bootindex=0
sleep 8;   foto 01-menu-arranque
sleep 120; foto 02-live-inicio
$VM click 350 638 >/dev/null 2>&1      # «Probar» en la pantalla de idioma (1280x800)
sleep 150; foto 03-live-escritorio
sleep 60;  foto 04-live-escritorio-2
parar

echo "=== 2. Instalación en disco virtual"
if ! ARREGLOS_REPO="$(dirname "$(dirname "$DIR")")" bash "$DIR/instalar-en-disco.sh" "$ISO" "$OUT/disco.img" > "$OUT/instalacion.log" 2>&1; then
    tail -40 "$OUT/instalacion.log"; echo "FALLO: la instalación en el disco virtual no terminó"; exit 1
fi
tail -25 "$OUT/instalacion.log"

echo "=== 3. Sistema instalado"
arrancar instalado -drive "file=$OUT/disco.img,format=raw,if=none,id=hd" -device virtio-blk-pci,drive=hd,bootindex=0
sleep 10;  foto 05-instalado-arranque
sleep 150; foto 06-instalado-escritorio
sleep 120; foto 07-instalado-escritorio-2
timeout 1200 python3 "$DIR/serie.py" "$OUT/serie.sock" prueba aurora2026 "$OUT/comprobaciones.txt" \
  "export LANG=es_ES.UTF-8 XDG_RUNTIME_DIR=/run/user/\$(id -u) DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/\$(id -u)/bus" \
  "id" \
  "mokutil --sb-state 2>/dev/null || cat /sys/firmware/efi/efivars/SecureBoot-*  | od -An -tu1 | tail -c 3" \
  "systemctl is-system-running; systemctl --failed --no-pager | head -20" \
  "systemctl status aurora-primer-arranque aurora-flatpak-pendientes --no-pager | head -30" \
  "grep -h Hola ~/.local/share/plasma/look-and-feel/org.aurora.desktop/contents/splash/Splash.qml" \
  "ls ~/.config/autostart/ ; ls -la ~/ia/" \
  "flatpak list --app --columns=application" \
  "cat /var/lib/aurora-flatpak-pendientes 2>/dev/null || echo 'sin flatpaks pendientes'" \
  "pgrep -af 'aurora|plasmashell|kwin' | head" \
  "/opt/so-custom/comprobar.sh 2>&1" \
  "ls -la ~/.config/autostart/ ~/.local/share/aurora/ | head -30; grep -c . ~/.config/plasma-org.kde.plasma.desktop-appletsrc; grep -E 'plugin=' ~/.config/plasma-org.kde.plasma.desktop-appletsrc | sort | uniq -c | head -30" \
  "journalctl --user -b --no-pager 2>/dev/null | grep -iE 'disposicion|evaluateScript|aurora|js:|TypeError|ReferenceError' | head -40" \
  "ls ~/Desktop ~/Escritorio 2>/dev/null; ls /etc/skel/Desktop /etc/skel/Escritorio 2>/dev/null" \
  "systemctl status ollama --no-pager 2>&1 | head -12; systemctl is-enabled ollama 2>&1" \
  "qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \"\$(cat ~/.local/share/aurora/disposicion.js)\" 2>&1 | tail -5; echo evaluado; sleep 25" \
  "uname -r; nvidia-smi 2>&1 | head -3; dpkg -l | grep -E 'nvidia-driver|linux-modules-nvidia' | awk '{print \$2, \$3}'"
cat "$OUT/comprobaciones.txt" 2>/dev/null
foto 08-instalado-final-tras-aplicar-disposicion
parar
echo "=== Pruebas terminadas"
