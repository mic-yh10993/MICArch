# MICArch

Lightweight Arch-based OS for low-end devices with ChromeOS-style desktop (Niri + Dux).

## Features

- **Base**: Arch Linux (rolling, minimal)
- **Desktop**: Niri (tiling Wayland compositor) + Dux (ChromeOS-style shell)
- **Target**: Low-end devices, office work, web browsing
- **Build**: GitHub Actions with `coderadu/actions-mkarchiso`
- **Boot**: UEFI + BIOS (syslinux, systemd-boot, GRUB)

## Quick Start

### Download ISO
Check the [Releases](https://github.com/mic-yh10993/MICArch/releases) or [Actions artifacts](https://github.com/mic-yh10993/MICArch/actions) for the latest ISO.

### Boot
- Write to USB: `dd if=MICArch-*.iso of=/dev/sdX status=progress`
- Or boot in VM: `qemu-system-x86_64 -enable-kvm -m 2G -cdrom MICArch-*.iso`

### Live Session
- User: `micarch`
- Password: `micarch`
- Auto-login on TTY1
- Start desktop: Press `Super+Return` for terminal, or it starts automatically

### Key Bindings (ChromeOS-style)
| Key | Action |
|-----|--------|
| `Super+Return` | Terminal (foot) |
| `Super+Space` | App launcher (fuzzel) |
| `Super+Q` | Close window |
| `Super+H/J/K/L` | Focus left/down/up/right |
| `Super+Shift+H/J/K/L` | Move window |
| `Super+Ctrl+H/J/K/L` | Resize window |
| `Super+F` | Toggle floating |
| `Super+F11` | Toggle fullscreen |
| `Super+1-4` | Switch workspace |
| `Super+A` | Overview |
| `Super+Shift+S` | Screenshot area |
| `Super+Shift+Escape` | Power menu |
| `Super+Shift+R` | Reload Niri config |

## Building Locally

```bash
# Install archiso
sudo pacman -S archiso

# Build
cd profile
sudo mkarchiso -v -w /tmp/micarch-build -o ../out .
```

## Profile Structure

```
profile/
├── packages.x86_64/
│   └── packages          # Package list
├── profiledef.sh         # Profile definition
├── airootfs/             # Overlay filesystem
│   ├── etc/
│   │   ├── skel/         # User skeleton configs
│   │   ├── systemd/      # Systemd services
│   │   ├── NetworkManager/
│   │   ├── polkit-1/
│   │   └── sudoers.d/
│   └── usr/local/bin/    # Custom scripts
└── syslinux/             # BIOS bootloader
```

## Included Software

### System
- **Kernel**: linux, linux-firmware
- **Init**: systemd, mkinitcpio
- **Bootloader**: GRUB, systemd-boot, syslinux

### Desktop
- **Compositor**: Niri (tiling Wayland)
- **Shell**: Dux (ChromeOS-style panel/launcher)
- **Terminal**: foot, alacritty
- **Launcher**: fuzzel
- **Lock**: swaylock-effects
- **Logout**: wlogout

### Drivers
- **Graphics**: mesa, vulkan (radeon, intel, nouveau), AMD/Intel/Nouveau X11 drivers
- **Input**: libinput, synaptics
- **Audio**: PipeWire, WirePlumber, ALSA

### Network
- NetworkManager, iwd, openssh, firewalld

### Applications
- **Browser**: Firefox, Chromium
- **Office**: LibreOffice Fresh
- **Files**: Thunar
- **Utils**: htop, btop, neofetch, vim, git, reflector

### Power
- TLP, upower, acpi, powertop

## Customization

### Add Packages
Edit `profile/packages.x86_64/packages`

### Modify Configs
Edit files in `profile/airootfs/etc/skel/.config/`

### Build Scripts
- `profile/airootfs/usr/lib/archiso/micarch-build.sh` - Main build script
- `profile/airootfs/usr/local/bin/micarch-setup-user` - Live user setup
- `profile/airootfs/usr/local/bin/micarch-build-aur` - AUR package builder

## GitHub Actions

The workflow (`.github/workflows/build-iso.yml`):
- Builds on push to main, PRs, weekly schedule, manual dispatch
- Uses `coderadu/actions-mkarchiso@v1`
- Uploads ISO as artifact (30 days retention)
- Optional: Creates release on version tags
- Optional: Boots in QEMU for smoke test

## License

MIT License - see LICENSE file.

## Credits

- [archiso](https://wiki.archlinux.org/title/archiso)
- [Niri](https://github.com/YaLTeR/niri)
- [Dux](https://github.com/dux-shell/dux)
- [coderadu/actions-mkarchiso](https://github.com/coderadu/actions-mkarchiso)