#!/usr/bin/env bash

# MICArch profile definition for archiso
# Lightweight Arch-based OS with Niri + Dux (ChromeOS-style)

# Get the script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Profile name
profile_name="MICArch"

# Description
profile_description="Lightweight Arch-based OS for low-end devices with ChromeOS-style desktop (Niri + Dux)"

# Architecture
arch="x86_64"

# ISO name prefix
iso_name="MICArch"

# ISO label (max 32 chars)
iso_label="MICARCH_$(date +%Y%m)"

# ISO publisher
iso_publisher="MICArch Project"

# ISO application name
iso_application="MICArch Live/Install CD"

# Boot modes supported
# bios.syslinux.mbr, bios.syslinux.eltorito, uefi-x64.systemd-boot.esp, uefi-x64.grub.esp, uefi-x64.grub.eltorito
bootmodes=('bios.syslinux.mbr' 'bios.syslinux.eltorito' 'uefi-x64.systemd-boot.esp' 'uefi-x64.grub.esp' 'uefi-x64.grub.eltorito')

# Packages to install (from packages.x86_64)
packages=()

# Read packages from file
PACKAGES_FILE="${SCRIPT_DIR}/packages.x86_64"
while IFS= read -r line; do
    [[ -z "$line" || "$line" =~ ^# ]] && continue
    packages+=("$line")
done < "$PACKAGES_FILE"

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
    'micarch-setup-user.service'
)

# Systemd services to disable
disable_services=(
    'systemd-rfkill.service'
    'systemd-rfkill.socket'
)

# File permissions to set
declare -A file_permissions=(
    ["/etc/shadow"]="0:0:400"
    ["/etc/gshadow"]="0:0:400"
    ["/root"]="0:0:750"
    ["/root/.automated_script.sh"]="0:0:755"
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
)

# mkinitcpio hooks for archiso
# These hooks ensure proper boot from ISO
mkinitcpio_hooks=(
    'base'
    'udev'
    'autodetect'
    'modconf'
    'kms'
    'keyboard'
    'keymap'
    'consolefont'
    'block'
    'filesystems'
    'fsck'
)

# Overlay directories to include
# The airootfs directory is automatically included
# Additional overlays can be specified here