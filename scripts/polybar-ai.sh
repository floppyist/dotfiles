#!/usr/bin/env bash
# Local AI capsule (the ai-stack, command `ai`): an icon while a model holds graphics memory,
# nothing otherwise. Yellow while a model loads.
# Usage: polybar-ai.sh --status   one status line
#        polybar-ai.sh --events   a line per change (polybar-watch event source): llama-swap tells
#                                 when it loads or unloads a model
#        polybar-ai.sh --unload   free the graphics memory now (e.g. before a game)
# The picture model (ComfyUI) sends no events: it shows with the next fallback refresh.
set -u

DF_AQUA_HI="#8ec07c" DF_YELLOW_HI="#fabd2f"
# shellcheck source=/dev/null
. "${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/theme.sh" 2>/dev/null

SWAP=${AI_SWAP_URL:-http://127.0.0.1:8080}
COMFY=${AI_COMFY_URL:-http://127.0.0.1:8188}
ICON=$'\xf3\xb0\x9a\xa9'        # md-robot U+F06A9

get() { curl -fsS --max-time 2 "$1" 2>/dev/null; }

# bytes PyTorch holds in ComfyUI: more than 500 MB is a loaded model
comfy_loaded() {
    [[ $(get "$COMFY/system_stats") =~ \"torch_vram_total\":\ *([0-9]{1,15}) ]] && (( BASH_REMATCH[1] > 500000000 ))
}

status() {
    local running color=""
    running=$(get "$SWAP/running")
    if [[ $running == *'"state":"ready"'* ]]; then color=$DF_AQUA_HI
    elif [[ $running == *'"state":"starting"'* ]]; then color=$DF_YELLOW_HI
    elif comfy_loaded; then color=$DF_AQUA_HI
    fi
    [[ -n $color ]] && printf '%%{F%s}%s %%{F-}\n' "$color" "$ICON" || echo ""
}

events() {
    local line src src_pid
    exec {src}< <(exec curl -fsSN "$SWAP/api/events" 2>/dev/null)
    src_pid=$!
    trap 'kill "$src_pid" 2>/dev/null' EXIT
    trap 'exit 0' TERM INT HUP PIPE
    while IFS= read -r line <&"$src"; do
        [[ $line == *'"type":"modelStatus"'* ]] && echo change
    done
    # curl ended (the stack is down): polybar-watch starts this again
}

case "${1:-}" in
    --status) status ;;
    --events) events ;;
    --unload)
        if ai unload >/dev/null 2>&1; then notify-send -a ai -t 2500 "AI" "Model unloaded, the graphics memory is free"
        else notify-send -a ai -u critical "AI" "Unloading failed (ai status)"; fi >/dev/null 2>&1 ;;
    *) echo "usage: polybar-ai.sh --status|--events|--unload" >&2; exit 2 ;;
esac
