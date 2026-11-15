#!/bin/bash
set -euo pipefail

if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    echo "Run this script as your normal user (not root)." >&2
    exit 1
fi

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/5] Updating pacman & installing base tools..."
sudo pacman -Syu --needed --noconfirm base-devel git

if ! command -v paru >/dev/null 2>&1; then
    echo "[2/5] Installing paru-bin..."
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' EXIT
    git clone https://aur.archlinux.org/paru-bin.git "$tmp_dir/paru-bin"
    (cd "$tmp_dir/paru-bin" && makepkg -si --noconfirm)
else
    echo "[2/5] paru already installed."
fi

if [ -f "$DOTFILES_DIR/packages.txt" ]; then
    echo "[3/5] Installing packages from packages.txt..."
    paru -S --needed --noconfirm - < "$DOTFILES_DIR/packages.txt"
fi

echo "[4/5] Linking dotfiles & fixing script permissions..."
chmod +x "$DOTFILES_DIR/install-links.sh" "$DOTFILES_DIR"/bin/*.sh "$DOTFILES_DIR"/bin/*.py
"$DOTFILES_DIR/install-links.sh"

echo "[5/5] Enabling available system & user services..."
sys_services=(
    NetworkManager.service
    bluetooth.service
    power-profiles-daemon.service
    tccd.service
    tccd-sleep.service
    nvidia-suspend.service
    nvidia-hibernate.service
    nvidia-resume.service
    fstrim.timer
)

for svc in "${sys_services[@]}"; do
    if systemctl list-unit-files "$svc" >/dev/null 2>&1; then
        sudo systemctl enable "$svc" >/dev/null 2>&1 || true
    fi
done

user_services=(
    pipewire.socket
    pipewire-pulse.socket
    wireplumber.service
    hyprpolkitagent.service
    xdg-user-dirs.service
    systemd-tmpfiles-clean.timer
)

for svc in "${user_services[@]}"; do
    if systemctl --user list-unit-files "$svc" >/dev/null 2>&1; then
        systemctl --user enable "$svc" >/dev/null 2>&1 || true
    fi
done

echo "Done. Reboot or start Hyprland to apply everything."
