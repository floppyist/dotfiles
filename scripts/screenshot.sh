#!/usr/bin/env bash
# Screenshot (Print) or selected region (Shift+Print, Win+Shift+S).
# Saved as <screenshot_dir>/screenshot_NNN.png (dotfiles.conf; auto = the pictures folder) and
# copied to the clipboard. X11: scrot + xclip; sway: grim (one capture per monitor, each in its
# own resolution) + wl-copy. The full screenshot on sway is every monitor in one picture (grim
# scales the lower-density ones up to the highest scale).
# Usage: screenshot.sh [--select]
set -u

DF_SCREENSHOT_DIR=""
# shellcheck source=/dev/null
. "${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/theme.sh" 2>/dev/null
TARGET_DIR=${DF_SCREENSHOT_DIR:-$HOME/Pictures/screenshots}
PREFIX="screenshot_"

notify() { notify-send -a screenshot "$@" >/dev/null 2>&1; }

select=0
[[ "${1:-}" == "--select" ]] && select=1

if (( select )); then
    # Lock file and the frozen picture in a private directory. No fallback to /tmp: a
    # predictable name there could be a symlink another user planted (the lock is opened
    # for writing).
    if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "$XDG_RUNTIME_DIR" && -O "$XDG_RUNTIME_DIR" ]]; then
        run=$XDG_RUNTIME_DIR
    else
        run=${XDG_CACHE_HOME:-$HOME/.cache}/screenshot
        mkdir -p -m 700 "$run" || exit 1
    fi
    # One selection at a time (a second Shift+Print while choosing does nothing)
    exec 9>>"$run/screenshot-select.lock"
    flock -n 9 || exit 0
    tmp=$(mktemp -d "$run/screenshot.XXXXXX") || exit 1
    trap 'rm -rf "$tmp"' EXIT
fi

mkdir -p "$TARGET_DIR"

# Next free number (highest existing + 1)
shopt -s nullglob
max=-1
for f in "$TARGET_DIR/$PREFIX"*.png; do
    n=${f##*/"$PREFIX"}; n=${n%.png}
    [[ "$n" =~ ^[0-9]+$ ]] && (( 10#$n > max )) && max=$(( 10#$n ))
done
FILENAME=$(printf '%s%03d.png' "$PREFIX" $(( max + 1 )))
FILE_PATH="$TARGET_DIR/$FILENAME"

wayland=0
[[ -n ${WAYLAND_DISPLAY-} ]] && wayland=1

# The frozen picture for snip: X11 one file, sway a directory with NAME.png per monitor
capture_all() {
    if (( wayland )); then
        local name
        for name in $(swaymsg -r -t get_outputs | python3 -c '
import json, re, sys
for o in json.load(sys.stdin):
    if o.get("active") and re.fullmatch(r"[A-Za-z0-9_.-]{1,32}", o.get("name", "")):
        print(o["name"])'); do
            grim -o "$name" "$tmp/shots/$name.png" || return 1
        done
    else
        scrot -z "$tmp/full.png"
    fi
}
tool=scrot
(( wayland )) && tool=grim

if (( select )); then
    (( wayland )) && mkdir -p "$tmp/shots"
    # Freeze: capture the whole screen first, then choose the region on that picture (snip
    # shows it dimmed, with a hint bar; drag = region, click = window, Esc = cancel).
    # timeout: never leave the pointer and keyboard grabbed if snip hangs.
    if ! capture_all; then
        notify -u critical "Screenshot failed" "$tool could not capture the screen"
        exit 1
    fi
    src=$tmp/full.png
    (( wayland )) && src=$tmp/shots
    timeout 300 "$(dirname "$(readlink -f "$0")")/snip" "$src" "$FILE_PATH" 2>"$tmp/err"
    rc=$?
    exec 9>&-      # release the lock (xclip below stays in the background and would keep it)
    case $rc in
        0) ;;
        1) exit 0 ;;   # cancelled
        124) notify -u critical "Screenshot cancelled" "no region chosen within 5 minutes"; exit 1 ;;
        *) err=$(tail -n 1 "$tmp/err" 2>/dev/null)
           notify -u critical "Screenshot failed" "${err:-region selection did not start}"
           exit 1 ;;
    esac
elif (( wayland )) && ! grim "$FILE_PATH"; then
    notify -u critical "Screenshot failed" "grim could not capture the screen"
    exit 1
elif (( ! wayland )) && ! scrot -z "$FILE_PATH"; then
    notify -u critical "Screenshot failed" "scrot could not capture the screen"
    exit 1
fi

clip=""
if (( wayland )); then
    # wl-copy forks and serves the clipboard in the background
    command -v wl-copy >/dev/null && wl-copy --type image/png < "$FILE_PATH" 2>/dev/null && clip="  ·  copied"
elif command -v xclip >/dev/null && xclip -selection clipboard -t image/png -i "$FILE_PATH" 2>/dev/null; then
    clip="  ·  copied"
fi

notify "Screenshot saved" "$FILENAME$clip"
