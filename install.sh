#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles_backup_$(date +%Y%m%d_%H%M%S)"
INSTALL_PKGS=false

for arg in "$@"; do
    case "$arg" in
        --packages) INSTALL_PKGS=true ;;
        -h|--help)
            echo "Usage: $0 [--packages]"
            echo "  --packages   Install official + AUR packages (requires paru or yay)"
            exit 0
            ;;
    esac
done

if $INSTALL_PKGS; then
    echo "==> Installing official packages..."
    sudo pacman -S --needed --noconfirm - < "$REPO_DIR/packages-repo.txt"

    if command -v paru >/dev/null 2>&1; then
        echo "==> Installing AUR packages with paru..."
        paru -S --needed --noconfirm - < "$REPO_DIR/packages-aur.txt"
    elif command -v yay >/dev/null 2>&1; then
        echo "==> Installing AUR packages with yay..."
        yay -S --needed --noconfirm - < "$REPO_DIR/packages-aur.txt"
    else
        echo "Warning: neither paru nor yay found. Install AUR packages manually from packages-aur.txt."
    fi
fi

backup_if_exists() {
    local target="$1"
    if [[ -e "$target" && ! -L "$target" ]]; then
        mkdir -p "$BACKUP_DIR"
        echo "  Backing up $target -> $BACKUP_DIR/"
        cp -a "$target" "$BACKUP_DIR/"
    fi
}

echo "==> Installing ~/.config files..."
mkdir -p "$HOME/.config/quickshell" "$HOME/.local/bin" "$HOME/.local/share/waywallen-bin"

for dir in hypr caelestia kitty rofi waywallen; do
    backup_if_exists "$HOME/.config/$dir"
    mkdir -p "$HOME/.config/$dir"
    rsync -a "$REPO_DIR/config/$dir/" "$HOME/.config/$dir/"
done

backup_if_exists "$HOME/.config/quickshell/overview"
mkdir -p "$HOME/.config/quickshell/overview"
rsync -a "$REPO_DIR/config/quickshell/overview/" "$HOME/.config/quickshell/overview/"

echo "==> Installing ~/.local helpers..."
install -Dm755 "$REPO_DIR/local/bin/waywallen" "$HOME/.local/bin/waywallen"
install -Dm755 "$REPO_DIR/local/share/waywallen-bin/hyprctl" "$HOME/.local/share/waywallen-bin/hyprctl"

# Adapt hardcoded home path if installing on a different username
if [[ "$HOME" != "/home/guillem" ]]; then
    sed -i "s|/home/guillem|$HOME|g" \
        "$HOME/.config/caelestia/shell.json" \
        "$HOME/.config/hypr/scripts/apply_caelestia_patches.py"
fi

chmod +x "$HOME/.config/hypr/scripts/"*.sh "$HOME/.config/hypr/scripts/"*.py 2>/dev/null || true

echo "==> Installing pacman hook & applying Caelestia QML patches..."
TMP_HOOK="$(mktemp)"
sed "s|/home/guillem|$HOME|g" "$REPO_DIR/system/etc/pacman.d/hooks/caelestia-custom-patches.hook" > "$TMP_HOOK"
sudo install -Dm644 "$TMP_HOOK" /etc/pacman.d/hooks/caelestia-custom-patches.hook
rm -f "$TMP_HOOK"

if [[ -d /etc/xdg/quickshell/caelestia ]]; then
    sudo /usr/bin/python3 "$HOME/.config/hypr/scripts/apply_caelestia_patches.py"
fi

echo "==> Done! Reload Hyprland (hyprctl reload) or restart your session."
