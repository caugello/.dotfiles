#!/usr/bin/env bash
# install-greeter.sh — deploy the matrix greeter system-wide.
#
# Installs:
#   /etc/greetd/config.toml              -> greetd runs matrix-greeter-launch
#   /usr/local/bin/matrix-greeter-launch -> cage + quickshell (matrix-greeter),
#                                           falls back to agetty if it exits badly
# The greeter UI itself is read live from the owner's
#   ~/.config/quickshell/matrix-greeter  (symlink into this repo)
# so UI edits need no reinstall.
#
# Usage: sudo ./install-greeter.sh
set -euo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ $EUID -ne 0 ]]; then
  echo "error: run with sudo" >&2
  exit 1
fi

for bin in greetd cage quickshell; do
  command -v "$bin" >/dev/null || { echo "error: $bin not installed" >&2; exit 1; }
done

# back up the live config once, then install
[[ -f /etc/greetd/config.toml && ! -f /etc/greetd/config.toml.bak.pre-matrix ]] \
  && cp /etc/greetd/config.toml /etc/greetd/config.toml.bak.pre-matrix
install -Dm644 "$REPO/etc/greetd/config.toml" /etc/greetd/config.toml
install -Dm755 "$REPO/usr-local-bin/matrix-greeter-launch" /usr/local/bin/matrix-greeter-launch

echo "greeter installed. it takes effect at the next login screen."
echo "restart now with:  sudo systemctl restart greetd   (ENDS the current session)"
echo "if it ever fails:  Ctrl+Alt+F2 gives a console login"
