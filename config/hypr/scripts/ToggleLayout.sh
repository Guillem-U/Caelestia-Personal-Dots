#!/usr/bin/env bash
# Toggle Hyprland tiling layout between symmetric/spiral (dwindle) and asymmetric (master)

layout=$(hyprctl -j getoption general:layout | jq -r '.str')

if [[ "$layout" == "master" ]]; then
    hyprctl eval 'hl.config({ general = { layout = "dwindle" } })' >/dev/null
    notify-send -e -u low "Layout: Dwindle" "Modo mosaico / simétrico activado"
else
    hyprctl eval 'hl.config({ general = { layout = "master" } })' >/dev/null
    notify-send -e -u low "Layout: Master" "Modo asimétrico (principal + columna) activado"
fi
