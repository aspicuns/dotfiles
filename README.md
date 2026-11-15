# dotfiles

Arch Linux + Hyprland desktop configuration for **Monster Abra A7 V13.3** (Intel i7-11800H + NVIDIA RTX 3050 Ti).

## Stack

- **WM:** Hyprland (`config/hypr/hyprland.lua`) + `hyprlock` / `hypridle` / `hyprsunset`
- **Bar & Popups:** Quickshell (`config/quickshell/shell.qml`) — workspaces, power profiles, clock/calendar, Wi-Fi, Bluetooth (with Discoverable toggle), Audio output selector + volume slider, OSD
- **Notifications:** Mako (`config/mako/config`)
- **Launcher & Menus:** Rofi (`config/rofi/`) + helper scripts in `bin/`
- **Terminal & Shell:** Alacritty, Zsh + Starship, Fastfetch
- **Audio & Extras:** EasyEffects, Cava, WayVibes, Zathura

## Structure

- `config/` — Symlinked to `~/.config/*`
- `bin/` — Helper scripts (power profiles, clipboard, OCR, screen record, wallpaper, workspace tools)
- `bash/`, `zsh/` — Shell configs symlinked to `~/.bashrc` and `~/.zshrc`
- `docs/` — Notes (`PLYMOUTH.md`, `ZAPZAP.md`)
- `packages.txt` — Explicitly installed packages (`pacman -Qqe`)
- `install-links.sh` — Creates symlinks in `$HOME` and `$HOME/.config`

## Setup

Full setup (installs `paru`, packages from `packages.txt`, symlinks, and enables services):

```bash
git clone <repo-url> ~/dotfiles
cd ~/dotfiles
./install.sh
```

Or link configs only:

```bash
./install-links.sh
```

## Keybindings (`Super` = `mainMod`)

| Binding | Action |
| --- | --- |
| `Super + Q` / `E` / `R` | Terminal / File manager / Rofi |
| `Super + C` / `Space` / `J` | Close / Float toggle / Split toggle |
| `Super + P` | Cycle power profile (`eco` / `performance`) |
| `Super + V` | Clipboard history (`cliphist-rofi.sh`) |
| `Super + W` | Wallpaper picker |
| `Super + G` | Night light (`hyprsunset`) |
| `Super + Shift + C` | Caffeine toggle |
| `Super + Shift + T` / `R` | OCR / Screen record |
| `Super + D` / `Alt + C` | Dictionary / Calculator |
| `Super + L` / `F4` | Lock screen / Power menu |
| `Fn + F1` / `Super + F9` | Touchpad toggle |
