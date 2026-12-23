#!/bin/bash
# MICArch build script - runs inside archiso chroot
# This is called by archiso during the build process

set -euo pipefail

echo "=========================================="
echo "MICArch build script starting"
echo "=========================================="

# Update package database
pacman -Sy

# Install base packages from packages.x86_64
# archiso copies the profile to /etc/archiso.d/<profile_name>/
PACKAGES_FILE="/etc/archiso.d/MICArch/packages.x86_64"
if [ -f "$PACKAGES_FILE" ]; then
    echo "Installing packages from $PACKAGES_FILE"
    # Filter out comments and empty lines
    grep -v '^#' "$PACKAGES_FILE" | grep -v '^$' | pacman -S --needed --noconfirm -
elif [ -f "/packages.x86_64" ]; then
    echo "Installing packages from /packages.x86_64"
    grep -v '^#' "/packages.x86_64" | grep -v '^$' | pacman -S --needed --noconfirm -
else
    echo "WARNING: No packages file found at /etc/archiso.d/MICArch/packages.x86_64 or /packages.x86_64"
fi

# Build and install AUR packages
echo "Building AUR packages..."
/usr/local/bin/micarch-build-aur || echo "WARNING: AUR package build had failures, continuing..."

# Setup live user
echo "Setting up live user..."
/usr/local/bin/micarch-setup-user

# Enable services
echo "Enabling services..."
systemctl enable NetworkManager.service
systemctl enable systemd-resolved.service
systemctl enable systemd-timesyncd.service
systemctl enable fstrim.timer
systemctl enable paccache.timer
systemctl enable tlp.service
systemctl enable bluetooth.service
systemctl enable cups.service
systemctl enable sshd.service
systemctl enable firewalld.service
systemctl enable accounts-daemon.service
systemctl enable upower.service
systemctl enable micarch-setup-user.service

# Set default target
systemctl set-default graphical.target

# Configure locale
echo "Configuring locale..."
echo "LANG=en_US.UTF-8" > /etc/locale.conf
echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen
locale-gen

# Configure keymap
echo "KEYMAP=us" > /etc/vconsole.conf

# Configure hostname
echo "micarch" > /etc/hostname

# Configure hosts
cat > /etc/hosts << EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   micarch.localdomain micarch
EOF

# Configure timezone
ln -sf /usr/share/zoneinfo/UTC /etc/localtime

# Update font cache
fc-cache -f

# Update icon cache
gtk-update-icon-cache -f /usr/share/icons/Adwaita 2>/dev/null || true

# Update desktop database
update-desktop-database /usr/share/applications 2>/dev/null || true

# Update MIME database
update-mime-database /usr/share/mime 2>/dev/null || true

# Clean up
echo "Cleaning up..."
pacman -Sc --noconfirm
rm -rf /tmp/aur-build
rm -rf /root/.cache
rm -rf /home/aurbuilder/.cache 2>/dev/null || true

# Remove build user
userdel -r aurbuilder 2>/dev/null || true
rm -f /etc/sudoers.d/aurbuilder

echo "=========================================="
echo "MICArch build script complete"
echo "=========================================="