# shellcheck shell=bash
# Shared by the bar module scripts that run for a long time (polybar-watch, polybar-music.sh,
# bar-sys): one output path for both bars. Sourced, not run.
#
#   polybar (X11)   the text as it is, with polybar's %{F#rrggbb} tags
#   waybar (sway)   one JSON line per update ({"text": pango markup, "class": [...]}): the tags
#                   become <span>s, everything else is escaped (pango would parse it)
#
# The bar is told apart by the parent process: both bars run the module command with `exec`, so
# the parent of a module is the bar itself.
#
# Overflow (scripts/polybar-fit): every new text is also written to the module's slot file
# $XDG_RUNTIME_DIR/polybar-fit/<bar pid>/NAME, where polybar-fit measures it. Polybar hides
# modules itself (IPC); waybar cannot, so there polybar-fit writes its decision to .view in the
# same directory and sends SIGUSR1 to every module (.pid-NAME):
#   hidden NAME...   show nothing (the module disappears)
#   lead NAME...     the first visible module of a capsule: class "lead" (the gap in front)
#   date long|short  the clock's form
# Without polybar-fit (no private runtime directory) waybar modules lead by their place in the
# capsule (BAR_LEAD_DEFAULT).

BAR_NAME="" BAR_JSON=0 BAR_DIR="" BAR_LAST="" BAR_SHOWN="" BAR_KEY="" BAR_PREFIX=""
BAR_HIDDEN=0 BAR_LEAD=0 BAR_LONG=0 BAR_CLASS=""
BAR_LEAD_DEFAULT=" music ai updates wlan volume cpu battery date "

# bar_init NAME: called once, before the first bar_show
bar_init() {
    local comm=""
    BAR_NAME=$1
    read -r comm 2>/dev/null < "/proc/$PPID/comm"
    [[ $comm == waybar ]] && BAR_JSON=1
    [[ $BAR_NAME =~ ^[a-z0-9-]{1,32}$ ]] || return 0
    if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "$XDG_RUNTIME_DIR" && -O "$XDG_RUNTIME_DIR" ]]; then
        BAR_DIR="$XDG_RUNTIME_DIR/polybar-fit/$PPID"
        mkdir -p -m 700 "$XDG_RUNTIME_DIR/polybar-fit" "$BAR_DIR" 2>/dev/null || BAR_DIR=""
    fi
    if (( BAR_JSON )); then
        [[ $BAR_LEAD_DEFAULT == *" $BAR_NAME "* ]] && BAR_LEAD=1
        if [[ -n $BAR_DIR ]]; then
            { printf '%s\n' "$BASHPID" > "$BAR_DIR/.pid-$BAR_NAME"; } 2>/dev/null
            bar_view
        fi
        trap 'bar_view; bar_print' USR1
    fi
}

# polybar-fit's decision for this module -> BAR_HIDDEN, BAR_LEAD, BAR_LONG
bar_view() {
    # The trap runs inside the caller's `read -t`: no `read` here. A nested read builtin clears
    # the timeout of the interrupted one (bash 5.3), which then waits forever. mapfile is safe.
    local line key rest lines=()
    [[ -n $BAR_DIR && -f $BAR_DIR/.view ]] || return 0
    BAR_HIDDEN=0 BAR_LEAD=0 BAR_LONG=0
    mapfile -t lines 2>/dev/null < "$BAR_DIR/.view"
    for line in "${lines[@]}"; do
        key=${line%% *} rest=${line#"$key"}
        # (BAR_LONG: read by bar-sys, the clock)
        # shellcheck disable=SC2034
        case $key in
            hidden) [[ " $rest " == *" $BAR_NAME "* ]] && BAR_HIDDEN=1 ;;
            lead)   [[ " $rest " == *" $BAR_NAME "* ]] && BAR_LEAD=1 ;;
            date)   [[ ${rest# } == long ]] && BAR_LONG=1 ;;
        esac
    done
}

# Pango-escape $1 -> REPLY (bash 5.2: quoted replacements, & would mean "the match")
bar_escape() {
    local s=${1//[[:cntrl:]]/}
    s=${s//'&'/'&amp;'}
    s=${s//'<'/'&lt;'}
    s=${s//'>'/'&gt;'}
    s=${s//"'"/'&#39;'}
    REPLY=${s//'"'/'&quot;'}
}

# polybar text $1 -> REPLY (pango markup), BAR_CLASS ("alert" for a colored capsule: %{B...})
bar_pango() {
    local s=$1 out="" tag fg=0
    BAR_CLASS=""
    while [[ $s == *'%{'*'}'* ]]; do
        bar_escape "${s%%'%{'*}"
        out+=$REPLY
        s=${s#*'%{'}
        tag=${s%%'}'*}
        s=${s#*'}'}
        if [[ $tag =~ ^F#[0-9a-fA-F]{6}$ ]]; then
            (( fg )) && out+='</span>'
            out+="<span foreground='${tag#F}'>"
            fg=1
        elif [[ $tag == F- ]]; then
            (( fg )) && out+='</span>'
            fg=0
        elif [[ $tag == B#* ]]; then
            BAR_CLASS=alert
        fi
    done
    bar_escape "$s"
    out+=$REPLY
    (( fg )) && out+='</span>'
    REPLY=$out
}

# Print the current text (BAR_LAST) for the bar in use
bar_print() {
    local text=$BAR_LAST cls=() c j=""
    if (( ! BAR_JSON )); then
        printf '%s\n' "$text"
        return
    fi
    (( BAR_HIDDEN )) && text=""
    [[ -n $text ]] && text=$BAR_PREFIX$text
    bar_pango "$text"
    [[ -n $BAR_CLASS ]] && cls+=("$BAR_CLASS")
    (( BAR_LEAD )) && cls+=(lead)
    [[ -n ${BAR_EXTRA_CLASS-} ]] && cls+=("$BAR_EXTRA_CLASS")
    for c in "${cls[@]}"; do j+="${j:+,}\"$c\""; done
    # JSON: backslash and double quote (pango escaped the rest)
    REPLY=${REPLY//'\'/'\\'}
    printf '{"text":"%s","class":[%s]}\n' "${REPLY//'"'/'\"'}" "$j"
}

# bar_show TEXT: print it if it changed, and give it to polybar-fit (only when the width can
# change: every digit is one cell, so a ticking clock or countdown is not written each time)
bar_show() {
    local key
    BAR_LAST=$1
    if [[ $1 != "$BAR_SHOWN" ]]; then
        BAR_SHOWN=$1
        bar_print
    fi
    [[ -n $BAR_DIR ]] || return 0
    key="${#1}:${1//[0-9]/}"
    [[ $key == "$BAR_KEY" ]] && return 0
    BAR_KEY=$key
    { printf '%s\n' "$1" > "$BAR_DIR/$BAR_NAME"; } 2>/dev/null
}
