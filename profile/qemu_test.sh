#!/bin/bash
set -euo pipefail

ISO="$1"
MEMORY="${2:-2G}"
TIMEOUT="${3:-180}"

echo "Booting ISO: $ISO"
echo "Memory: $MEMORY, Timeout: ${TIMEOUT}s"

SERIAL_LOG="/tmp/qemu_serial.log"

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
  -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
  -cdrom "$ISO"
  -display none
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

# Wait a moment for QEMU to daemonize and write pidfile
sleep 2

if [ -f /tmp/qemu.pid ]; then
  QEMU_PID=$(cat /tmp/qemu.pid)
else
  echo "ERROR: QEMU failed to start (no pidfile)"
  exit 1
fi

echo "QEMU PID: $QEMU_PID"

START_TIME=$(date +%s)
DESKTOP_REACHED=false
GRAPHICAL_TARGET=false
NIRI_STARTED=false

while [ $(($(date +%s) - START_TIME)) -lt $TIMEOUT ]; do
  if ! kill -0 $QEMU_PID 2>/dev/null; then
    echo "QEMU process died unexpectedly"
    break
  fi

  if [ -f "$SERIAL_LOG" ]; then
    if grep -q "Reached target Graphical Interface" "$SERIAL_LOG" 2>/dev/null; then
      GRAPHICAL_TARGET=true
      echo "Detected: Graphical target reached"
    fi

    if grep -q "niri" "$SERIAL_LOG" 2>/dev/null && grep -q "started\|running" "$SERIAL_LOG" 2>/dev/null; then
      NIRI_STARTED=true
      echo "Detected: niri compositor started"
    fi

    if grep -q "micarch login:" "$SERIAL_LOG" 2>/dev/null; then
      echo "Detected: Login prompt reached"
      DESKTOP_REACHED=true
    fi

    if grep -q "Welcome to MICArch" "$SERIAL_LOG" 2>/dev/null; then
      echo "Detected: Auto-login successful"
      DESKTOP_REACHED=true
    fi
  fi

  if [ "$DESKTOP_REACHED" = true ] || [ "$GRAPHICAL_TARGET" = true ] || [ "$NIRI_STARTED" = true ]; then
    echo "=== Desktop environment detected ==="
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

if [ "$GRAPHICAL_TARGET" = true ] || [ "$DESKTOP_REACHED" = true ] || [ "$NIRI_STARTED" = true ]; then
  echo "=== QEMU smoke test PASSED ==="
  exit 0
else
  echo "=== QEMU smoke test FAILED: Desktop not reached in ${TIMEOUT}s ==="
  exit 1
fi
