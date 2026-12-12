#!/usr/bin/env bash
# lid-policy.sh — lid/power policy for the matrix rice laptop.
#
# Policy (see ~/.dotfiles/README "lid policy"):
#   lid closed + battery, no external   -> suspend (logind default handles it)
#   lid closed + AC,    no external     -> stay awake, turn internal panel OFF
#   lid closed + external monitor       -> stay awake (docked; logind ignores lid)
#   lid open                             -> internal panel back on
#
# Runs as a systemd USER service; reacts to logind LidSwitch D-Bus signals
# and UPower OnLine changes. Needs: bash, jq, upower, hyprctl.
set -euo pipefail

INTERNAL="eDP-1"
GRACE_SECS=0   # battery + lid closed + external: suspend immediately (0) or after N secs

log() { echo "lid-policy: $*" >&2; }

lid_state() { cat /proc/acpi/button/lid/LID0/state 2>/dev/null | awk '{print $2}'; }
on_ac() {
  local p
  p=$(upower -e 2>/dev/null | grep -m1 'line_power' || true)
  [[ -n $p ]] && upower -i "$p" 2>/dev/null | awk '/online:/{print $2}' | grep -q yes
}
external_connected() {
  hyprctl monitors -j 2>/dev/null | jq -e "[.[] | select(.name != \"$INTERNAL\")] | length > 0" >/dev/null 2>&1
}

apply() {
  local lid ac ext
  lid=$(lid_state); ac=$(on_ac && echo yes || echo no); ext=$(external_connected && echo yes || echo no)
  log "lid=$lid ac=$ac ext=$ext"

  if [[ $lid == "open" ]]; then
    # lid open -> internal panel back on (policy spec).
    # When docked, sync_monitors will disable it again on the next monitor
    # event; the debounce in hyprland.lua prevents an enable/disable fight.
    hyprctl eval "hl.monitor({output=\"$INTERNAL\", disabled=false})" >/dev/null 2>&1 || true
    return
  fi

  # lid closed
  if [[ $ext == "yes" ]]; then
    # docked: stay awake (logind HandleLidSwitchDocked=ignore), external only.
    # sync_monitors only fires on monitor.added/removed, so closing the lid
    # with an external attached produces no monitor event — disable eDP-1 here.
    log "docked + lid closed: disabling $INTERNAL (external only, stay awake)"
    hyprctl eval "hl.monitor({output=\"$INTERNAL\", disabled=true})" >/dev/null 2>&1 || true
    return
  fi

  if [[ $ac == "yes" ]]; then
    # case 3: lid closed, AC, no external -> keep running, panel off
    log "closing lid on AC: disabling $INTERNAL (screen off, machine stays awake)"
    hyprctl eval "hl.monitor({output=\"$INTERNAL\", disabled=true})" >/dev/null 2>&1 || true
  else
    # case 1: lid closed, battery, no external -> let logind suspend us.
    # nothing to do; logind HandleLidSwitch=suspend takes over.
    log "battery + lid closed: deferring to logind suspend"
  fi
}

# --- event loop ---------------------------------------------------------------
# React to: logind LidSwitch signals, UPower Online/StateChanged, hyprctl socket.
monitor_loop() {
  local lid_prev="" ac_prev=""
  while true; do
    local lid ac ext
    lid=$(lid_state); ac=$(on_ac && echo yes || echo no); ext=$(external_connected && echo yes || echo no)
    if [[ $lid != $lid_prev || $ac != $ac_prev ]]; then
      lid_prev=$lid; ac_prev=$ac
      apply
    fi
    sleep 2
  done
}

# run once at startup (covers "service started with lid already closed")
apply &
monitor_loop