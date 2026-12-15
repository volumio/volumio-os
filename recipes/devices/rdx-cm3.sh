#!/usr/bin/env bash
# shellcheck disable=SC2034

## Setup for Radxa CM3 (RK3566) on the Raspberry Pi CM4 IO Board
DEVICE_SUPPORT_TYPE="S" # First letter (Community Porting|Supported Officially|OEM)
DEVICE_STATUS="P"       # First letter (Planned|Test|Maintenance)

# Base system
BASE="Debian"
ARCH="armhf"
BUILD="armv7"
UINITRD_ARCH="arm64"

### Device information
DEVICENAME="Radxa CM3"
# This is useful for multiple devices sharing the same/similar kernel
DEVICEFAMILY="radxa-rockchip"
# tarball from DEVICEFAMILY repo to use
#DEVICEBASE=${DEVICE} # Defaults to ${DEVICE} if unset
DEVICEREPO="https://github.com/Darmur/platform-${DEVICEFAMILY}.git"

### What features do we want to target
# TODO: Not fully implement
VOLVARIANT=no # Custom Volumio (Motivo/Primo etc)
MYVOLUMIO=no
VOLINITUPDATER=yes
KIOSKMODE=yes
KIOSKBROWSER=vivaldi

# Plymouth theme
PLYMOUTH_THEME="volumio-adaptive"
# Debug image
DEBUG_IMAGE=no

## Partition info
BOOT_START=25
BOOT_END=281
IMAGE_END=4569     # BOOT_END + 4288 MiB (/img squashfs)
BOOT_TYPE=msdos          # msdos or gpt
BOOT_USE_UUID=yes        # Add UUID to fstab
INIT_TYPE="initv3"

# Modules that will be added to intramsfs
MODULES=("fuse" "nls_cp437" "overlay" "overlayfs" "squashfs")
# Packages that will be installed
PACKAGES=("abootimg" "bluetooth" "bluez" "bluez-firmware" "bluez-tools" "fbset" "linux-base" "lirc" "mc" "triggerhappy")

### Device customisation
# Copy the device specific files (Image/DTS/etc..)
write_device_files() {
  log "Running write_device_files" "ext"
  cp -dR "${PLTDIR}/${DEVICE}/boot" "${ROOTFSMNT}"
  cp -pdR "${PLTDIR}/${DEVICE}/lib/modules" "${ROOTFSMNT}/lib"
  cp -pdR "${PLTDIR}/${DEVICE}/lib/firmware" "${ROOTFSMNT}/lib"
}

write_device_bootloader() {
  log "Running write_device_bootloader" "ext"
  dd if="${PLTDIR}/${DEVICE}/u-boot/idbloader.img" of="${LOOP_DEV}" seek=64 conv=notrunc status=none
  dd if="${PLTDIR}/${DEVICE}/u-boot/u-boot.itb" of="${LOOP_DEV}" seek=16384 conv=notrunc status=none
}

# Will be called by the image builder for any customisation
device_image_tweaks() {
  :
}

### Chroot tweaks
# Will be run in chroot (before other things)
device_chroot_tweaks() {
  :
}

# Will be run in chroot - Pre initramfs
device_chroot_tweaks_pre() {
  log "Performing device_chroot_tweaks_pre" "ext"
  log "Fixing armv8 deprecated instruction emulation with armv7 rootfs"
  cat <<-EOF >>/etc/sysctl.conf
abi.cp15_barrier=2
EOF

  log "Capping the CPU at 1416 MHz with the conservative governor" "cfg"
  # volumio_cpu_tweak also picks conservative for this model; both must agree
  cat <<-EOF >/etc/default/cpufrequtils
ENABLE="true"
GOVERNOR="conservative"
MAX_SPEED="1416000"
MIN_SPEED="0"
EOF

  log "Configure kernel cmdline parameters" "cfg"

  sed -i "s/rootdev=UUID=/rootdev=UUID=${UUID_BOOT}/g" /boot/armbianEnv.txt
  sed -i "s/imgpart=UUID=/imgpart=UUID=${UUID_IMG}/g" /boot/armbianEnv.txt
  sed -i "s/bootpart=UUID=/bootpart=UUID=${UUID_BOOT}/g" /boot/armbianEnv.txt
  sed -i "s/datapart=UUID=/datapart=UUID=${UUID_DATA}/g" /boot/armbianEnv.txt

  log "Deactivate Armbian bootlogo and consolearg settings" "info"
  sed -i "s/splash=verbose//" /boot/boot.cmd
  sed -i "s/splash plymouth.ignore-serial-consoles//" /boot/boot.cmd

  log "Configure debug or default kernel parameters" "cfg"
  if [ "${DEBUG_IMAGE}" == "yes" ]; then
    log "Configuring DEBUG kernel parameters" "info"
    sed -i "s/loglevel=\${verbosity}/loglevel=8 nosplash break= use_kmsg=yes/" /boot/boot.cmd
  else
    log "Configuring default kernel parameters" "info"
    sed -i "s/loglevel=\${verbosity}/quiet loglevel=0/" /boot/boot.cmd
     if [[ -n "${PLYMOUTH_THEME}" ]]; then
      log "Adding splash kernel parameters" "cfg"
      sed -i "s/loglevel=0/loglevel=0 splash plymouth.ignore-serial-consoles initramfs.clear/" /boot/boot.cmd
    fi
  fi

  log "Adding gpio group and udev rules"
  groupadd -f --system gpio
  usermod -aG gpio volumio
  # Works with newer kernels as well
  cat <<-EOF >/etc/udev/rules.d/99-gpio.rules
	SUBSYSTEM=="gpio*", PROGRAM="/bin/sh -c 'find -L /sys/class/gpio/ -maxdepth 2 -exec chown root:gpio {} \; -exec chmod 770 {} \; || true'"
	EOF
}

# Will be run in chroot - Post initramfs
device_chroot_tweaks_post() {
  # log "Running device_chroot_tweaks_post" "ext"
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
  if [[ -f "${ROOTFSMNT}"/boot/boot.cmd ]]; then
    log "Creating boot.scr"
    mkimage -A arm -T script -C none -d "${ROOTFSMNT}"/boot/boot.cmd "${ROOTFSMNT}"/boot/boot.scr
  fi
  # Vivaldi 7.5 renders in software with --use-gl=egl; ANGLE on GLES uses the Mali GPU.
  # Changes nothing once install-kiosk-vivaldi.sh no longer sets --use-gl=egl.
  if [[ -f "${ROOTFSMNT}"/opt/volumiokiosk.sh ]]; then
    log "Switching the Vivaldi kiosk to ANGLE on GLES" "info"
    sed -i 's/ --use-gl=egl / --use-gl=angle --use-angle=gles /' "${ROOTFSMNT}"/opt/volumiokiosk.sh
  fi
}
