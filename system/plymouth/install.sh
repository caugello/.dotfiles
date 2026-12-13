#!/usr/bin/env bash
# install.sh — install the matrix Plymouth theme and rebuild the initramfs.
#   sudo system/plymouth/install.sh
# Rollback:  sudo plymouth-set-default-theme -R bgrt
# Only the running kernel's initramfs is rebuilt, so older GRUB entries keep
# their previous splash as a fallback.
set -euo pipefail
REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC="$REPO/system/usr/share/plymouth/themes/matrix"
DST=/usr/share/plymouth/themes/matrix

[[ $EUID -eq 0 ]] || { echo "error: run with sudo" >&2; exit 1; }
[[ -f /usr/lib64/plymouth/script.so ]] || dnf install -y plymouth-plugin-script

install -d "$DST"
install -m644 "$SRC"/*.png "$SRC"/matrix.plymouth "$SRC"/matrix.script "$DST"/
echo "theme files -> $DST"
echo "previous theme: $(plymouth-set-default-theme)"
plymouth-set-default-theme -R matrix      # -R: rebuild initramfs (dracut) for the running kernel
echo "default theme: $(plymouth-set-default-theme)  — shows on next boot / shutdown"
