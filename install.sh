#!/bin/bash
set -euo pipefail

if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    echo "Run this script as your normal user (not root)." >&2
    exit 1
fi

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/6] Updating pacman & installing base tools..."
sudo pacman -Syu --needed --noconfirm base-devel git

if ! command -v paru >/dev/null 2>&1; then
    echo "[2/6] Installing paru-bin..."
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' EXIT
    git clone https://aur.archlinux.org/paru-bin.git "$tmp_dir/paru-bin"
    (cd "$tmp_dir/paru-bin" && makepkg -si --noconfirm)
else
    echo "[2/6] paru already installed."
fi

if [ -f "$DOTFILES_DIR/packages.txt" ]; then
    echo "[3/6] Installing packages from packages.txt..."
    paru -S --needed --noconfirm - < "$DOTFILES_DIR/packages.txt"
fi

echo "[4/6] Linking dotfiles & fixing script permissions..."
chmod +x "$DOTFILES_DIR/install-links.sh" "$DOTFILES_DIR"/bin/*.sh "$DOTFILES_DIR"/bin/*.py
"$DOTFILES_DIR/install-links.sh"

echo "[5/6] Configuring udev rules, NVIDIA PM & default shell..."
sudo mkdir -p /etc/udev/rules.d /etc/modprobe.d
cat <<'EOF' | sudo tee /etc/udev/rules.d/99-powercap.rules >/dev/null
SUBSYSTEM=="powercap", KERNEL=="intel-rapl*", RUN+="/usr/bin/chmod a+r /sys/%p/energy_uj"
EOF
cat <<'EOF' | sudo tee /etc/udev/rules.d/80-nvidia-pm.rules >/dev/null
ACTION=="bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030000", TEST=="power/control", ATTR{power/control}="auto"
ACTION=="bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030200", TEST=="power/control", ATTR{power/control}="auto"
EOF
echo 'options nvidia "NVreg_DynamicPowerManagement=0x03"' | sudo tee /etc/modprobe.d/nvidia-power.conf >/dev/null
sudo udevadm control --reload-rules || true

if [ "${SHELL:-}" != "/bin/zsh" ] && command -v zsh >/dev/null 2>&1; then
    chsh -s /bin/zsh "$USER" || true
fi

echo "[6/6] Enabling available system & user services..."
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
