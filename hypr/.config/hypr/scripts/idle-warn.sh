#!/usr/bin/env bash
# hypridle's heads-up before the lock (hypridle.conf, 9:30 listener).
#   idle-warn.sh show   toast "Locking in 30s", remember its id
#   idle-warn.sh hide   on any input (before the lock or after unlocking):
#                       withdraw it, so it doesn't wait in the bell
id_file="${XDG_RUNTIME_DIR:-/tmp}/idle-warn.id"

case "$1" in
show)
    # already locked (SUPER+L, then away): nothing to warn about
    [ "$(qs -c matrix-lock ipc call lock isLocked 2>/dev/null)" = "true" ] && exit 0
    pgrep -x hyprlock >/dev/null && exit 0
    notify-send -p -a matrix-lock -u low -t 25000 \
        "Locking in 30s" "Move the mouse or press a key to stay unlocked" >"$id_file"
    ;;
hide)
    id=$(cat "$id_file" 2>/dev/null) || exit 0
    rm -f "$id_file"
    [[ $id =~ ^[0-9]+$ ]] && gdbus call --session --dest org.freedesktop.Notifications \
        --object-path /org/freedesktop/Notifications \
        --method org.freedesktop.Notifications.CloseNotification "$id" >/dev/null
    ;;
esac
