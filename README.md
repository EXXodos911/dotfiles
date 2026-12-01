# Installer

Post-archinstall setup for my Arch + Sway machine. Run as the normal user (not root) after the first boot:

```bash
git clone https://github.com/EXXodos911/installer
./installer/install.sh
```

- `scripts/packages.sh`: pacman tweaks (Color, multilib, IgnorePkg), yay, repo and AUR packages, pwntools, LazyVim
- `scripts/dotfiles.sh`: deploys [dotfiles](https://github.com/EXXodos911/dotfiles) into `~/.config`, bash files, Nautilus templates
- `scripts/system.sh`: DNS, firewall, sysctl, sudo/faillock, greetd + tuigreet, keyring unlock, docker, libvirt, tailscale, timers, GTK theme
- `scripts/hardware.sh`: AMD drivers, Bluetooth, iwd, USB autosuspend, Wi-Fi region

archinstall is expected to handle disks, bootloader/UKI, locale, keymap, zram, PipeWire, Bluetooth and the iwd/networkd network config.
After reboot, run `sudo tailscale up` to log in to Tailscale.
