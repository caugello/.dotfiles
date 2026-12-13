#!/usr/bin/env bash
# bootstrap.sh — wire this repo into $HOME (and optionally /etc).
#
#   ./bootstrap.sh              link configs into $HOME
#   ./bootstrap.sh --dry-run    show what would change, change nothing
#   ./bootstrap.sh --system     also install system bits via sudo (greetd greeter, logind power key,
#                               matrix plymouth boot splash)
#
# Safe by default: correct links are left alone; a real file that is IDENTICAL
# to the repo copy is replaced by a link; anything that DIFFERS is reported and
# skipped (re-run with --force to back it up as <name>.bak-<date> and link).
set -euo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DRY=0 SYSTEM=0 FORCE=0
for a in "$@"; do
  case $a in
    --dry-run) DRY=1 ;;
    --system)  SYSTEM=1 ;;
    --force)   FORCE=1 ;;
    -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

g=$'\e[32m' y=$'\e[33m' r=$'\e[31m' d=$'\e[2m' n=$'\e[0m'
ok()   { printf '%s  ok%s    %s\n' "$g" "$n" "$*"; }
do_()  { printf '%s  link%s  %s\n' "$y" "$n" "$*"; }
skip() { printf '%s  skip%s  %s\n' "$r" "$n" "$*"; }
run()  { if (( DRY )); then printf '%s        $ %s%s\n' "$d" "$*" "$n"; else "$@"; fi; }

# repo path (relative to REPO) -> target in $HOME
LINKS=(
  "hypr/.config/hypr/hyprland.lua                    .config/hypr/hyprland.lua"
  "hypr/.config/hypr/hypridle.conf                   .config/hypr/hypridle.conf"
  "hypr/.config/hypr/hyprtoolkit.conf                .config/hypr/hyprtoolkit.conf"
  "hypr/.config/hypr/scripts                         .config/hypr/scripts"
  "quickshell/.config/quickshell/matrix-bar          .config/quickshell/matrix-bar"
  "quickshell/.config/quickshell/matrix-launcher     .config/quickshell/matrix-launcher"
  "quickshell/.config/quickshell/matrix-agent        .config/quickshell/matrix-agent"
  "quickshell/.config/quickshell/matrix-lock         .config/quickshell/matrix-lock"
  "quickshell/.config/quickshell/matrix-greeter      .config/quickshell/matrix-greeter"
  "kitty/.config/kitty                               .config/kitty"
  "nvim/.config/nvim                                 .config/nvim"
  "herdr/.config/herdr/config.toml                   .config/herdr/config.toml"
  "chrome-themes/.config/chrome-themes               .config/chrome-themes"
  "spicetify/.config/spicetify/Themes/Matrix         .config/spicetify/Themes/Matrix"
  "gtk/.local/share/themes/Matrix                    .local/share/themes/Matrix"
  "gtk/.local/share/icons/Matrix                     .local/share/icons/Matrix"
  "gtk/.config/gtk-3.0                               .config/gtk-3.0"
  "gtk/.config/gtk-4.0                               .config/gtk-4.0"
  "yazi/.config/yazi                                 .config/yazi"
  "yazi/.local/share/applications/yazi.desktop       .local/share/applications/yazi.desktop"
  "nvim/.local/share/applications/nvim.desktop       .local/share/applications/nvim.desktop"
  "tmux/.tmux.conf                                   .tmux.conf"
  "zsh/.config/zshrc                                 .zshrc"
  "bin/.local/bin/tmux-cwd                           .local/bin/tmux-cwd"
)

link() {
  local src="$REPO/$1" dst="$HOME/$2"
  if [[ ! -e $src ]]; then skip "$2  (missing in repo: $1)"; return; fi
  if [[ -L $dst && "$(readlink -f "$dst")" == "$(readlink -f "$src")" ]]; then ok "$2"; return; fi
  if [[ -e $dst || -L $dst ]]; then
    if [[ ! -L $dst && -f $dst && -f $src ]] && cmp -s "$dst" "$src"; then
      do_ "$2  (identical copy -> link)"; run rm -f "$dst"
    elif (( FORCE )); then
      local bak="$dst.bak-$(date +%Y%m%d-%H%M%S)"
      do_ "$2  (differs -> backed up to $(basename "$bak"))"; run mv "$dst" "$bak"
    else
      skip "$2  (exists and differs from repo; --force backs it up and links)"; return
    fi
  else
    do_ "$2"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
}

echo "== links -> \$HOME"
for entry in "${LINKS[@]}"; do
  read -r src dst <<<"$entry"
  link "$src" "$dst"
done

echo "== private settings"
CFG="$HOME/.config/matrix/config.json"
if [[ -f $CFG ]]; then ok ".config/matrix/config.json (yours, untouched)"
else do_ ".config/matrix/config.json (from template — set your weather coordinates)"
  run mkdir -p "$(dirname "$CFG")"
  run cp "$REPO/quickshell/.config/quickshell/matrix-bar/config.example.json" "$CFG"
fi

echo "== desktop settings (gsettings: GTK dialogs read these on Wayland)"
if command -v gsettings >/dev/null; then
  for kv in "gtk-theme Matrix" "icon-theme Matrix" "color-scheme prefer-dark" "accent-color green" \
            "font-name Source Code Pro 10" "document-font-name Source Code Pro 10" \
            "monospace-font-name Source Code Pro 10"; do
    key=${kv%% *}; want=${kv#* }
    have=$(gsettings get org.gnome.desktop.interface "$key" 2>/dev/null | tr -d "'")
    if [[ $have == "$want" ]]; then ok "$key = $want"
    else do_ "$key: $have -> $want"; run gsettings set org.gnome.desktop.interface "$key" "$want"; fi
  done
fi

echo "== default apps"
if command -v xdg-mime >/dev/null; then
  have=$(xdg-mime query default inode/directory 2>/dev/null)
  if [[ $have == yazi.desktop ]]; then ok "folders open in yazi"
  else do_ "folders: ${have:-none} -> yazi.desktop"; run xdg-mime default yazi.desktop inode/directory; fi
  # text / code -> nvim (in kitty, see nvim/.local/share/applications/nvim.desktop)
  text_types=(text/plain text/markdown text/x-markdown application/json application/x-yaml application/yaml application/toml application/xml text/xml text/x-python text/x-python3 application/x-shellscript text/x-shellscript text/x-csrc text/x-chdr text/x-c++src text/x-c++hdr text/x-go text/rust text/x-rust text/x-java text/x-lua text/x-makefile text/x-cmake text/x-tex text/x-log text/x-ini text/x-diff text/x-patch text/csv text/x-qml application/x-desktop application/javascript text/javascript application/typescript text/css)
  wrong=()
  for m in "${text_types[@]}"; do [[ $(xdg-mime query default "$m" 2>/dev/null) == nvim.desktop ]] || wrong+=("$m"); done
  if (( ${#wrong[@]} )); then do_ "text/code -> nvim (${#wrong[@]} types)"; run xdg-mime default nvim.desktop "${wrong[@]}"
  else ok "text/code opens in nvim (${#text_types[@]} types)"; fi
fi

echo "== stale links"
for stale in .config/noctalia .config/systemd/user/lid-policy.service; do
  if [[ -L $HOME/$stale && ! -e $HOME/$stale ]]; then do_ "remove dangling $stale"; run rm -f "$HOME/$stale"; fi
done

echo "== dependencies"
missing=()
for bin in Hyprland quickshell hypridle hyprlock cage greetd kitty nvim tmux \
           brightnessctl wlsunset playerctl nmcli bluetoothctl powerprofilesctl \
           pavucontrol blueman-manager nm-connection-editor rg fzf cliphist wl-copy \
           grim notify-send mpvpaper wofi curl; do
  command -v "$bin" >/dev/null || missing+=("$bin")
done
fonts="$(fc-list : family 2>/dev/null)"   # captured: `fc-list | grep -q` trips pipefail
[[ $fonts == *"Source Code Pro"* ]]  || missing+=("font:Source Code Pro (adobe-source-code-pro-fonts)")
[[ $fonts == *"Noto Sans CJK JP"* ]] || missing+=("font:Noto Sans CJK JP (google-noto-sans-cjk-fonts)")
command -v yazi >/dev/null           || missing+=("yazi (run yazi/install.sh: official release, no root)")
[[ -x $HOME/.local/share/agent/venv/bin/python ]] || missing+=("agentd venv (run quickshell/.config/quickshell/matrix-agent/agentd/install.sh)")
if (( ${#missing[@]} )); then skip "missing: ${missing[*]}"; else ok "all tools and fonts present"; fi

if (( SYSTEM )); then
  echo "== system (sudo)"
  run sudo install -Dm644 "$REPO/system/etc/systemd/logind.conf.d/power-key.conf" \
      /etc/systemd/logind.conf.d/power-key.conf
  run sudo systemctl kill -s HUP systemd-logind
  ok "logind: power key -> session widget, long press -> poweroff"
  run sudo "$REPO/greetd/scripts/install-greeter.sh"
  run sudo "$REPO/system/plymouth/install.sh"
else
  echo "== system: skipped (run with --system to install greetd greeter + logind power key)"
fi

(( DRY )) && echo "(dry run — nothing changed)"
exit 0
