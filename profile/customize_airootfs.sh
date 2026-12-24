#!/bin/bash
set -euo pipefail

# Add archiso hook to mkinitcpio.conf so initramfs can find the live medium root device
# NOTE: autodetect is intentionally omitted — it strips CD-ROM drivers (sr_mod, cdrom)
# that are needed to boot from ISO in QEMU. archiso official releng profile also omits it.
sed -i 's/^HOOKS=(.*/HOOKS=(base udev modconf kms keyboard keymap consolefont block archiso filesystems fsck)/' /etc/mkinitcpio.conf

# Ensure CD-ROM drivers are included in initramfs for QEMU boot
cat >> /etc/mkinitcpio.conf << 'EOF'

MODULES=(sr_mod cdrom ata_piix)
EOF

# Regenerate initramfs with archiso hook
mkinitcpio -P