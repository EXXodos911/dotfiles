#!/bin/bash
# Post-archinstall setup for my Arch + Sway machine.
# Run as the normal user (not root) from the repo: ./deploy.sh
# Made for archinstall's "minimal" profile. archinstall handles disks, bootloader/UKI,
# kernel, locale, keymap, timezone, hostname and the user. Pick "Copy ISO network
# configuration" so the machine is online for the first run; this script then sets up
# networkd, iwd, DNS, zram, PipeWire and everything else itself.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

BASE=(
  # Needed by this script (base-devel for building AUR packages)
  base-devel
  git
  rsync
  xdg-user-dirs

  # Sway desktop
  sway
  swayidle
  swaylock
  swaybg
  uwsm
  greetd
  greetd-tuigreet
  xorg-xwayland
  xdg-desktop-portal-wlr
  xdg-desktop-portal-gtk
  mate-polkit
  mako
  libnotify
  fuzzel
  cliphist
  wl-clipboard
  wtype
  grim
  slurp
  satty
  hyprpicker
  gpu-screen-recorder
  qt5-wayland
  qt6-wayland
  kvantum-qt5
  gnome-themes-extra
  gnome-keyring
  seahorse
  libsecret
  python-gobject
  libappindicator

  # Audio, Bluetooth, network
  pipewire
  pipewire-alsa
  pipewire-jack
  pipewire-pulse
  gst-plugin-pipewire
  libpulse
  wireplumber
  wiremix
  alsa-utils
  bluez
  bluez-utils
  bluetui
  iwd
  impala
  wireless-regdb
  nss-mdns
  ufw
  bolt
  power-profiles-daemon
  zram-generator
  kernel-modules-hook
  fwupd
  arch-audit
  pacman-contrib
  reflector

  # Fonts
  fontconfig
  noto-fonts
  noto-fonts-cjk
  noto-fonts-emoji
  ttf-liberation
  ttf-jetbrains-mono-nerd

  # Apps
  ghostty
  nautilus
  ffmpegthumbnailer
  gvfs-mtp
  gvfs-nfs
  gvfs-smb
  gnome-calculator
  gnome-text-editor
  libqalculate
  imv
  mpv
  obs-studio
  audacity
  foliate
  obsidian
  libreoffice-fresh
  qbittorrent
  remmina
  freerdp
  pika-backup
  veracrypt
  torbrowser-launcher
  steam
  vulkan-tools

  # CLI
  bash-completion
  bat
  btop
  curl
  dust
  eza
  fastfetch
  fd
  fzf
  gum
  inxi
  jq
  less
  man-db
  man-pages
  nano
  neovim
  ripgrep
  starship
  tldr
  tmux
  tree
  unzip
  unrar
  zip
  7zip
  wget
  yt-dlp
  monolith
  xmlstarlet
  zoxide
  exfatprogs
  expac
  dmidecode
  imagemagick
  time
  whois
  bind
  inetutils
  net-tools
  openbsd-netcat
  nfs-utils
  rpcbind
  dos2unix
  github-cli

  # Development
  clang
  llvm
  cmake
  ninja
  ccache
  autoconf-archive
  rust
  go
  bun
  npm
  pnpm
  php
  ruby
  rubygems
  uv
  tcc
  nasm
  fasm
  mingw-w64-gcc
  raylib
  libyaml
  qt6-tools
  qt6-positioning
  tree-sitter-cli
  cloc
  hyperfine
  tinyxxd

  # Containers and VMs
  docker
  libvirt
  qemu-desktop
  virt-manager
  dnsmasq

  # Security
  nmap
  wireshark-qt
  metasploit
  sqlmap
  nikto
  hydra
  sslscan
  binwalk
  sleuthkit
  checksec

  # AMD CPU/GPU
  vulkan-radeon
  mesa
  amd-ucode
)

AUR=(
  brave-bin
  mullvad-browser-bin
  ladybird-bin
  visual-studio-code-bin
  vesktop-bin
  spotify
  spicetify-cli
  localsend-bin
  marktext-bin
  zoom
  lunar-client
  t3code-nightly-bin
  yaru-icon-theme
)

echo "==> pacman"
# Colour output, multilib (for Steam)
sudo sed -i 's/^#Color$/Color/' /etc/pacman.conf
sudo sed -i '/^#\[multilib\]$/{s/^#//;n;s/^#//}' /etc/pacman.conf
# Spotify is patched by spicetify, so keep pacman from updating it
if ! grep -q '^IgnorePkg.*spotify' /etc/pacman.conf; then
  sudo sed -i 's/^#\?IgnorePkg *=.*/IgnorePkg    = spotify/' /etc/pacman.conf
fi

echo "==> Packages"
sudo pacman -Syu --noconfirm --needed "${BASE[@]}"

if ! command -v yay &>/dev/null; then
  rm -rf /tmp/yay-install
  git clone https://aur.archlinux.org/yay.git /tmp/yay-install
  (cd /tmp/yay-install && makepkg -si --noconfirm)
  rm -rf /tmp/yay-install
fi
# Interactive, so PKGBUILDs can be reviewed
yay -S --needed "${AUR[@]}"

echo "==> Dotfiles"
mkdir -p ~/.config
if [[ -n "$(ls -A ~/.config)" ]]; then
  BACKUP="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
  cp -r ~/.config "$BACKUP"
  echo "Existing ~/.config backed up to $BACKUP"
fi
rsync -a --exclude='.git*' --exclude='/README*' --exclude='/deploy.sh' \
  --exclude='/bashrc' --exclude='/bash_profile' "$DIR"/ ~/.config/
cp "$DIR/bashrc" ~/.bashrc
cp "$DIR/bash_profile" ~/.bash_profile
find ~/.config -name '*.sh' -exec chmod +x {} +
# Bookmarks hold absolute paths
sed -i "s|/home/exxo|$HOME|g" ~/.config/gtk-3.0/bookmarks
xdg-user-dirs-update

# Nautilus "New Document" template
mkdir -p ~/Templates
touch ~/Templates/"New Text File.txt"

echo "==> Network"
# DNS (Quad9) via systemd-resolved
sudo mkdir -p /etc/systemd/resolved.conf.d
sudo tee /etc/systemd/resolved.conf.d/dns.conf >/dev/null <<'EOT'
[Resolve]
DNS=9.9.9.9
FallbackDNS=9.9.9.9 149.112.112.112
EOT
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
sudo systemctl enable --now systemd-resolved
# systemd-networkd for wired, Wi-Fi and mobile links (Ethernet preferred, then Wi-Fi).
# Same as the Arch ISO's files, but DHCP/RA DNS is ignored so Quad9 is always used.
sudo mkdir -p /etc/systemd/network
sudo tee /etc/systemd/network/20-ethernet.network >/dev/null <<'EOT'
[Match]
Type=ether
# Exclude virtual Ethernet interfaces
Kind=!*

[Link]
RequiredForOnline=routable

[Network]
DHCP=yes
MulticastDNS=yes

[DHCPv4]
UseDNS=no
RouteMetric=100

[IPv6AcceptRA]
UseDNS=no
RouteMetric=100
EOT
sudo tee /etc/systemd/network/20-wlan.network >/dev/null <<'EOT'
[Match]
Type=wlan

[Link]
RequiredForOnline=routable

[Network]
DHCP=yes
MulticastDNS=yes

[DHCPv4]
UseDNS=no
RouteMetric=600

[IPv6AcceptRA]
UseDNS=no
RouteMetric=600
EOT
sudo tee /etc/systemd/network/20-wwan.network >/dev/null <<'EOT'
[Match]
Type=wwan

[Link]
RequiredForOnline=routable

[Network]
DHCP=yes

[DHCPv4]
UseDNS=no
RouteMetric=700

[IPv6AcceptRA]
UseDNS=no
RouteMetric=700
EOT
sudo systemctl enable systemd-networkd.service
# networkd and NetworkManager must not both manage links
if systemctl is-enabled -q NetworkManager.service 2>/dev/null; then
  sudo systemctl disable NetworkManager.service
fi

# Recover from MTU black holes (VPNs, PPPoE)
echo 'net.ipv4.tcp_mtu_probing=1' | sudo tee /etc/sysctl.d/99-sysctl.conf >/dev/null
sudo sysctl --system >/dev/null

# iwd for Wi-Fi; don't hold boot waiting for every link
sudo systemctl enable iwd.service
sudo systemctl disable systemd-networkd-wait-online.service
sudo systemctl mask systemd-networkd-wait-online.service
# Time sync
sudo systemctl enable systemd-timesyncd.service
# Wireless regulatory domain
sudo sed -i 's/^#\?WIRELESS_REGDOM="\?IL"\?$/WIRELESS_REGDOM="IL"/' /etc/conf.d/wireless-regdom

# Firewall
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 53317 comment 'LocalSend'
sudo ufw --force enable
sudo systemctl enable ufw

echo "==> System"
# Faster shutdown (5s instead of 90s), for system and user services
sudo mkdir -p /etc/systemd/system.conf.d /etc/systemd/user.conf.d
printf '[Manager]\nDefaultTimeoutStopSec=5s\n' | sudo tee /etc/systemd/system.conf.d/10-faster-shutdown.conf >/dev/null
printf '[Manager]\nDefaultTimeoutStopSec=5s\n' | sudo tee /etc/systemd/user.conf.d/10-faster-shutdown.conf >/dev/null

# 5 password tries for sudo, 5 failures before a 2-minute lockout
echo 'Defaults passwd_tries=5' | sudo tee /etc/sudoers.d/passwd-tries >/dev/null
sudo chmod 440 /etc/sudoers.d/passwd-tries
sudo sed -i 's/^# *deny = .*/deny = 5/' /etc/security/faillock.conf
sudo sed -i 's|^\(auth\s\+required\s\+pam_faillock.so\)\s\+preauth.*$|\1 preauth silent deny=5 unlock_time=120|' /etc/pam.d/system-auth
sudo sed -i 's|^\(auth\s\+\[default=die\]\s\+pam_faillock.so\)\s\+authfail.*$|\1 authfail deny=5 unlock_time=120|' /etc/pam.d/system-auth

# Disable USB autosuspend to prevent peripheral disconnections
echo 'options usbcore autosuspend=-1' | sudo tee /etc/modprobe.d/disable-usb-autosuspend.conf >/dev/null

# Swap on zram (compressed RAM)
printf '[zram0]\ncompression-algorithm = zstd\n' | sudo tee /etc/systemd/zram-generator.conf >/dev/null

# PipeWire audio for every user session
sudo systemctl --global enable pipewire.socket pipewire-pulse.socket wireplumber.service

sudo systemctl enable bluetooth.service
sudo systemctl enable power-profiles-daemon.service

# Maintenance
sudo systemctl enable linux-modules-cleanup.service
sudo systemctl enable paccache.timer
sudo systemctl enable fstrim.timer

echo "==> Login"
# greetd + tuigreet, starting Sway through uwsm
sudo mkdir -p /usr/local/share/wayland-sessions
sudo tee /usr/local/share/wayland-sessions/sway-uwsm.desktop >/dev/null <<'EOT'
[Desktop Entry]
Name=Sway (uwsm-managed)
Comment=An i3-compatible Wayland compositor
Exec=uwsm start -e -D sway -- sway.desktop
TryExec=uwsm
DesktopNames=sway
Type=Application
EOT
sudo tee /etc/greetd/config.toml >/dev/null <<'EOT'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --asterisks --remember --remember-session --sessions /usr/local/share/wayland-sessions:/usr/share/wayland-sessions --cmd 'uwsm start -e -D sway -- sway.desktop'"
user = "greeter"
EOT
# Keep boot messages from drawing over tuigreet
sudo mkdir -p /etc/systemd/system/greetd.service.d
sudo tee /etc/systemd/system/greetd.service.d/override.conf >/dev/null <<'EOT'
[Service]
Type=idle
StandardInput=tty
StandardOutput=tty
StandardError=journal
TTYReset=yes
TTYVHangup=yes
TTYVTDisallocate=yes
EOT
# Unlock GNOME Keyring at login
if ! grep -q pam_gnome_keyring /etc/pam.d/greetd; then
  sudo tee -a /etc/pam.d/greetd >/dev/null <<'EOT'
auth       optional     pam_gnome_keyring.so
password   optional     pam_gnome_keyring.so use_authtok
session    optional     pam_gnome_keyring.so auto_start
EOT
fi
sudo systemctl enable greetd.service

echo "==> Containers and VMs"
sudo usermod -aG docker,libvirt "$USER"
sudo systemctl enable docker.service
# libvirt uses iptables so its NAT rules coexist with ufw and docker
sudo sed -i 's/^#\?firewall_backend = .*/firewall_backend = "iptables"/' /etc/libvirt/network.conf
sudo systemctl enable --now libvirtd.service
sudo virsh -c qemu:///system net-autostart default || true

echo "==> Theme"
# Yaru's Nautilus back/forward arrows are thin and faint; use Adwaita's bolder ones
sudo ln -snf /usr/share/icons/Adwaita/symbolic/actions/go-previous-symbolic.svg /usr/share/icons/Yaru/scalable/actions/go-previous-symbolic.svg
sudo ln -snf /usr/share/icons/Adwaita/symbolic/actions/go-next-symbolic.svg /usr/share/icons/Yaru/scalable/actions/go-next-symbolic.svg
sudo gtk-update-icon-cache /usr/share/icons/Yaru
# Re-apply after every Yaru update, which restores the thin arrows
sudo mkdir -p /etc/pacman.d/hooks
sudo tee /etc/pacman.d/hooks/yaru-arrows.hook >/dev/null <<'EOT'
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = yaru-icon-theme

[Action]
Description = Using Adwaita's Nautilus arrows in Yaru...
When = PostTransaction
Exec = /bin/sh -c 'cd /usr/share/icons && ln -snf /usr/share/icons/Adwaita/symbolic/actions/go-previous-symbolic.svg Yaru/scalable/actions/go-previous-symbolic.svg && ln -snf /usr/share/icons/Adwaita/symbolic/actions/go-next-symbolic.svg Yaru/scalable/actions/go-next-symbolic.svg && gtk-update-icon-cache -q Yaru'
EOT
gsettings set org.gnome.desktop.interface gtk-theme "Adwaita-dark"
gsettings set org.gnome.desktop.interface color-scheme "prefer-dark"
gsettings set org.gnome.desktop.interface icon-theme "Yaru-blue"
gsettings set org.gnome.nautilus.preferences default-folder-viewer "list-view"

sudo systemctl daemon-reload
echo "Done. Please reboot."
