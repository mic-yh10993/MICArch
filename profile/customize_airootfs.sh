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