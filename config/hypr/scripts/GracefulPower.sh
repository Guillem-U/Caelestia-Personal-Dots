#!/bin/bash

# GracefulPower.sh: Cierra ventanas con el equivalente a SUPER+Q (hl.dsp.window.close)
# y apaga/reinicia de forma segura. Si alguna app queda abierta (ej. pidiendo guardar),
# enfoca esa ventana y muestra un único aviso sin volver a abrir el popup en bucle.

set -u

ACTION="poweroff"
DRY_RUN="false"
SHOW_MENU="false"

for arg in "$@"; do
    case "$arg" in
        poweroff|shutdown)
            ACTION="poweroff"
            ;;
        reboot|restart)
            ACTION="reboot"
            ;;
        logout|exit)
            ACTION="logout"
            ;;
        --menu)
            SHOW_MENU="true"
            ;;
        --dry-run)
            DRY_RUN="true"
            ;;
    esac
done

ROFI_THEME="$HOME/.config/rofi/config-clipboard.rasi"

if [ "$SHOW_MENU" = "true" ]; then
    pkill -x rofi >/dev/null 2>&1 || true
    menu_choice="$(printf '󰐥  Apagar\n󰜉  Reiniciar\n󰍃  Cerrar sesión\n󰒲  Suspender\n󰌾  Bloquear\n󰜺  Cancelar\n' | rofi -i -dmenu \
        -p "󰐥" \
        -config "$ROFI_THEME" \
        -mesg "Menú de energía" 2>/dev/null)"

    case "$menu_choice" in
        *"Apagar"*)
            ACTION="poweroff"
            ;;
        *"Reiniciar"*)
            ACTION="reboot"
            ;;
        *"Cerrar sesión"*)
            ACTION="logout"
            ;;
        *"Suspender"*)
            exec systemctl suspend
            ;;
        *"Bloquear"*)
            exec caelestia shell lock lock
            ;;
        *)
            exit 0
            ;;
    esac
fi

case "$ACTION" in
    poweroff)
        ACTION_VERB="apagado"
        ACTION_FORCE="Forzar cierre y apagar"
        ACTION_START_MSG="Cerrando aplicaciones abiertas..."
        ACTION_FINAL_MSG="Programas cerrados. Sincronizando discos y apagando..."
        ;;
    reboot)
        ACTION_VERB="reinicio"
        ACTION_FORCE="Forzar cierre y reiniciar"
        ACTION_START_MSG="Cerrando aplicaciones abiertas..."
        ACTION_FINAL_MSG="Programas cerrados. Sincronizando discos y reiniciando..."
        ;;
    logout)
        ACTION_VERB="cierre de sesión"
        ACTION_FORCE="Forzar cierre y salir"
        ACTION_START_MSG="Cerrando aplicaciones abiertas..."
        ACTION_FINAL_MSG="Programas cerrados. Saliendo de Hyprland..."
        ;;
esac

LOCK_FILE="/tmp/graceful-power.lock"
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    exit 0
fi

# Cerrar el menú de sesión de Caelestia si está abierto
if command -v caelestia >/dev/null 2>&1; then
    if [ "$(caelestia shell drawers isOpen session 2>/dev/null || echo false)" = "true" ]; then
        caelestia shell drawers toggle session >/dev/null 2>&1 || true
        sleep 0.1
    fi
fi

notify_user() {
    local summary="$1"
    local body="$2"
    local icon="${3:-system-shutdown}"
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -u normal -a "Sistema" -i "$icon" "$summary" "$body" >/dev/null 2>&1 || true
    fi
}

get_open_windows_json() {
    hyprctl clients -j 2>/dev/null | jq -c '
        [ .[] | select(
            .mapped == true
            and ((.class // "") != "" or (.title // "") != "")
        ) ]
    '
}

close_windows_gently() {
    local clients_json="$1"
    # Orden: primero apps generales, al final editores/ofimática (Word/OnlyOffice)
    local ordered_addrs
    ordered_addrs="$(printf '%s\n' "$clients_json" | jq -r '
        def is_editor:
            ((.class // "") + " " + (.title // ""))
            | ascii_downcase
            | test("onlyoffice|desktopeditors|libreoffice|soffice|wps|et|wpp|antigravity|code|kate|gimp|krita|inkscape|blender|kdenlive");
        ( [ .[] | select(is_editor | not) ] + [ .[] | select(is_editor) ] )
        | .[].address
    ')"

    while IFS= read -r addr; do
        [ -z "$addr" ] && continue
        hyprctl dispatch "hl.dsp.window.close({ window = 'address:$addr' })" >/dev/null 2>&1 || true
        sleep 0.05
    done <<< "$ordered_addrs"
}

format_window_list() {
    local clients_json="$1"
    printf '%s\n' "$clients_json" | jq -r '
        .[:6][] | "• " + (if (.class // "") != "" then .class else "Aplicación" end) + " — " + ((.title // "Sin título") | .[0:45])
    '
}

force_close_remaining() {
    local clients_json="$1"
    local pids
    pids="$(printf '%s\n' "$clients_json" | jq -r '.[].pid // empty' | sort -u)"

    for pid in $pids; do
        [ -n "$pid" ] && kill -TERM "$pid" 2>/dev/null || true
    done

    local i=0
    while [ "$i" -lt 8 ]; do
        local alive=0
        for pid in $pids; do
            if kill -0 "$pid" 2>/dev/null; then
                alive=1
                break
            fi
        done
        [ "$alive" -eq 0 ] && break
        sleep 0.15
        i=$((i + 1))
    done

    for pid in $pids; do
        if kill -0 "$pid" 2>/dev/null; then
            kill -KILL "$pid" 2>/dev/null || true
        fi
    done
}

# Paso 1: Lanzar cierre suave (SUPER+Q) a todas las ventanas y esperar hasta 3s a que cierren
initial_json="$(get_open_windows_json)"
initial_count="$(printf '%s\n' "$initial_json" | jq 'length')"

if [ "$initial_count" -gt 0 ]; then
    notify_user "Apagado seguro" "$ACTION_START_MSG" "system-shutdown"
    close_windows_gently "$initial_json"

    for _ in $(seq 1 20); do
        sleep 0.15
        [ "$(get_open_windows_json | jq 'length')" -eq 0 ] && break
    done
fi

# Paso 2: Si alguna app NO cerró (ej. pidiendo guardar cambios), enfocarse en ella y preguntar UNA sola vez
remaining_json="$(get_open_windows_json)"
remaining_count="$(printf '%s\n' "$remaining_json" | jq 'length')"

if [ "$remaining_count" -gt 0 ]; then
    first_addr="$(printf '%s\n' "$remaining_json" | jq -r '.[0].address')"
    if [ -n "$first_addr" ] && [ "$first_addr" != "null" ]; then
        hyprctl dispatch "hl.dsp.focus({ window = 'address:$first_addr' })" >/dev/null 2>&1 || true
        sleep 0.1
    fi

    win_list="$(format_window_list "$remaining_json")"
    if [ "$remaining_count" -gt 6 ]; then
        win_list="${win_list}"$'\n'"• ...y $((remaining_count - 6)) más"
    fi

    msg="No se cerraron solas (guarda tus cambios y vuelve a apagar cuando quieras):
${win_list}"

    pkill -x rofi >/dev/null 2>&1 || true
    choice="$(printf '󰆓  Ir a guardar (cancelar)\n󰅖  %s\n' "$ACTION_FORCE" | rofi -i -dmenu \
        -p "󰐥" \
        -config "$ROFI_THEME" \
        -mesg "$msg" 2>/dev/null)"

    case "$choice" in
        *"$ACTION_FORCE"*)
            force_close_remaining "$remaining_json"
            sleep 0.15
            ;;
        *)
            # Dejar al usuario en esa ventana para guardar, sin volver a abrir el popup
            exit 0
            ;;
    esac
fi

# Paso 3: Cierre ordenado de procesos en segundo plano y sincronización de discos
notify_user "Sistema listo" "$ACTION_FINAL_MSG" "system-shutdown"

if [ "$DRY_RUN" = "true" ]; then
    echo "DRY-RUN OK: Todas las ventanas cerradas limpiamente. Acción final: $ACTION"
    exit 0
fi

for proc in easyeffects gammastep blueman-applet; do
    pkill -TERM -x "$proc" >/dev/null 2>&1 || true
done
pkill -TERM -f "SyncCaelestiaThemes.sh" >/dev/null 2>&1 || true
sleep 0.2

sync

case "$ACTION" in
    poweroff)
        exec systemctl poweroff
        ;;
    reboot)
        exec systemctl reboot
        ;;
    logout)
        exec loginctl terminate-session "$XDG_SESSION_ID"
        ;;
esac
