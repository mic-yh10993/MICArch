#!/bin/bash
set -euo pipefail

# Add archiso hook to mkinitcpio.conf so initramfs can find the live medium root device
# NOTE: autodetect is intentionally omitted — it strips CD-ROM drivers (sr_mod, cdrom)
# that are needed to boot from ISO in QEMU. archiso official releng profile also omits it.
sed -i 's/^HOOKS=(.*/HOOKS=(base udev modconf kms keyboard keymap consolefont block archiso filesystems fsck)/' /etc/mkinitcpio.conf

# Ensure CD-ROM drivers are included in initramfs for QEMU boot (replace any existing MODULES line)
sed -i 's/^MODULES=.*/MODULES=(sr_mod cdrom iso9660 ata_piix)/' /etc/mkinitcpio.conf
grep -q '^MODULES=' /etc/mkinitcpio.conf || echo 'MODULES=(sr_mod cdrom isofs ata_piix)' >> /etc/mkinitcpio.conf

# Regenerate initramfs with archiso hook
mkinitcpio -P || true

# Mask systemd-firstboot.service to skip interactive timezone setup
# This symlink overrides the service unit, pointing it to /dev/null so it never runs.
# Created both here and as a static overlay file in airootfs/etc/systemd/system/.
ln -sf /dev/null /etc/systemd/system/systemd-firstboot.service

# Pre-create the micarch live user at build time by directly writing to /etc/passwd,
# /etc/shadow, /etc/group. This is more reliable than useradd in the archiso chroot
# environment, where useradd may not persist correctly to the squashfs.
USERNAME="micarch"
USER_ID="1000"
GROUP_ID="1000"
PASSWORD_HASH='$6$randomsalt$kz13H3CCzz96l3ekbWXBI4LK/mfF4DJXUsOspAY9Iyi.PtcOYdV.UAkN7Y6gRs7BfBLpmfr3xXO37ZGtsOMc80'

# Append micarch user to /etc/passwd (if not already present)
grep -q "^${USERNAME}:" /etc/passwd 2>/dev/null || \
    echo "${USERNAME}:x:${USER_ID}:${GROUP_ID}:micarch live user:/home/${USERNAME}:/bin/bash" >> /etc/passwd

# Append micarch user to /etc/shadow (if not already present)
grep -q "^${USERNAME}:" /etc/shadow 2>/dev/null || \
    echo "${USERNAME}:${PASSWORD_HASH}:19641:0:99999:7:::" >> /etc/shadow

# Append micarch group to /etc/group (if not already present)
grep -q "^${USERNAME}:" /etc/group 2>/dev/null || \
    echo "${USERNAME}:x:${GROUP_ID}:" >> /etc/group

# Append micarch to seat group for Wayland compositor seat access
grep -q "^seat:" /etc/group 2>/dev/null || echo "seat:x:998:" >> /etc/group
grep -q ":${USERNAME}$" /etc/group 2>/dev/null || sed -i "s/^seat:x:998:/seat:x:998:${USERNAME}/" /etc/group

# Create home directory
mkdir -p /home/${USERNAME}
chown -R ${USER_ID}:${GROUP_ID} /home/${USERNAME}
chmod 755 /home/${USERNAME}

# Configure tty1 autologin (build-time, user exists now)
mkdir -p /etc/systemd/system/getty@tty1.service.d
cat > /etc/systemd/system/getty@tty1.service.d/autologin.conf << EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin $USERNAME --noclear %I \$TERM
EOF

# Configure ttyS0 autologin (build-time, serial console)
mkdir -p /etc/systemd/system/serial-getty@ttyS0.service.d
cat > /etc/systemd/system/serial-getty@ttyS0.service.d/autologin.conf << EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin $USERNAME --noclear %I \$TERM
EOF

# Enable tty1 and ttyS0 getty autologin services
ln -sf /usr/lib/systemd/system/getty@.service /etc/systemd/system/getty@tty1.service
ln -sf /usr/lib/systemd/system/getty@.service /etc/systemd/system/getty@ttyS0.service
ln -sf /etc/systemd/system/getty@tty1.service /etc/systemd/system/getty.target.wants/getty@tty1.service

# Configure niri autostart on tty1 via systemd user service:
# After autologin on tty1, start niri Wayland compositor.
# We stop getty@tty1 first so niri can claim the TTY.
mkdir -p /etc/systemd/system/getty@tty1.service.d
cat > /etc/systemd/system/getty@tty1.service.d/niri-override.conf << 'EOF'
[Service]
ExecStartPre=-/bin/systemctl stop getty@tty1.service
EOF

# Create niri systemd user service for micarch
mkdir -p /home/$USERNAME/.config/systemd/user
cat > /home/$USERNAME/.config/systemd/user/niri.service << 'EOF'
[Unit]
Description=Niri Wayland Compositor
Wants=seatd.service
After=seatd.service

[Service]
Type=simple
ExecStart=/usr/bin/niri
Restart=on-failure

[Install]
WantedBy=default.target
EOF

# Enable niri user service
mkdir -p /etc/systemd/user
ln -sf /home/$USERNAME/.config/systemd/user/niri.service /etc/systemd/user/niri.service

# Configure .bash_profile to start niri on tty1 after autologin
mkdir -p /home/$USERNAME/.config
cat > /home/$USERNAME/.bash_profile << 'EOF'
# Start niri on tty1 after autologin (Wayland compositor)
if [ -z "$DISPLAY" ] && [ "$(tty)" = "/dev/tty1" ]; then
    export XDG_RUNTIME_DIR=/run/user/1000
    systemctl --user start niri.service
    exec niri
fi
EOF
chown -R "$USERNAME:$USERNAME" "/home/$USERNAME"

# Set default target to graphical
ln -sf /usr/lib/systemd/system/graphical.target /etc/systemd/system/default.target

# Seatd is needed for Wayland compositor seat access
ln -sf /usr/lib/systemd/system/seatd.service /etc/systemd/system/multi-user.target.wants/seatd.service

echo "Build-time user setup complete"
