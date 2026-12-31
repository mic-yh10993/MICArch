#!/bin/bash
set -euo pipefail

ISO="$1"
MEMORY="${2:-2G}"
TIMEOUT="${3:-300}"
SCREEN_DIR="/tmp/qemu_screens"

echo "Booting ISO: $ISO"
echo "Memory: $MEMORY, Timeout: ${TIMEOUT}s"

SERIAL_LOG="/tmp/qemu_serial.log"
QMP_SOCK="/tmp/qmp.sock"
SCREEN_PID=""

# Clean previous screenshots
rm -rf "$SCREEN_DIR"
mkdir -p "$SCREEN_DIR"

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

# QMP screendump helper: send a QMP command via unix socket
qmp_cmd() {
  local cmd="$1"
  python3 -c "
import socket,json,sys
s=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM)
try:
    s.connect('$QMP_SOCK')
    s.sendall(b'{"execute":"'$cmd'"}' + b'\n')
    data=b''
    while True:
        chunk=s.recv(4096)
        if not chunk:
            break
        data+=chunk
    print(data.decode(errors='ignore'))
except Exception as e:
    print('QMP_ERROR:'+str(e),file=sys.stderr)
finally:
    s.close()
" 2>/dev/null || true
}

take_screenshot() {
  local ts="$1"
  local out="$SCREEN_DIR/screen-${ts}.png"
  qmp_cmd "screendump" > /dev/null 2>&1 || true
  # screendump writes to filename argument; we need to pass filename
  python3 -c "
import socket,json,sys,os
s=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM)
try:
    s.connect('$QMP_SOCK')
    cmd={\"execute\":\"screendump\",\"arguments\":{\"filename\":\"$out\"}}
    s.sendall((json.dumps(cmd)+'\n').encode())
    data=b''
    while True:
        chunk=s.recv(4096)
        if not chunk:
            break
        data+=chunk
except Exception as e:
    print('QMP_ERROR:'+str(e),file=sys.stderr)
finally:
    s.close()
" 2>/dev/null || true
  if [ -f "$out" ]; then
    echo "Screenshot saved: $out"
  fi
}

# Screenshot loop in background
(
  while true; do
    take_screenshot "$(date +%s%N)"
    sleep 5
  done
) &
SCREEN_PID=$!

QEMU_ARGS=(
  -enable-kvm
  -m "$MEMORY"
  -cpu host
  -smp 2
  -vga stdio
  -display sdl,gl=off
  -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
  -cdrom "$ISO"
  -serial file:"$SERIAL_LOG"
  -qmp unix:"$QMP_SOCK,server,nowait"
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
sleep 3

if [ -f /tmp/qemu.pid ]; then
  QEMU_PID=$(cat /tmp/qemu.pid)
else
  echo "ERROR: QEMU failed to start (no pidfile)"
  kill $SCREEN_PID 2>/dev/null || true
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

    if grep -q "User not known to the underlying authentication module" "$SERIAL_LOG" 2>/dev/null; then
      echo "WARNING: authentication module error detected"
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

  if [ "$AUTOLOGIN_OK" = true ] && [ "$NIRI_OK" = true ] && [ "$NO_KDL_ERROR" = true ] && [ "$NO_PANIC" = true ]; then
    echo "=== All strict pass criteria met ==="
    break
  fi

  sleep 5
done

if [ -f "$SERIAL_LOG" ]; then
  echo "=== Serial log (last 200 lines) ==="
  tail -200 "$SERIAL_LOG"
fi

kill $SCREEN_PID 2>/dev/null || true
kill -TERM $QEMU_PID 2>/dev/null || true
sleep 3
kill -KILL $QEMU_PID 2>/dev/null || true

# Upload screenshots as artifacts via workflow (handled by actions/upload-artifact)
if [ -d "$SCREEN_DIR" ]; then
  echo "=== Screenshots captured ==="
  ls -la "$SCREEN_DIR/" | head -20
fi

# Strict evaluation
if [ "$AUTOLOGIN_OK" = true ] && [ "$NIRI_OK" = true ] && [ "$NO_KDL_ERROR" = true ] && [ "$NO_PANIC" = true ]; then
  echo "=== QEMU smoke test PASSED (strict) ==="
  exit 0
else
  echo "=== QEMU smoke test FAILED: strict criteria not met ==="
  echo "  autologin=$AUTOLOGIN_OK niri_ok=$NIRI_OK no_kdl_error=$NO_KDL_ERROR no_panic=$NO_PANIC"
  exit 1
fi
