#!/bin/bash

# Device Info Radxa CM3 on the Raspberry Pi CM4 IO Board
DEVICEBASE="radxa-rockchip"
BOARDFAMILY="rdx-cm3"
PLATFORMREPO="https://github.com/Darmur/platform-${DEVICEBASE}.git"
BUILD="armv7"
NONSTANDARD_REPO=no	# yes requires "non_standard_repo() function in make.sh 
LBLBOOT="BOOT"
LBLIMAGE="volumio"
LBLDATA="volumio_data"

# Partition Info, as in recipes/devices/rdx-cm3.sh
BOOT_TYPE=msdos			# msdos or gpt   
BOOT_START=25
BOOT_END=281
IMAGE_END=4569
BOOT=/mnt/boot
BOOTDELAY=1
# The installer boots from the SD card and writes the eMMC
BOOTDEV="mmcblk1"
BOOTPART=/dev/${BOOTDEV}p1
BOOTCONFIG=armbianEnv.txt

TARGETBOOT="/dev/mmcblk0p1"
TARGETDEV="/dev/mmcblk0"
TARGETDATA="/dev/mmcblk0p3"
TARGETIMAGE="/dev/mmcblk0p2"
HWDEVICE="rdx-cm3"
USEKMSG="yes"
UUIDFMT="yes"			# yes|no (actually, anything non-blank)
FACTORYCOPY="yes"

INSTALLER_SIZE=3000

# Modules to load (as a blank separated string array)
MODULES="nls_cp437 fuse"

# Additional packages to install (as a blank separated string)
#PACKAGES=""

# initramfs type
RAMDISK_TYPE=image		# image or gzip (ramdisk image = uInitrd, gzip compressed = volumio.initrd) 

non_standard_repo()
{
   :
}

fetch_bootpart_uuid()
{
   :
}

is_dataquality_ok()
{
   return 0
}

write_device_files()
{
  cp ${PLTDIR}/${BOARDFAMILY}/boot/Image ${ROOTFSMNT}/boot
  cp ${PLTDIR}/${BOARDFAMILY}/boot/armbianEnv.txt ${ROOTFSMNT}/boot
  cp ${PLTDIR}/${BOARDFAMILY}/boot/boot.scr ${ROOTFSMNT}/boot
  cp -dR ${PLTDIR}/${BOARDFAMILY}/boot/dtb ${ROOTFSMNT}/boot

  # Volumio V4: add kernel config file to /boot (without the data-time part!)
  kernelconfig="config-$(ls $ROOTFSMNT/lib/modules)"
  cp ${PLTDIR}/${BOARDFAMILY}/boot/${kernelconfig}* $ROOTFSMNT/boot/${kernelconfig}
}

write_device_bootloader()
{
  dd if=${PLTDIR}/${BOARDFAMILY}/u-boot/idbloader.img of=${LOOP_DEV} seek=64 conv=notrunc status=none
  dd if=${PLTDIR}/${BOARDFAMILY}/u-boot/u-boot.itb of=${LOOP_DEV} seek=16384 conv=notrunc status=none
}

copy_device_bootloader_files()
{
   mkdir ${ROOTFSMNT}/boot/u-boot
   cp ${PLTDIR}/${BOARDFAMILY}/u-boot/idbloader.img $ROOTFSMNT/boot/u-boot
   cp ${PLTDIR}/${BOARDFAMILY}/u-boot/u-boot.itb $ROOTFSMNT/boot/u-boot
}

write_boot_parameters()
{
   sed -i "s/imgpart=UUID= bootpart=UUID= datapart=UUID= uuidconfig=armbianEnv.txt imgfile=\/volumio_current.sqsh net.ifnames=0/loglevel=0/g" $ROOTFSMNT/boot/armbianEnv.txt
}
