

## Auto Installer image
**Create**
```
./mkinstaller.sh -i <location of the volumio image>
```

where currently supported devices are  **Volumio Rivo/Primo/Integro**, **Raspberry Pi CM4/CM5**, **Khadas VIM1S**, **Odroid N2** **Odroid M1S**, **RockPi 4B** and **Radxa CM3 (rdx-cm3)**

NOTE: Due to limited image filename parsing options, the board name is only allowed to have a maximum of one single dash, like "rockpi-4b".
With more than one, the installer will not work!


**Use**
- Flash the Auto installer to an SD card
- Insert the SD card in the target device
- Power the target device
- Wait until finished (after 30-40 secs the devices leds should be steady)


## CM5 USB installer

**Create**

Build the `cm5` image first, so `build/bookworm/arm_rootfs.lz4` exists, then:
```
sudo ./installer/mkinstaller.sh -i Volumio-<version>-<date>-cm5.img
```

**Flash**
- Write `Autoinstaller-*-cm5.img` to a USB stick (8 GB or larger)
- With the CM5 powered off, plug the stick into a USB port
- Power on
- The two LEDs alternate, green then red, while the eMMC is being written
- Both LEDs steady = done: cut the power, remove the stick and power on

The screen stays black while the installer runs: its log goes to the serial console only, so no static text is left on a display panel.

**LED states**

| LEDs | Meaning |
|---|---|
| both off | the installer has not started, or it stopped before reaching the eMMC |
| alternating green / red, 1 Hz | writing the eMMC |
| both steady | finished, safe to power off |

**Install log**

The installer writes three files to the stick, every 5 seconds and once more at the end:

| File | Content |
|---|---|
| `install.log` | the kernel log: each installer step, error messages, USB and eMMC errors |
| `install-io.log` | uptime, then the `/proc/diskstats` lines of the stick (`sda`) and the eMMC (`mmcblk0`), and the dirty and writeback memory |
| `install-mmc.log` | uptime, then the eMMC request queue (requests waiting, requests sent to the driver, tags in use) and the eMMC error counters |

Read them from any computer. In `install-io.log`, sector counters that keep growing mean a slow copy; counters that stop mean a hang, and the last lines of `install.log` show the step it stopped in. The last sample in `install-mmc.log` shows whether the stuck request is still waiting in the queue or already with the eMMC.
**Installer-only boot settings**

If the image's boot partition has an `installer-config.txt`, its lines are put at the top of the installer's `config.txt`, ahead of any overlay, so they apply to the base device tree. Only the installer boots with them; the installed system does not.

The installer's `config.txt` always starts with:
- `dtparam=sd_cqe=0`: eMMC command queueing is off while installing, at no measurable cost to the copy speed
- `dtparam=act_led_activelow=off`: the green LED is driven active high, so the progress signal alternates with the red one

The installed system keeps the defaults.

**Boot order**

The installer never writes the bootloader EEPROM. It writes the eMMC and nothing else, so whatever boot order a module arrives with is the boot order it keeps.

A CM5 with a blank eMMC boots the stick on its factory EEPROM, which falls through to USB when the eMMC has nothing to offer. That is the case this installer is for.

A CM5 that already has a working install boots the eMMC and ignores the stick. To reflash one, put USB ahead of eMMC in its EEPROM yourself, once, with `rpiboot`:
```
rpi-eeprom-config --config bootconf.txt --out pieeprom.bin firmware-2712/default/pieeprom-<date>.bin
```
with `BOOT_ORDER=0xf614` (USB, then eMMC, then NVMe) and `USB_MSD_DISCOVER_TIMEOUT=3000` in `bootconf.txt`.

A bootable USB stick present at power on then boots before the eMMC, so remove the installer stick after flashing.

## CM4 USB installer

**Create**

Build the `cm4` image first, so `build/bookworm/arm_rootfs.lz4` exists, then:
```
sudo ./installer/mkinstaller.sh -i Volumio-<version>-<date>-cm4.img
```

**Flash**
- Write `Autoinstaller-*-cm4.img` to a USB stick (8 GB or larger)
- With the CM4 powered off, plug the stick into a USB port
- Power on
- The two LEDs alternate, green then red, while the eMMC is being written
- Both LEDs steady = done: cut the power, remove the stick and power on

**LED states**

| LEDs | Meaning |
|---|---|
| both off | the installer has not started, or it stopped before reaching the eMMC |
| alternating green / red, 1 Hz | writing the eMMC |
| both steady | finished, safe to power off |

The screen stays black and the install log goes to the stick, as on CM5.

**Boot order**

The installer never writes the bootloader EEPROM. It writes the eMMC and nothing else, so whatever boot order a module arrives with is the boot order it keeps.

A CM4 with a blank eMMC boots the stick on its factory EEPROM, whose default boot order already falls through to USB. That is the case this installer is for.

A CM4 that already has a working install boots the eMMC and ignores the stick. To reflash one, put USB ahead of eMMC in its EEPROM yourself, once, with `rpiboot`:
```
rpi-eeprom-config --config bootconf.txt --out pieeprom.bin firmware-2711/default/pieeprom-<date>.bin
```
with `BOOT_ORDER=0xf14` (USB, then eMMC) and `USB_MSD_DISCOVER_TIMEOUT=3000` in `bootconf.txt`.

A bootable USB stick present at power on then boots before the eMMC, so remove the installer stick after flashing.

## How it works

Basically, the installer creates the 3 standard partitions on the target devices, as specified in the build recipe, for the data partition it takes the rest of the disk. does.  Then it copies the bootpartition and the image partition files. 

The installer is made up of 5 components:

**mkinstaller.sh**  
This is the main build script.
It creates an autoinstaller image with 
- a kernel
- an initramfs (incl. scripts and config)
- the tarbal with the contents of the volumio image's boot partition
- the volumiocurrent.sqsh
- the bootloader files (u-boot)

**mkinstaller_config.sh**  
Device-specific mkinstaller configuration and script functions

**mkinitrd.sh**  
A build script running in chroot.  
It creates the runtime, board-specific initramfs, which acts as the "autoinstaller" 

 
**initramfs**
It is board-specific and is made up of:   

It mounts the boot partiton of the autoinstaller, loads the necessary modules, checks whether UUID are used and checks whether the target disk device is present.
When the target disk device is present, the installer 
- clears all existing partitions
- creates the boot and imgpart partitions according to the config
- the data partiton with the remaining of the disk device

It then 
- mounts the 3 partitions 
- in the boot partition it unpacks the boot partiton tarbal 
- copies the .sqsh file to the image partition

When UUIDs are used in the boot configuration, they will be replaced by the ones from the newly created partitions.

Process start and finish will be notified by the led functions (board-specific).   

**board-functions**  
These are the board-specific function, used by the init scripts.
Example: write_device_bootloader, which is different for most boards.

## Installer creation ##

The main part of the installer is generic, these parts are *mkinstaller.sh*, *mkinitrd.sh* (which creates the initramfs), they do not change.
To make the installer board-specific, two specific scripts are needed, *board-functions* and "mkinstall_config.sh"
These scripts need to be placed in the *board-config* folder, in a subfolder with the name of the board.
To explain how this is done, the creation of an installer for the Rock Pi 4B is taken as an example and described below


 # How to add a new installer

This looks more complicated than it actually is.
Most of the functionality is already there and creating your device-specific installer only takes two files to be copied from an existing installer and modified.
Most of the information you need was already configured in the board's recipe.
With this example, the Rock PI 4B, you will need the "rockpi-4b.sh" device recipe as a reference.

First create folder ```rockpi-4b``` in the installer's ```board-config``` folder
```
installer
  |
  +--board-config
      |
      +---rockpi-4b
```
Note: the folder name must match the boards name as used in it's recipe.
Then copy from any of the exisiting board configurastion the two scripts ```board-functions``` and ```mkinstall_config.sh```.
We will use these as templates, I used the ones from odroidm1s as they came closest
```
installer
  |
  +--board-config
      |
      +--rockpi-4b
          |
          +--board-functions
          +--mkinstall_config.sh
```

# Script ```mkinstall_config.sh```
- Start with the ```mkinstall_config.sh``` file, you need rockpi-4b.sh as a reference.  
Modify the following parameters, some may have the correct values already.

|Parameter|New content|Comment|
|---|---|---|
|DEVICEBASE|rock4
|BOARDFAMILY|rockpi-4b
|PLATFORMREPO|https://github.com/volumio/platform-${DEVICEBASE}.git"
|DEVICEREPO_BRANCH|variable lets you specify which Git branch to use when cloning the platform-<DEVICEFAMILY> repository|If not set, it defaults to main
|BOOT_START|20
|BOOT_END|148
|BOOTDEV|mmcblk0|Check this by booting from an SD card and then see which device you booted from and which one is your target disk (with eMMC it is the one with the special boot0 and boot1 partitions). Use this info for the following TARGET parameters
|BOOTDEVICE|/dev/mmcblk0p1
|BOOTCONFIG|armbianEnv.txt
|TARGETBOOT|/dev/mmcblk1p1|Used by the installer image
|TARGETDEV|/dev/mmcblk1|Used by the installer image
|TARGETDATA|dev/mmcblk1p3|Used by the installer image
|TARGETIMAGE|/dev/mmcblk1p2|Used by the installer image
|MODULES|"nls_cp437 fuse"|To be safe, match this with your build recipe. But omit overlay, overlayfs and squashfs, the installer does not need them.
|HWDEVICE|rockpi-4b|Used by the installer image

- Next in ```mkinstall_config.sh```, re-write the board-specific functions.  
For ```write_device_files()```, just copy the needed basic files for booting, no need for an overlay or any other board-specific run-time content.  
  
```
write_device_files()
{
  cp ${PLTDIR}/${BOARDFAMILY}/boot/Image ${ROOTFSMNT}/boot
  cp ${PLTDIR}/${BOARDFAMILY}/boot/armbianEnv.txt ${ROOTFSMNT}/boot
  cp ${PLTDIR}/${BOARDFAMILY}/boot/boot.scr ${ROOTFSMNT}/boot
  cp -dR ${PLTDIR}/${BOARDFAMILY}/boot/dtb ${ROOTFSMNT}/boot
} 
```
- For ```write_device_bootloader()```, refer to ```rockpi-4b.sh```
```
write_device_bootloader()
{
  dd if=${PLTDIR}/${BOARDFAMILY}/u-boot/idbloader.img of=${LOOP_DEV} seek=64 conv=notrunc status=none
  dd if=${PLTDIR}/${BOARDFAMILY}/u-boot/u-boot.itb of=${LOOP_DEV} seek=16384 conv=notrunc status=none
}
```
- For ```copy_device_bootloader_files()```, refer to ```rockpi-4b.sh```
```
copy_device_bootloader_files()
{
   mkdir ${ROOTFSMNT}/boot/u-boot
   cp ${PLTDIR}/${BOARDFAMILY}/u-boot/idbloader.img $ROOTFSMNT/boot/u-boot
   cp ${PLTDIR}/${BOARDFAMILY}/u-boot/u-boot.itb $ROOTFSMNT/boot/u-boot
}
```
- For ```write_boot_parameters()```, refer to platform template ```armbianEnv.txt```.  
Only very basic data is needed, it is only to start into initramfs. There is no rootfs to load.
Console information can be helpful for debugging, note that at the end of the process you can issue the "dmesg" command to check.
```
write_boot_parameters()
{
   sed -i "s/verbosity/#verbosity/g" $ROOTFSMNT/boot/armbianEnv.txt
   sed -i "s/imgpart=UUID= bootpart=UUID= datapart=UUID= bootconfig=armbianEnv.txt imgfile=\/volumio_current.sqsh net.ifnames=0/loglevel=0/g" $ROOTFSMNT/boot/armbianEnv.txt
   sed -i "s/user_overlays=spdif_sound//g" $ROOTFSMNT/boot/armbianEnv.txt
}
```  

# Script ```board_functions```
The next script to modify is ```board_functions```  
This one has 4 script, of which only one is crucial: ```write_device_bootloader()```

```
write_device_bootloader()
{
   echo "[info] Flashing u-boot"
   dd if=${BOOT}/u-boot/idbloader.img of=$1 seek=64 conv=notrunc status=none
   dd if=${BOOT}/u-boot/u-boot.itb of=$1 seek=16384 conv=notrunc status=none
}
```

The other 3 functions are used to play with the leds while the installer is running.
It is very board-specific, some boards only have a power led, which you cannot even switch off. Others are a bit more flexible, most ones have at least with a heartbeat/on/off function, some have two different colored leds.  
This part is up to someone's imagination.  
Try to indicate at least start and stop, so the user has some idea when the process is finished.   