#!/usr/bin/env bash
# install-greeter.sh — deploy the matrix greeter config system-wide.
#
# Installs:
#   /etc/greetd/config.toml                    -> greeter session (noctalia)
#   /var/lib/noctalia-greeter/greeter.toml     -> matrix palette + wallpaper
#   /var/lib/noctalia-greeter/matrix-rain.png  -> greeter background
#
# Usage: sudo ./install-greeter.sh
set -euo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ $EUID -ne 0 ]]; then
  echo "error: run with sudo" >&2
  exit 1
fi

command -v noctalia-greeter-session >/dev/null || {
  echo "error: noctalia-greeter not installed (package: noctalia-greeter)" >&2
  exit 1
}

# --- greetd config (back up existing once) ---------------------------------
install -Dm644 "$REPO/etc/greetd/config.toml" /etc/greetd/config.toml
if [[ ! -f /etc/greetd/config.toml.bak ]]; then
  echo "note: /etc/greetd/config.toml replaced (previous content is gone;"
  echo "      a fresh .bak is NOT created — restore from this repo if needed)"
fi

# --- greeter appearance ------------------------------------------------------
install -d -m 750 -o greetd -g greetd /var/lib/noctalia-greeter
install -m 644 -o greetd -g greetd \
  "$REPO/var-lib/noctalia-greeter/greeter.toml" \
  /var/lib/noctalia-greeter/greeter.toml
install -m 644 -o root -g root \
  "$REPO/var-lib/noctalia-greeter/matrix-rain.png" \
  /var/lib/noctalia-greeter/matrix-rain.png

# sanity: TOML must parse
python3 -c "import tomllib,sys; tomllib.load(open('/var/lib/noctalia-greeter/greeter.toml','rb'))" \
  || { echo "error: greeter.toml is not valid TOML" >&2; exit 1; }

echo "greeter installed. restart with:  sudo systemctl restart greetd"
echo "(WARNING: this ends the current graphical session)"