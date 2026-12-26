# MICArch .bash_profile - start niri only on tty1 (graphical session)
# ttyS0 serial console stays as a plain shell.

if [ -z "$DISPLAY" ] && [ "$(tty 2>/dev/null)" = "/dev/tty1" ]; then
    export XDG_RUNTIME_DIR=/run/user/1000
    export WLR_LIBINPUT_NO_DEVICES=1
    # Release the TTY from getty so niri can claim it
    sudo systemctl stop getty@tty1.service 2>/dev/null || true
    echo "MICARCH_NIRI_STARTED_ON_TTY1" > /dev/ttyS0 2>/dev/null || true
    # Start niri; if it fails (e.g. no DRM seat), stay on shell so we do NOT
    # drop back to a getty login prompt that asks for a password.
    exec niri 2>/dev/null || exec bash
fi
