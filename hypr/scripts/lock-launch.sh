#!/usr/bin/env bash
set -euo pipefail

ASSETS_DIR="${HOME}/.config/hypr/assets"
WALL_CLEAN="${ASSETS_DIR}/dedsec-lock.png"
WALL_GLITCH="${ASSETS_DIR}/dedsec-lock-glitch.png"
PID_FILE="/tmp/dedsec-hyprlock-anim.pid"

stop_anim() {
    if [ -f "$PID_FILE" ]; then
        kill "$(cat "$PID_FILE")" 2>/dev/null || true
        rm -f "$PID_FILE"
    fi
    # Restore clean wallpaper after unlock
    if [ -f "$WALL_CLEAN" ]; then
        cp -f "$WALL_CLEAN" "${ASSETS_DIR}/dedsec-lock-active.png" 2>/dev/null || true
    fi
}

if [ "${1:-}" = "--stop-anim" ]; then
    stop_anim
    exit 0
fi

# Prevent duplicate hyprlock instances
if pgrep -x hyprlock >/dev/null 2>&1; then
    exit 0
fi

# Short burst animation on lock entry (swaps glitch frame briefly, then settles)
(
    trap 'exit 0' INT TERM
    if [ -f "$WALL_GLITCH" ] && [ -f "$WALL_CLEAN" ]; then
        for _ in 1 2 3; do
            cp -f "$WALL_GLITCH" "${ASSETS_DIR}/dedsec-lock-active.png" 2>/dev/null || true
            sleep 0.07
            cp -f "$WALL_CLEAN" "${ASSETS_DIR}/dedsec-lock-active.png" 2>/dev/null || true
            sleep 0.14
        done
    fi
) &
echo $! > "$PID_FILE"

hyprlock
stop_anim
