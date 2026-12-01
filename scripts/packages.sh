#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# pacman: colour output and multilib (needed for steam)
sudo sed -i 's/^#Color$/Color/' /etc/pacman.conf
sudo sed -i '/^#\[multilib\]$/{s/^#//;n;s/^#//}' /etc/pacman.conf
sudo pacman -Syu --noconfirm

# Bootstrap yay if not present
if ! command -v yay &>/dev/null; then
  sudo pacman -S --noconfirm --needed git base-devel
  rm -rf /tmp/yay-install
  git clone https://aur.archlinux.org/yay.git /tmp/yay-install
  (cd /tmp/yay-install && makepkg -si --noconfirm)
  rm -rf /tmp/yay-install
fi

# Base packages
mapfile -t base < <(grep -v '^#' "$DIR/../packages/base" | grep -v '^$')
sudo pacman -S --noconfirm --needed "${base[@]}"

# AUR packages (interactive, so PKGBUILDs can be reviewed)
mapfile -t aur < <(grep -v '^#' "$DIR/../packages/aur" | grep -v '^$')
yay -S --needed "${aur[@]}"

# Spotify is patched by spicetify, so keep pacman from updating it
if ! grep -q '^IgnorePkg.*spotify' /etc/pacman.conf; then
  sudo sed -i 's/^#\?IgnorePkg *=.*/IgnorePkg    = spotify/' /etc/pacman.conf
fi

# Python CLI tools
uv tool install pwntools || true

# LazyVim
[[ -d ~/.config/nvim ]] && mv ~/.config/nvim ~/.config/nvim.bak
git clone https://github.com/LazyVim/starter ~/.config/nvim
rm -rf ~/.config/nvim/.git
mkdir -p ~/.config/nvim/lua/plugins
cat > ~/.config/nvim/lua/plugins/tokyonight.lua <<'EOF'
return {
  { "folke/tokyonight.nvim", priority = 1000 },
  { "LazyVim/LazyVim", opts = { colorscheme = "tokyonight-night" } },
}
EOF
