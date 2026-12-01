#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# DNS (Quad9) via systemd-resolved
sudo mkdir -p /etc/systemd/resolved.conf.d
sudo tee /etc/systemd/resolved.conf.d/dns.conf >/dev/null <<'EOF'
[Resolve]
DNS=9.9.9.9
FallbackDNS=9.9.9.9 149.112.112.112
EOF
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
sudo systemctl enable --now systemd-resolved

# Patch any systemd-networkd .network files to not override our DNS
for file in /etc/systemd/network/*.network; do
  [[ -f $file ]] || continue
  grep -q '^\[DHCPv4\]' "$file" || continue
  grep -q '^UseDNS=' <(sed -n '/^\[DHCPv4\]/,/^\[/p' "$file") || sudo sed -i '/^\[DHCPv4\]/a UseDNS=no' "$file"
  if grep -q '^\[IPv6AcceptRA\]' "$file"; then
    grep -q '^UseDNS=' <(sed -n '/^\[IPv6AcceptRA\]/,/^\[/p' "$file") || sudo sed -i '/^\[IPv6AcceptRA\]/a UseDNS=no' "$file"
  fi
done

# Firewall
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 53317 comment 'LocalSend'
sudo ufw --force enable
sudo systemctl enable ufw

# Faster shutdown (5s instead of 90s default)
sudo mkdir -p /etc/systemd/system.conf.d
sudo tee /etc/systemd/system.conf.d/10-faster-shutdown.conf >/dev/null <<'EOF'
[Manager]
DefaultTimeoutStopSec=5s
EOF
sudo mkdir -p /etc/systemd/system/user@.service.d
sudo tee /etc/systemd/system/user@.service.d/faster-shutdown.conf >/dev/null <<'EOF'
[Manager]
DefaultTimeoutStopSec=5s
EOF

# Cap the journal size
sudo mkdir -p /etc/systemd/journald.conf.d
sudo tee /etc/systemd/journald.conf.d/size.conf >/dev/null <<'EOF'
[Journal]
SystemMaxUse=300M
EOF

# Sysctl tweaks
echo 'fs.inotify.max_user_watches=524288' | sudo tee /etc/sysctl.d/90-file-watchers.conf >/dev/null
echo 'net.ipv4.tcp_mtu_probing=1' | sudo tee /etc/sysctl.d/99-sysctl.conf >/dev/null
sudo tee /etc/sysctl.d/90-security.conf >/dev/null <<'EOF'
kernel.dmesg_restrict = 1
kernel.kptr_restrict = 2
kernel.yama.ptrace_scope = 1
fs.protected_fifos = 2
fs.protected_regular = 2
EOF
sudo sysctl --system >/dev/null

# Groups
sudo usermod -aG input,docker,libvirt "$USER"

# More sudo tries
echo 'Defaults passwd_tries=5' | sudo tee /etc/sudoers.d/passwd-tries >/dev/null
sudo chmod 440 /etc/sudoers.d/passwd-tries
sudo sed -i 's/^# *deny = .*/deny = 5/' /etc/security/faillock.conf
sudo sed -i 's|^\(auth\s\+required\s\+pam_faillock.so\)\s\+preauth.*$|\1 preauth silent deny=5 unlock_time=120|' /etc/pam.d/system-auth
sudo sed -i 's|^\(auth\s\+\[default=die\]\s\+pam_faillock.so\)\s\+authfail.*$|\1 authfail deny=5 unlock_time=120|' /etc/pam.d/system-auth

# Login: greetd + tuigreet, starting Sway through uwsm
sudo mkdir -p /usr/local/share/wayland-sessions
sudo tee /usr/local/share/wayland-sessions/sway-uwsm.desktop >/dev/null <<'EOF'
[Desktop Entry]
Name=Sway (uwsm-managed)
Comment=An i3-compatible Wayland compositor
Exec=uwsm start -e -D sway -- sway.desktop
TryExec=uwsm
DesktopNames=sway
Type=Application
EOF
sudo tee /etc/greetd/config.toml >/dev/null <<'EOF'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --asterisks --remember --remember-session --sessions /usr/local/share/wayland-sessions:/usr/share/wayland-sessions --cmd 'uwsm start -e -D sway -- sway.desktop'"
user = "greeter"
EOF
# Keep boot messages from drawing over tuigreet
sudo mkdir -p /etc/systemd/system/greetd.service.d
sudo tee /etc/systemd/system/greetd.service.d/override.conf >/dev/null <<'EOF'
[Service]
Type=idle
StandardInput=tty
StandardOutput=tty
StandardError=journal
TTYReset=yes
TTYVHangup=yes
TTYVTDisallocate=yes
EOF
# Unlock GNOME Keyring at login
if ! grep -q pam_gnome_keyring /etc/pam.d/greetd; then
  sudo tee -a /etc/pam.d/greetd >/dev/null <<'EOF'
auth       optional     pam_gnome_keyring.so
password   optional     pam_gnome_keyring.so use_authtok
session    optional     pam_gnome_keyring.so auto_start
EOF
fi
sudo systemctl enable greetd.service

# Containers and VMs
sudo systemctl enable docker.service
# libvirt uses iptables so its NAT rules coexist with ufw and docker
sudo sed -i 's/^#\?firewall_backend = .*/firewall_backend = "iptables"/' /etc/libvirt/network.conf
sudo systemctl enable --now libvirtd.service
sudo virsh -c qemu:///system net-autostart default || true

# Tailscale (run `sudo tailscale up` after reboot to log in)
sudo systemctl enable tailscaled.service

# Power profile
sudo systemctl enable --now power-profiles-daemon.service
powerprofilesctl set performance || true

# Maintenance timers
sudo systemctl enable linux-modules-cleanup.service
sudo systemctl enable paccache.timer
sudo systemctl enable fstrim.timer
sudo systemctl enable arch-audit.timer
sudo systemctl enable fwupd-refresh.timer

# Screenshot and recording directories (used by the Sway scripts)
mkdir -p ~/Pictures/Screenshots ~/Videos/Recordings

# Yaru lacks these Nautilus arrows; borrow Adwaita's
sudo ln -snf /usr/share/icons/Adwaita/symbolic/actions/go-previous-symbolic.svg /usr/share/icons/Yaru/scalable/actions/go-previous-symbolic.svg
sudo ln -snf /usr/share/icons/Adwaita/symbolic/actions/go-next-symbolic.svg /usr/share/icons/Yaru/scalable/actions/go-next-symbolic.svg
sudo gtk-update-icon-cache /usr/share/icons/Yaru

# GTK theme, icons and Nautilus view
gsettings set org.gnome.desktop.interface gtk-theme "Adwaita-dark"
gsettings set org.gnome.desktop.interface color-scheme "prefer-dark"
gsettings set org.gnome.desktop.interface icon-theme "Yaru-blue"
gsettings set org.gnome.nautilus.preferences default-folder-viewer "list-view"

# Default apps come from mimeapps.list in the dotfiles repo

sudo systemctl daemon-reload
