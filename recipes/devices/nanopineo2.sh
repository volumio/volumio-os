#!/usr/bin/env bash
# shellcheck disable=SC2034

## Setup for NanoPi Neo2 H5 based devices
DEVICE_SUPPORT_TYPE="C,O" # First letter (Community Porting|Supported Officially|OEM)
DEVICE_STATUS="T"       # First letter (Planned|Test|Maintenance)

# Base system
BASE="Debian"
ARCH="armhf"
BUILD="armv7"
UINITRD_ARCH="arm64"

### Device information
DEVICENAME="NanoPi Neo2"
# This is useful for multiple devices sharing the same/similar kernel
DEVICEFAMILY="nanopi"
# tarball from DEVICEFAMILY repo to use
DEVICEBASE="nanopi-neo2"
DEVICEREPO="https://github.com/volumio/platform-${DEVICEFAMILY}"
DEVICEREPO_BRANCH="master"

### What features do we want to target
# TODO: Not fully implement
VOLVARIANT=no # Custom Volumio (Motivo/Primo etc)
MYVOLUMIO=no
VOLINITUPDATER=yes
DISABLE_DISPLAY=yes

## Partition info
BOOT_START=21
BOOT_END=84
IMAGE_END=4372         # BOOT_END + 4288 MiB (/img squashfs)
BOOT_TYPE=msdos          # msdos or gpt
INIT_TYPE="initv3"
INIT_UUID_TYPE="non-uuid-devices" # Use block device GPEN if dynamic UUIDs are not handled.

# Modules that will be added to intramsfs
MODULES=("overlay" "overlayfs" "squashfs" "nls_cp437" "fuse")
# Packages that will be installed
# PACKAGES=("u-boot-tools")

### Device customisation
# Copy the device specific files (Image/DTS/etc..)
write_device_files() {
  log "Running write_device_files" "ext"

  cp -dR "${PLTDIR}/${DEVICEBASE}/boot" "${ROOTFSMNT}"

  cp -pdR "${PLTDIR}/${DEVICEBASE}/lib/modules" "${ROOTFSMNT}/lib"
  cp -pdR "${PLTDIR}/${DEVICEBASE}/lib/firmware" "${ROOTFSMNT}/lib"
  # mkinitramfs reads /boot/config-<kernel version>
  kver=$(ls "${PLTDIR}/${DEVICEBASE}/lib/modules")
  cp "${ROOTFSMNT}/boot/config-${kver}"-* "${ROOTFSMNT}/boot/config-${kver}"

  # Volumio needs predictable device naming switched off
  # Use a volumio-specific version which adds "net.ifnames=0" to the kernel parameters
  cp "${PLTDIR}/${DEVICEBASE}/boot/boot.cmd.volumio-os3" "${ROOTFSMNT}/boot/boot.cmd"
}

write_device_bootloader() {
  log "Running write_device_bootloader" "ext"

  dd if="${PLTDIR}/${DEVICEBASE}/u-boot/sunxi-spl.bin" of="${LOOP_DEV}" bs=1024 seek=8
  dd if="${PLTDIR}/${DEVICEBASE}/u-boot/u-boot.itb" of="${LOOP_DEV}" bs=1024 seek=40
}

# Will be called by the image builder for any customisation
device_image_tweaks() {
	# log "Performing device_image_tweaks" "ext"
  :
}

# Will be run in chroot - Pre initramfs
device_chroot_tweaks_pre() {
  log "Performing device_chroot_tweaks_pre" "ext"

  log "Fixing armv8 deprecated instruction emulation with armv7 rootfs"
  cat <<-EOF >>/etc/sysctl.conf
abi.cp15_barrier=2
EOF

  log "Changing to 'modules=list' to limit volumio.initrd size"
  sed -i "s/MODULES=most/MODULES=list/g" /etc/initramfs-tools/initramfs.conf

  # Before kernel 4.18, nftables NAT rewrites replies only when a POSTROUTING chain
  # exists too, so the port 80 -> 3000 redirect never answers. Drop with a newer kernel.
  log "Using iptables-legacy, nft NAT redirect does not work on kernel 4.14"
  update-alternatives --set iptables /usr/sbin/iptables-legacy

#  log "Adding gpio group and udev rules"
#  groupadd -f --system gpio
#  usermod -aG gpio volumio
#  #TODO: Refactor to cat
#  touch /etc/udev/rules.d/99-gpio.rules
#  echo "SUBSYSTEM==\"gpio\", ACTION==\"add\", RUN=\"/bin/sh -c '
#          chown -R root:gpio /sys/class/gpio && chmod -R 770 /sys/class/gpio;\
#          chown -R root:gpio /sys$DEVPATH && chmod -R 770 /sys$DEVPATH    '\"" >/etc/udev/rules.d/99-gpio.rules
}

# Will be run in chroot - Post initramfs
device_chroot_tweaks_post() {
  :
}

# Will be called by the image builder post the chroot, before finalisation
device_image_tweaks_post() {
  log "Running device_image_tweaks_post" "ext"
  log "Creating uInitrd from 'volumio.initrd'" "info"
  if [[ -f "${ROOTFSMNT}"/boot/volumio.initrd ]]; then
    mkimage -v -A "${UINITRD_ARCH}" -O linux -T ramdisk -C none -a 0 -e 0 -n uInitrd -d "${ROOTFSMNT}"/boot/volumio.initrd "${ROOTFSMNT}"/boot/uInitrd
    rm "${ROOTFSMNT}"/boot/volumio.initrd
  fi
  log "Creating boot.scr, compiling the volumio version of the .cmd" "info"
  mkimage -A arm -T script -C none -d "${ROOTFSMNT}"/boot/boot.cmd.volumio-os3 "${ROOTFSMNT}"/boot/boot.scr

}
