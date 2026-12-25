#!/usr/bin/env bash

# MICArch profile definition for archiso
# Lightweight Arch-based OS with Niri + Dux (ChromeOS-style)

# Profile name
profile_name="MICArch"

# Description
profile_description="Lightweight Arch-based OS for low-end devices with ChromeOS-style desktop (Niri + Dux)"

# Architecture
arch="x86_64"

# ISO name prefix
iso_name="MICArch"

# ISO label (max 32 chars)
iso_label="MICARCH"

# ISO UUID
iso_uuid="$(date +%Y-%m-%d)"

# ISO publisher
iso_publisher="MICArch Project"

# ISO application name
iso_application="MICArch Live/Install CD"

# Install directory (used by bootloader entries)
install_dir="arch"

# Boot modes supported
# bios.syslinux, uefi.systemd-boot
bootmodes=('bios.syslinux' 'uefi.systemd-boot')

# Pacman configuration (relative to profile directory)
pacman_conf="pacman.conf"

# Packages file - archiso will auto-detect packages.x86_64 when unset
# DO NOT set packages as an array; archiso reads the packages file itself

# Files to copy to airootfs (overlay)
# These are handled by the airootfs directory structure

# Systemd services to enable
enable_services=(
    'NetworkManager.service'
    'systemd-resolved.service'
    'systemd-timesyncd.service'
    'fstrim.timer'
    'paccache.timer'
    'tlp.service'
    'bluetooth.service'
    'cups.service'
    'sshd.service'
    'firewalld.service'
    'accounts-daemon.service'
    'upower.service'
    'seatd.service'
    'micarch-setup-user.service'
    'micarch-ttyS0-autologin.service'
)

# Systemd services to disable
disable_services=(
    'systemd-rfkill.service'
    'systemd-rfkill.socket'
    'systemd-firstboot.service'
)

# File permissions to set
# archiso already declares: declare -A file_permissions=()
# Only set permissions for paths that exist in airootfs (or will exist after pacstrap)
file_permissions=(
    ["/etc/shadow"]="0:0:400"
    ["/etc/gshadow"]="0:0:400"
    ["/usr/local/bin/"]="0:0:755"
    ["/etc/sudoers.d/"]="0:0:750"
    ["/etc/polkit-1/rules.d/"]="0:0:750"
)

# User and group setup
# Create a default user "micarch" with password "micarch" (for live session)
# The user will be in wheel group for sudo access
user_groups=('wheel' 'network' 'video' 'audio' 'storage' 'optical' 'power' 'lp' 'scanner' 'log' 'sys' 'adm')

# Sudo configuration for wheel group (no password for live session)
sudoers_content='%wheel ALL=(ALL) NOPASSWD: ALL'

# Locale and keymap
locale="en_US.UTF-8"
keymap="us"

# Timezone
timezone="UTC"

# Hostname
hostname="micarch"

# Kernel command line options
kernel_cmdline_options=(
    'quiet'
    'splash'
    'rd.udev.log_level=3'
    'systemd.show_status=auto'
    'archisolabel=MICARCH'
)

# mkinitcpio hooks for archiso
# These hooks ensure proper boot from ISO
# archiso hook is required to find the live medium root device
mkinitcpio_hooks=(
    'base'
    'udev'
    'modconf'
    'kms'
    'keyboard'
    'keymap'
    'consolefont'
    'block'
    'archiso'
    'filesystems'
    'fsck'
)

# Overlay directories to include
# The airootfs directory is automatically included
# Additional overlays can be specified here