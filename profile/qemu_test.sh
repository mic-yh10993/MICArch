#!/bin/bash
set -euo pipefail

ISO="$1"
MEMORY="${2:-2G}"
TIMEOUT="${3:-300}"

echo "Booting ISO: $ISO"
echo "Memory: $MEMORY, Timeout: ${TIMEOUT}s"

SERIAL_LOG="/tmp/qemu_serial.log"

# ---- Static ISO validation (pre-QEMU) ----
# Verify tty1 autologin config is baked into the ISO so tty1 does not ask for a password.
ISO_STATIC_OK=false
ISO_TTY1_AUTOLOGIN=false
ISO_STATIC_MSG=""

# Extract ISO to temp dir to inspect airootfs contents
ISO_MNT="/tmp/micarch_iso_mnt"
mkdir -p "$ISO_MNT"
if mount -o loop,ro "$ISO" "$ISO_MNT" 2>/dev/null; then
  if [ -f "$ISO_MNT/arch/x86_64/airootfs.sfs" ]; then
    SQFS_TMP="/tmp/micarch_sqfs"
    mkdir -p "$SQFS_TMP"
    # Unsquashfs the airoootfs
    if unsquashfs -dest "$SQFS_TMP" "$ISO_MNT/arch/x86_64/airootfs.sfs" >/dev/null 2>&1; then
      # Check tty1 autologin override exists
      if grep -q "agetty --autologin micarch" "$SQFS_TMP/etc/systemd/system/getty@tty1.service.d/autologin.conf" 2>/dev/null; then
        ISO_TTY1_AUTOLOGIN=true
      fi
      # Check micarch shell is bash in static passwd
      if grep -q "^micarch:x:1000:1000:.*:/home/micarch:/bin/bash$" "$SQFS_TMP/etc/passwd" 2>/dev/null; then
        :
      else
        ISO_STATIC_MSG="WARNING: static /etc/passwd micarch shell is not /bin/bash"
      fi
    fi
  fi
  umount "$ISO_MNT" 2>/dev/null || true
  rmdir "$ISO_MNT" 2>/dev/null || true
  rm -rf "$SQFS_TMP" 2>/dev/null || true
fi

if [ "$ISO_TTY1_AUTOLOGIN" = true ]; then
  ISO_STATIC_OK=true
  echo "Static check: tty1 autologin config present in ISO"
else
  echo "Static check: tty1 autologin config MISSING from ISO"
fi

# Find OVMF firmware path
OVMF_CODE=""
OVMF_VARS=""
for path in \
  "/usr/share/edk2/x64/OVMF_CODE.fd" \
  "/usr/share/edk2/x64/OVMF_CODE.4m.fd" \
  "/usr/share/OVMF/OVMF_CODE.fd" \
  "/usr/share/ovmf/x64/OVMF_CODE.fd"; do
  if [ -f "$path" ]; then
    OVMF_CODE="$path"
    break
  fi
done

# Find OVMF vars path (pflash needs a writable copy)
for path in \
  "/usr/share/edk2/x64/OVMF_VARS.fd" \
  "/usr/share/edk2/x64/OVMF_VARS.4m.fd" \
  "/usr/share/OVMF/OVMF_VARS.fd" \
  "/usr/share/ovmf/x64/OVMF_VARS.fd"; do
  if [ -f "$path" ]; then
    cp "$path" /tmp/OVMF_VARS.fd
    OVMF_VARS="/tmp/OVMF_VARS.fd"
    break
  fi
done

if [ -z "$OVMF_CODE" ]; then
  echo "ERROR: No OVMF firmware found"
  exit 1
fi

echo "Using OVMF_CODE: $OVMF_CODE"
echo "Using OVMF_VARS: $OVMF_VARS"

QEMU_ARGS=(
  -enable-kvm
  -m "$MEMORY"
  -cpu host
  -smp 2
  -display none
  -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
  -cdrom "$ISO"
  -serial file:"$SERIAL_LOG"
  -device virtio-rng-pci
  -netdev user,id=net0
  -device virtio-net-pci,netdev=net0
  -rtc base=utc
  -no-reboot
  -daemonize
  -pidfile /tmp/qemu.pid
)

if [ -n "$OVMF_VARS" ]; then
  QEMU_ARGS+=(-drive "if=pflash,format=raw,file=$OVMF_VARS")
fi

echo "Starting QEMU..."
qemu-system-x86_64 "${QEMU_ARGS[@]}" 2>&1

sleep 3

if [ -f /tmp/qemu.pid ]; then
  QEMU_PID=$(cat /tmp/qemu.pid)
else
  echo "ERROR: QEMU failed to start (no pidfile)"
  exit 1
fi

echo "QEMU PID: $QEMU_PID"

START_TIME=$(date +%s)
AUTOLOGIN_OK=false
GRAPHICAL_TARGET=false
NIRI_STARTED=false
NIRI_OK=false
NO_KDL_ERROR=false
NO_PANIC=false

while [ $(($(date +%s) - START_TIME)) -lt $TIMEOUT ]; do
  if ! kill -0 $QEMU_PID 2>/dev/null; then
    echo "QEMU process died unexpectedly"
    break
  fi

  if [ -f "$SERIAL_LOG" ]; then
    if grep -q "micarch (automatic login)" "$SERIAL_LOG" 2>/dev/null; then
      AUTOLOGIN_OK=true
      echo "Detected: autologin successful"
    fi

    if grep -q "Reached target Graphical Interface" "$SERIAL_LOG" 2>/dev/null; then
      GRAPHICAL_TARGET=true
      echo "Detected: Graphical target reached"
    fi

    if grep -q "niri starting version" "$SERIAL_LOG" 2>/dev/null; then
      NIRI_STARTED=true
      echo "Detected: niri starting"
    fi

    if grep -q "MICARCH_NIRI_STARTED_ON_TTY1" "$SERIAL_LOG" 2>/dev/null; then
      NIRI_OK=true
      echo "Detected: niri started on tty1 marker"
    fi

    if ! grep -q "error loading config" "$SERIAL_LOG" 2>/dev/null; then
      NO_KDL_ERROR=true
    fi

    if ! grep -q "panicked" "$SERIAL_LOG" 2>/dev/null; then
      NO_PANIC=true
    fi
  fi

  if [ "$AUTOLOGIN_OK" = true ] && [ "$NO_KDL_ERROR" = true ] && [ "$NO_PANIC" = true ]; then
    echo "=== All strict pass criteria met ==="
    break
  fi

  sleep 5
done

if [ -f "$SERIAL_LOG" ]; then
  echo "=== Serial log (last 200 lines) ==="
  tail -200 "$SERIAL_LOG"
fi

kill -TERM $QEMU_PID 2>/dev/null || true
sleep 3
kill -KILL $QEMU_PID 2>/dev/null || true

# Static: tty1 autologin must be baked into ISO
if [ "$ISO_STATIC_OK" != true ]; then
  echo "=== QEMU smoke test FAILED: tty1 autologin config missing from ISO ==="
  exit 1
fi

# QEMU serial criteria: autologin + no niri errors/panics
if [ "$AUTOLOGIN_OK" = true ] && [ "$NO_KDL_ERROR" = true ] && [ "$NO_PANIC" = true ]; then
  echo "=== QEMU smoke test PASSED (strict) ==="
  echo "  tty1_autologin_static=$ISO_STATIC_OK autologin_serial=$AUTOLOGIN_OK no_kdl_error=$NO_KDL_ERROR no_panic=$NO_PANIC"
  exit 0
else
  echo "=== QEMU smoke test FAILED: strict criteria not met ==="
  echo "  tty1_autologin_static=$ISO_STATIC_OK autologin_serial=$AUTOLOGIN_OK no_kdl_error=$NO_KDL_ERROR no_panic=$NO_PANIC"
  exit 1
fi
