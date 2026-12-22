#!/usr/bin/env bash
# Backlight (bar module with polybar-watch --push, brightness keys and mouse wheel, with the
# on-screen bar)
# Usage: polybar-backlight.sh [up|down]   (no argument: print the current percentage)
#        polybar-backlight.sh set PERCENT       (digit keys over the capsule: polybar-fit)
#        polybar-backlight.sh up|down --wheel   the mouse wheel: 5 % per notch
#        polybar-backlight.sh --check     after a monitor change: the built-in panel comes back
#                                         on when it was off and is the only monitor now
#        polybar-backlight.sh --restore   at login: the built-in panel back on, if it was off
#        polybar-backlight.sh --events    a line whenever the bar should ask again (polybar-watch)
#
# A press moves 5 % (at least one level of the device: some have only 8 or 16) and glides there
# within 0.1 s; the capsule and the on-screen bar follow the glide. A held key repeats: X repeats
# keyboard keys 25 times a second, but the brightness keys of many laptops come from the firmware
# (ACPI "Video Bus"), which repeats after 0.5 s and then every 0.25 s. Each glide lasts until just
# after the next repeat is due, so holding a key is one smooth ramp, and the longer a slow key
# is held, the further each repeat goes (5, 10, 15, 20, then 25 %). A repeat is a press in the
# same direction within 0.33 s, at the pace of the one before (a person tapping is not that
# even) or after a pause like a key's first repeat (0.4 to 0.7 s). Three quick taps stay 5 % each.
# Devices with fewer than 100 levels, or that only brightnessctl may set, jump instead.
#
# 0 %: below the lowest step the built-in panel goes dark (black picture through its gamma, the
# backlight at its minimum; sway: the panel's power off), for a mirrored or second monitor. Only while another monitor is on:
# with the panel alone it stops at 5 %. Up brings it back; so does unplugging the other monitor
# (`displays` runs --check through `dotfiles apply --layout`) and logging in again (--restore).
set -u
# when the key came (first thing: repeats are told apart by their timing)
T0=${EPOCHREALTIME/[.,]/}
T0=$((10#$T0))

STEP=5              # percent per press
MIN=5               # the lowest step with the panel on
REPEAT_US=330000    # a press this soon after the last one (same direction) may repeat a held key
EVEN_US=50000       # ... if its interval is this close to the one before
TAP_US=100000       # a single press glides this long
FRAME_US=20000      # one glide step
FRAME=0.02
SHOW_US=40000       # the capsule and the on-screen bar follow the glide this often

SYS=${DOTFILES_SYSFS:-/sys}    # tests: a fake /sys
# The device dotfiles.conf `backlight` picked (`dotfiles apply`: firmware, then platform, then
# raw interface). Before the first apply: the same choice made here.
DF_BACKLIGHT_DEVICE="" DF_MUTED="#7c6f64"
# shellcheck source=/dev/null
. "${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/theme.sh" 2>/dev/null
if [[ -z $DF_BACKLIGHT_DEVICE && ${DF_BACKLIGHT:-auto} == auto ]]; then
    for want in firmware platform raw; do
        for d in "$SYS"/class/backlight/*; do
            t=""
            read -r t 2>/dev/null < "$d/type" && [[ $t == "$want" ]] && { DF_BACKLIGHT_DEVICE=${d##*/}; break 2; }
        done
    done
    # no panel (a desktop): external monitors over DDC/CI
    [[ -z $DF_BACKLIGHT_DEVICE ]] && command -v ddcutil >/dev/null && compgen -G "/dev/i2c-*" >/dev/null &&
        DF_BACKLIGHT_DEVICE=ddc
fi
DDC=0
if [[ $DF_BACKLIGHT_DEVICE == ddc ]]; then
    command -v ddcutil >/dev/null || { echo ""; exit 0; }
    # (the DDC part below works in percent)
    DDC=1 MAX=100 CURR=0
else
    SYSFS=$SYS/class/backlight/$DF_BACKLIGHT_DEVICE
    [[ -n $DF_BACKLIGHT_DEVICE && $DF_BACKLIGHT_DEVICE != */* && -d $SYSFS ]] || { echo ""; exit 0; }

    read -r CURR < "$SYSFS/brightness"
    read -r MAX < "$SYSFS/max_brightness"
    [[ $CURR =~ ^[0-9]{1,9}$ && $MAX =~ ^[0-9]{1,9}$ ]] && (( MAX > 0 )) || { echo ""; exit 0; }
fi
# the level of the lowest step (0 is off on many devices)
LOW=$(( (MIN * MAX + 50) / 100 ))
(( LOW < 1 )) && LOW=1

# The panel is off: "PERCENT OUTPUT" (the brightness before, the xrandr output). In the state
# directory, not the runtime one: the backlight stays low across logins, the gamma does not.
OFF_FILE=${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/backlight-off

# $1 right-aligned in 4 cells, as wide as 100 %: the bar does not move. No-break spaces: the bars
# and polybar-msg would drop plain ones at the start.
field() { local s; printf -v s '%4s' "$1"; printf '%s\n' "${s// /$'\xc2\xa0'}"; }

percent() { P=$(( ($1 * 100 + MAX / 2) / MAX )); }
now_us() { local t=${EPOCHREALTIME/[.,]/}; NOW=$((10#$t)); }

# Direct write needs the udev rule (group video); else brightnessctl (logind), for this device
write_raw() {
    { echo "$1" > "$SYSFS/brightness"; } 2>/dev/null ||
        brightnessctl -q -d "$DF_BACKLIGHT_DEVICE" set "$1" >/dev/null 2>&1
}

# The capsule and the on-screen bar for level $1, "off" while the panel is dark. In the
# background (callers `wait` where the order matters); the lock descriptors stay here.
show() {
    local text summary value
    if [[ -e $OFF_FILE ]]; then
        text="%{F$DF_MUTED}$(field off)%{F-}" summary="󰃠  Display off" value=0
    else
        percent "$1"
        value=$P text=$(field "$P%") summary="󰃠  Brightness  $P%"
    fi
    capsule "$text" 8>&- 9>&- &
    notify-send -a osd -u low -h string:x-dunst-stack-tag:brightness -h "int:value:$value" \
        "$summary" >/dev/null 2>&1 8>&- 9>&- &
}

# The capsule's new text: the push FIFO of the bar module (polybar-watch --push backlight; <> never
# blocks on a FIFO)
capsule() {
    local fifo=${XDG_RUNTIME_DIR:-}/polybar-push/backlight fd
    [[ -n ${XDG_RUNTIME_DIR:-} && -p $fifo && -O $fifo ]] || return 0
    exec {fd}<>"$fifo" || return 0
    printf '@@show %s\n' "$1" >&"$fd"
    exec {fd}<&-
}

# The built-in panel's output (eDP, LVDS, DSI) -> PANEL; OTHERS: other monitors are on
panel_outputs() {
    local name rest
    PANEL="" OTHERS=0
    if [[ -n ${WAYLAND_DISPLAY-} ]]; then
        command -v swaymsg >/dev/null || return 1
        # "Output eDP-1 'Make Model Serial' (focused)", "(disabled)" when off
        while read -r name rest; do
            [[ $name == Output ]] || continue
            name=${rest%% *}
            [[ $rest == *"(disabled)"* ]] && continue
            if [[ $name =~ ^(eDP|LVDS|DSI) && -z $PANEL ]]; then PANEL=$name; else OTHERS=1; fi
        done < <(swaymsg -p -t get_outputs 2>/dev/null)
        [[ -n $PANEL ]]
        return
    fi
    [[ -n ${DISPLAY-} ]] && command -v xrandr >/dev/null || return 1
    while read -r name rest; do
        [[ $rest == connected* && $name =~ ^(eDP|LVDS|DSI) && -z $PANEL ]] && PANEL=$name
    done < <(xrandr --current 2>/dev/null)
    [[ -n $PANEL ]] || return 1
    # RandR monitors in use ("0: +*eDP 1920/309x1080/174+0+0  eDP"); a mirror counts too
    while read -r _ _ _ name; do
        [[ -n $name && $name != "$PANEL" ]] && OTHERS=1
    done < <(xrandr --listactivemonitors 2>/dev/null | tail -n +2)
    return 0
}

panel_on() {
    local out=""
    read -r _ out 2>/dev/null < "$OFF_FILE"
    [[ $out =~ ^[A-Za-z0-9-]+$ ]] || { panel_outputs; out=$PANEL; }
    if [[ -n ${WAYLAND_DISPLAY-} ]]; then
        [[ -n $out ]] && swaymsg output "$out" power on >/dev/null 2>&1
    elif [[ -n $out && -n ${DISPLAY-} ]]; then
        xrandr --output "$out" --brightness 1 >/dev/null 2>&1
    fi
    rm -f "$OFF_FILE"
}

# A private directory for the state and the locks -> RUN
private_run() {
    if [[ -n ${XDG_RUNTIME_DIR:-} && -d $XDG_RUNTIME_DIR && -O $XDG_RUNTIME_DIR ]]; then
        RUN=$XDG_RUNTIME_DIR
    else
        RUN=${XDG_CACHE_HOME:-$HOME/.cache}/backlight
        mkdir -p -m 700 "$RUN" 2>/dev/null && [[ -O $RUN ]] || return 1
    fi
    STATE=$RUN/backlight.state
}

# The last press: "TARGET_LEVEL TIME_US DIRECTION GLIDE_END_US REPEATS INTERVAL_US"
read_state() {
    local tg="" t="" d="" u="" n="" i=""
    read -r tg t d u n i 2>/dev/null < "$STATE"
    if [[ $tg =~ ^[0-9]{1,9}$ && $t =~ ^[0-9]{1,18}$ && $u =~ ^[0-9]{1,18}$ && $n =~ ^[0-9]{1,4}$ &&
          $i =~ ^[0-9]{1,9}$ ]] && (( tg <= MAX )); then
        TARGET=$tg PRESSED=$t DIR=$d UNTIL=$u REPEATS=$n INTERVAL=$i
    else
        TARGET="" PRESSED=0 DIR="" UNTIL=0 REPEATS=0 INTERVAL=0
    fi
}

# Glides to the target of the last press, so that it arrives at the press's glide end, and
# shows the way. One glide at a time; it takes up new targets while it runs.
animate() {
    local sfd cur prev=-1 frames move shown=0 n=0
    exec 8>>"$RUN/backlight-anim.lock"
    flock -n 8 || return 0
    # a read that never gets data: sleeps without starting a process per frame
    exec {sfd}<> <(:)
    while (( n++ < 500 )); do      # (10 s at most)
        read_state
        [[ -n $TARGET ]] || break
        read -r cur < "$SYSFS/brightness" || break
        [[ $cur =~ ^[0-9]{1,9}$ ]] || break
        # there, or the last write did not take (no permission any more)
        (( cur == TARGET || cur == prev )) && break
        prev=$cur
        now_us
        frames=$(( (UNTIL - NOW) / FRAME_US ))
        (( frames < 1 )) && frames=1
        # the rest of the way in equal steps until the end time
        move=$(( (TARGET - cur) / frames ))
        (( move == 0 )) && move=$(( TARGET > cur ? 1 : -1 ))
        write_raw $(( cur + move ))
        if (( NOW - shown >= SHOW_US )); then
            show $(( cur + move ))
            shown=$NOW
        fi
        read -r -t "$FRAME" -u "$sfd" _
    done
    exec {sfd}<&-
    # the final value last: after the ones still on their way
    wait
    read -r cur < "$SYSFS/brightness" && show "$cur" && wait
    exec 8>&-
    # a press that came while this glide was ending found the lock taken: go on for it
    read_state
    [[ -n $TARGET ]] && read -r cur < "$SYSFS/brightness" && (( cur != TARGET && cur != prev )) && animate
    return 0
}

press() {
    local dir=$1 base dt=-1 n=0 step=$STEP speed dur=$TAP_US new p
    exec 9>>"$RUN/backlight.lock"
    flock 9
    read_state
    # (read again: this press may have waited for the one before)
    read -r CURR < "$SYSFS/brightness"
    [[ $CURR =~ ^[0-9]{1,9}$ ]] || return 0
    # from the target of the last press while it is fresh (else from the real value: another
    # program may have changed it since)
    base=$CURR
    [[ -n $TARGET ]] && (( T0 - PRESSED < 1000000 )) && base=$TARGET
    [[ $DIR == "$dir" ]] && (( T0 > PRESSED )) && dt=$(( T0 - PRESSED ))
    if [[ -z ${WHEEL-} ]] && (( dt >= 0 && dt <= REPEAT_US )); then
        n=1
        if (( REPEATS )); then
            (( (dt > INTERVAL ? dt - INTERVAL : INTERVAL - dt) <= EVEN_US )) && n=$(( REPEATS + 1 ))
        elif (( INTERVAL >= 400000 && INTERVAL <= 700000 )); then
            n=3
        fi
    fi
    if (( n >= 2 )); then
        # a held key: percent per second 20, 40, 60, 80, then 100, times its interval, 5 % steps
        speed=$(( n >= 6 ? 100 : 20 * (n - 1) ))
        step=$(( (speed * dt / 100000 + 25) / 50 * 5 ))
        (( step < STEP )) && step=$STEP
        (( step > 25 )) && step=25
    fi
    if (( dt >= 0 && dt < 700000 )); then
        # until just after the next press would come (this bridges the firmware's first pause too)
        dur=$(( dt * 5 / 4 ))
        (( dur < 40000 )) && dur=40000
        (( dur > 300000 )) && dur=300000
    fi
    percent "$base"
    p=$P
    if [[ $dir == set ]]; then
        [[ -e $OFF_FILE ]] && panel_on
        new=$(( (SET * MAX + 50) / 100 ))
        (( new < LOW )) && new=$LOW
    elif [[ $dir == up ]]; then
        if [[ -e $OFF_FILE ]]; then
            panel_on
            new=$LOW
        else
            p=$(( (p + step) / 5 * 5 ))
            (( p > 100 )) && p=100
            new=$(( (p * MAX + 50) / 100 ))
            (( new <= base )) && new=$(( base + 1 ))
            (( new > MAX )) && new=$MAX
        fi
    elif [[ -e $OFF_FILE ]]; then
        # off already: stays off while another monitor is on (else the panel comes back)
        if panel_outputs && (( OTHERS )); then
            new=0 dur=150000
        else
            panel_on
            new=$LOW
        fi
    elif (( base <= LOW )) && panel_outputs && (( OTHERS )); then
        # below the lowest step: the panel off, while another monitor shows the desktop
        mkdir -p "${OFF_FILE%/*}"
        printf '%s %s\n' "$p" "$PANEL" > "$OFF_FILE"
        if [[ -n ${WAYLAND_DISPLAY-} ]]; then
            # sway: the panel's power off (it keeps its workspaces and its place in the layout)
            swaymsg output "$PANEL" power off >/dev/null 2>&1
        else
            xrandr --output "$PANEL" --brightness 0 >/dev/null 2>&1
        fi
        new=0 dur=150000
    else
        p=$(( (p - step + 4) / 5 * 5 ))
        new=$(( (p * MAX + 50) / 100 ))
        (( new >= base )) && new=$(( base - 1 ))
        (( new < LOW )) && new=$LOW
        (( new > base )) && new=$base
    fi
    (( dt >= 0 && dt < 10000000 )) || dt=0
    printf '%s %s %s %s %s %s\n' "$new" "$T0" "$dir" $(( T0 + dur )) "$n" "$dt" > "$STATE"
    if (( GLIDE )); then
        # the glide outlives this press (with one running already, it takes up the new target)
        animate 9>&- </dev/null >/dev/null 2>&1 &
    else
        write_raw "$new"
        show "$new"
        wait
    fi
}

# ── External monitors over DDC/CI (ddcutil) ─────────────────────────────────────────
# VCP feature 0x10 (brightness, 0-100) on every monitor that answers. A command takes about
# 0.15 s, so the buses and the last value are kept in the runtime directory, the capsule shows
# the new value at once, and one writer in the background sends only the latest target: a held
# key does not queue up dozens of writes. No glide and no "off" (an external monitor at 0 % is
# still on). Monitors whose maximum is not 100 get the percentage as is.
DDC_TTL_US=10000000     # the monitor's own buttons may have changed it: read again after 10 s
# ddcutil waits between the I2C steps as the DDC/CI spec says; half of that is enough for current
# monitors (20 of 20 write/read cycles right) and takes 0.16 instead of 0.21 s per write, 0.18
# instead of 0.34 s per read. --skip-ddc-checks: the monitor answered when it was detected.
DDC_OPTS=(--skip-ddc-checks --sleep-multiplier 0.5)

# The I2C bus numbers of the DDC monitors -> BUSES (cached; "fresh": ask ddcutil again)
ddc_buses() {
    local f=$RUN/backlight-ddc.buses line ok=0
    BUSES=()
    [[ ${1-} != fresh && -s $f ]] && read -ra BUSES < "$f"
    if (( ! ${#BUSES[@]} )); then
        # "Display 1" / "   I2C bus:  /dev/i2c-4" ("Invalid display": no DDC)
        while read -r line; do
            case $line in
                Display*) ok=1 ;;
                Invalid*|Phantom*) ok=0 ;;
                "I2C bus:"*) (( ok )) && [[ $line =~ /dev/i2c-([0-9]+) ]] && BUSES+=("${BASH_REMATCH[1]}") ;;
            esac
        done < <(ddcutil detect --terse 2>/dev/null)
        echo "${BUSES[*]}" > "$f"
    fi
    (( ${#BUSES[@]} ))
}

ddc_store() {
    now_us
    printf '%s %s\n' "$1" "$NOW" > "$RUN/backlight-ddc.value"
    printf '%s\n' "$1" > "$RUN/backlight-ddc.last"
}

# The event source of the bar module: a monitor was plugged in, went or came back (udev), or the
# last question got no answer: again after 2, 4, 8 ... 60 s until there is one. The monitor
# itself is never polled while all is well.
ddc_events() {
    local udev="" fd wait_s=2 rc
    trap '[[ -n $udev ]] && kill "$udev" 2>/dev/null' EXIT
    trap 'exit 0' TERM INT HUP PIPE
    exec {fd}< <(exec udevadm monitor --kernel --subsystem-match=drm 2>/dev/null)
    udev=$!
    while :; do
        IFS= read -r -t "$wait_s" _ <&"$fd"
        rc=$?
        if (( rc == 0 )); then
            # the monitor needs a moment; one question for the whole burst
            sleep 2
            while IFS= read -r -t 0.1 _ <&"$fd"; do :; done
            rm -f "$RUN/backlight-ddc.value"
            echo
            wait_s=4
            continue
        fi
        # (udevadm ended: polybar-watch starts this again)
        (( rc > 128 )) || exit 0
        if [[ -e $RUN/backlight-ddc.value ]]; then
            wait_s=60
        else
            echo
            (( wait_s = wait_s >= 60 ? 4 : wait_s * 2, wait_s > 60 )) && wait_s=60
        fi
    done
}

# The brightness -> VAL: the stored value while it is fresh, else the first monitor's
ddc_get() {
    local v="" t="" try
    read -r v t 2>/dev/null < "$RUN/backlight-ddc.value"
    now_us
    if [[ $v =~ ^[0-9]{1,3}$ && $t =~ ^[0-9]{1,18}$ ]] && (( NOW - t < DDC_TTL_US )); then
        VAL=$v
        return 0
    fi
    for try in cached fresh; do
        ddc_buses "$try" || return 1
        # "VCP 10 C 50 100"
        read -r _ _ _ v _ < <(ddcutil --bus "${BUSES[0]}" "${DDC_OPTS[@]}" getvcp 10 --terse 2>/dev/null)
        [[ $v =~ ^[0-9]{1,3}$ ]] && { VAL=$v; ddc_store "$v"; return 0; }
    done
    return 1
}

# Sends the latest target to all monitors until it stays the same
ddc_writer() {
    local tg="" sent=-1 b ok
    exec 8>>"$RUN/backlight-ddc-write.lock"
    flock -n 8 || return 0
    while read -r tg _ 2>/dev/null < "$RUN/backlight-ddc.target" &&
          [[ $tg =~ ^[0-9]{1,3}$ ]] && (( tg != sent )); do
        ok=0
        ddc_buses && for b in "${BUSES[@]}"; do
            ddcutil --bus "$b" "${DDC_OPTS[@]}" --noverify setvcp 10 "$tg" >/dev/null 2>&1 && ok=1
        done
        # none answered: the monitors changed, look again once
        (( ok )) || { ddc_buses fresh && for b in "${BUSES[@]}"; do
            ddcutil --bus "$b" "${DDC_OPTS[@]}" --noverify setvcp 10 "$tg" >/dev/null 2>&1
        done; }
        sent=$tg
        ddc_store "$tg"
    done
    exec 8>&-
    # a press that came while this writer was ending found the lock taken: go on for it
    read -r tg _ 2>/dev/null < "$RUN/backlight-ddc.target"
    [[ $tg =~ ^[0-9]{1,3}$ ]] && (( tg != sent )) && ddc_writer
    return 0
}

ddc_press() {
    local tg="" t="" base p
    exec 9>>"$RUN/backlight.lock"
    flock 9
    # from the target of the last press while it is fresh (it may not be sent yet)
    read -r tg t 2>/dev/null < "$RUN/backlight-ddc.target"
    if [[ $tg =~ ^[0-9]{1,3}$ && $t =~ ^[0-9]{1,18}$ ]] && (( T0 - t < 1000000 )); then
        base=$tg
    else
        ddc_get || return 0
        base=$VAL
    fi
    if [[ $1 == set ]]; then
        p=$SET
    elif [[ $1 == up ]]; then
        p=$(( (base + STEP) / 5 * 5 ))
        (( p > 100 )) && p=100
    else
        p=$(( (base - STEP + 4) / 5 * 5 ))
        (( p < 0 )) && p=0
    fi
    printf '%s %s\n' "$p" "$T0" > "$RUN/backlight-ddc.target"
    exec 9>&-
    ddc_writer </dev/null >/dev/null 2>&1 &
    show "$p"
}

SET=${2-}
[[ ${1-} != set || $SET =~ ^(100|[1-9]?[0-9])$ ]] || exit 2

if (( DDC )); then
    rm -f "$OFF_FILE"
    case "${1:-}" in
        up|down|set)
            private_run || exit 1
            ddc_press "$1"
            ;;
        --check)
            # a monitor change: find the monitors again on the next use
            private_run && rm -f "$RUN/backlight-ddc.buses" "$RUN/backlight-ddc.value"
            ;;
        --restore) ;;
        --events) private_run && ddc_events ;;
        *)
            private_run || { echo ""; exit 0; }
            if ddc_get; then
                field "$VAL%"
            else
                # no answer (asleep, just switched on, busy): the last value stays in the bar, and
                # without a value file --events has it asked again
                rm -f "$RUN/backlight-ddc.value"
                VAL=""
                read -r VAL 2>/dev/null < "$RUN/backlight-ddc.last"
                [[ $VAL =~ ^[0-9]{1,3}$ ]] && field "$VAL%" || echo ""
            fi
            ;;
    esac
    exit 0
fi

case "${1:-}" in
    up|down|set)
        [[ ${2-} == --wheel ]] && WHEEL=1
        private_run || exit 1
        # gliding needs many fine levels and a direct write
        GLIDE=0
        (( MAX >= 100 )) && [[ -w $SYSFS/brightness ]] && GLIDE=1
        press "$1"
        ;;
    # (the keys push every change of a built-in panel themselves)
    --events) exec sleep infinity ;;
    --check|--restore)
        [[ -e $OFF_FILE ]] || exit 0
        if [[ $1 == --check ]]; then
            panel_outputs || exit 0
            (( OTHERS )) && exit 0
        fi
        read -r was _ 2>/dev/null < "$OFF_FILE"
        [[ ${was-} =~ ^[0-9]{1,3}$ ]] && (( was >= MIN && was <= 100 )) || was=$MIN
        panel_on
        new=$(( (was * MAX + 50) / 100 ))
        (( new < LOW )) && new=$LOW
        write_raw "$new"
        private_run && rm -f "$STATE"
        capsule "$(field "$was%")"
        ;;
    *)
        percent "$CURR"
        if [[ -e $OFF_FILE ]]; then echo "%{F$DF_MUTED}$(field off)%{F-}"; else field "$P%"; fi
        ;;
esac
