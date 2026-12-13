#!/usr/bin/env bash
# File index for matrix-launcher's Files mode.
# Writes $XDG_RUNTIME_DIR/matrix-launcher/files.txt atomically, prints the count.
#   ~                    visible files, .gitignore respected, minus the go module cache
#   ~/.config ~/.dotfiles hidden included (that's where configs live), minus browser junk
#   ~/.local/bin
set -u
dir="${XDG_RUNTIME_DIR:-/tmp}/matrix-launcher"
mkdir -p "$dir"
tmp="$dir/files.$$"
{
    rg --files --follow -g '!**/go/pkg/**' "$HOME"
    rg --files --hidden -g '!.git/' "$HOME/.dotfiles" "$HOME/.local/bin"
    rg --files --hidden --follow -g '!.git/' \
        -g '!google-chrome/' -g '!chromium/' -g '!BraveSoftware/' -g '!Code/' \
        -g '!discord/' -g '!Slack/' -g '!**/Cache*/' -g '!*.log' \
        "$HOME/.config"
} 2>/dev/null | awk '!seen[$0]++' > "$tmp"
mv -f "$tmp" "$dir/files.txt"
wc -l < "$dir/files.txt"
