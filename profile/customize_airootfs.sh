#!/bin/bash
set -euo pipefail

# Add archiso hook to mkinitcpio.conf so initramfs can find the live medium root device
sed -i 's/^HOOKS=(.*/HOOKS=(base udev autodetect modconf kms keyboard keymap consolefont block archiso filesystems fsck)/' /etc/mkinitcpio.conf

# Regenerate initramfs with archiso hook
mkinitcpio -P