# shellcheck shell=bash
# install/steps.sh  ·  the steps of the installation. For every step:
#   plan_<step> [MODULE]  fills PLAN with what it would do ("!" in front: a warning) and
#                          returns 1 if there is nothing to do; MODULE limits it to one module
#   run_<step>            does it; runs in the background, output in the log (lib.sh protocol)

STEP_ORDER=(update packages upstream font btconf services swcursor kms nvclock pointer backlight ddc gamelimits gamemode zram sunshine firewall docker alsa shell links firefox mail mpris githook theme nvim dualboot othersys fixes kernel backup health login autostart network)

declare -A STEP_TITLE=(
    [update]="System update"  [packages]="Packages"        [font]="Font"   [upstream]="From upstream"
    [btconf]="Bluetooth settings"  [services]="Services"     [swcursor]="Mouse pointer"   [pointer]="Mouse settings"
    [kms]="NVIDIA for Wayland"  [nvclock]="GPU minimum clock"  [docker]="Docker"  [firewall]="Firewall"  [sunshine]="Sunshine"
    [backlight]="Backlight"    [ddc]="Monitor brightness"  [gamelimits]="Game limits"  [gamemode]="GameMode"  [zram]="Compressed swap"
    [alsa]="ALSA to PipeWire" [shell]="Login shell"        [links]="Links"
    [firefox]="Firefox"       [mail]="neomutt"             [mpris]="mpv MPRIS"  [githook]="git push check"
    [theme]="Theme"           [nvim]="Neovim plugins"      [backup]="Backup"  [health]="Health watch"  [login]="Login screen"  [autostart]="Start on login"
    [network]="NetworkManager" [kernel]="Custom kernel"
    [dualboot]="Dual boot"    [othersys]="Second system"  [fixes]="Hardware fixes"
)
# width of the title column in plans: the longest title and two spaces
STEP_KW=0
for _t in "${STEP_TITLE[@]}"; do (( ${#_t} + 2 > STEP_KW )) && STEP_KW=$(( ${#_t} + 2 )); done
unset _t
# share of the whole installation, for the progress bar
declare -A STEP_WEIGHT=(
    [update]=12 [packages]=40 [upstream]=6 [font]=4 [btconf]=1 [services]=1 [swcursor]=1 [kms]=1 [nvclock]=1 [pointer]=1 [backlight]=1 [ddc]=1 [gamelimits]=1 [gamemode]=1 [zram]=1 [sunshine]=1 [firewall]=1 [docker]=2 [alsa]=1
    [shell]=1 [links]=3 [firefox]=3 [mail]=1 [mpris]=1 [githook]=1 [theme]=5 [nvim]=14 [dualboot]=2 [othersys]=20 [fixes]=1 [kernel]=30 [backup]=1 [health]=1 [login]=1 [autostart]=1 [network]=3
)
declare -A STEP_ROOT=( [update]=1 [packages]=1 [upstream]=1 [btconf]=1 [services]=1 [swcursor]=1 [kms]=1 [nvclock]=1 [pointer]=1 [backlight]=1 [ddc]=1 [gamelimits]=1 [gamemode]=1 [zram]=1 [sunshine]=1 [firewall]=1 [docker]=1 [alsa]=1 [shell]=1 [network]=1 [backup]=1 [health]=1 [login]=1 [kernel]=1 [dualboot]=1 [othersys]=1 [fixes]=1 )

plan_step() {
    PLAN=()
    "plan_$1" "${2-}"
}

# ── System update ─────────────────────────────────────────────────────────────────

plan_update() {
    case $PM in
        xbps)   PLAN=("sync the repositories, update xbps, then every installed package") ;;
        pacman) PLAN=("pacman -Syu: sync the repositories and update every installed package") ;;
        apt)    PLAN=("apt-get update, then full-upgrade: every installed package") ;;
        dnf)    PLAN=("dnf upgrade --refresh: every installed package") ;;
        apk)    PLAN=("apk update, then apk upgrade: every installed package") ;;
    esac
    case ${UPDATES-} in
        ""|0) ;;
        1) PLAN+=("1 update is known from the last sync") ;;
        *) PLAN+=("$UPDATES updates are known from the last sync") ;;
    esac
    return 0
}

run_update() {
    detail "syncing the repositories"
    pm_sync || return 1
    pm_upgrade
}

# ── Packages ──────────────────────────────────────────────────────────────────────

plan_packages() {
    PLAN=()
    apk_community_off && PLAN+=("enable the community repository in /etc/apk/repositories (i3, polybar, ...)")
    (( ${#SM[@]} )) && PLAN+=("${SM[*]}")
    (( ${#PLAN[@]} ))
}

run_packages() {
    pkg_scan
    sel_pkgs
    local p repos=() rest=()
    if apk_community_off; then
        apk_community_on || return 1
        say "enabled the community repository"
    fi
    for p in "${SM[@]}"; do
        if [[ $p == void-repo-* ]]; then repos+=("$p"); else rest+=("$p"); fi
    done
    # A repository package (nonfree for NVIDIA) has to be installed and synced first
    if (( ${#repos[@]} )); then
        detail "adding ${repos[*]}"
        xbps_install -S "${repos[@]}" || return 1
        as_root xbps-install -S 2>&1 || return 1
    fi
    (( ${#rest[@]} )) || { say "every package is installed"; return 0; }
    detail "syncing the repositories"
    pm_sync || return 1
    # Packages the repository does not have (another architecture, musl, an older release)
    # would stop the whole transaction: leave them out
    pm_dry "${rest[@]}"
    for p in "${TX_UNKNOWN[@]}"; do warn "Package $p is not in the repository, left out"; done
    (( ${#PM_OK[@]} )) || return 1
    say "installing: ${PM_OK[*]}"
    pm_install "${PM_OK[@]}"
}

# ── Font ──────────────────────────────────────────────────────────────────────────

plan_font() {
    font_ok && return 1
    PLAN=("download JetBrainsMono Nerd Font $FONT_VERSION (7 MB, SHA-256 checked) into ${FONT_DIR/#$HOME/\~}")
}

run_font() {
    if font_ok; then say "$FONT_FAMILY is installed"; return 0; fi
    local tmp sum _ n
    tmp=$(mktemp -d) || return 1
    detail "downloading $FONT_VERSION"
    if ! curl -fsSL --proto '=https' --tlsv1.2 --retry 3 --connect-timeout 20 -o "$tmp/font.tar.xz" "$FONT_URL"; then
        rm -rf "$tmp"; return 1
    fi
    read -r sum _ < <(sha256sum "$tmp/font.tar.xz")
    if [[ $sum != "$FONT_SHA256" ]]; then
        say "SHA-256 does not match: $sum (expected $FONT_SHA256)"
        rm -rf "$tmp"; return 1
    fi
    detail "unpacking"
    mkdir -p "$tmp/x" "$FONT_DIR" || { rm -rf "$tmp"; return 1; }
    # the font with its full width icons ("Nerd Font"), not the Mono and Propo variants
    if ! tar -xJf "$tmp/font.tar.xz" -C "$tmp/x" --wildcards 'JetBrainsMonoNerdFont-*.ttf' OFL.txt; then
        rm -rf "$tmp"; return 1
    fi
    install -m644 "$tmp"/x/* "$FONT_DIR"/ || { rm -rf "$tmp"; return 1; }
    rm -rf "$tmp"
    detail "updating the font cache"
    fc-cache -f "$FONT_DIR" >/dev/null 2>&1
    n=("$FONT_DIR"/*.ttf)
    say "installed ${#n[@]} fonts into $FONT_DIR"
}

# ── Bluetooth settings (bluetooth) ────────────────────────────────────────────────

# Xbox controllers (Bluetooth LE) pair and then disconnect every two seconds with the defaults of BlueZ, at
# least with the common Realtek RTL8761BU sticks. The settings are those of the xpadneo troubleshooting guide:
# the controller wants identity information (Privacy), and short connection intervals keep the input fluent.
# JustWorksRepairing: a controller that was paired elsewhere in between may pair again (bt-agent confirms it).
BT_CONF=$SYSROOT/etc/bluetooth/main.conf
BT_SETTINGS=(General:Privacy=device General:JustWorksRepairing=confirm LE:MinConnectionInterval=7
    LE:MaxConnectionInterval=9 LE:ConnectionLatency=0 LE:ConnectionSupervisionTimeout=200)

# main.conf with BT_SETTINGS -> stdout: replaces the line of a key, also a commented one, in its section
bt_conf() {
    printf '%s\n' "${BT_SETTINGS[@]}" | awk '
        function rest(   k) { for (k in want) if (index(k, section SUBSEP) == 1) { print substr(k, length(section) + 2) " = " want[k]; delete want[k] } }
        NR == FNR { i = index($0, ":"); e = index($0, "="); want[substr($0, 1, i - 1), substr($0, i + 1, e - i - 1)] = substr($0, e + 1); next }
        /^\[/ { rest(); section = $0; gsub(/[][]|[ \t\r]+$/, "", section) }
        {
            key = $0; sub(/^#?[ \t]*/, "", key)
            if (key ~ /^[A-Za-z]+[ \t]*=/) {
                sub(/[ \t]*=.*/, "", key)
                if ((section, key) in want) { print key " = " want[section, key]; delete want[section, key]; next }
            }
            print
        }
        END { rest() }' - "$BT_CONF"
}

plan_btconf() {
    PLAN=()
    [[ -r $BT_CONF ]] || { PLAN=("settings for Xbox controllers in $BT_CONF, once BlueZ is installed"); return 0; }
    [[ $(bt_conf) == "$(<"$BT_CONF")" ]] && return 1
    PLAN=("settings for Xbox controllers in $BT_CONF (without them they disconnect every few seconds)")
}

run_btconf() {
    local new
    [[ -r $BT_CONF ]] || { warn "$BT_CONF is missing: no settings for Xbox controllers"; return 0; }
    new=$(bt_conf) && [[ -n $new ]] || return 1
    [[ $new == "$(<"$BT_CONF")" ]] && { say "already set"; return 0; }
    printf '%s\n' "$new" | as_root tee "$BT_CONF" >/dev/null || return 1
    say "changed $BT_CONF (from the next start of Bluetooth: a restart now would cut the headphones off)"
    need_reboot
}

# ── Services ──────────────────────────────────────────────────────────────────────

# Services of the selection (or of module $1) that are not enabled yet -> SVC (their names in this
# init system; openrc: name:runlevel)
services_todo() {
    local m s want=()
    for m in core bluetooth; do
        [[ -n ${1-} && $1 != "$m" ]] && continue
        [[ -z ${1-} ]] && ! (( ${SEL[$m]:-0} )) && continue
        case $m in
            # runit: D-Bus starts elogind (see elogind_twice)
            core)      want+=(dbus); [[ $INIT == runit ]] || want+=(elogind) ;;
            bluetooth) want+=(bluetooth) ;;
        esac
    done
    SVC=()
    for s in "${want[@]}"; do
        svc_name "$s"
        [[ -n $_SN ]] || continue
        svc_enabled "$_SN" && continue
        SVC+=("$_SN")
    done
    # Alpine: Xorg finds keyboards and mice through udev (mdev is the default there)
    if [[ $INIT == openrc && ( -z ${1-} || $1 == core ) ]] && svc_exists udev; then
        for s in udev:sysinit udev-trigger:sysinit udev-settle:sysinit udev-postmount:default; do
            svc_enabled "${s%:*}" || SVC+=("$s")
        done
    fi
}

# With the elogind service of runit enabled, two start elogind at boot: runit, and D-Bus for the first
# program that asks for it. When D-Bus is faster, the service fails every second until shutdown ("elogind
# is already running" on the console and in the log). So D-Bus alone does it. The file `down` keeps runit from
# starting the service at the next boot; removing the service now could end the running session.
elogind_twice() {
    [[ $INIT == runit ]] && svc_enabled elogind && [[ ! -e $SV_DIR/elogind/down ]]
}

plan_services() {
    services_todo "${1-}"
    PLAN=()
    (( ${#SVC[@]} )) && PLAN=("enable ${SVC[*]%%:*}")
    [[ -z ${1-} || $1 == core ]] && elogind_twice && PLAN+=("leave the start of elogind to D-Bus (from the next boot; runit and D-Bus both start it)")
    (( ${#PLAN[@]} ))
}

# Waits until runit reports service $1 as running (runsvdir picks a new link up within 5 s)
wait_service() {
    local end=$(( SECONDS + 20 ))
    [[ $INIT == runit ]] && command -v sv >/dev/null || return 0
    while (( SECONDS < end )); do
        as_root sv -w 2 check "$RUNSV_DIR/$1" >/dev/null 2>&1 && return 0
        sleep 1
    done
    return 1
}

run_services() {
    local s name changed=0
    if elogind_twice; then
        as_root touch "$SV_DIR/elogind/down" || return 1
        say "D-Bus alone starts elogind from the next boot"
        changed=1
    fi
    services_todo
    for s in "${SVC[@]}"; do
        name=${s%%:*}
        if ! svc_exists "$name"; then
            warn "Service $name is not installed"
            continue
        fi
        if [[ $s == *:* ]]; then svc_enable "$name" "${s#*:}"; else svc_enable "$name"; fi || return 1
        say "enabled $name"
        changed=1
        if [[ $name == dbus ]]; then
            detail "waiting for D-Bus"
            wait_service dbus || warn "D-Bus did not start within 20 s"
        fi
    done
    (( changed )) && need_reboot
    (( ${#SVC[@]} )) || say "every service is enabled"
    return 0
}

# ── Mouse pointer (graphics) ──────────────────────────────────────────────────────

# An earlier version of this installer made Xorg draw the pointer in software on every monitor.
# Xorg does that by itself on a scaled monitor; everywhere else it only made the pointer flicker
# and turned page flips off (tearing). Removed again.
SWCURSOR_CONF=$SYSROOT/etc/X11/xorg.conf.d/20-dotfiles-swcursor.conf

plan_swcursor() {
    PLAN=()
    [[ -e $SWCURSOR_CONF ]] || return 1
    PLAN=("remove ${SWCURSOR_CONF#"$SYSROOT"} (software pointer of an earlier version: it flickered; after logging in again)")
}

run_swcursor() {
    [[ -e $SWCURSOR_CONF ]] || { say "no software pointer configured"; return 0; }
    as_root rm -f -- "$SWCURSOR_CONF" || return 1
    say "removed $SWCURSOR_CONF"
    note "Mouse pointer: log in again, the graphics card draws it again (no more flickering)."
}

# ── NVIDIA for Wayland (graphics) ─────────────────────────────────────────────────

# sway runs on the proprietary driver only with its kernel mode setting, which the driver leaves
# off (Arch's package switches it on, Void's does not). fbdev: the console on the driver's own
# framebuffer (since 545; the 470 driver does not know it).
KMS_CONF=$SYSROOT/etc/modprobe.d/dotfiles-nvidia-drm.conf

kms_line() {
    _KL="options nvidia_drm modeset=1"
    [[ $NVIDIA_DRIVER != nvidia470 ]] && _KL+=" fbdev=1"
}

plan_kms() {
    PLAN=()
    nvidia_kms || return 1
    kms_line
    grep -qsxF "$_KL" "$KMS_CONF" && return 1
    PLAN=("${KMS_CONF#"$SYSROOT"}: $_KL (sway needs it; after a restart)")
}

run_kms() {
    local tmp
    nvidia_kms || { say "not needed"; return 0; }
    kms_line
    grep -qsxF "$_KL" "$KMS_CONF" && { say "${KMS_CONF#"$SYSROOT"} is set up"; return 0; }
    tmp=$(mktemp) || return 1
    printf '%s\n' "# dotfiles install.sh: kernel mode setting for Wayland (sway)" "$_KL" > "$tmp"
    as_root install -D -m644 "$tmp" "$KMS_CONF" || { rm -f "$tmp"; return 1; }
    rm -f "$tmp"
    say "wrote $KMS_CONF"
    need_reboot
}

# ── GPU minimum clock (graphics) ──────────────────────────────────────────────────

# The proprietary driver lets an idle GPU drop to its lowest power state (P8, ~200 MHz). From there
# it ramps up too slowly for a window that is moved or resized: the desktop stutters. At boot the
# GPU gets a minimum clock (P5, about 5 W more, the fans stay off), up to its maximum as before.
# Desktop PCs with a GPU of the driver `nvidia` (GTX 16xx, RTX 20xx and newer; older ones cannot
# lock clocks); runit runs /etc/rc.local at every boot.
RC_LOCAL=$SYSROOT/etc/rc.local
NVCLOCK_LINE='nvidia-smi -lgc 1200,$(nvidia-smi --query-gpu=clocks.max.graphics --format=csv,noheader,nounits | head -n 1) >/dev/null 2>&1  # dotfiles: GPU minimum clock (smooth desktop)'

nvclock_wanted() {
    nvidia_prop && [[ $NVIDIA_DRIVER == nvidia && $INIT == runit && -z $BACKLIGHT ]]
}

plan_nvclock() {
    PLAN=()
    nvclock_wanted || return 1
    grep -qsxF "$NVCLOCK_LINE" "$RC_LOCAL" && return 1
    PLAN=("${RC_LOCAL#"$SYSROOT"}: GPU minimum clock 1200 MHz at every boot (no stutter when moving windows; about 5 W)")
    grep -qs 'nvidia-smi -lgc' "$RC_LOCAL" && PLAN+=("replaces the nvidia-smi -lgc line that is in there")
    return 0
}

run_nvclock() {
    local tmp
    nvclock_wanted || { say "not needed"; return 0; }
    grep -qsxF "$NVCLOCK_LINE" "$RC_LOCAL" && { say "${RC_LOCAL#"$SYSROOT"} sets the minimum clock"; return 0; }
    tmp=$(mktemp) || return 1
    if [[ -f $RC_LOCAL ]]; then
        grep -v 'nvidia-smi -lgc' "$RC_LOCAL" > "$tmp"
    else
        printf '#!/bin/sh\n' > "$tmp"
    fi
    printf '%s\n' "$NVCLOCK_LINE" >> "$tmp"
    as_root install -D -m755 "$tmp" "$RC_LOCAL" || { rm -f "$tmp"; return 1; }
    rm -f "$tmp"
    say "${RC_LOCAL#"$SYSROOT"}: GPU minimum clock at every boot"
    # now too (the driver may only be loaded after a restart)
    if as_root sh -c "$NVCLOCK_LINE" && nvidia-smi --query-gpu=clocks.gr --format=csv,noheader >/dev/null 2>&1; then
        say "GPU minimum clock set"
    else
        need_reboot
    fi
    return 0
}

# ── Mouse settings (core) ─────────────────────────────────────────────────────────

# Mouse and touchpad settings come from dotfiles.conf now (scripts/input-setup, as the user). An
# earlier version installed this Xorg config for the flat mouse profile: it would override
# `mouse_acceleration = adaptive` at the start of X, so it goes.
POINTER_CONF=$SYSROOT/etc/X11/xorg.conf.d/40-dotfiles-pointer.conf

plan_pointer() {
    PLAN=()
    [[ -z ${1-} || $1 == core ]] || return 1
    grep -qs '"dotfiles pointer"' "$POINTER_CONF" || return 1
    PLAN=("remove ${POINTER_CONF#"$SYSROOT"} (an earlier version's mouse settings; dotfiles.conf has them now)")
}

run_pointer() {
    grep -qs '"dotfiles pointer"' "$POINTER_CONF" || { say "no old mouse config"; return 0; }
    as_root rm -f -- "$POINTER_CONF" || return 1
    say "removed $POINTER_CONF"
}

# ── Backlight (laptop) ────────────────────────────────────────────────────────────

BACKLIGHT_RULE=$SYSROOT/etc/udev/rules.d/90-backlight.rules

plan_backlight() {
    PLAN=()
    same_file "$DOTFILES/config/udev/90-backlight.rules" "$BACKLIGHT_RULE" ||
        PLAN+=("udev rule $BACKLIGHT_RULE: the group video may set the backlight")
    in_group video || PLAN+=("add $USER_NAME to the group video")
    (( ${#PLAN[@]} ))
}

run_backlight() {
    local src=$DOTFILES/config/udev/90-backlight.rules
    if ! same_file "$src" "$BACKLIGHT_RULE"; then
        as_root install -D -m644 "$src" "$BACKLIGHT_RULE" || return 1
        say "installed $BACKLIGHT_RULE"
        as_root udevadm control --reload-rules 2>&1
        as_root udevadm trigger --subsystem-match=backlight --action=add 2>&1
    fi
    if ! in_group video; then
        as_root usermod -aG video "$USER_NAME" || return 1
        say "added $USER_NAME to the group video"
        need_reboot
    fi
    return 0
}

# ── Monitor brightness (desktop) ──────────────────────────────────────────────────

# systemd and runit read /etc/modules-load.d; OpenRC (Alpine) its /etc/modules
I2C_CONF=$SYSROOT/etc/modules-load.d/i2c-dev.conf
OPENRC_MODULES=$SYSROOT/etc/modules

ddc_persistent() {
    if [[ $INIT == openrc ]]; then
        grep -qsxE '[[:space:]]*i2c-dev[[:space:]]*' "$OPENRC_MODULES"
    else
        same_file "$DOTFILES/config/modules-load/i2c-dev.conf" "$I2C_CONF"
    fi
}

plan_ddc() {
    PLAN=()
    if ! ddc_persistent; then
        if [[ $INIT == openrc ]]; then PLAN+=("load i2c-dev at boot ($OPENRC_MODULES)")
        else PLAN+=("load i2c-dev at boot ($I2C_CONF)"); fi
    fi
    [[ -d /sys/module/i2c_dev ]] || PLAN+=("load i2c-dev now (ddcutil reaches the monitors through /dev/i2c-*)")
    (( ${#PLAN[@]} ))
}

run_ddc() {
    if ! ddc_persistent; then
        if [[ $INIT == openrc ]]; then
            as_root sh -c 'echo i2c-dev >> "$1"' sh "$OPENRC_MODULES" || return 1
            say "i2c-dev added to $OPENRC_MODULES"
        else
            as_root install -D -m644 "$DOTFILES/config/modules-load/i2c-dev.conf" "$I2C_CONF" || return 1
            say "installed $I2C_CONF"
        fi
    fi
    if [[ ! -d /sys/module/i2c_dev ]]; then
        as_root modprobe i2c-dev 2>&1 || { warn "modprobe i2c-dev failed: works after a reboot"; need_reboot; }
        # ddcutil's udev rule (uaccess) gives the logged-in user the new /dev/i2c-* devices
        as_root udevadm trigger --subsystem-match=i2c-dev --action=add 2>&1
    fi
    return 0
}

# ── Game limits (games) ───────────────────────────────────────────────────────────

GAMES_SYSCTL=$SYSROOT/etc/sysctl.d/80-games.conf
GAMES_LIMITS=$SYSROOT/etc/security/limits.d/20-nofile.conf

# systemd gives every session 524288 open files already (DefaultLimitNOFILE); elsewhere pam_limits
nofile_needed() {
    [[ $INIT != systemd ]]
}

plan_gamelimits() {
    PLAN=()
    same_file "$DOTFILES/config/sysctl/80-games.conf" "$GAMES_SYSCTL" ||
        PLAN+=("vm.max_map_count = 1048576 ($GAMES_SYSCTL), now and at every boot")
    if nofile_needed && ! same_file "$DOTFILES/config/limits/20-nofile.conf" "$GAMES_LIMITS"; then
        PLAN+=("524288 open files per process ($GAMES_LIMITS), from the next login")
    fi
    (( ${#PLAN[@]} ))
}

run_gamelimits() {
    if ! same_file "$DOTFILES/config/sysctl/80-games.conf" "$GAMES_SYSCTL"; then
        as_root install -D -m644 "$DOTFILES/config/sysctl/80-games.conf" "$GAMES_SYSCTL" || return 1
        as_root sysctl -q -w vm.max_map_count=1048576 2>&1
        say "installed $GAMES_SYSCTL (vm.max_map_count = 1048576)"
    fi
    if nofile_needed && ! same_file "$DOTFILES/config/limits/20-nofile.conf" "$GAMES_LIMITS"; then
        as_root install -D -m644 "$DOTFILES/config/limits/20-nofile.conf" "$GAMES_LIMITS" || return 1
        say "installed $GAMES_LIMITS (open files: 524288 from the next login)"
        need_reboot
    fi
    return 0
}

# ── GameMode (games) ──────────────────────────────────────────────────────────────

EPP_RULE=$SYSROOT/etc/udev/rules.d/91-cpu-epp.rules

plan_gamemode() {
    PLAN=()
    same_file "$DOTFILES/config/udev/91-cpu-epp.rules" "$EPP_RULE" ||
        PLAN+=("udev rule $EPP_RULE: the group gamemode may set the CPU's energy preference")
    in_group gamemode || PLAN+=("add $USER_NAME to the group gamemode")
    (( ${#PLAN[@]} ))
}

run_gamemode() {
    local src=$DOTFILES/config/udev/91-cpu-epp.rules
    if ! same_file "$src" "$EPP_RULE"; then
        as_root install -D -m644 "$src" "$EPP_RULE" || return 1
        say "installed $EPP_RULE"
        as_root udevadm control --reload-rules 2>&1
        as_root udevadm trigger --subsystem-match=cpu --action=add 2>&1
    fi
    if ! in_group gamemode; then
        # the package creates the group (Arch, Debian and Fedora too)
        getent group gamemode >/dev/null || as_root groupadd -r gamemode || return 1
        as_root usermod -aG gamemode "$USER_NAME" || return 1
        say "added $USER_NAME to the group gamemode"
        need_reboot
    fi
    return 0
}

# ── Compressed swap (zram) ────────────────────────────────────────────────────────

ZRAM_SYSCTL=$SYSROOT/etc/sysctl.d/99-zram.conf
ZRAM_GEN_CONF=$SYSROOT/etc/systemd/zram-generator.conf

# The config of the zram tool of this init system: ZSRC (in the repo) and ZDST
zram_conf() {
    ZSRC="" ZDST=""
    case $INIT in
        runit)   ZSRC=$DOTFILES/config/zram/zramen.conf;         ZDST=$SV_DIR/zramen/conf ;;
        systemd) ZSRC=$DOTFILES/config/zram/zram-generator.conf; ZDST=$ZRAM_GEN_CONF ;;
    esac
}

plan_zram() {
    PLAN=()
    zram_conf
    if [[ -z $ZSRC ]]; then
        PLAN=("! no zram setup for $INIT here")
        return 0
    fi
    same_file "$ZSRC" "$ZDST" || PLAN+=("zram: a quarter of the RAM, at most 8 GiB, zstd ($ZDST)")
    [[ $INIT == runit ]] && ! svc_enabled zramen && PLAN+=("enable the service zramen (now and at every boot)")
    same_file "$DOTFILES/config/sysctl/99-zram.conf" "$ZRAM_SYSCTL" ||
        PLAN+=("vm.swappiness = 100, vm.page-cluster = 0 ($ZRAM_SYSCTL)")
    (( ${#PLAN[@]} ))
}

run_zram() {
    local changed=0
    zram_conf
    [[ -n $ZSRC ]] || { warn "No zram setup for $INIT"; return 0; }
    if ! same_file "$ZSRC" "$ZDST"; then
        as_root install -D -m644 "$ZSRC" "$ZDST" || return 1
        say "installed $ZDST"
        changed=1
    fi
    case $INIT in
        runit)
            if ! svc_enabled zramen; then
                svc_exists zramen || { warn "Service zramen is not installed"; return 1; }
                svc_enable zramen || return 1
                say "enabled zramen"
            elif (( changed )); then
                # sets the device up again with the new size (moves what is swapped out back first)
                as_root sv restart "$RUNSV_DIR/zramen" >/dev/null 2>&1 && say "restarted zramen"
            fi ;;
        systemd)
            if (( changed )); then
                as_root systemctl daemon-reload 2>&1
                as_root systemctl restart systemd-zram-setup@zram0.service 2>&1 &&
                    say "zram0 set up" || { warn "zram0 starts after a reboot"; need_reboot; }
            fi ;;
    esac
    if ! same_file "$DOTFILES/config/sysctl/99-zram.conf" "$ZRAM_SYSCTL"; then
        as_root install -D -m644 "$DOTFILES/config/sysctl/99-zram.conf" "$ZRAM_SYSCTL" || return 1
        as_root sysctl -q -p "$ZRAM_SYSCTL" 2>&1
        say "installed $ZRAM_SYSCTL (vm.swappiness = 100, vm.page-cluster = 0)"
    fi
    return 0
}

# ── Sunshine (streaming) ──────────────────────────────────────────────────────────

SUN_RULE=$SYSROOT/etc/udev/rules.d/60-sunshine.rules
SUN_MODULES=$SYSROOT/etc/modules-load.d/sunshine.conf

plan_sunshine() {
    PLAN=()
    sunshine_ok || return 1
    same_file "$DOTFILES/config/udev/60-sunshine.rules" "$SUN_RULE" ||
        PLAN+=("udev rule $SUN_RULE: the logged-in user may create virtual input devices")
    same_file "$DOTFILES/config/modules-load/sunshine.conf" "$SUN_MODULES" ||
        PLAN+=("load uhid now and at every boot ($SUN_MODULES): gamepads")
    (( ${#PLAN[@]} ))
}

run_sunshine() {
    sunshine_ok || { say "not needed"; return 0; }
    as_root install -D -m644 "$DOTFILES/config/udev/60-sunshine.rules" "$SUN_RULE" || return 1
    as_root install -D -m644 "$DOTFILES/config/modules-load/sunshine.conf" "$SUN_MODULES" || return 1
    say "installed $SUN_RULE and $SUN_MODULES"
    as_root udevadm control --reload-rules 2>&1
    as_root modprobe uhid 2>&1 || { warn "modprobe uhid failed: works after a reboot"; need_reboot; }
    as_root udevadm trigger --subsystem-match=misc --action=add 2>&1
    return 0
}

# ── Firewall (firewall) ───────────────────────────────────────────────────────────

NFT_SRC=$DOTFILES/config/nftables/nftables.conf
NFT_CONF=$SYSROOT/etc/nftables.conf

plan_firewall() {
    PLAN=()
    if [[ $DISTRO != void ]]; then
        PLAN=("! only set up on Void: use the firewall of the distribution")
        return 0
    fi
    if ! same_file "$NFT_SRC" "$NFT_CONF"; then
        PLAN+=("firewall rules ${NFT_CONF#"$SYSROOT"}: incoming only ping, and SSH, Steam and Sunshine from the home network")
        [[ -e $NFT_CONF ]] && PLAN+=("keep the rules that are there as ${NFT_CONF#"$SYSROOT"}.before-dotfiles")
    fi
    svc_enabled nftables || PLAN+=("enable the service nftables (now and at every boot)")
    (( ${#PLAN[@]} ))
}

run_firewall() {
    [[ $DISTRO == void ]] || { warn "Firewall: only set up on Void"; return 0; }
    if ! same_file "$NFT_SRC" "$NFT_CONF"; then
        # an error in the rules shows before anything is replaced
        as_root nft -c -f "$NFT_SRC" 2>&1 || { warn "Firewall: the kernel does not take the rules (new kernel? restart first)"; return 1; }
        # the first copy stays: it is the one from before this installer
        if [[ -e $NFT_CONF && ! -e $NFT_CONF.before-dotfiles ]]; then
            as_root cp -p -- "$NFT_CONF" "$NFT_CONF.before-dotfiles" || return 1
        fi
        as_root install -D -m644 "$NFT_SRC" "$NFT_CONF" || return 1
        as_root nft -f "$NFT_CONF" 2>&1 || return 1
        say "installed and loaded $NFT_CONF"
    fi
    if ! svc_enabled nftables; then
        svc_exists nftables || { warn "Service nftables is not installed"; return 1; }
        svc_enable nftables || return 1
        say "enabled nftables"
    fi
    return 0
}

# ── Docker (containers) ───────────────────────────────────────────────────────────

DOCKER_JSON=$SYSROOT/etc/docker/daemon.json
NVIDIA_CDI=$SYSROOT/etc/cdi/nvidia.yaml

# The CDI description names the driver's files with its version: after a driver update it is
# made again (`docker run --gpus` works without it, `--device nvidia.com/gpu=all` needs it)
cdi_current() {
    local v
    [[ -s $NVIDIA_CDI ]] || return 1
    v=$(cat /sys/module/nvidia/version 2>/dev/null) || return 0
    [[ -z $v ]] || grep -qF "$v" "$NVIDIA_CDI"
}

plan_docker() {
    PLAN=()
    svc_enabled docker || PLAN+=("enable the service docker (now and at every boot)")
    in_group docker || PLAN+=("add $USER_NAME to the group docker (docker without sudo, from the next login)")
    if nvidia_prop; then
        grep -qs '"nvidia"' "$DOCKER_JSON" ||
            PLAN+=("the NVIDIA runtime in ${DOCKER_JSON#"$SYSROOT"}: containers get the GPU (--gpus all)")
        cdi_current || PLAN+=("describe the GPU for containers (CDI, ${NVIDIA_CDI#"$SYSROOT"}; again after a driver update)")
    fi
    (( ${#PLAN[@]} ))
}

run_docker() {
    local restart=0
    if nvidia_prop; then
        if ! command -v nvidia-ctk >/dev/null; then
            warn "nvidia-ctk is missing (package nvidia-container-toolkit): containers get no GPU"
        else
            if ! grep -qs '"nvidia"' "$DOCKER_JSON"; then
                as_root nvidia-ctk runtime configure --runtime=docker 2>&1 || return 1
                say "NVIDIA runtime in $DOCKER_JSON"
                restart=1
            fi
            if ! cdi_current; then
                as_root mkdir -p "${NVIDIA_CDI%/*}"
                if as_root nvidia-ctk cdi generate --output="$NVIDIA_CDI" 2>&1; then
                    say "wrote $NVIDIA_CDI"
                else
                    warn "CDI: the NVIDIA driver is not loaded yet; after a restart: ./install.sh modules containers"
                fi
            fi
        fi
    fi
    if ! svc_enabled docker; then
        svc_exists docker || { warn "Service docker is not installed"; return 1; }
        svc_enable docker || return 1
        say "enabled docker"
    elif (( restart )); then
        case $INIT in
            runit)   as_root sv restart "$RUNSV_DIR/docker" >/dev/null 2>&1 ;;
            systemd) as_root systemctl restart docker.service 2>&1 ;;
            openrc)  as_root rc-service docker restart 2>&1 ;;
        esac && say "restarted docker"
    fi
    if ! in_group docker; then
        getent group docker >/dev/null || as_root groupadd -r docker || return 1
        as_root usermod -aG docker "$USER_NAME" || return 1
        say "added $USER_NAME to the group docker (from the next login)"
        need_reboot
    fi
    return 0
}

# ── ALSA to PipeWire (audio) ──────────────────────────────────────────────────────

ALSA_CONFS=(50-pipewire.conf 99-pipewire-default.conf)

plan_alsa() {
    local f todo=0
    PLAN=()
    # other distributions ship these links in their pipewire-alsa package
    [[ $DISTRO == void ]] || return 1
    for f in "${ALSA_CONFS[@]}"; do
        [[ -e $SYSROOT/etc/alsa/conf.d/$f ]] || todo=1
    done
    (( todo )) && PLAN+=("link the PipeWire ALSA configs into /etc/alsa/conf.d")
    pipewire_dupes
    for f in "${PW_DUPES[@]}"; do
        PLAN+=("!$f also starts what i3 starts (wireplumber, pipewire-pulse): remove it")
    done
    (( todo ))
}

# Drop-ins from the Void handbook that make pipewire start wireplumber and pipewire-pulse itself;
# session-start starts both on its own, they would run twice
pipewire_dupes() {
    local f
    PW_DUPES=()
    for f in 10-wireplumber.conf 20-pipewire-pulse.conf; do
        [[ -e $SYSROOT/etc/pipewire/pipewire.conf.d/$f ]] && PW_DUPES+=("/etc/pipewire/pipewire.conf.d/$f")
    done
}

run_alsa() {
    local f src dir=$SYSROOT/etc/alsa/conf.d
    for f in "${ALSA_CONFS[@]}"; do
        src=/usr/share/alsa/alsa.conf.d/$f
        [[ -e $dir/$f || -L $dir/$f ]] && continue
        if [[ ! -e $src ]]; then warn "$src is missing (package alsa-pipewire)"; continue; fi
        as_root mkdir -p "$dir" || return 1
        as_root ln -s "$src" "$dir/$f" || return 1
        say "linked $dir/$f"
    done
    pipewire_dupes
    for f in "${PW_DUPES[@]}"; do
        warn "$f makes PipeWire start what i3 starts as well (wireplumber, pipewire-pulse): remove it"
    done
    return 0
}

# ── Login shell ───────────────────────────────────────────────────────────────────

plan_shell() {
    case $LOGIN_SHELL in
        */bash) return 1 ;;
        ""|/bin/sh|/usr/bin/sh|/bin/dash|/usr/bin/dash|/bin/ash)
            PLAN=("login shell ${LOGIN_SHELL:-unknown} -> /bin/bash (prompt, vi mode, start of X)") ;;
        *)  PLAN=("!login shell is $LOGIN_SHELL: the prompt, vi mode and the start of X need bash")
            return 1 ;;
    esac
}

run_shell() {
    case $LOGIN_SHELL in
        */bash) say "the login shell is bash"; return 0 ;;
        ""|/bin/sh|/usr/bin/sh|/bin/dash|/usr/bin/dash|/bin/ash) ;;
        *) warn "Your login shell is $LOGIN_SHELL: the prompt, vi mode and the start of X need bash (chsh -s /bin/bash)"
           return 0 ;;
    esac
    as_root usermod -s /bin/bash "$USER_NAME" || return 1
    say "login shell: /bin/bash"
    need_reboot
}

# ── Links ─────────────────────────────────────────────────────────────────────────

# The dry run is cached: it reads every link (a few hundred processes)
links_plan() {
    [[ -n ${LINKS_PLANNED-} ]] && return 0
    LINKS_DRY=1 links_run
    LINKS_PLANNED=1
    LINKS_PLAN_TODO=$LINKS_TODO
    LINKS_PLAN_BACKUPS=("${LINKS_BACKUPS[@]}")
    LINKS_PLAN_TIDY=("${LINKS_TIDY[@]}")
}

plan_links() {
    local f
    links_plan
    (( LINKS_PLAN_TODO + ${#LINKS_PLAN_TIDY[@]} )) || return 1
    PLAN=()
    (( LINKS_PLAN_TODO )) && PLAN+=("$LINKS_PLAN_TODO links into ~/.config, ~/.local/bin, ~/.local/share/applications")
    for f in "${LINKS_PLAN_BACKUPS[@]}"; do PLAN+=("keep ${f/#$HOME/\~} as *.bak-$STAMP"); done
    for f in "${LINKS_PLAN_TIDY[@]}"; do PLAN+=("tidy ~: $f"); done
}

run_links() {
    links_run
}

# ── Firefox ───────────────────────────────────────────────────────────────────────

FF_PREF='user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'

# The stylesheets are switched on: in user.js, or in prefs.js (about:config) and not off in user.js
ff_pref_on() {
    grep -qsF "$FF_PREF" "$FF_PROFILE/user.js" && return 0
    grep -qs 'legacyUserProfileCustomizations.stylesheets' "$FF_PROFILE/user.js" && return 1
    grep -qsF "$FF_PREF" "$FF_PROFILE/prefs.js"
}

plan_firefox() {
    local p
    PLAN=()
    if ! ff_profile; then
        PLAN=("create a profile (Firefox runs once, headless)" "link userChrome.css and userContent.css, enable them in user.js")
        return 0
    fi
    p=${FF_PROFILE/#$HOME/\~}
    [[ ( -L $FF_PROFILE/chrome/userChrome.css && -L $FF_PROFILE/chrome/userContent.css ) ||
       -e $FF_PROFILE/chrome/.dotfiles-copy ]] ||
        PLAN+=("link userChrome.css and userContent.css into $p/chrome")
    ff_pref_on || PLAN+=("enable them in $p/user.js")
    (( ${#PLAN[@]} ))
}

# The Firefox command: firefox, firefox-esr (Debian) -> FF_BIN
ff_bin() {
    FF_BIN=""
    command -v firefox >/dev/null && { FF_BIN=firefox; return 0; }
    command -v firefox-esr >/dev/null && { FF_BIN=firefox-esr; return 0; }
    return 1
}

run_firefox() {
    local tmp f
    ff_bin || { say "firefox is not installed"; return 1; }
    if ! ff_profile; then
        detail "creating a profile"
        tmp=$(mktemp -d) || return 1
        # a headless screenshot creates the profile the normal way (installs.ini) and quits
        timeout 120 "$FF_BIN" --headless --no-remote --screenshot "$tmp/shot.png" about:blank >/dev/null 2>&1
        rm -rf "$tmp"
        ff_profile || { say "Firefox did not create a profile"; return 1; }
        say "created the profile $FF_PROFILE"
    fi
    if [[ $FF_PROFILE == "$HOME/snap/"* ]]; then
        # The snap may not read hidden directories of the home (~/.config/dotfiles): copies,
        # which `dotfiles apply` keeps up to date (the marker file tells it which profile)
        mkdir -p "$FF_PROFILE/chrome" || return 1
        for f in userChrome.css userContent.css; do
            [[ -L $FF_PROFILE/chrome/$f ]] && rm -f "$FF_PROFILE/chrome/$f"
            install -m644 "$DOTFILES/firefox/$f" "$FF_PROFILE/chrome/$f" || return 1
        done
        : > "$FF_PROFILE/chrome/.dotfiles-copy"
        say "copied userChrome.css and userContent.css into $FF_PROFILE/chrome (snap)"
    else
        link "$DOTFILES/firefox/userChrome.css" "$FF_PROFILE/chrome/userChrome.css" || return 1
        link "$DOTFILES/firefox/userContent.css" "$FF_PROFILE/chrome/userContent.css" || return 1
    fi
    if ! ff_pref_on; then
        printf '%s\n' "$FF_PREF" >> "$FF_PROFILE/user.js" || return 1
        say "user.js: $FF_PREF"
    fi
    pgrep -x firefox >/dev/null && note "Firefox: restart it for the new look."
    return 0
}

# ── neomutt ───────────────────────────────────────────────────────────────────────

MUTT_LINES=("source ~/.config/mutt/notify.muttrc" "source ~/.config/mutt/theme.muttrc")

# The file neomutt reads -> MUTTRC (empty: none yet)
muttrc_find() {
    local f
    MUTTRC=""
    for f in "$HOME/.neomuttrc" "$CONFIG/neomutt/neomuttrc" "$HOME/.muttrc" "$CONFIG/mutt/muttrc"; do
        [[ -f $f ]] && { MUTTRC=$f; return 0; }
    done
    return 1
}

plan_mail() {
    local l n=0
    if ! muttrc_find; then PLAN=("create ~/.config/mutt/muttrc with the two source lines (accounts go above them)"); return 0; fi
    for l in "${MUTT_LINES[@]}"; do grep -qsF "$l" "$MUTTRC" || (( n++ )); done
    (( n )) || return 1
    PLAN=("add $n source lines to ${MUTTRC/#$HOME/\~} (theme and new-mail notifications)")
}

run_mail() {
    local l add=()
    if ! muttrc_find; then
        MUTTRC=$CONFIG/mutt/muttrc
        mkdir -p "$CONFIG/mutt" || return 1
        printf '%s\n' "# neomutt: put your account settings here, above the source lines (the theme comes last)" \
            > "$MUTTRC" || return 1
        say "created $MUTTRC"
    fi
    for l in "${MUTT_LINES[@]}"; do grep -qsF "$l" "$MUTTRC" || add+=("$l"); done
    (( ${#add[@]} )) || { say "$MUTTRC sources the theme already"; return 0; }
    { printf '\n# dotfiles (install.sh): new-mail notifications, colors and formats\n'
      printf '%s\n' "${add[@]}"; } >> "$MUTTRC" || return 1
    say "added to $MUTTRC: ${add[*]}"
}

# ── mpv MPRIS (music) ─────────────────────────────────────────────────────────────

# Void installs the plugin outside mpv's script directories, so mpv never loads it and the
# music capsule (playerctl) does not see mpv: link it into the user's scripts directory
MPRIS_SO=/usr/lib/mpv-mpris/mpris.so
MPRIS_LINK=$CONFIG/mpv/scripts/mpris.so

mpris_loaded() {
    [[ -e $MPRIS_LINK || -e $SYSROOT/etc/mpv/scripts/mpris.so ]]
}

plan_mpris() {
    PLAN=()
    # the other distributions install the plugin where mpv loads it (/etc/mpv/scripts)
    [[ $DISTRO == void ]] || return 1
    mpris_loaded && return 1
    PLAN=("link $MPRIS_SO into ${MPRIS_LINK/#$HOME/\~}: mpv shows up in the music capsule")
}

run_mpris() {
    if mpris_loaded; then say "mpv loads the MPRIS plugin already"; return 0; fi
    if [[ ! -e $SYSROOT$MPRIS_SO ]]; then warn "$MPRIS_SO is missing (package mpv-mpris)"; return 0; fi
    # a dangling link (old package path) is replaced, a real file is not touched (mpris_loaded)
    [[ -L $MPRIS_LINK ]] && { rm -f "$MPRIS_LINK" || return 1; }
    mkdir -p "${MPRIS_LINK%/*}" || return 1
    ln -s "$SYSROOT$MPRIS_SO" "$MPRIS_LINK" || return 1
    say "linked $MPRIS_LINK"
}

# ── Secrets in git (tools) ────────────────────────────────────────────────────────

# git runs scripts/git-check-secrets before every push, in every repository (hooks in the config: git 2.54)
GITHOOK_CMD=$HOME/.local/bin/git-check-secrets

githook_on() {
    [[ $(git config --global hook.secrets.command 2>/dev/null) == "$GITHOOK_CMD" &&
       $(git config --global hook.secrets.event 2>/dev/null) == pre-push ]]
}

plan_githook() {
    PLAN=()
    githook_on && return 1
    PLAN=("git checks the new commits for passwords and keys before every push (hook \"secrets\" in ~/.config/git/config)")
}

run_githook() {
    githook_on && return 0
    # git writes ~/.gitconfig when neither file exists
    [[ -e $HOME/.gitconfig ]] || { mkdir -p "$CONFIG/git" && touch "$CONFIG/git/config"; } || return 1
    git config --global --replace-all hook.secrets.command "$GITHOOK_CMD" || return 1
    git config --global --replace-all hook.secrets.event pre-push || return 1
    say "git push checks for secrets"
}

# ── Theme ─────────────────────────────────────────────────────────────────────────

plan_theme() {
    PLAN=("generate ~/.config/dotfiles from dotfiles.conf, draw the cursor theme into ~/.local/share/icons/dotfiles")
    keyboard_detect && PLAN+=("keyboard layout $KB_LAYOUT (console keymap in $KB_FROM) into ~/.config/dotfiles.conf")
    session_conf
    [[ $_SC != "$SESSION_START" ]] && PLAN+=("session = $SESSION_START into ~/.config/dotfiles.conf (what tty1 starts)")
    return 0
}

# The X keyboard layout from the console keymap -> KB_LAYOUT, KB_FROM. Only when nothing sets
# one: dotfiles.conf (the user's file), an Xorg config (localectl writes one), or Debian's
# /etc/default/keyboard (X reads it through udev).
keyboard_detect() {
    local f v km=""
    KB_LAYOUT="" KB_FROM=""
    grep -qsE '^[[:space:]]*keyboard_layout[[:space:]]*=' "$CONFIG/dotfiles.conf" && return 1
    grep -qsiE '^[[:space:]]*Option[[:space:]]+"XkbLayout"' "$SYSROOT"/etc/X11/xorg.conf.d/*.conf && return 1
    [[ $DISTRO == debian || $DISTRO == ubuntu ]] && [[ -r $SYSROOT/etc/default/keyboard ]] && return 1
    # Void: rc.conf; systemd: vconsole.conf; Alpine: loadkmaps (a path to the .bmap.gz)
    for f in /etc/rc.conf /etc/vconsole.conf /etc/conf.d/loadkmaps; do
        [[ -r $SYSROOT$f ]] || continue
        v=$(sed -n "s/^[[:space:]]*KEYMAP=[\"']\{0,1\}\([^\"' ]*\).*/\1/p" "$SYSROOT$f" | tail -1)
        [[ -n $v ]] && { km=$v; KB_FROM=$f; break; }
    done
    [[ -n $km ]] || return 1
    km=${km##*/}; km=${km%%.*}
    keymap_to_xkb "$km"
}

# Console keymap name $1 (de-latin1-nodeadkeys, uk, fr_CH, ...) -> KB_LAYOUT (de(nodeadkeys), gb, ch(fr))
keymap_to_xkb() {
    local base=${1%%-*} variant=""
    [[ $1 == *nodeadkeys* ]] && variant=nodeadkeys
    case $base in
        uk) base=gb ;;
        sg|de_CH) base=ch ;;
        fr_CH) base=ch variant=fr ;;
        dvorak) base=us variant=dvorak ;;
        colemak) base=us variant=colemak ;;
        jp106) base=jp ;;
        trq|trf) base=tr ;;
        pl[0-9]) base=pl ;;
        cf) base=ca ;;
        br) base=br ;;
    esac
    [[ $base =~ ^[a-z]{2,3}$ ]] || return 1
    # X's default anyway
    [[ $base == us && -z $variant ]] && return 1
    KB_LAYOUT=$base${variant:+($variant)}
}

run_theme() {
    command -v python3 >/dev/null || { say "python3 is not installed (core packages)"; return 1; }
    if keyboard_detect; then
        "$DOTFILES/scripts/dotfiles" set keyboard_layout "$KB_LAYOUT" &&
            say "keyboard layout $KB_LAYOUT (from the console keymap in $KB_FROM)"
    fi
    session_conf
    if [[ $_SC != "$SESSION_START" ]]; then
        "$DOTFILES/scripts/dotfiles" set session "$SESSION_START" >/dev/null &&
            say "session = $SESSION_START (logging in on tty1 starts it)"
    fi
    detail "dotfiles apply"
    "$DOTFILES/scripts/dotfiles" apply --no-reload || return 1
    note "Settings: your own go into ~/.config/dotfiles.conf (dotfiles edit). The defaults with every key: $DOTFILES/dotfiles.conf."
}

# ── Neovim plugins ────────────────────────────────────────────────────────────────

plan_nvim() {
    PLAN=("install the plugins at the versions of lazy-lock.json (needs network, a few minutes)")
    return 0
}

run_nvim() {
    local lock=$CONFIG/nvim/lazy-lock.json saved rc
    command -v nvim >/dev/null || { say "nvim is not installed"; return 1; }
    command -v git >/dev/null || { say "git is not installed"; return 1; }
    saved=$(mktemp) || return 1
    cp "$lock" "$saved" 2>/dev/null
    # 1. LazyVim installs what is missing. lazy.nvim then writes the commits it got into
    #    lazy-lock.json (a link into this repository): put the file back afterwards.
    detail "installing the plugins (lazy.nvim)"
    nvim_headless "+Lazy! install"
    rc=$?
    [[ -s $saved ]] && ! same_file "$saved" "$lock" && cat "$saved" > "$lock"
    # 2. Every plugin to its commit in lazy-lock.json
    if (( rc == 0 )); then
        detail "checking out the versions of lazy-lock.json"
        nvim_headless "+Lazy! restore"
        rc=$?
    fi
    if [[ -s $saved ]] && ! same_file "$saved" "$lock"; then
        cat "$saved" > "$lock"
        say "lazy-lock.json put back to the version of the repository"
    fi
    rm -f "$saved"
    (( rc == 0 )) || return "$rc"
    note "Neovim: language servers and Treesitter parsers install themselves on the first start."
}

# nvim --headless CMD +qa, its git progress left out of the log
nvim_headless() {
    timeout 1800 nvim --headless "$1" +qa 2>&1 | tr '\r' '\n' |
        sed -u -e 's/\x1b\[[0-9;]*m//g' -e '/Receiving objects\|Resolving deltas\|Counting objects\|Compressing objects\|Enumerating objects/d' |
        grep -v '^[[:space:]]*$'
    return "${PIPESTATUS[0]}"
}

# ── Backup (backup) ───────────────────────────────────────────────────────────────

BACKUP_CONF=${XDG_CONFIG_HOME:-$HOME/.config}/backup.conf

# The settings as they are installed: your own file when there is one
backup_conf() {
    local src=$DOTFILES/config/backup/backup.conf
    [[ -r $BACKUP_CONF ]] && src=$BACKUP_CONF
    sed "s/@USER@/$(id -un)/" "$src"
}

# "MODE SOURCE TARGET" of every file
backup_files() {
    printf '%s\n' \
        "755 $DOTFILES/config/backup/backup $SYSROOT/usr/local/sbin/backup" \
        "644 $DOTFILES/config/backup/excludes $SYSROOT/etc/backup/excludes" \
        "644 $DOTFILES/config/backup/cron $SYSROOT/etc/cron.d/backup"
}

backup_current() {
    local mode src dst
    while read -r mode src dst; do same_file "$src" "$dst" || return 1; done < <(backup_files)
    [[ $(backup_conf) == "$(cat "$SYSROOT/etc/backup/backup.conf" 2>/dev/null)" ]]
}

plan_backup() {
    PLAN=()
    backup_current || PLAN+=("/usr/local/sbin/backup, its settings in /etc/backup and the daily job /etc/cron.d/backup")
    svc_enabled cronie || PLAN+=("enable the service cronie")
    (( ${#PLAN[@]} ))
}

run_backup() {
    local mode src dst
    [[ $DISTRO == void ]] || { warn "Backup: only set up on Void"; return 0; }
    if ! backup_current; then
        # settings first, the job last: cron must not find half of it
        as_root mkdir -p "$SYSROOT/etc/backup" || return 1
        backup_conf | as_root tee "$SYSROOT/etc/backup/backup.conf" >/dev/null || return 1
        while read -r mode src dst; do
            as_root install -D -m"$mode" "$src" "$dst" </dev/null || return 1
        done < <(backup_files)
        say "installed the daily backup"
    fi
    if ! svc_enabled cronie; then
        svc_exists cronie || { warn "Service cronie is not installed"; return 1; }
        svc_enable cronie || return 1
        say "enabled cronie"
    fi
    return 0
}

# ── Health watch (health) ─────────────────────────────────────────────────────────

HEALTH_BIN=$SYSROOT/usr/local/sbin/health-watch
HEALTH_CRON=$SYSROOT/etc/cron.d/health

health_cron() { sed "s/@USER@/$(id -un)/" "$DOTFILES/config/health/cron"; }

health_current() {
    same_file "$DOTFILES/config/health/health-watch" "$HEALTH_BIN" && [[ $(health_cron) == "$(cat "$HEALTH_CRON" 2>/dev/null)" ]]
}

plan_health() {
    PLAN=()
    health_current || PLAN+=("/usr/local/sbin/health-watch and its job /etc/cron.d/health: checks this PC every 5 minutes")
    svc_enabled cronie || PLAN+=("enable the service cronie")
    (( ${#PLAN[@]} ))
}

run_health() {
    [[ $DISTRO == void ]] || { warn "Health watch: only set up on Void"; return 0; }
    if ! health_current; then
        as_root install -D -m755 "$DOTFILES/config/health/health-watch" "$HEALTH_BIN" || return 1
        as_root mkdir -p "${HEALTH_CRON%/*}" || return 1
        health_cron | as_root tee "$HEALTH_CRON" >/dev/null || return 1
        as_root chmod 644 "$HEALTH_CRON" || return 1
        say "installed the health watch"
    fi
    if ! svc_enabled cronie; then
        svc_exists cronie || { warn "Service cronie is not installed"; return 1; }
        svc_enable cronie || return 1
        say "enabled cronie"
    fi
    return 0
}

# ── Login screen (login) ──────────────────────────────────────────────────────────

# LightDM with our own greeter. It runs as the user lightdm, who cannot read anybody's home: the programs, the
# font and the colors are copied to LOGIN_DIR.
LOGIN_DIR=$SYSROOT/usr/local/lib/dotfiles-greeter
LOGIN_FONT=${XDG_DATA_HOME:-$HOME/.local/share}/fonts/JetBrainsMonoNerdFont/JetBrainsMonoNerdFont-Regular.ttf
LOGIN_THEME=${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/theme.sh

# "MODE SOURCE TARGET" of every file
login_files() {
    printf '%s\n' \
        "755 $DOTFILES/scripts/dotfiles-greeter $LOGIN_DIR/dotfiles-greeter" \
        "644 $DOTFILES/scripts/dotfiles-lock $LOGIN_DIR/dotfiles-lock" \
        "755 $DOTFILES/config/login/greeter $LOGIN_DIR/greeter" \
        "755 $DOTFILES/config/login/session $LOGIN_DIR/session" \
        "644 $DOTFILES/config/login/greeter.desktop $SYSROOT/usr/share/xgreeters/dotfiles-greeter.desktop" \
        "644 $DOTFILES/config/login/session.desktop $SYSROOT/usr/share/xsessions/dotfiles.desktop" \
        "644 $DOTFILES/config/login/lightdm.conf $SYSROOT/etc/lightdm/lightdm.conf.d/50-dotfiles.conf"
    [[ -r $LOGIN_FONT ]] && printf '%s\n' "644 $LOGIN_FONT $LOGIN_DIR/share/fonts/${LOGIN_FONT##*/}"
}

# The lines of the theme the login screen reads
login_theme() {
    grep -E '^DF_(BG|OVERLAY|FG|SUBTLE|MUTED|ACCENT|RED|RED_HI|YELLOW_HI|FONT|SCALE_PCT|KEYBOARD_LAYOUT)=' "$LOGIN_THEME" 2>/dev/null
}

login_current() {
    local mode src dst
    while read -r mode src dst; do same_file "$src" "$dst" || return 1; done < <(login_files)
    [[ $(login_theme) == "$(cat "$LOGIN_DIR/dotfiles/theme.sh" 2>/dev/null)" ]]
}

plan_login() {
    PLAN=()
    login_current || PLAN+=("the login screen: programs, font and colors in ${LOGIN_DIR#"$SYSROOT"}, LightDM's settings in lightdm.conf.d")
    svc_enabled lightdm || PLAN+=("enable the service lightdm: from the next boot the login screen instead of the text login (that one stays on Ctrl+Alt+F1)")
    (( ${#PLAN[@]} ))
}

run_login() {
    local mode src dst _
    [[ $DISTRO == void ]] || { warn "Login screen: only set up on Void"; return 0; }
    svc_exists lightdm || { warn "LightDM is not installed"; return 1; }
    if ! login_current; then
        while read -r mode src dst; do
            as_root install -D -m"$mode" "$src" "$dst" </dev/null || return 1
        done < <(login_files)
        as_root mkdir -p "$LOGIN_DIR/dotfiles" || return 1
        login_theme | as_root tee "$LOGIN_DIR/dotfiles/theme.sh" >/dev/null || return 1
        as_root chmod 644 "$LOGIN_DIR/dotfiles/theme.sh" || return 1
        say "installed the login screen in $LOGIN_DIR"
    fi
    if ! svc_enabled lightdm; then
        # runit starts a new service within 5 s and would switch to the login screen in the middle of this
        # session: the file `down` holds it back until runit has taken the service in
        as_root touch "$SV_DIR/lightdm/down" || return 1
        svc_enable lightdm || return 1
        for _ in {1..20}; do
            as_root sv status "$RUNSV_DIR/lightdm" 2>/dev/null | grep -q '^down: ' && break
            sleep 0.5
        done
        as_root rm -f "$SV_DIR/lightdm/down" || return 1
        say "enabled lightdm (from the next boot)"
        need_reboot
    fi
    return 0
}

# ── Start the desktop on login ────────────────────────────────────────────────────

AUTOSTART_MARK="# dotfiles: start X on tty1"
AUTOSTART_MARK2="# dotfiles: start the desktop on tty1"

plan_autostart() {
    local f=$HOME/.bash_profile
    if grep -qsF "$AUTOSTART_MARK2" "$f"; then return 1
    elif grep -qsF "$AUTOSTART_MARK" "$f"; then
        PLAN=("~/.bash_profile: the block that runs startx on tty1 runs start-session instead (X11 or Wayland)")
    else
        PLAN=("~/.bash_profile: logging in on tty1 runs start-session (X11 or Wayland: dotfiles.conf session)")
    fi
    [[ -n $DM ]] && PLAN+=("!the display manager $DM is enabled: it does not read ~/.config/X11/xinitrc")
    return 0
}

autostart_block() {
    cat <<EOF
$AUTOSTART_MARK2 (install.sh). exec: logging out ends the login, and no shell stays
# logged in on tty1 if the session stops. start-session: X11 or Wayland, dotfiles.conf session.
if [ -z "\${DISPLAY:-}\${WAYLAND_DISPLAY:-}" ] && [ "\$(tty)" = /dev/tty1 ] && [ -x ~/.local/bin/start-session ]; then
    exec ~/.local/bin/start-session
fi
EOF
}

run_autostart() {
    local f=$HOME/.bash_profile tmp
    if grep -qsF "$AUTOSTART_MARK2" "$f"; then say "~/.bash_profile starts the desktop already"; return 0; fi
    if grep -qsF "$AUTOSTART_MARK" "$f"; then
        # the block of earlier versions (startx only): from its mark to its `fi`, replaced in place
        tmp=$(mktemp) || return 1
        if ! awk -v mark="$AUTOSTART_MARK" -v block="$(autostart_block)" '
                !skip && index($0, mark) == 1 { skip = 1; print block; next }
                skip { if ($0 == "fi") skip = 0; next }
                { print }' "$f" > "$tmp" || ! cat "$tmp" > "$f"; then
            rm -f "$tmp"
            return 1
        fi
        rm -f "$tmp"
        say "~/.bash_profile runs start-session on tty1 now (was startx)"
        return 0
    fi
    if [[ ! -e $f ]]; then
        # bash reads ~/.profile only when there is no ~/.bash_profile: keep it working
        printf '%s\n' "# ~/.bash_profile: login shells" \
            '[ -f ~/.profile ] && . ~/.profile' '[ -f ~/.bashrc ] && . ~/.bashrc' > "$f" || return 1
    fi
    { echo; autostart_block; } >> "$f" || return 1
    say "~/.bash_profile starts the desktop after logging in on tty1"
    [[ -n $DM ]] && warn "The display manager $DM is enabled: it starts its own session, not ~/.config/X11/xinitrc."
    return 0
}

# ── NetworkManager (last: the connection drops for a moment) ──────────────────────

plan_network() {
    detect_net
    PLAN=()
    # no init system to talk to (a container)
    [[ -n $INIT && $INIT != none ]] || return 1
    (( NM_ON && ${#NET_OLD[@]} == 0 )) && return 1
    if [[ $DISTRO != void ]]; then
        (( NM_ON )) && return 1
        if (( ${#NET_OLD[@]} )); then
            PLAN=("!${NET_OLD[*]} manages the network: NetworkManager is installed but stays off (a note at the end says how to switch)")
        else
            PLAN=("enable NetworkManager (no other service manages the network)")
        fi
        return 0
    fi
    (( NM_ON )) || PLAN+=("enable NetworkManager")
    (( ${#NET_OLD[@]} )) && PLAN+=("disable ${NET_OLD[*]} (last step: the connection drops for a few seconds)")
    (( ${#WPA_CONFS[@]} )) && PLAN+=("copy the WiFi networks of wpa_supplicant to NetworkManager (keys stay root-only)")
    [[ " ${NET_OLD[*]} " == *" iwd "* ]] && PLAN+=("!networks saved by iwd are not copied: choose them again in the WiFi menu")
    return 0
}

run_network() {
    local s kind ssid reason state i
    [[ -n $INIT && $INIT != none ]] || { say "no init system to enable services with: skipped"; return 0; }
    svc_name networkmanager
    local nm=$_SN
    svc_exists "$nm" || { say "NetworkManager is not installed"; return 1; }
    detect_net
    if (( NM_ON && ${#NET_OLD[@]} == 0 )); then say "NetworkManager is active"; return 0; fi
    if [[ $DISTRO != void ]]; then
        if (( NM_ON )); then say "NetworkManager is active"; return 0; fi
        if (( ${#NET_OLD[@]} )); then
            say "${NET_OLD[*]} manages the network: NetworkManager stays off"
            if [[ $INIT == systemd ]]; then
                note "Network: ${NET_OLD[*]} manages the network, so NetworkManager was installed but not switched on (the WiFi, IP and VPN capsules need it). To switch: sudo systemctl disable --now ${NET_OLD[*]}; sudo systemctl enable --now NetworkManager (have the WiFi password ready)."
            else
                note "Network: ${NET_OLD[*]} manages the network, so NetworkManager was installed but not switched on (the WiFi, IP and VPN capsules need it). To switch: sudo rc-update del <service> for each of them, then sudo rc-update add networkmanager and reboot."
            fi
            return 0
        fi
        svc_enable "$nm" || return 1
        say "enabled NetworkManager"
    else
        if (( ${#WPA_CONFS[@]} )); then
            detail "copying the WiFi networks"
            while IFS=$'\t' read -r kind ssid reason; do
                case $kind in
                    migrated) say "WiFi network copied: $ssid"; note "WiFi: \"$ssid\" moved to NetworkManager." ;;
                    skipped)  say "WiFi network not copied: $ssid ($reason)"; warn "WiFi: \"$ssid\" not copied: $reason." ;;
                    *)        say "$kind${ssid:+ $ssid}${reason:+ $reason}" ;;
                esac
            done < <(as_root python3 "$DOTFILES/install/nm-migrate" --root "${SYSROOT:-/}" 2>&1)
        fi
        for s in "${NET_OLD[@]}"; do
            detail "stopping $s"
            as_root sv down "$RUNSV_DIR/$s" >/dev/null 2>&1
            as_root rm "$RUNSV_DIR/$s" || return 1
            say "disabled $s"
        done
        if (( ! NM_ON )); then
            # dhcpcd's hook starts its own wpa_supplicant; NetworkManager starts one over D-Bus
            as_root pkill -x wpa_supplicant >/dev/null 2>&1
            svc_enable "$nm" || return 1
            say "enabled NetworkManager"
        fi
    fi
    detail "waiting for a connection"
    for (( i = 0; i < 40; i++ )); do
        state=$(nmcli -t -f STATE general 2>/dev/null)
        [[ $state == connected* ]] && break
        sleep 1
    done
    case $state in
        "connected")  say "NetworkManager is connected" ;;
        connected*)   say "NetworkManager: $state" ;;
        *) note "NetworkManager is not connected yet: pick a network in the WiFi menu (click the WiFi capsule)." ;;
    esac
    return 0
}

# ── GRUB (helpers of the steps dual boot, hardware fixes) ─────────────────────────

GRUB_DEFAULTS=$SYSROOT/etc/default/grub

# Line $1 if it sets KEY $2 -> _GPRE ("KEY="), _GQ (its quote or empty), _GV (the value),
# _GTAIL (what follows the value: spaces, a comment)
grub_parse() {
    local rest
    [[ $1 =~ ^([[:space:]]*$2=)(.*)$ ]] || return 1
    _GPRE=${BASH_REMATCH[1]} rest=${BASH_REMATCH[2]} _GQ="" _GTAIL=""
    case $rest in
        \"*|\'*)
            _GQ=${rest:0:1} rest=${rest:1}
            if [[ $rest == *"$_GQ"* ]]; then _GV=${rest%%"$_GQ"*} _GTAIL=${rest#*"$_GQ"}
            else _GV=$rest; fi ;;
        *)  _GV=${rest%%[[:space:]#]*} _GTAIL=${rest:${#_GV}} ;;
    esac
}

# The value of KEY $1 in /etc/default/grub (the last line that sets it), without quotes -> _GV
grub_value() {
    local l v=""
    _GV=""
    [[ -r $GRUB_DEFAULTS ]] || return 1
    while IFS= read -r l || [[ -n $l ]]; do
        grub_parse "$l" "$1" && v=$_GV
    done < "$GRUB_DEFAULTS"
    _GV=$v
}

# Installs the edited copy $1 as /etc/default/grub (the original is kept once as *.dotfiles-bak)
grub_install() {
    as_root cp -n -- "$GRUB_DEFAULTS" "$GRUB_DEFAULTS.dotfiles-bak" 2>/dev/null
    as_root install -m644 -T -- "$1" "$GRUB_DEFAULTS"
}

# KEY=VALUE as the only uncommented line of that key
grub_set() {
    local key=$1 val=$2 l tmp done=0
    [[ -r $GRUB_DEFAULTS ]] || { warn "$GRUB_DEFAULTS is missing"; return 1; }
    tmp=$(mktemp) || return 1
    while IFS= read -r l || [[ -n $l ]]; do
        if [[ $l =~ ^[[:space:]]*$key= ]]; then
            (( done )) || printf '%s=%s\n' "$key" "$val"
            done=1
        else
            printf '%s\n' "$l"
        fi
    done < "$GRUB_DEFAULTS" > "$tmp"
    (( done )) || printf '%s=%s\n' "$key" "$val" >> "$tmp"
    grub_install "$tmp"; local rc=$?
    rm -f "$tmp"
    return "$rc"
}

# Adds the word $2 to the quoted value of KEY $1 (GRUB_CMDLINE_LINUX_DEFAULT)
grub_add_word() {
    local key=$1 word=$2 l tmp done=0 q rest
    [[ -r $GRUB_DEFAULTS ]] || { warn "$GRUB_DEFAULTS is missing"; return 1; }
    tmp=$(mktemp) || return 1
    while IFS= read -r l || [[ -n $l ]]; do
        if grub_parse "$l" "$key"; then
            # the word goes inside the quotes; a comment after them stays where it is
            q=${_GQ:-\"}
            rest=${_GV%"${_GV##*[![:space:]]}"}
            l="$_GPRE$q${rest:+$rest }$word$q$_GTAIL"
            done=1
        fi
        printf '%s\n' "$l"
    done < "$GRUB_DEFAULTS" > "$tmp"
    (( done )) || printf '%s="%s"\n' "$key" "$word" >> "$tmp"
    grub_install "$tmp"; local rc=$?
    rm -f "$tmp"
    return "$rc"
}

# Makes the boot menu again -> GRUB_OUT (what grub-mkconfig printed; os-prober reports there)
grub_regen() {
    local cfg=/boot/grub/grub.cfg rc
    as_root test -e "$SYSROOT/boot/grub2/grub.cfg" && cfg=/boot/grub2/grub.cfg
    detail "making the boot menu (grub-mkconfig)"
    if command -v grub-mkconfig >/dev/null; then
        GRUB_OUT=$(as_root grub-mkconfig -o "$SYSROOT$cfg" 2>&1); rc=$?
    elif command -v grub2-mkconfig >/dev/null; then
        # Fedora: grub2 names; the EFI grub.cfg only points to this one
        GRUB_OUT=$(as_root grub2-mkconfig -o "$SYSROOT/boot/grub2/grub.cfg" 2>&1); rc=$?
    elif command -v update-grub >/dev/null; then
        GRUB_OUT=$(as_root update-grub 2>&1); rc=$?
    else
        warn "grub-mkconfig is not installed"; return 1
    fi
    printf '%s\n' "$GRUB_OUT"
    # os-prober found a system on a disk GRUB cannot address (USB disk, a disk the firmware does not
    # list): grub-probe complains, GRUB skips that one entry, everything else is fine
    local bad
    grub_bad_devices
    # (the dual boot step says it itself, with what to do)
    [[ -n ${GRUB_BAD_QUIET-} ]] && GRUB_BAD=()
    for bad in "${GRUB_BAD[@]}"; do
        warn "GRUB cannot address $bad (a USB disk or one the firmware does not list): its menu entry will not work. Unplug it and run the installer again, or boot that system from the firmware boot menu."
    done
    (( rc == 0 )) || warn "grub-mkconfig failed ($rc), see the log"
    return "$rc"
}

# ── Dual boot ─────────────────────────────────────────────────────────────────────

# Devices of the "cannot find a GRUB drive for /dev/X" lines of grub-mkconfig -> GRUB_BAD
grub_bad_devices() {
    local l
    GRUB_BAD=()
    while IFS= read -r l; do
        [[ $l =~ cannot\ find\ a\ GRUB\ drive\ for\ (/dev/[A-Za-z0-9/_-]+) ]] && GRUB_BAD+=("${BASH_REMATCH[1]}")
    done < <(grep 'cannot find a GRUB drive' <<< "${GRUB_OUT-}" | sort -u)
}

# True if device $1 (a partition or a disk) is on a USB disk
dev_on_usb() {
    local d
    d=$(lsblk -no PKNAME "$1" 2>/dev/null | head -1)
    [[ $(disk_tran "/dev/${d:-${1#/dev/}}") == usb ]]
}

plan_dualboot() {
    local o
    PLAN=()
    detect_boot; detect_other_os
    case $BOOTLOADER in
        grub)
            grub_value GRUB_DISABLE_OS_PROBER
            [[ $_GV == false ]] && command -v os-prober >/dev/null && return 1
            PLAN+=("os-prober (and ntfs-3g) read the other disks when the boot menu is made")
            [[ $_GV == false ]] || PLAN+=("GRUB_DISABLE_OS_PROBER=false in /etc/default/grub (GRUB switches it off by default)")
            PLAN+=("!unplug USB sticks first: os-prober would put the systems on them into the menu")
            PLAN+=("make the boot menu again, check that every system of the firmware is in it") ;;
        systemd-boot)
            PLAN+=("systemd-boot lists Windows by itself when its boot loader is on the same EFI partition: nothing to set up, notes at the end") ;;
        *)  PLAN+=("!boot loader not recognized: nothing is changed, notes at the end") ;;
    esac
    for o in "${OTHER_OS[@]}"; do PLAN+=("found: $o"); done
    (( ${#OTHER_OS[@]} )) || [[ -n $DUAL_TARGET ]] || PLAN+=("!no other system found: the boot menu will only list this one")
    return 0
}

run_dualboot() {
    local found l win=0
    detect_boot; detect_other_os
    case $BOOTLOADER in
        grub)
            if ! command -v os-prober >/dev/null; then
                warn "os-prober is not installed (package os-prober)"; return 1
            fi
            grub_set GRUB_DISABLE_OS_PROBER false || return 1
            say "GRUB_DISABLE_OS_PROBER=false"
            GRUB_BAD_QUIET=1 grub_regen || return 1
            # a system os-prober found on a USB stick: GRUB cannot address it, its menu entry would
            # not work (and the stick is gone tomorrow). Unplugging it and retrying makes a clean menu.
            local dev usb=()
            grub_bad_devices
            for dev in "${GRUB_BAD[@]}"; do
                if dev_on_usb "$dev"; then usb+=("$dev")
                else warn "GRUB cannot address $dev (a disk the firmware does not list?): the menu entry of the system on it will not work. Boot that one from the firmware boot menu."; fi
            done
            if (( ${#usb[@]} )); then
                warn "Unplug the USB disk with ${usb[*]}, then choose Retry (r): os-prober found a system on it that GRUB cannot boot, and its entry would stay in the boot menu."
                return 1
            fi
            # os-prober's lines: "Found <system> on /dev/..." (not the kernels of this system)
            found=$(grep -E '^Found .+ on /dev/' <<< "$GRUB_OUT")
            if [[ -n $found ]]; then
                while IFS= read -r l; do say "$l"; done <<< "$found"
                note "Boot menu: GRUB found $(grep -c . <<< "$found") other system(s); they are in the menu."
                [[ ${found,,} == *windows* ]] && win=1
            elif [[ -n $DUAL_TARGET ]]; then
                say "no other system yet: the installer of ${OS_TITLE[$DUAL_TARGET]} comes next"
            elif (( ${#OTHER_OS[@]} )); then
                warn "GRUB found no other system, but the firmware lists: ${OTHER_OS[*]}. A system that was not shut down properly (Windows Fast Startup, hibernation) cannot be read: switch it off in Windows (see the note), shut down completely and run the installer again."
            else
                note "Boot menu: no other system found. Connect the disk (or install the other system) and run ./install.sh modules dualboot again."
            fi ;;
        systemd-boot)
            note "Boot menu: systemd-boot shows Windows by itself if its boot loader (EFI/Microsoft) is on the EFI partition that systemd-boot uses. Another EFI partition: copy EFI/Microsoft there, or pick it in the firmware boot menu." ;;
        *)  warn "Boot loader not recognized: add the other systems to your boot menu by hand." ;;
    esac
    (( OTHER_WINDOWS || win )) || return 0
    note "Windows, Fast Startup: switch it off in Windows (Control Panel > Power Options > Choose what the power buttons do), and shut Windows down completely before you start Linux. Otherwise Windows keeps its partition locked and Linux cannot read it."
    note "Windows, clock: Windows takes the hardware clock for local time, Linux for UTC: the time is off by your time zone after switching. Fix it once in Windows (administrator prompt): reg add \"HKLM\\SYSTEM\\CurrentControlSet\\Control\\TimeZoneInformation\" /v RealTimeIsUniversal /d 1 /t REG_QWORD /f"
    note "Windows updates may put the Windows boot manager first in the firmware order: change it back in the firmware setup, or with efibootmgr -o."
    return 0
}

# ── Hardware fixes ────────────────────────────────────────────────────────────────

plan_fixes() {
    local f
    PLAN=()
    fixes_chosen
    (( ${#FIXC[@]} )) || return 1
    detect_boot
    for f in "${FIXC[@]}"; do
        if [[ $BOOTLOADER == grub ]]; then
            grub_value GRUB_CMDLINE_LINUX_DEFAULT
            [[ " $_GV " == *" ${FIX_PARAM[$f]} "* ]] && continue
            PLAN+=("${FIX_PARAM[$f]} into GRUB_CMDLINE_LINUX_DEFAULT: ${FIX_TITLE[$f]}, for ${FIX_WHO[$f]}")
        else
            PLAN+=("!${FIX_PARAM[$f]}: boot loader is ${BOOTLOADER}, add it to the kernel command line by hand")
        fi
    done
    (( ${#PLAN[@]} )) && [[ $BOOTLOADER == grub ]] && PLAN+=("make the boot menu again")
    (( ${#PLAN[@]} ))
}

run_fixes() {
    local f changed=0
    fixes_chosen
    detect_boot
    if [[ $BOOTLOADER != grub ]]; then
        for f in "${FIXC[@]}"; do
            warn "Add ${FIX_PARAM[$f]} to the kernel command line of your boot loader ($BOOTLOADER) by hand."
        done
        return 0
    fi
    for f in "${FIXC[@]}"; do
        grub_value GRUB_CMDLINE_LINUX_DEFAULT
        if [[ " $_GV " == *" ${FIX_PARAM[$f]} "* ]]; then say "${FIX_PARAM[$f]} is set already"; continue; fi
        grub_add_word GRUB_CMDLINE_LINUX_DEFAULT "${FIX_PARAM[$f]}" || return 1
        say "GRUB_CMDLINE_LINUX_DEFAULT += ${FIX_PARAM[$f]}"
        changed=1
    done
    (( changed )) || return 0
    grub_regen || return 1
    need_reboot
    note "Hardware fix: ${FIXC[*]} is in the boot menu now; it takes effect with the next start."
}

# ── Custom kernel ─────────────────────────────────────────────────────────────────

KERNELFORGE=$DOTFILES/kernelforge/bin/kernelforge

plan_kernel() {
    local r
    r=$(uname -r)
    r=${r%%[!0-9.]*}; r=${r%.}
    PLAN=("${KERNEL_VERSION:+Linux $KERNEL_VERSION}${KERNEL_VERSION:-The newest Linux ${r%.*}.x, like the running kernel} from kernel.org, signature checked")
    PLAN+=("only the modules loaded now (localmodconfig), built as $USER_NAME (10 to 40 minutes, 8 GB)")
    PLAN+=("installed next to the running kernel as ...-kf: modules, initramfs, boot entry (root)")
    PLAN+=("the new kernel becomes the default of the boot menu; the running one stays under Advanced options")
    [[ -x $KERNELFORGE ]] || PLAN=("!kernelforge is missing in this repository")
    return 0
}

# kernelforge runs as the user and uses sudo (the installer keeps it alive) for /boot and /lib/modules
run_kernel() {
    local args=(--yes --set-default)
    [[ -x $KERNELFORGE ]] || { warn "$KERNELFORGE is missing"; return 1; }
    [[ -n ${KERNEL_VERSION-} ]] && args+=(--version "$KERNEL_VERSION")
    KF_PROTOCOL=1 KF_NONINTERACTIVE=1 "$KERNELFORGE" "${args[@]}"
}
