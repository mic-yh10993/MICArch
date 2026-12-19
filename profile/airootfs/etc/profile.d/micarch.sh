#!/bin/bash
# MICArch profile script

# Set default user for live session
export MICARCH_USER="micarch"
export MICARCH_PASSWORD="micarch"

# Wayland environment
export XDG_CURRENT_DESKTOP="niri"
export XDG_SESSION_DESKTOP="niri"
export XDG_SESSION_TYPE="wayland"

# Ensure XDG_RUNTIME_DIR is set
if [ -z "$XDG_RUNTIME_DIR" ]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi