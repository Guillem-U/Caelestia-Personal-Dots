#!/usr/bin/env bash
# /* ---- 💫 Theme Switcher for Hyprland / Caelestia 💫 ---- */ ##
# Switches system-wide Dark and Light themes across GTK, Qt, Dolphin, Electron, and Zen Browser

notif="$HOME/.config/swaync/images/bell.png"
swaync_style="$HOME/.config/swaync/style.css"
wallust_config="$HOME/.config/wallust/wallust.toml"
wallust_rofi="$HOME/.config/wallust/templates/colors-rofi.rasi"

# Determine current theme mode
if [ "$1" = "--light" ]; then
    next_mode="Light"
elif [ "$1" = "--dark" ]; then
    next_mode="Dark"
else
    current_mode=$(cat "$HOME/.cache/.theme_mode" 2>/dev/null || echo "Dark")
    if [ "$current_mode" = "Dark" ] || [ "$current_mode" = "dark" ]; then
        next_mode="Light"
    else
        next_mode="Dark"
    fi
fi

# 1. Switch Caelestia shell scheme
if command -v caelestia >/dev/null 2>&1; then
    if [ "$next_mode" = "Dark" ]; then
        caelestia scheme set -m dark >/dev/null 2>&1 || true
    else
        caelestia scheme set -m light >/dev/null 2>&1 || true
    fi
fi

# 2. GTK Themes, Color Scheme, and Icons (xdg-desktop-portal, Electron, Antigravity, Zen browser)
if [ "$next_mode" = "Dark" ]; then
    color_scheme="prefer-dark"
    gtk_theme="Breeze-Dark"
    icon_theme="Papirus-Dark"
    kde_color="BreezeDark"
    kvantum_theme="KvLibadwaitaDark"
    qt5ct_color="$HOME/.config/qt5ct/colors/Catppuccin-Mocha.conf"
    qt6ct_color="$HOME/.config/qt6ct/colors/Catppuccin-Mocha.conf"
    prefer_dark_bool="true"
else
    color_scheme="prefer-light"
    gtk_theme="Breeze"
    icon_theme="Papirus-Light"
    kde_color="BreezeLight"
    kvantum_theme="KvLibadwaita"
    qt5ct_color="$HOME/.config/qt5ct/colors/Catppuccin-Latte.conf"
    qt6ct_color="$HOME/.config/qt6ct/colors/Catppuccin-Latte.conf"
    prefer_dark_bool="false"
fi

# Gsettings (immediate broadcast to xdg-desktop-portal)
gsettings set org.gnome.desktop.interface color-scheme "$color_scheme"
gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme"
gsettings set org.gnome.desktop.interface icon-theme "$icon_theme"

# Update GTK 3 & 4 configuration files
for ini in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
    if [ -f "$ini" ]; then
        sed -i "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$prefer_dark_bool/" "$ini"
        sed -i "s/^gtk-theme-name=.*/gtk-theme-name=$gtk_theme/" "$ini"
        sed -i "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$icon_theme/" "$ini"
    fi
done

# 3. Qt / KDE / Dolphin
if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --file kdeglobals --group General --key ColorScheme "$kde_color" 2>/dev/null || true
    kwriteconfig6 --file kdeglobals --group Icons --key Theme "$icon_theme" 2>/dev/null || true
fi

[ -f "$HOME/.config/qt5ct/qt5ct.conf" ] && sed -i "s|^color_scheme_path=.*$|color_scheme_path=$qt5ct_color|" "$HOME/.config/qt5ct/qt5ct.conf"
[ -f "$HOME/.config/qt6ct/qt6ct.conf" ] && sed -i "s|^color_scheme_path=.*$|color_scheme_path=$qt6ct_color|" "$HOME/.config/qt6ct/qt6ct.conf"

if [ -f "$HOME/.config/Kvantum/kvantum.kvconfig" ]; then
    sed -i "s|^theme=.*|theme=$kvantum_theme|" "$HOME/.config/Kvantum/kvantum.kvconfig"
fi

# 4. SwayNC notifications & Rofi
if [ -f "$swaync_style" ]; then
    if [ "$next_mode" = "Dark" ]; then
        sed -i '/@define-color noti-bg/s/rgba([0-9]*,\s*[0-9]*,\s*[0-9]*,\s*[0-9.]*);/rgba(0, 0, 0, 0.8);/' "${swaync_style}"
    else
        sed -i '/@define-color noti-bg/s/rgba([0-9]*,\s*[0-9]*,\s*[0-9]*,\s*[0-9.]*);/rgba(255, 255, 255, 0.9);/' "${swaync_style}"
    fi
fi

if [ -f "$wallust_rofi" ]; then
    if [ "$next_mode" = "Dark" ]; then
        sed -i '/^background:/s/.*/background: rgba(0,0,0,0.7);/' "$wallust_rofi"
    else
        sed -i '/^background:/s/.*/background: rgba(255,255,255,0.9);/' "$wallust_rofi"
    fi
fi

# 5. Flatpak environment overrides
if command -v flatpak >/dev/null 2>&1; then
    flatpak --user override --env=GTK_THEME="$gtk_theme" 2>/dev/null || true
    flatpak --user override --env=ICON_THEME="$icon_theme" 2>/dev/null || true
fi

# 6. Save current mode
echo "$next_mode" > "$HOME/.cache/.theme_mode"

# 7. Reload terminal themes
kill -SIGUSR1 $(pidof kitty) 2>/dev/null || true

# 8. Notify
notify-send -u low -i "$notif" "Tema Cambiado" "Modo $next_mode Activado"

exit 0
