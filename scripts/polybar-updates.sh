#!/usr/bin/env bash
# Pending package updates (polybar and waybar, through polybar-watch --push updates):
# "<update> 12" in yellow, hidden when the system is up to date or the check fails (offline).
#
# Usage: polybar-updates.sh --status    the capsule text (polybar-watch runs it every 2 hours)
#        polybar-updates.sh             a click: the update in a floating terminal, then the
#                                       capsule is counted again
#        polybar-updates.sh --refresh   count again now and show it (right click)
#
# The count without root, per package manager:
#   xbps     xbps-install -Mun: the repository index fetched into memory (no sync, no root)
#   pacman   checkupdates (pacman-contrib): a temporary copy of the sync databases
#   dnf      dnf check-update (its own metadata cache)
#   apt      apt-get -s upgrade: as of the last `apt update` (root, often a timer)
#   apk      apk list -u: as of the last `apk update`
set -u

DF_YELLOW_HI="#fabd2f"
# shellcheck source=/dev/null
. "${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/theme.sh" 2>/dev/null

ICON=$'\xf3\xb0\x9a\xb0'    # md-update U+F06B0 (as bytes: private use glyphs get lost in editors)

# the number of pending updates -> N; 1 when it cannot be told (no tool, offline)
count() {
    local out rc
    if command -v xbps-install >/dev/null; then
        out=$(xbps-install -Mun 2>/dev/null) || return 1
        N=$(grep -c ' update ' <<< "$out")
    elif command -v pacman >/dev/null; then
        command -v checkupdates >/dev/null || return 1
        out=$(checkupdates 2>/dev/null); rc=$?
        (( rc == 0 || rc == 2 )) || return 1     # 2: nothing to update
        N=$(grep -c . <<< "$out")
    elif command -v dnf >/dev/null; then
        out=$(dnf -q check-update 2>/dev/null); rc=$?
        (( rc == 0 || rc == 100 )) || return 1   # 100: updates available
        N=$(grep -cE '^[A-Za-z0-9_.+-]+\.[a-z0-9_]+[[:space:]]' <<< "$out")
    elif command -v apt-get >/dev/null; then
        out=$(apt-get -s -o Debug::NoLocking=1 upgrade 2>/dev/null) || return 1
        N=$(grep -c '^Inst ' <<< "$out")
    elif command -v apk >/dev/null; then
        out=$(apk list -u 2>/dev/null) || return 1
        N=$(grep -c . <<< "$out")
    else
        return 1
    fi
    return 0
}

status() {
    local N=0
    count || { echo ""; return; }
    if (( N > 0 )); then echo "%{F$DF_YELLOW_HI}$ICON%{F-} $N"; else echo ""; fi
}

# the new text straight into the capsule (polybar-watch --push updates); <> never blocks on a FIFO
push() {
    local fifo=${XDG_RUNTIME_DIR:-}/polybar-push/updates fd
    [[ -n ${XDG_RUNTIME_DIR:-} && -p $fifo && -O $fifo ]] || return 0
    exec {fd}<>"$fifo" || return 0
    printf '@@show %s\n' "$1" >&"$fd"
    exec {fd}<&-
}

# the update command of this system, run in the terminal
upgrade_cmd() {
    if command -v xbps-install >/dev/null; then echo "sudo xbps-install -Su"
    elif command -v pacman >/dev/null; then echo "sudo pacman -Syu"
    elif command -v dnf >/dev/null; then echo "sudo dnf upgrade"
    elif command -v apt-get >/dev/null; then echo "sudo apt-get update && sudo apt-get full-upgrade"
    elif command -v apk >/dev/null; then echo "sudo apk upgrade -U"
    fi
}

case "${1:-}" in
    --status) status ;;
    --refresh) push "$(status)" ;;
    "")
        cmd=$(upgrade_cmd)
        [[ -n $cmd ]] || exit 0
        "$(dirname "$(readlink -f "$0")")/terminal.sh" --float bash -c \
            "echo '\$ $cmd'; $cmd; echo; read -rsn1 -p 'Press a key to close'"
        push "$(status)"
        ;;
    *) echo "usage: polybar-updates.sh [--status|--refresh]" >&2; exit 2 ;;
esac
