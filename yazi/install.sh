#!/usr/bin/env bash
# Install / update yazi from its official GitHub release into ~/.local/bin.
# No repo, no root. The download is checked against GitHub's sha256 digest.
#   yazi/install.sh            latest release
#   yazi/install.sh v26.9.1    a specific tag
set -euo pipefail

TAG="${1:-latest}"
ASSET="yazi-x86_64-unknown-linux-gnu.zip"
BIN="$HOME/.local/bin"
API="https://api.github.com/repos/sxyazi/yazi/releases/$([[ $TAG == latest ]] && echo latest || echo "tags/$TAG")"

json="$(curl -fsSL "$API")"
read -r tag url digest < <(python3 -c '
import json, sys
r = json.loads(sys.stdin.read())
a = next(a for a in r["assets"] if a["name"] == sys.argv[1])
print(r["tag_name"], a["browser_download_url"], (a.get("digest") or "").removeprefix("sha256:"))
' "$ASSET" <<<"$json")

have="$("$BIN/yazi" --version 2>/dev/null | awk '/Version/{print $2}' || true)"
if [[ -n $have && "v$have" == "$tag" ]]; then echo "yazi $tag already installed"; exit 0; fi
[[ -n $digest ]] || { echo "no sha256 digest published for $tag — refusing" >&2; exit 1; }

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
curl -fsSL -o "$tmp/$ASSET" "$url"
echo "$digest  $tmp/$ASSET" | sha256sum -c --quiet -
unzip -q "$tmp/$ASSET" -d "$tmp"
mkdir -p "$BIN"
install -m 755 "$tmp/${ASSET%.zip}/yazi" "$tmp/${ASSET%.zip}/ya" "$BIN/"
# zsh completions
mkdir -p "$HOME/.local/share/zsh/site-functions"
install -m 644 "$tmp/${ASSET%.zip}/completions/_yazi" "$tmp/${ASSET%.zip}/completions/_ya" \
    "$HOME/.local/share/zsh/site-functions/"
echo "yazi ${have:+$have -> }$tag installed to $BIN"
