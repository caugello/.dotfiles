#!/usr/bin/env bash

INTERNAL="HDMI-A-3"

check_monitors() {
    # Count connected external displays (anything other than eDP-1)
    EXTERNAL_COUNT=$(hyprctl monitors -j | jq "[.[] | select(.name != \"$INTERNAL\")] | length")

    if [ "$EXTERNAL_COUNT" -gt 0 ]; then
        hyprctl keyword monitor "$INTERNAL, disable"
    else
        hyprctl keyword monitor "$INTERNAL, preferred, auto, 1"
    fi
}

# Run once on startup
check_monitors

# Listen to Hyprland socket for monitor plug/unplug events
socat -U - UNIX-CONNECT:"$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock" | while read -r line; do
    case "$line" in
        monitoradded*|monitorremoved*)
            check_monitors
            ;;
    esac
done

