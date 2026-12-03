#!/usr/bin/env bash
# =============================================================================
#  iso/dentro-del-sistema.sh — Se ejecuta DENTRO del sistema de la ISO (chroot)
# =============================================================================
#  Lo lanza iso/construir-iso.sh; no hay que ejecutarlo a mano.
#  1. Instala el driver de NVIDIA (precompilado y firmado: funciona con Secure Boot).
#  2. Ejecuta instalar.sh --si con un usuario temporal, igual que en un PC real.
#  3. Pasa la configuración de ese usuario a /etc/skel: así cada usuario nuevo
#     (el de la sesión live y el que crees al instalar) empieza ya con Aurora.
#  4. Instala los servicios de primer arranque y la bienvenida.
#  5. Limpia (usuario temporal, cachés, registros...).
# =============================================================================
set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive
FUENTE=/run/aurora-construccion          # el repositorio, montado desde fuera
DESTINO=/opt/so-custom                   # copia del repositorio dentro del sistema
CONSTRUCTOR=aurora-construye             # usuario temporal
paso() { printf '\n\e[1;35m--> %s\e[0m\n' "$*"; }

# --- 0) Preparativos ---------------------------------------------------------------
paso "Preparativos"
# Certificado extra (solo si quien construye está detrás de un proxy con su propia CA)
if [[ -f /run/aurora-ca-extra.crt ]]; then
    cp /run/aurora-ca-extra.crt /usr/local/share/ca-certificates/aurora-construccion.crt
    update-ca-certificates >/dev/null
fi
# La fuente «cdrom» (el propio pendrive) solo existe al arrancar la ISO: se aparta mientras se construye
[[ -f /etc/apt/sources.list.d/cdrom.sources ]] && mv /etc/apt/sources.list.d/cdrom.sources /root/cdrom.sources.aurora
# Descargas de Ubuntu por https mientras se construye (algunas redes cortan http); al final se deja como estaba
for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list; do
    [[ -f "$f" ]] && sed -i -E "s%https?://(archive|security)\\.ubuntu\\.com%https://${MIRROR_UBUNTU:-\\1.ubuntu.com}%g" "$f"
done
# Reintentar descargas si un servidor falla un momento
printf 'Acquire::Retries "8";\nAcquire::http::Timeout "60";\n' >/etc/apt/apt.conf.d/99-aurora-construccion
# Que los paquetes no intenten arrancar servicios dentro de la jaula
printf '#!/bin/sh\nexit 101\n' >/usr/sbin/policy-rc.d; chmod +x /usr/sbin/policy-rc.d
dpkg --configure -a || true
apt-get -y -f install -q || true
{ apt-mark showhold | grep '^linux' || true; } | xargs -r apt-mark unhold >/dev/null   # restos de un intento anterior
apt-get update -q

# --- 1) Sistema al día (núcleo incluido) y NVIDIA -------------------------------------------
paso "Actualizando Kubuntu (también el núcleo) y driver de NVIDIA (RTX 4060)"
apt-get -y -q -o Dpkg::Options::=--force-confold full-upgrade
NUCLEO="$(ls /boot/vmlinuz-* | sed "s|.*/vmlinuz-||" | sort -V | tail -1)"   # por /boot: en /lib/modules puede haber otras carpetas (p. ej. «kernel»)
echo "Núcleo del sistema: $NUCLEO"
# Núcleos viejos fuera (el de la ISO original): solo queda el nuevo.
# Solo se quitan los paquetes linux-* cuyo nombre acaba en «-<versión vieja>», nada más
# (en la versión anterior un patrón demasiado amplio se llevó por delante el driver de NVIDIA).
for k in /lib/modules/[0-9]*; do
    k="$(basename "$k")"; [[ "$k" == "$NUCLEO" ]] && continue
    viejos="$(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'linux-*' 2>/dev/null \
              | awk -v k="-$k" '$1 ~ /^.i/ && substr($2, length($2)-length(k)+1) == k {print $2}')"
    echo "Núcleo viejo $k: ${viejos:-sin paquetes}"
    [[ -n "$viejos" ]] && apt-get purge -y -q $viejos
    rm -rf "/lib/modules/$k"
done

# Para las RTX 40 NVIDIA recomienda la versión «open» de los módulos. Se elige la más nueva que
# tenga módulos precompilados y firmados por Ubuntu (funcionan con Secure Boot, sin DKMS).
NV=""
for v in $(apt-cache search --names-only '^nvidia-driver-[0-9]+-open$' | grep -o 'nvidia-driver-[0-9]*' | grep -o '[0-9]*$' | sort -rn); do
    apt-cache show "linux-modules-nvidia-$v-open-$NUCLEO" >/dev/null 2>&1 || continue
    if apt-get install -s -q "linux-modules-nvidia-$v-open-generic" "nvidia-driver-$v-open" >/dev/null 2>&1; then NV="$v"; break; fi
done
[[ -n "$NV" ]] || { echo "ERROR: no hay driver de NVIDIA precompilado para $NUCLEO"; exit 1; }
echo "Driver NVIDIA elegido: $NV (open, precompilado y firmado)"
apt-get install -y -q "linux-modules-nvidia-$NV-open-generic" "nvidia-driver-$NV-open"
apt-mark manual "linux-modules-nvidia-$NV-open-generic" "nvidia-driver-$NV-open" >/dev/null
if dpkg -l 'nvidia-dkms-*' 2>/dev/null | grep -q '^ii'; then echo "AVISO: se ha instalado DKMS (no debería)"; fi
comprobar_nvidia() {   # El driver tiene que seguir instalado; si no, la construcción se para
    local p
    for p in "nvidia-driver-$NV-open" "linux-modules-nvidia-$NV-open-$NUCLEO" "nvidia-utils-$NV"; do
        dpkg-query -W -f='${db:Status-Abbrev}' "$p" 2>/dev/null | grep -q '^ii' \
            || { echo "ERROR: falta $p (el driver de NVIDIA se ha quitado: $1)"; exit 1; }
    done
    echo "Driver NVIDIA $NV presente ($1)"
}
comprobar_nvidia "tras instalarlo"

# --- 2) SO-custom completo con un usuario temporal -------------------------------------
paso "Copiando SO-custom a $DESTINO"
rm -rf "$DESTINO"; mkdir -p "$DESTINO"
( cd "$FUENTE" && tar --exclude=./iso/trabajo --exclude=./iso/salida -cf - . ) | tar -C "$DESTINO" -xf -
chown -R root:root "$DESTINO"
git config --system --add safe.directory "$DESTINO" 2>/dev/null || true

paso "Ejecutando instalar.sh (todos los módulos)"
id "$CONSTRUCTOR" >/dev/null 2>&1 || useradd -m -s /bin/bash -c "__NOMBRE__" "$CONSTRUCTOR"
cat >/etc/sudoers.d/90-aurora-construye <<FIN
$CONSTRUCTOR ALL=(ALL) NOPASSWD: ALL
Defaults env_keep += "https_proxy HTTPS_PROXY no_proxy NO_PROXY REQUESTS_CA_BUNDLE PIP_CERT SSL_CERT_FILE"
FIN
chmod 440 /etc/sudoers.d/90-aurora-construye
CASA="/home/$CONSTRUCTOR"
# PyTorch va para todos los usuarios en /opt/ia/pytorch (cada usuario lo ve en ~/ia/pytorch)
install -d -o "$CONSTRUCTOR" /opt/ia
set +e
sudo -u "$CONSTRUCTOR" -H env \
    https_proxy="${https_proxy:-}" HTTPS_PROXY="${HTTPS_PROXY:-}" no_proxy="${no_proxy:-}" NO_PROXY="${NO_PROXY:-}" \
    REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt PIP_CERT=/etc/ssl/certs/ca-certificates.crt \
    SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    SO_CUSTOM_ISO=1 DIR_IA=/opt/ia LANG=C.UTF-8 \
    "$DESTINO/instalar.sh" --si </dev/null 2>&1 | tee /root/aurora-instalacion.log
set -e
pkill -u "$CONSTRUCTOR" 2>/dev/null || true
# Resumen de módulos con fallos (la construcción se para si falla alguno)
# Si algún módulo falla, la ISO se termina igual (no se pierde la construcción entera),
# pero queda apuntado y construir-iso.sh lo avisa bien claro al final.
if grep -q "Módulos con fallos" /root/aurora-instalacion.log; then
    grep -m1 "Módulos con fallos" /root/aurora-instalacion.log | sed 's/\x1b\[[0-9;]*m//g' >/var/log/aurora-modulos-con-fallos
    echo "AVISO: $(cat /var/log/aurora-modulos-con-fallos)"
fi
chown -R root:root /opt/ia; chmod -R a+rX /opt/ia

# --- 3) La configuración del usuario temporal pasa a ser la de todos los usuarios nuevos ----
paso "Configuración de Aurora para todos los usuarios nuevos (/etc/skel)"
# Lo que el instalador dejó en marcha (isla, temporizadores...) se para antes de copiar
pkill -u "$CONSTRUCTOR" 2>/dev/null || true; sleep 2; pkill -9 -u "$CONSTRUCTOR" 2>/dev/null || true
echo "Apps de VS Code: $(ls /usr/share/applications | grep -i code | tr '\n' ' ')"
# tar sale con 1 si algún archivo cambió mientras se copiaba: no es grave, solo >1 lo es
set +e
( cd "$CASA" && tar --warning=no-file-changed --warning=no-file-removed --ignore-failed-read --exclude=./.ssh --exclude=./.cache --exclude=./.local/state --exclude=./.bash_history \
      --exclude=./.sudo_as_admin_successful --exclude=./.wget-hsts --exclude=./.lesshst --exclude=./.pki \
      --exclude=./.gnupg --exclude=./.docker --exclude=./.npm --exclude=./.config/pulse \
      --exclude=./.local/share/aurora/copias --exclude='*.sock' --exclude='*.socket' -cf - . ) | tar -C /etc/skel -xf -
estado=("${PIPESTATUS[@]}"); set -e
echo "Copia a /etc/skel: tar ${estado[*]}"
(( estado[0] <= 1 && estado[1] == 0 )) || { echo "ERROR: falló la copia a /etc/skel"; exit 1; }
chown -R root:root /etc/skel
# Las rutas que apuntaban a la carpeta del usuario temporal pasan a ser «$HOME» (la de cada uno)
{ grep -rlI "$CASA" /etc/skel 2>/dev/null || true; } | while read -r f; do sed -i "s|$CASA|\$HOME|g" "$f"; done
# Enlaces que apuntaban a la carpeta del usuario temporal -> relativos
find /etc/skel -type l | while read -r l; do
    destino="$(readlink "$l")"
    if [[ "$destino" == "$CASA"/* ]]; then
        rel="$(realpath -m --relative-to="$(dirname "$l")" "/etc/skel/${destino#"$CASA"/}")"
        ln -sfn "$rel" "$l"
    fi
done
# Chrome como navegador predeterminado (dentro de la jaula no siempre se puede con xdg-settings)
if [[ -f /usr/share/applications/google-chrome.desktop ]]; then
    m=/etc/skel/.config/mimeapps.list; touch "$m"
    grep -q '^\[Default Applications\]' "$m" || printf '[Default Applications]\n' >>"$m"
    for t in x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml; do
        grep -q "^$t=" "$m" || sed -i "/^\[Default Applications\]/a $t=google-chrome.desktop" "$m"
    done
    kwriteconfig6 --file /etc/skel/.config/kdeglobals --group General --key BrowserApplication google-chrome.desktop 2>/dev/null || true
fi
install -d /etc/skel/ia && ln -sfn /opt/ia/pytorch /etc/skel/ia/pytorch
userdel -r "$CONSTRUCTOR" 2>/dev/null || userdel "$CONSTRUCTOR"
rm -rf "$CASA"
rm -f /etc/sudoers.d/90-aurora-construye

# --- 4) Primer arranque y bienvenida ------------------------------------------------------
paso "Servicios de primer arranque y bienvenida"
install -m 0755 "$DESTINO/iso/sistema/aurora-primer-arranque" /usr/local/sbin/aurora-primer-arranque
install -m 0644 "$DESTINO/iso/sistema/aurora-primer-arranque.service" /etc/systemd/system/
install -m 0644 "$DESTINO/iso/sistema/aurora-flatpak-pendientes.service" /etc/systemd/system/
systemctl enable aurora-primer-arranque.service aurora-flatpak-pendientes.service
# Ollama: su instalador no puede activar el servicio dentro de la construcción (no hay systemd en marcha)
if [[ -f /etc/systemd/system/ollama.service ]]; then systemctl enable ollama.service; else echo "AVISO: no está el servicio de Ollama"; fi
install -m 0755 "$DESTINO/iso/sistema/aurora-bienvenida" /usr/local/bin/aurora-bienvenida
install -m 0644 "$DESTINO/iso/sistema/aurora-bienvenida.desktop" /usr/local/share/applications/
install -d /etc/skel/.config/autostart
install -m 0644 "$DESTINO/iso/sistema/aurora-bienvenida-inicio.desktop" /etc/skel/.config/autostart/
# El instalador pide al menos 40 GB (Aurora instalada ocupa unos 30)
sed -i 's/^\(\s*requiredStorage:\s*\).*/\140/' /etc/calamares/modules/welcome.conf 2>/dev/null || true
# Arranque «de reserva» en el disco (EFI/BOOT/BOOTX64.EFI): así un disco externo arranca
# aunque la placa no recuerde la entrada de Aurora
if [[ -f /etc/calamares/modules/bootloader.conf ]] && ! grep -q '^installEFIFallback' /etc/calamares/modules/bootloader.conf; then
    echo 'installEFIFallback: true' >>/etc/calamares/modules/bootloader.conf
fi
# Los usuarios nuevos van también a los grupos docker (Docker sin sudo) y kvm (Cowork de Claude)
if [[ -f /etc/calamares/modules/users.conf ]] && ! grep -q 'name: docker' /etc/calamares/modules/users.conf; then
    sed -i '/^defaultGroups:/a\    - name: docker\n      must_exist: false\n      system: true\n    - name: kvm\n      must_exist: false\n      system: true\n    - name: render\n      must_exist: false\n      system: true' \
        /etc/calamares/modules/users.conf
fi
# Arranque de la sesión live con el núcleo nuevo (lo copia construir-iso.sh a la ISO)
comprobar_nvidia "al final"
update-initramfs -u -k "$NUCLEO"

# --- 5) Limpieza ---------------------------------------------------------------------------
paso "Limpieza"
apt-get clean
rm -rf /var/lib/apt/lists/* /var/cache/apt/*.bin /tmp/* /var/tmp/* /root/.cache /root/.wget-hsts
rm -f /run/aurora-nucleo /usr/sbin/policy-rc.d /etc/apt/apt.conf.d/99-aurora-construccion
for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list; do
    [[ -f "$f" ]] && sed -i -E -e "s%https://[^ ]*/ubuntu/? resolute-security%http://security.ubuntu.com/ubuntu/ resolute-security%" \
        -e "s%https://(${MIRROR_UBUNTU:-archive.ubuntu.com}|archive\\.ubuntu\\.com|security\\.ubuntu\\.com)%http://archive.ubuntu.com%g" "$f"
done
[[ -f /root/cdrom.sources.aurora ]] && mv /root/cdrom.sources.aurora /etc/apt/sources.list.d/cdrom.sources
if [[ -f /usr/local/share/ca-certificates/aurora-construccion.crt ]]; then
    rm -f /usr/local/share/ca-certificates/aurora-construccion.crt
    update-ca-certificates --fresh >/dev/null
fi
cp /root/aurora-instalacion.log /var/log/aurora-construccion.log; rm -f /root/aurora-instalacion.log
# apt necesita las listas: se regeneran solas en el primer «apt update»; las de la ISO (cdrom) se mantienen
truncate -s 0 /etc/machine-id 2>/dev/null || true
echo "Todo listo dentro del sistema."
