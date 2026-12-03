#!/usr/bin/env bash
# (Re)start waybar on the primary monitor (sway). The twin of ~/.config/polybar/launch.sh.
# Called by sway on start and `swaymsg reload`, and by `dotfiles apply` after a layout change.
set -u

# Stop only our own bars, then wait until they are gone
pkill -u "$UID" -x waybar
for _ in {1..50}; do
    pgrep -u "$UID" -x waybar >/dev/null || break
    sleep 0.1
done

# The primary monitor of `displays` (sway has none of its own), else the first active one
MONITOR=$(~/.local/bin/displays primary 2>/dev/null)
[[ $MONITOR =~ ^[A-Za-z0-9._-]+$ ]] || MONITOR=""
export MONITOR

# A small config that puts the bar on that monitor and includes the real one
if [[ -n ${XDG_RUNTIME_DIR:-} && -d $XDG_RUNTIME_DIR && -O $XDG_RUNTIME_DIR ]]; then
    run=$XDG_RUNTIME_DIR
else
    run=${XDG_CACHE_HOME:-$HOME/.cache}/waybar
    mkdir -p -m 700 "$run" || exit 1
fi
conf=$run/waybar-main.jsonc
{
    printf '{\n    "include": ["~/.config/waybar/config.jsonc"]'
    [[ -n $MONITOR ]] && printf ',\n    "output": "%s"' "$MONITOR"
    printf '\n}\n'
} > "$conf"

cd ~ || exit 1
waybar -c "$conf" -s ~/.config/waybar/style.css >/dev/null 2>&1 &
disown
