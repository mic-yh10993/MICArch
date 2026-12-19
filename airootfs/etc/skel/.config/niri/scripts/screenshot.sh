#!/bin/bash
# Screenshot helper for Niri using grimblast

MODE="$1"
case "$MODE" in
    "area")
        grimblast save area
        ;;
    "area-copy")
        grimblast copy area
        ;;
    "screen")
        grimblast save screen
        ;;
    "screen-copy")
        grimblast copy screen
        ;;
    "window")
        grimblast save window
        ;;
    "window-copy")
        grimblast copy window
        ;;
    *)
        grimblast save area
        ;;
esac