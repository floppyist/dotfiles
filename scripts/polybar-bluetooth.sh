#!/usr/bin/env bash
# Bluetooth status (polybar) and device menu (rofi)
# Usage: polybar-bluetooth.sh [--status|--debug]
set -u

# Helpers resolved next to this script (works without ~/.local/bin in PATH)
HERE=$(dirname "$(readlink -f "$0")")
ROFI_MENU="$HERE/rofi-menu"
# polybar_safe, truncate (device names are chosen by the remote device)
# shellcheck source=lib/polybar.sh
. "$HERE/lib/polybar.sh" || exit 1

ICON_ON="󰂱"   # md-bluetooth_connect
ICON_IDLE="󰂯" # md-bluetooth
ICON_OFF="󰂲"  # md-bluetooth_off
ICON_BATTERY=$'\xf3\xb0\x81\xbb' # md-battery_20
DF_BLUE_HI="#83a598" DF_MUTED="#7c6f64" DF_YELLOW_HI="#fabd2f" DF_RED_HI="#fb4934"
# shellcheck source=/dev/null
. "${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/theme.sh" 2>/dev/null

notify() { notify-send -a bluetooth "$@" >/dev/null 2>&1; }

powered() { bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; }

# "MAC Name" lines of connected devices
connected_devices() {
    bluetoothctl devices Connected 2>/dev/null | sed -n 's/^Device //p'
}

# Battery of a device in percent, if it tells it (headsets do, through PipeWire) -> stdout
battery() {
    bluetoothctl info "$1" 2>/dev/null | sed -n 's/.*Battery Percentage:.*(\([0-9]\{1,3\}\)).*/\1/p'
}

# "  <battery> 25%" for the emptiest connected device below BATTERY_LOW, red below BATTERY_EMPTY
BATTERY_LOW=30 BATTERY_EMPTY=15
low_battery() {
    local mac pct min=101 color=$DF_YELLOW_HI
    while read -r mac _; do
        pct=$(battery "$mac")
        [[ -n $pct ]] && (( pct < min )) && min=$pct
    done <<< "$1"
    (( min < BATTERY_LOW )) || return 0
    (( min < BATTERY_EMPTY )) && color=$DF_RED_HI
    printf '  %%{F%s}%s %s%%%%{F-}' "$color" "$ICON_BATTERY" "$min"
}

# Polybar. Two spaces after the glyph: Nerd Font icons are drawn wider than one cell.
bt_status() {
    # no adapter (or no BlueZ): no capsule
    local hci=(/sys/class/bluetooth/hci*)
    if [[ ! -e ${hci[0]} ]] || ! command -v bluetoothctl >/dev/null; then
        echo ""
        return
    fi
    if ! powered; then
        echo "%{F$DF_MUTED}$ICON_OFF%{F-}"
        return
    fi
    local list count first
    list=$(connected_devices)
    if [[ -z "$list" ]]; then
        echo "%{F$DF_MUTED}$ICON_IDLE%{F-}"
        return
    fi
    count=$(wc -l <<< "$list")
    first=$(truncate "$(polybar_safe "$(head -n1 <<< "$list" | cut -d' ' -f2-)")" 20)
    (( count > 1 )) && first+=" +$((count - 1))"
    echo "%{F$DF_BLUE_HI}$ICON_ON  %{F-}$first$(low_battery "$list")"
}

SCAN_S=8
SCAN_LABEL="󰍉  scan for new devices…"

# "MAC Name" lines of paired devices
paired_devices() {
    bluetoothctl devices Paired 2>/dev/null | sed -n 's/^Device //p'
}

# "MAC Name" lines of unpaired devices found by a scan. Devices that send no name (bluetoothctl
# shows the address as the name) are left out: headsets in pairing mode always send theirs.
scan_devices() {
    notify "Scanning" "Searching for ${SCAN_S} s: put the device into pairing mode"
    bluetoothctl --timeout "$SCAN_S" scan on >/dev/null 2>&1
    bluetoothctl devices 2>/dev/null | sed -n 's/^Device //p' \
        | grep -v -F -f <(paired_devices | cut -d' ' -f1; echo "~~none~~") \
        | awk '{ name = $0; sub(/^[^ ]+ /, "", name); gsub(/-/, ":", name) } name != $1'
}

is_paired() { bluetoothctl info "$1" 2>/dev/null | grep -q 'Paired: yes'; }

# Trust, then pair (bond): a paired and trusted device reconnects on its own (e.g. a headset when
# it is switched on). Trust first: right after pairing a headset connects its audio profiles by
# itself, and BlueZ asks an agent to allow that for a device it does not trust yet; our
# agent (bt-agent) only says yes to trusted devices, otherwise the headset hangs up.
pair_device() {
    local mac=$1 name=$2 _
    # BlueZ forgets scanned devices 30 s after the scan: look again if the menu took longer
    if ! bluetoothctl info "$mac" >/dev/null 2>&1; then
        bluetoothctl --timeout 6 scan on >/dev/null 2>&1
    fi
    notify "Pairing" "$name"
    # Without a default agent (bt-agent not running) BlueZ leaves the controller not pairable, and then it pairs
    # without bonding: the keys are not stored and the pairing is gone with the first disconnect
    bluetoothctl pairable on >/dev/null 2>&1
    bluetoothctl trust "$mac" >/dev/null 2>&1
    bluetoothctl --agent NoInputNoOutput --timeout 30 pair "$mac" >/dev/null 2>&1
    for _ in {1..10}; do
        is_paired "$mac" && break
        sleep 0.5
    done
    if ! is_paired "$mac"; then
        notify -u critical "Pairing failed" "$name: is it still in pairing mode?"
        return 1
    fi
}

wait_connected() {
    local mac=$1 _
    for _ in {1..10}; do
        bluetoothctl info "$mac" 2>/dev/null | grep -q 'Connected: yes' && return 0
        sleep 0.5
    done
    return 1
}

case "${1:-}" in
    --status)
        bt_status
        exit 0
        ;;
    --debug)
        echo "=== Controller ==="; bluetoothctl show 2>&1 | grep -E 'Powered|Discoverable|PowerState'
        echo "=== Paired ===";     bluetoothctl devices Paired 2>&1
        echo "=== Connected ===";  bluetoothctl devices Connected 2>&1
        exit 0
        ;;
esac

if ! powered; then
    bluetoothctl power on >/dev/null 2>&1
    sleep 1
    powered || { notify -u critical "Bluetooth is off" "Turn it on with Super+b"; exit 1; }
fi

mapfile -t DEVICES < <(paired_devices)
SCANNED=0
if (( ${#DEVICES[@]} == 0 )); then
    mapfile -t DEVICES < <(scan_devices)
    SCANNED=1
    if (( ${#DEVICES[@]} == 0 )); then
        notify -u critical "No devices found" "Is the device in pairing mode? See: polybar-bluetooth.sh --debug"
        exit 1
    fi
fi

CONNECTED=$(connected_devices | cut -d' ' -f1)

LABELS=()
for line in "${DEVICES[@]}"; do
    mac=${line%% *}
    name=${line#* }
    name=${name//[[:cntrl:]]/}
    if grep -qxF "$mac" <<< "$CONNECTED"; then
        pct=$(battery "$mac")
        LABELS+=("●  $name${pct:+  $pct%}")
    else
        LABELS+=("○  $name")
    fi
done
(( SCANNED )) || LABELS+=("$SCAN_LABEL")

IDX=$(printf '%s\n' "${LABELS[@]}" | "$ROFI_MENU" "bluetooth" "● connected  ·  select to toggle") || exit 0

if (( IDX == ${#DEVICES[@]} )); then
    # the scan entry: list what the scan found
    mapfile -t DEVICES < <(scan_devices)
    if (( ${#DEVICES[@]} == 0 )); then
        notify -u critical "No new devices found" "Is the device in pairing mode?"
        exit 1
    fi
    LABELS=()
    for line in "${DEVICES[@]}"; do
        name=${line#* }
        LABELS+=("○  ${name//[[:cntrl:]]/}")
    done
    IDX=$(printf '%s\n' "${LABELS[@]}" | "$ROFI_MENU" "bluetooth" "select to pair") || exit 0
elif (( ${#DEVICES[@]} == 0 )); then
    exit 0
fi

line=${DEVICES[$IDX]}
mac=${line%% *}
name=${line#* }

if grep -qxF "$mac" <<< "$CONNECTED"; then
    if bluetoothctl disconnect "$mac" >/dev/null 2>&1; then
        notify "Disconnected" "$name"
    else
        notify -u critical "Disconnect failed" "$name"
    fi
    exit 0
fi

if ! is_paired "$mac"; then
    pair_device "$mac" "$name" || exit 1
fi
# paired before this script trusted first: trust now, or its reconnects are refused
bluetoothctl info "$mac" 2>/dev/null | grep -q 'Trusted: yes' || bluetoothctl trust "$mac" >/dev/null 2>&1

notify "Connecting" "$name"
bluetoothctl connect "$mac" >/dev/null 2>&1
if wait_connected "$mac"; then
    notify "Connected" "$name"
else
    notify -u critical "Connection failed" "$name"
    exit 1
fi
