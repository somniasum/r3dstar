#!/usr/bin/env bash
set -u

mode="${1:-footer}"

layout_tag() {
    if command -v hyprctl >/dev/null 2>&1; then
        local lay
        lay="$(hyprctl devices -j 2>/dev/null | sed -n 's/.*"active_keymap"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1)"
        printf '%s' "${lay:-US}"
    else
        printf 'US'
    fi
}

bat_tag() {
    local p=""
    for f in /sys/class/power_supply/BAT*/capacity; do
        [ -r "$f" ] && { p="$(cat "$f")"; break; }
    done
    [ -n "$p" ] && printf 'BAT %s%%' "$p" || printf 'AC'
}

vol_tag() {
    if command -v wpctl >/dev/null 2>&1; then
        wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{printf "VOL %d%%", $2*100}'
    elif command -v pamixer >/dev/null 2>&1; then
        printf 'VOL %s%%' "$(pamixer --get-volume 2>/dev/null || echo 0)"
    else
        printf 'VOL --'
    fi
}

case "$mode" in
    bar-left)
        printf '<span foreground="#ff1e2d">[0xLOCK]</span>  <span foreground="#f2f2f5">%s@%s</span>  //  <span foreground="#a4a4b0">DEDSEC_TAKEOVER</span>' "${USER:-user}" "${HOSTNAME:-hypr}"
        ;;
    bar-right)
        printf '[ %s ]  [ %s ]  [ %s ]' "$(layout_tag)" "$(bat_tag)" "$(vol_tag)"
        ;;
    media)
        if command -v playerctl >/dev/null 2>&1; then
            status="$(playerctl status 2>/dev/null || true)"
            if [ "$status" = "Playing" ] || [ "$status" = "Paused" ]; then
                artist="$(playerctl metadata artist 2>/dev/null || true)"
                title="$(playerctl metadata title 2>/dev/null || true)"
                printf '[ %s: %s - %s ]' "$status" "$artist" "$title"
                exit 0
            fi
        fi
        printf '[ IDLE // NO_ACTIVE_STREAM ]'
        ;;
    footer)
        load="$(awk '{print $1}' /proc/loadavg 2>/dev/null || echo 0.00)"
        up="$(awk '{printf "%dh %dm", $1/3600, ($1%3600)/60}' /proc/uptime 2>/dev/null || echo 0h)"
        printf 'LOAD %s  |  UPTIME %s  |  LOCK_MODE: FAST_GPU' "$load" "$up"
        ;;
esac
