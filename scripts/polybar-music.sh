#!/usr/bin/env bash
# Now playing for the music module of polybar (tail = true) and waybar (custom, json): "<icon> Title  -mm:ss"
#
# Event-driven: `playerctl --follow` prints a line when the status, the track or the
# position changes. While playing that is once per second (the countdown), while paused
# or stopped nothing at all, so the module costs nothing when no music runs.
#
# polybar-music.sh --click: play/pause, or as a guest in Muxy a vote to skip the host's song (the
# host decides by its rules: alone at once, else when the majority has voted).
# polybar-music.sh --seek 5+|5-: the mouse wheel, seconds forward or back in the song shown (not as a
# guest: the host's song).
#
# Track titles come from websites (browser MPRIS) and media files, so they are untrusted:
# - they go through polybar_safe (lib/polybar.sh).
# - Numbers are validated before bash arithmetic (it evaluates expressions recursively).
set -u

DF_ACCENT="#cc241d" DF_MUTED="#7c6f64"
# shellcheck source=/dev/null
. "${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/theme.sh" 2>/dev/null

# Muxy as the guest of another MUXY: the host's song instead of the local one. Muxy keeps it in
# muxy-host-PID as long as it has joined: status, position, length, the time the position was right
# (all in microseconds), title. -> host_line (empty: not a guest)
host_song() {
    local f
    host_line=""
    for f in "${XDG_RUNTIME_DIR:-/nonexistent}"/muxy-host-*; do
        [[ ${f##*-} =~ ^[0-9]+$ && -O $f && -d /proc/${f##*-} ]] || continue
        IFS= read -r host_line 2>/dev/null < "$f" && [[ -n $host_line ]] && return 0
    done
    host_line=""
    return 1
}

# One vote to skip, with the address and the guest token Muxy keeps in its settings
vote_skip() {
    local text
    text=$(python3 - "${XDG_CONFIG_HOME:-$HOME/.config}/muxy/settings.json" <<'EOF'
import json, os, sys, urllib.parse, urllib.request
try:
    with open(sys.argv[1], encoding="utf-8") as f:
        s = json.load(f)
    base = s["guestLast"] if "://" in s["guestLast"] else "http://" + s["guestLast"]
    nick = {"nick": s.get("guestNick") or os.environ.get("USER", "")}

    def ask(path, form=None):
        body = urllib.parse.urlencode(form).encode() if form else None
        r = urllib.request.Request(base + path, body, {"X-Muxy-Id": s["guestToken"], "Accept": "application/json"})
        with urllib.request.urlopen(r, timeout=5) as a:
            return json.load(a)

    if not ask("/status?" + urllib.parse.urlencode(nick)).get("limits", {}).get("skipVote", True):
        print("The host has switched skip votes off")
    else:
        v = ask("/skip", nick)
        # (votes used up: the song is skipped)
        print("Vote %d of %d" % (v["votes"], v["needed"]) if v["voted"] else "Skipped" if v["votes"] == 0 else "Not allowed")
except (OSError, ValueError, KeyError):
    print("The host does not answer")
EOF
    )
    notify-send -a muxy -t 2500 "Skip" "$text" >/dev/null 2>&1
}

if [[ ${1:-} == --click ]]; then
    if host_song; then vote_skip; else playerctl play-pause; fi
    exit 0
fi

# the player the capsule shows, for --seek (only in a private runtime directory)
PLAYER_FILE=""
[[ -n ${XDG_RUNTIME_DIR:-} && -O $XDG_RUNTIME_DIR ]] && PLAYER_FILE=$XDG_RUNTIME_DIR/polybar-music.player

if [[ ${1:-} == --seek ]]; then
    [[ ${2:-} =~ ^[0-9]{1,3}[+-]$ ]] || exit 2
    host_song && exit 0
    player=""
    [[ -n $PLAYER_FILE ]] && read -r player 2>/dev/null < "$PLAYER_FILE"
    # (a player that has just closed: the one playerctl picks)
    [[ $player =~ ^[A-Za-z0-9._-]+$ ]] && playerctl -p "$player" position "$2" 2>/dev/null && exit 0
    exec playerctl position "$2"
fi

# polybar_safe, truncate (next to this script, also without ~/.local/bin in PATH)
# shellcheck source=lib/polybar.sh
. "$(dirname "$(readlink -f "$0")")/lib/polybar.sh" || exit 1

# One output path for polybar and waybar; polybar-fit measures the text (only when the width
# can change: title, state, not every countdown tick). scripts/lib/bar.sh
# shellcheck source=lib/bar.sh
. "$(dirname "$(readlink -f "$0")")/lib/bar.sh" || exit 1
bar_init music
emit() { bar_show "$1"; }

# the bar closed the pipe (restart) or stops us: leave quietly, the EXIT trap stops playerctl
trap 'exit 0' PIPE TERM INT HUP

# While nothing plays, nothing is written, so a closed pipe would go unnoticed:
# also leave when the parent (the bar) is gone.
parent=$PPID
orphaned() {
    local stat
    read -r stat < "/proc/$BASHPID/stat" || return 0
    stat=${stat##*) }
    set -- $stat
    [[ "$2" != "$parent" ]]
}

show() {
    local status=$1 pos=$2 len=$3 title icon left
    title=$(truncate "$(polybar_safe "$4")" 32)
    if [[ "$status" != "Playing" && "$status" != "Paused" ]] || [[ -z "$title" ]]; then
        emit ""
        return
    fi
    icon="󰎇"
    [[ "$status" == "Paused" ]] && icon="󰏤"
    # position and length in microseconds
    if [[ ! "$pos" =~ ^[0-9]+$ || ! "$len" =~ ^[0-9]+$ ]] || (( len == 0 )); then
        emit "%{F$DF_ACCENT}$icon %{F-}$title"
        return
    fi
    left=$(( (len - pos) / 1000000 ))
    (( left < 0 )) && left=0
    printf -v left '%02d:%02d' $(( left / 60 )) $(( left % 60 ))
    emit "%{F$DF_ACCENT}$icon %{F-}$title %{F$DF_MUTED}-$left%{F-}"
}

# Several players at once (an idle mpv next to Firefox playing YouTube): playerctl reports each of
# them (--all-players), and showing every line made the capsule jump between them and go blank.
# State per player instead (by instance: two Firefox windows are two players); shown is the player
# that started playing last, else the paused one. A gap of a moment (track change, ad) does not
# blank the capsule.
# Fields are separated by \x1f, not tabs: read collapses repeated tab separators (tab is IFS
# whitespace), so a player without position or length (Firefox) shifted its title out of place.
SEP=$'\x1f'
declare -A p_status p_pos p_len p_title p_seq
seq=0 best_player="" told_player="-"

show_host() {
    local status pos len at title now=${EPOCHREALTIME//[.,]/}
    IFS=$SEP read -r status pos len at title <<< "$host_line"
    [[ $status == Playing && $pos =~ ^[0-9]{1,15}$ && $at =~ ^[0-9]{1,17}$ ]] && pos=$(( 10#$pos + now - 10#$at ))
    show "$status" "$pos" "$len" "$title"
}

# the player to show -> best_player (empty: none)
choose() {
    local n rank r bs=-1
    best_player=""
    for n in "${!p_status[@]}"; do
        case ${p_status[$n]} in Playing) rank=2 ;; Paused) rank=1 ;; *) continue ;; esac
        [[ -n ${p_title[$n]} ]] || continue
        r=$(( rank * 1000000 + ${p_seq[$n]:-0} ))
        (( r > bs )) && { bs=$r; best_player=$n; }
    done
}

forget() { unset "p_status[$1]" "p_pos[$1]" "p_len[$1]" "p_title[$1]" "p_seq[$1]"; }

# forget players that are gone (a closed player sends no line of its own)
prune() {
    local n alive
    alive=" $(playerctl -l 2>/dev/null | tr '\n' ' ')"
    for n in "${!p_status[@]}"; do
        [[ $alive == *" $n "* ]] || forget "$n"
    done
}

update() {
    local name=$1 status=$2
    if [[ ! $name =~ ^[A-Za-z0-9._-]+$ ]]; then
        prune          # an empty line: a player went away
        return 0
    fi
    if [[ -z $status ]]; then
        forget "$name"
        return 0
    fi
    # the order of starting decides between two playing players, not who reported last
    [[ $status != "${p_status[$name]-}" ]] && p_seq[$name]=$(( ++seq ))
    p_status[$name]=$status p_pos[$name]=$3 p_len[$name]=$4 p_title[$name]=$5
}

refresh() {
    if host_song; then
        blank_wait=0
        show_host
        return 0
    fi
    choose
    if [[ $best_player != "$told_player" ]]; then
        told_player=$best_player
        [[ -n $PLAYER_FILE ]] && printf '%s\n' "$best_player" > "$PLAYER_FILE"
    fi
    if [[ -n $best_player ]]; then
        blank_wait=0
        show "${p_status[$best_player]}" "${p_pos[$best_player]}" "${p_len[$best_player]}" "${p_title[$best_player]}"
    else
        blank_wait=1       # blank only if nothing comes back within 2 s
    fi
}

blank_wait=0 host_line="" pruned=0
while true; do
    # --follow keeps running while players come and go; restart it if it ever exits
    exec {src}< <(exec playerctl --all-players --follow metadata \
        --format "{{playerInstance}}$SEP{{status}}$SEP{{position}}$SEP{{mpris:length}}$SEP{{title}}" 2>/dev/null)
    pid=$!
    trap 'kill "$pid" 2>/dev/null' EXIT
    while true; do
        # as a guest every second (the countdown), else a look every 3 s whether Muxy has joined
        wait=3
        (( blank_wait )) && wait=2
        [[ -n $host_line ]] && wait=1
        if IFS=$SEP read -r -t "$wait" name status pos len title <&"$src"; then
            update "$name" "$status" "$pos" "$len" "$title"
            refresh
        elif (( $? > 128 )); then
            orphaned && exit 0
            if (( blank_wait )); then
                blank_wait=0
                emit ""
            else
                (( SECONDS - pruned >= 60 )) && { prune; pruned=$SECONDS; }
                refresh
            fi
        else
            break
        fi
    done
    exec {src}<&-
    kill "$pid" 2>/dev/null
    p_status=() p_pos=() p_len=() p_title=() p_seq=()
    blank_wait=0
    emit ""
    sleep 3
done
