# Caelestia Personal Dots (Hyprland Lua + Waywallen)

Dotfiles personales sobre **Hyprland (`hyprland.lua`)** y **Caelestia Shell** en Arch / CachyOS, con gestión de fondos animados mediante **Waywallen + Open Wallpaper Engine** y parches automáticos sobre `caelestia-shell`.

## Qué incluye

- **Hyprland (`config/hypr/`, `config/caelestia/`)**:
  - Configuración modular en Lua (`hyprland.lua`, `hypr-vars.lua`, `hypr-user.lua`, `monitors.lua`).
  - Espacios de trabajo independientes por monitor y `SUPER + Tab` con historial MRU priorizando escritorios con apps abiertas.
  - Alternancia de layout **Dwindle ↔ Master** con `SUPER + I` (`ToggleLayout.sh` usando `hyprctl eval`) y `togglesplit` con `SUPER + SHIFT + I`.
  - **Game Mode** integrado con `SUPER + G` (sincronizado con el botón de Caelestia y deteniendo/restaurando `waywallen`).
- **Waywallen + Wallpaper Engine (`config/waywallen/`, `local/`)**:
  - Atajo `SUPER + W` para abrir `waywallen` flotando (`70% × 80%`, centrado); `SUPER + ALT + W` para ajustes de Caelestia.
  - `any_window = "pause"` por monitor + shim `local/share/waywallen-bin/hyprctl` para compatibilidad con workspaces especiales en Hyprland `0.57+`.
  - `sync_waywallen.py`: sincroniza colores Material You (`caelestia wallpaper -f`) al cambiar de fondo en `waywallen` y silencia el audio del fondo salvo cuando todos los monitores están limpios.
- **Parches persistentes de Caelestia (`system/etc/pacman.d/hooks/`)**:
  - Hook `PostTransaction` de `pacman` que ejecuta `apply_caelestia_patches.py` tras cada actualización de `caelestia-shell` para mantener:
    - Botón de `pavucontrol` en `StatusIcons.qml`.
    - Sliders de volumen por aplicación en `Audio.qml` / `AudioPopout.qml` (ocultando flujos monitores de `pavucontrol`).
    - Integración de `GameMode.qml` con `waywallen`.
- **Apps y shell**: `config/quickshell/overview`, `config/kitty`, `config/rofi`.

## Instalación

```bash
git clone git@github.com:Guillem-U/Caelestia-Personal-Dots.git ~/Caelestia-Personal-Dots
cd ~/Caelestia-Personal-Dots

# Solo configs, scripts, hook de pacman y parches de Caelestia:
./install.sh

# O instalar también los paquetes de repo + AUR:
./install.sh --packages
```

> Si ya existían configuraciones previas en `~/.config/`, `install.sh` crea un respaldo automático en `~/.dotfiles_backup_<fecha>`.
