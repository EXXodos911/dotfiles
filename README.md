# dotfiles

My Arch + Sway setup. Files mirror `~/.config`, plus `bashrc` and `bash_profile`.

## Fresh install

After archinstall, log in as your user and run:

```bash
git clone https://github.com/EXXodos911/dotfiles
cd dotfiles
./deploy.sh
```

`deploy.sh` installs the packages, copies the configs into `~/.config`, and sets up my configurations for the
login (greetd + tuigreet), network, firewall, services and theme. Reboot when it finishes.

The old Hyprland setup is in the `hyprland-2026-11-29` tag.
