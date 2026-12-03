# fentoy

The Ventoy that's Ventoy't. 🦊

A small multi-ISO UEFI boot stick where every piece is built from source on
your own machine. Copy ISOs onto the stick, boot, pick one. No prebuilt
binaries ship in this repo: the bootloader is your distro's GRUB, packed by
`grub-mkstandalone`.

UEFI x86_64 only. No legacy BIOS.

## How it works

```
GPT
 p1  512 MiB  FAT32  FENTOY_EFI   EFI/BOOT/BOOTX64.EFI   (standalone GRUB)
                                   fentoy/main.cfg       (menu, editable)
                                   fentoy/lib.cfg        (detection + boot logic)
                                   fentoy/local.cfg      (your overrides, optional)
 p2  rest     exFAT  FENTOY       *.iso and iso/*.iso
```

1. Firmware loads `BOOTX64.EFI`. Its built-in stub finds the ESP by UUID
   (baked in at install time) and loads `fentoy/main.cfg`.
2. `main.cfg` globs the data partition for ISOs, loop-mounts each one, and
   decides how to boot it (`lib.cfg`, `fb_detect`).
3. Picking an entry boots the ISO using the distro's own boot-from-ISO
   support. Nothing is patched into the distro's initramfs.

| Kind      | Detected by                     | Boot method                                  |
|-----------|---------------------------------|----------------------------------------------|
| `loopcfg` | `/boot/grub/loopback.cfg`       | hand off to the ISO's own loopback.cfg       |
| `archiso` | `/arch/boot/x86_64`             | `img_dev=` + `img_loop=`                     |
| `casper`  | `/casper`                       | `iso-scan/filename=`                         |
| `live`    | `/live` (Debian live-boot)      | `findiso=`                                   |
| `efi`     | only `EFI/BOOT/BOOTX64.EFI`     | chainload (self-contained EFI apps only)     |
| `windows` | `/sources/boot.wim`             | not yet (tier 3: wimboot)                    |
| `proxmox` | `/.cd-info` or `/proxmox`       | not yet (tier 2: dm-linear hook)             |

## Dependencies (Arch)

```
sudo pacman -S --needed grub freetype2 fontconfig python dosfstools exfatprogs mtools util-linux
sudo pacman -S --needed qemu-desktop edk2-ovmf      # for `fentoy test`
```

## Usage

```
sudo ./fentoy install /dev/sdX          # DESTROYS the drive; asks you to type the path
cp ~/Downloads/archlinux-*.iso /run/media/$USER/FENTOY/iso/
sudo ./fentoy update /dev/sdX           # after pulling changes to grub/*.cfg
sudo setfacl -m u:${USER}:r /dev/sdX   # read-only access for QEMU
./fentoy test /dev/sdX                  # boot the real stick in QEMU, writes discarded
```

Try it without a USB stick:

```
sudo ./fentoy mkimage /tmp/fentoy.img 16G
sudo ./fentoy copy /tmp/fentoy.img ~/Downloads/archlinux-*.iso
./fentoy test /tmp/fentoy.img
```

Headless check (serial console, ANSI stripped), handy for CI:

```
test/menu-test.sh /tmp/fentoy.img 60 'set timeout=0
set default=0
set fb_kargs="console=ttyS0"'
```

## Menu theme

`theme/` holds a plain GRUB theme: black, orange `#ff8a00`, monospace, no
animation. Bootable ISOs are listed first; ones fentoy can't boot yet sit at
the bottom marked "not yet".

Fonts and the few solid-color PNGs are generated at install/update time by
`theme/build.sh` (`grub-mkfont` from your monospace TTF, PNGs from Python's
stdlib), so nothing binary lives in the repo. Pick a different font with
`FENTOY_FONT=/path/to/font.ttf FENTOY_FONT_BOLD=/path/to/bold.ttf`.
If no font is found, the stick still works with GRUB's text menu.

Per-stick options go in `/fentoy/local.cfg` on the ESP (see
`local.cfg.example`): `gfxmode` for a lower resolution on high-DPI screens,
`fb_textmode=1` to skip the theme.

## Safety rails

- Refuses the disk holding `/`, any disk with mounted partitions, and
  non-removable disks (override: `FENTOY_ALLOW_FIXED=1`).
- `install` makes you type the device path.
- `update` only rewrites the ESP and never touches ISOs or `local.cfg`.
- `test` runs QEMU with `snapshot=on`, so nothing is written to the stick.

## Known limits

- ISO filenames can't contain spaces (GRUB globbing). `fentoy copy` refuses them.
- Secure Boot: not yet. Disable it, or see the roadmap.
- An ISO whose installer hunts for a physical CD (Proxmox, TrueNAS SCALE,
  some others) shows up but won't boot until tier 2.

## Roadmap

- **Tier 2: dm-linear hook.** A small initramfs add-on, built here from
  source, that maps the ISO's on-disk extents to `/dev/mapper/fentoy-iso`
  before the installer looks for its CD. Same idea Ventoy uses, minus the
  prebuilt busybox/dmsetup bundle. Extents get recorded at copy time
  (`filefrag`), or ISOs are required to be contiguous.
- **Tier 3: Windows.** wimboot (from iPXE, GPL, built from source) to load
  `boot.wim`, plus a startup script that finds the ISO on the stick and runs
  setup.
- **Secure Boot.** Sign `BOOTX64.EFI` with your own key (`sbctl`) and enroll it.
  Distro kernels inside ISOs are signed by their vendors, so this needs either
  a shim or verification turned off for chainloaded kernels; to be decided.
