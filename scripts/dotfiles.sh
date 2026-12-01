#!/bin/bash
set -euo pipefail

DOTFILES="$HOME/.local/share/dotfiles"

rm -rf "$DOTFILES"
git clone https://github.com/EXXodos911/dotfiles "$DOTFILES"
rm -rf "$DOTFILES/.git"

mkdir -p ~/.config

# Backup existing config before overwriting
if [[ -n "$(ls -A ~/.config)" ]]; then
  BACKUP="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
  cp -r ~/.config "$BACKUP"
  echo "Existing ~/.config backed up to $BACKUP"
fi

# Deploy into ~/.config without clobbering unrelated config.
# bashrc and bash_profile live at the repo root and go to $HOME.
rsync -a --exclude='.git*' --exclude='README*' \
  --exclude='/bashrc' --exclude='/bash_profile' "$DOTFILES"/ ~/.config/
cp "$DOTFILES/bashrc" ~/.bashrc
cp "$DOTFILES/bash_profile" ~/.bash_profile

# Make sure scripts are executable
find ~/.config -name "*.sh" -exec chmod +x {} +

# Nautilus "New Document" templates
mkdir -p ~/Templates
touch ~/Templates/"New Text File.txt"
cat > ~/Templates/"Web Link.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Link
Name=Web Link
URL=https://example.com
EOF
