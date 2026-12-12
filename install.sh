#!/bin/bash
# link configs into place. run after clone on a new machine.
set -e
cd "$(dirname "$0")"

link() {
  local src="$1" dst="$2"
  [ -e "$dst" ] && [ ! -L "$dst" ] && mv "$dst" "$dst.pre-install"
  mkdir -p "$(dirname "$dst")"
  ln -sfn "$PWD/$src" "$dst"
  echo "  $dst"
}

echo "hyprland"
link hypr/.config/hypr/hyprland.lua   ~/.config/hypr/hyprland.lua
link hypr/.config/hypr/hyprtoolkit.conf ~/.config/hypr/hyprtoolkit.conf
link hypr/.config/hypr/scripts        ~/.config/hypr/scripts
link hypr/.config/hypr/shaders        ~/.config/hypr/shaders

echo "kitty"
link kitty/.config/kitty ~/.config/kitty

echo "noctalia"
link noctalia/.config/noctalia ~/.config/noctalia

echo "chrome theme"
link chrome-themes/.config/chrome-themes ~/.config/chrome-themes

echo "dunst"
link dunst/.config/dunst ~/.config/dunst

echo "foot"
link foot/.config/foot ~/.config/foot

echo "herdr"
link herdr/.config/herdr/config.toml ~/.config/herdr/config.toml

echo "nvim"
link nvim/.config/nvim ~/.config/nvim

echo "tmux"
link tmux/.tmux.conf ~/.tmux.conf

echo "done. restart services to apply."
