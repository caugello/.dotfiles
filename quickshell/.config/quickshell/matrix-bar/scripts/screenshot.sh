#!/usr/bin/env bash
# screenshot.sh area|full — grab to ~/Pictures/Screenshots, copy to the
# clipboard, then a matrix-bar toast with a preview and actions:
#   Copy · Open · Folder · Delete     (click the toast = Open)
# notify-send -A blocks until an action or dismissal; capped at 120s so stale
# toasts don't leave waiting processes behind.
set -u
mode=${1:-area}
dir="$HOME/Pictures/Screenshots"
mkdir -p "$dir"
f="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

if [ "$mode" = full ]; then
    grim "$f" || exit 1
else
    geom=$(slurp) || exit 0          # Esc during selection = cancel, no toast
    grim -g "$geom" "$f" || exit 1
fi
wl-copy --type image/png < "$f"

size=$(identify -format '%wx%h' "$f" 2>/dev/null || true)
action=$(timeout 120 notify-send -a Screenshot -t 12000 \
    -h "string:image-path:$f" \
    -A default=Open -A copy=Copy -A open=Open -A folder=Folder -A delete=Delete \
    "Screenshot copied" "$(basename "$f")${size:+  ·  $size}")

case $action in
    copy)         wl-copy --type image/png < "$f" ;;
    open|default) xdg-open "$f" ;;
    folder)       xdg-open "$dir" ;;
    delete)       rm -f -- "$f" ;;   # the clipboard still holds the image
esac
