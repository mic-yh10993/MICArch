#!/bin/bash
set -euo pipefail

# Add archiso hook to mkinitcpio.conf so initramfs can find the live medium root device
sed -i 's/^HOOKS=(.*/HOOKS=(base udev modconf kms keyboard keymap consolefont block archiso filesystems fsck)/' /etc/mkinitcpio.conf

# Ensure CD-ROM drivers are included in initramfs for QEMU boot
sed -i 's/^MODULES=.*/MODULES=(sr_mod cdrom iso9660 ata_piix)/' /etc/mkinitcpio.conf
grep -q '^MODULES=' /etc/mkinitcpio.conf || echo 'MODULES=(sr_mod cdrom isofs ata_piix)' >> /etc/mkinitcpio.conf

# Regenerate initramfs with archiso hook
mkinitcpio -P || true

# Mask systemd-firstboot.service to skip interactive timezone setup
ln -sf /dev/null /etc/systemd/system/systemd-firstboot.service

# Pre-create the micarch live user at build time
USERNAME="micarch"
USER_ID="1000"
GROUP_ID="1000"
PASSWORD_HASH='$6$randomsalt$kz13H3CCzz96l3ekbWXBI4LK/mfF4DJXUsOspAY9Iyi.PtcOYdV.UAkN7Y6gRs7BfBLpmfr3xXO37ZGtsOMc80'

grep -q "^${USERNAME}:" /etc/passwd 2>/dev/null || \
    echo "${USERNAME}:x:${USER_ID}:${GROUP_ID}:micarch live user:/home/${USERNAME}:/bin/bash" >> /etc/passwd

grep -q "^${USERNAME}:" /etc/shadow 2>/dev/null || \
    echo "${USERNAME}:${PASSWORD_HASH}:19641:0:99999:7:::" >> /etc/shadow

grep -q "^${USERNAME}:" /etc/group 2>/dev/null || \
    echo "${USERNAME}:x:${GROUP_ID}:" >> /etc/group

grep -q "^seat:" /etc/group 2>/dev/null || echo "seat:x:998:" >> /etc/group
grep -q ":${USERNAME}$" /etc/group 2>/dev/null || sed -i "s/^seat:x:998:/seat:x:998:${USERNAME}/" /etc/group

mkdir -p /home/${USERNAME}
chown -R ${USER_ID}:${GROUP_ID} /home/${USERNAME}
chmod 755 /home/${USERNAME}

# Configure tty1 autologin (build-time)
mkdir -p /etc/systemd/system/getty@tty1.service.d
cat > /etc/systemd/system/getty@tty1.service.d/autologin.conf << EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin $USERNAME --noclear %I \$TERM
EOF

# Enable getty@tty1.service (autologin on tty1 for graphical session)
ln -sf /usr/lib/systemd/system/getty@.service /etc/systemd/system/getty@tty1.service
ln -sf /etc/systemd/system/getty@tty1.service /etc/systemd/system/getty.target.wants/getty@tty1.service
ln -sf /etc/systemd/system/getty@tty1.service /etc/systemd/system/graphical.target.wants/getty@tty1.service

# Reload systemd so autologin override takes effect on first boot
systemctl daemon-reload 2>/dev/null || true

# Configure niri autostart on tty1 via .bash_profile:
# Autologin already started bash on tty1; just launch niri.
# If niri fails (no DRM seat), stay on shell so we do NOT drop to a password prompt.
mkdir -p /home/$USERNAME/.config
cat > /home/$USERNAME/.bash_profile << 'EOF'
# MICArch .bash_profile - start niri only on tty1 (graphical session)
# ttyS0 serial console stays as a plain shell.

if [ -z "$DISPLAY" ] && [ "$(tty 2>/dev/null)" = "/dev/tty1" ]; then
    export XDG_RUNTIME_DIR=/run/user/1000
    export WLR_LIBINPUT_NO_DEVICES=1
    echo "MICARCH_NIRI_STARTED_ON_TTY1" > /dev/ttyS0 2>/dev/null || true
    # Start niri; if it fails (e.g. no DRM seat), stay on shell so we do NOT
    # drop back to a getty login prompt that asks for a password.
    exec niri 2>/dev/null || exec bash
fi
EOF
chown -R "$USERNAME:$USERNAME" "/home/$USERNAME"

# Configure niri config directory
mkdir -p /home/$USERNAME/.config/niri
chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/.config"

# Set default target to graphical
ln -sf /usr/lib/systemd/system/graphical.target /etc/systemd/system/default.target

# Seatd is needed for Wayland compositor seat access
ln -sf /usr/lib/systemd/system/seatd.service /etc/systemd/system/multi-user.target.wants/seatd.service

# Configure ttyS0 autologin (serial console) - standalone service
mkdir -p /etc/systemd/system/serial-getty@ttyS0.service.d
cat > /etc/systemd/system/serial-getty@ttyS0.service.d/autologin.conf << EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin $USERNAME --noclear %I \$TERM
EOF
chown -R "$USERNAME:$USERNAME" "/home/$USERNAME"

# Configure niri config directory
mkdir -p /home/$USERNAME/.config/niri
chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/.config"

# Set default target to graphical
ln -sf /usr/lib/systemd/system/graphical.target /etc/systemd/system/default.target

# Seatd is needed for Wayland compositor seat access
ln -sf /usr/lib/systemd/system/seatd.service /etc/systemd/system/multi-user.target.wants/seatd.service

# Configure ttyS0 autologin (serial console) - standalone service, no conflict
mkdir -p /etc/systemd/system/serial-getty@ttyS0.service.d
cat > /etc/systemd/system/serial-getty@ttyS0.service.d/autologin.conf << EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin $USERNAME --noclear %I \$TERM
EOF

echo "Build-time user setup complete"
