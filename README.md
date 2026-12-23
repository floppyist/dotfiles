<!-- The images in assets/readme/ are drawn from dotfiles.conf: run assets/readme/render.py after changing the palette -->
<div align="center">
  <img src="assets/readme/banner.png" width="830" alt="dotfiles: a polybar with workspaces and status capsules, a VPN notification and the two-line shell prompt">
</div>

A complete i3wm desktop (X11) for **Void Linux, Arch, Debian, Ubuntu, Fedora and Alpine**: Polybar, Rofi, Dunst,
Alacritty, tmux, Neovim and a handful of scripts, all in one design. The same desktop also runs on **Wayland**
(sway and Waybar, for HDR and a sharp scale per monitor; see [Wayland](#wayland)). Gruvbox colors on a dark teal-black, one red
accent, sharp corners and JetBrainsMono Nerd Font everywhere. All of it comes from one settings file,
[`dotfiles.conf`](dotfiles.conf); hardware (sensors, backlight, batteries, WiFi, Bluetooth, monitors, mice and
touchpads) is detected, and every guess can be overridden there.

<!-- Gallery: 3 x 240 px fits the README column on GitHub (830 px); click a picture for full size -->
<div align="center">
<table>
  <tr>
    <td align="center"><a href="screenshots/general.png"><img src="screenshots/general.png" width="240" alt="Desktop: i3, Polybar, Alacritty"></a><br><sub><b>Desktop</b> · i3, Polybar, Alacritty</sub></td>
    <td align="center"><a href="screenshots/dunst.png"><img src="screenshots/dunst.png" width="240" alt="Notifications: Dunst, volume OSD"></a><br><sub><b>Notifications</b> · Dunst, volume OSD</sub></td>
    <td align="center"><a href="screenshots/browser.png"><img src="screenshots/browser.png" width="240" alt="Firefox: userChrome.css"></a><br><sub><b>Firefox</b> · userChrome.css</sub></td>
  </tr>
  <tr>
    <td align="center"><a href="screenshots/lazyvim.png"><img src="screenshots/lazyvim.png" width="240" alt="Neovim: LazyVim"></a><br><sub><b>Neovim</b> · LazyVim</sub></td>
    <td align="center"><a href="screenshots/mpv-wrapper.png"><img src="screenshots/mpv-wrapper.png" width="240" alt="Music: mpvim with album cover"></a><br><sub><b>Music</b> · mpvim with album cover</sub></td>
    <td align="center"><a href="screenshots/nerdsaver-modes.png"><img src="screenshots/nerdsaver-modes.png" width="240" alt="Screensaver: nerdsaver"></a><br><sub><b>Screensaver</b> · nerdsaver</sub></td>
  </tr>
</table>
</div>

## Contents

| Look | Daily use | Setup |
| --- | --- | --- |
| [Design](#design) | [Keybindings](#keybindings) | [Dependencies](#dependencies) |
| [Components](#components) | [Shell](#shell) | [Installation](#installation) |
| [Settings](#settings) | [Polybar](#polybar) | [Security notes](#security-notes) |
| [Idle and lock](#idle-and-lock) | [WiFi and VPN](#wifi-and-vpn) | [Troubleshooting](#troubleshooting) |
| [Backup](#backup), [Health watch](#health-watch) | [Monitors and scale](#monitors-and-scale) | [Wayland](#wayland) |

## Design

<img src="assets/readme/palette.png" width="830" alt="Palette: bg, surface, overlay, fg, subtle, muted, accent, accent_text and the bright gruvbox colors">

- **One accent** (`accent`, red by default) marks what is current or focused: the focused workspace, the clock,
  the directory in the prompt, the selected row (a `▌` bar, as in Rofi, fzf and mpvim), the cursor, progress bars.
  `accent_text` is the same color as text on dark backgrounds.
- **Grays have roles:** `surface` for capsules, input bars and selected rows, `overlay` for frames and separators,
  `subtle` for secondary text, `muted` for hints.
- **Bright gruvbox colors** identify things (the WiFi icon is aqua, volume blue, brightness yellow, a VPN tunnel
  green). Red, yellow and orange keep their meaning everywhere: error, warning, urgent.
- **Capsules:** Polybar, the prompt and the tmux status line group information in `surface` blocks with a colored
  icon, separated by a gap. Corners are sharp everywhere: windows, menus, notifications, GTK, Firefox and the
  mouse cursor.

> [!TIP]
> Change `accent = red` in `dotfiles.conf` to `blue`, `aqua` or any `#rrggbb` and run `dotfiles apply`: every
> component follows. `assets/readme/render.py` redraws the pictures of this README in the new colors.

## Components

| Part | What it is |
| --- | --- |
| **Settings** | one file, [`dotfiles.conf`](dotfiles.conf), your own values in `~/.config/dotfiles.conf`: accent, palette, scale, fonts, sizes, gaps, bar capsules, sensors, mouse and touchpad, idle times, keyboard layout, terminal, wallpaper (see [Settings](#settings)) |
| **Monitors** | `displays`: resolution, refresh rate, scale, position, alignment, rotation, primary monitor in Rofi; a window has the same physical size on every monitor (with a TearFree driver); layouts are remembered per set of monitors and come back on hotplug (see [Monitors and scale](#monitors-and-scale)) |
| **Window manager** | `i3wm` with `picom`; on Wayland `sway` (see [Wayland](#wayland)) |
| **Terminal and shell** | `Alacritty`; `bash` with a two-line prompt in the Polybar style and vi mode with vim text objects; `fzf` in the Rofi style (see [Shell](#shell)) |
| **Editor** | `Neovim` (LazyVim, gruvbox; sharp frames, Rofi-style Telescope, mode blocks in the statusline) |
| **Multiplexer** | `tmux` (prefix `Ctrl+a`; status line like Polybar) |
| **Status bar** | `Polybar` (on Wayland `Waybar`, the same capsules): grouped capsules, menus for WiFi, VPN and Bluetooth, event-driven updates, hides the least important capsules when it gets too full (see [Polybar](#polybar)) |
| **Notifications** | `Dunst`: a colored header per app, volume/brightness bar, new mail from `neomutt` |
| **Launcher and menus** | `Rofi`, fzf-style; one shared menu helper for all system menus |
| **Network** | WiFi menu and the `vpn` tool for NetworkManager: WireGuard, OpenVPN, Cisco, FRITZ!Box (see [WiFi and VPN](#wifi-and-vpn)) |
| **Lock and idle** | `xss-lock`, the `nerdsaver` screensaver and `i3lock-color` (clock, input line instead of a ring, status texts); on Wayland `swayidle` and `dotfiles-lock`, the same lock screen |
| **Browser** | `Firefox` (`userChrome.css`/`userContent.css` in the desktop colors; no buttons, a running download is an accent line under the URL bar) |
| **GTK apps** | Adwaita dark with the palette on top (file dialogs, tray menus, polkit prompts) |
| **Mouse cursor** | its own theme, drawn in the palette by `dotfiles apply` (`scripts/dotfiles-cursors`): sharp shapes, the busy indicator in the accent; `light`, `dark` or `accent` |
| **Mail** | `neomutt` (theme in `config/mutt/theme.muttrc`; accounts stay in `~/.config/mutt/muttrc`) |
| **Music** | `mpvim`, a vim-style terminal UI for `mpv` with the album cover (embedded or `cover.jpg`; sharper with `chafa`, `:cover` toggles it); `:dancer` shows a pixel-art sprite dancing to the track instead (`MPVIM_DANCER` picks another Aseprite sheet) |
| **Scripts** | Bluetooth, WiFi, VPN, display (Windows-style and `displays`), power menu, volume/brightness OSD, screenshots (region or window on a frozen screen), screensaver, mail notifications |

## Keybindings

<kbd>Alt</kbd> is the window-manager modifier (`Mod1`), <kbd>Super</kbd> (`Mod4`) is used for system actions.

| Keys | Action |
| --- | --- |
| <kbd>Alt</kbd> <kbd>Return</kbd> | Terminal |
| <kbd>Alt</kbd> <kbd>d</kbd> | Launcher (Rofi) |
| <kbd>Alt</kbd> <kbd>h</kbd> <kbd>j</kbd> <kbd>k</kbd> <kbd>l</kbd> | Focus (with <kbd>Shift</kbd>: move the window) |
| <kbd>Alt</kbd> <kbd>1</kbd> … <kbd>5</kbd> | Workspace (with <kbd>Shift</kbd>: move the window there) |
| <kbd>Alt</kbd> <kbd>b</kbd> / <kbd>Alt</kbd> <kbd>v</kbd> | Split horizontal / vertical |
| <kbd>Alt</kbd> <kbd>f</kbd> | Fullscreen |
| <kbd>Alt</kbd> <kbd>Shift</kbd> <kbd>Space</kbd> | Toggle floating |
| <kbd>Alt</kbd> <kbd>Space</kbd> | Focus between tiled and floating windows |
| <kbd>Alt</kbd> + left drag / right drag | Move / resize a floating window (tiled: move it in the layout / resize the split) |
| <kbd>Alt</kbd> <kbd>r</kbd> | Resize mode (<kbd>h</kbd> <kbd>j</kbd> <kbd>k</kbd> <kbd>l</kbd>, leave with <kbd>Return</kbd> or <kbd>Esc</kbd>) |
| <kbd>Alt</kbd> <kbd>Shift</kbd> <kbd>q</kbd> | Close the window |
| <kbd>Alt</kbd> <kbd>Shift</kbd> <kbd>r</kbd> | Restart i3 |
| <kbd>Alt</kbd> <kbd>Shift</kbd> <kbd>e</kbd> | Power menu (lock, suspend, log out, reboot, shut down) |
| <kbd>Super</kbd> <kbd>l</kbd> | Lock the screen |
| <kbd>Super</kbd> <kbd>p</kbd> | Display menu (PC screen only, duplicate, extend, second screen only, arrange) |
| <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>p</kbd> | Arrange monitors (`displays`) |
| <kbd>Super</kbd> <kbd>b</kbd> (or the display function key) | Bluetooth on/off |
| <kbd>Super</kbd> <kbd>v</kbd> | VPN menu |
| <kbd>Print</kbd> / <kbd>Shift</kbd> <kbd>Print</kbd> or <kbd>Win</kbd> <kbd>Shift</kbd> <kbd>S</kbd> | Screenshot / region screenshot (also copied to the clipboard) |
| Volume keys, microphone key | 5 % per press (never above 100 %), with an on-screen bar; the microphone key mutes or unmutes the microphone |
| `Shift` + volume keys (or knob) | brightness, 5 % per step |
| Brightness keys | 5 % per press (at least one step of the device), with an on-screen bar. The brightness glides to the new value; holding the key ramps smoothly and speeds up (5, 10, 15 … 25 % per repeat: laptop firmware repeats these keys only four times a second). Below 5 % the built-in panel goes dark (0 %) while another monitor is on, e.g. when mirroring; with the panel alone it stops at 5 %. Up, unplugging the other monitor or logging in again brings it back. External monitors (no backlight, `ddcutil` installed): over DDC/CI in 5 % steps, without gliding (a DDC command takes 0.15 s) |

**Region screenshot** (<kbd>Shift</kbd> <kbd>Print</kbd>): the screen freezes and dims, a bar at the top shows the
keys. Drag to take a region (its size is shown next to it), click to take the window under the pointer, <kbd>Return</kbd>
for the whole monitor, <kbd>Esc</kbd> or a right click to cancel. Lines through the pointer show where it is. Without
input it cancels itself after 30 s (sooner when `screensaver_after` is short, so it never blocks the lock).

Terminal tools started from Rofi (audio mixer, htop, neomutt) open as a centered floating window
(`terminal.sh --float`, with the terminal from `dotfiles.conf`).

## Shell

The prompt has two lines (see the picture at the top). The first one is built like Polybar: `user@host` behind
an accent bar (a red `ROOT@host` block for root), the directory in the accent block (last directory bold), then
capsules for git (branch, changes, ahead/behind; a `!` instead of the changes in a repository whose own config could run programs, see [Security notes](#security-notes)), the exit code or signal of the last command, background jobs
and the duration of commands that took 2 s or longer. The second line is the input line; its `▌` shows the vi mode.

- **Vi mode** (readline's own): <kbd>Esc</kbd> switches to normal mode (block cursor, yellow `▌`), <kbd>i</kbd>/<kbd>a</kbd>
  back to insert mode (bar cursor, accent `▌`). Motions, `c`/`d`/`y`, counts, `p`, `u`, `.` work, plus the text
  objects `iw aw iW aW i" a" i' a'` `` i` a` `` `i( a( i[ a[ i{ a{ i< a<` (also `ib`, `iB`) after `c`, `d` or `y`.
  <kbd>v</kbd> opens the line in Neovim (`$VISUAL`); it runs when you save and quit.
- **History and fzf:** <kbd>Up</kbd>/<kbd>Down</kbd> search the history for lines starting with what is typed;
  <kbd>Ctrl</kbd> <kbd>r</kbd> (history), <kbd>Ctrl</kbd> <kbd>t</kbd> (files) and <kbd>Alt</kbd> <kbd>c</kbd> (cd)
  open fzf in place of the second prompt line, styled like Rofi (input on top, accent bar on the selected row).
- **Fast:** all of it is readline itself (`~/.config/readline/inputrc`, `config/bash/vim.bash`), nothing runs while you type, and the
  prompt starts no subshell (bash 5.3). A new shell starts in about 20 ms; `git` only runs inside a repository.
- **Emacs keys instead:** remove `set -o vi` from `.bashrc`; the prompt then always shows the insert-mode bar.
- **A tidy home:** `config/shell/env.sh` (sourced first by `.bashrc` and by `start-session`) sets the XDG
  directories and points the programs that would write into `~` there: the X session (`~/.config/X11/xinitrc`,
  `xresources`, the X cookie in `$XDG_RUNTIME_DIR`), readline, the bash history (`~/.local/state/bash/history`),
  the cursor theme (`~/.local/share/icons`), CUDA, npm, Gradle, Wine, Docker, Cargo, Python and the pi agent
  (moved only while pi is not running).
  `./install.sh links` moves what is still in `~` there (only into free places; caches are dropped when the new
  place has one). Left in `~` are what has no setting: `.bashrc`, `.bash_profile`, `.ssh`, `.pki`, `.steam`,
  `.android` and some games.

## Polybar

Tray icons (`tray`): a left click opens the application, always as a floating window, a right click its menu in
the look of the desktop. The launcher (`launcher`) tags games with "Game" and hides entries nobody starts from there
(the list `HIDE` in it). While [Muxy](https://git.pi/floppyist/muxy) is the guest of another
Muxy, the music capsule shows the host's song and its time instead of the local one, and a click votes to skip it
(the host's rules decide: alone at once, else with the majority). Click the WiFi, VPN or Bluetooth capsule for its menu; right-click VPN or Bluetooth to toggle it (VPN: the last
used profile). The Bluetooth menu pairs new devices too ("scan for new devices"; trusted, so headphones reconnect by
themselves), and headphones still connected from the last session get their music link (A2DP) back when you log in
(`bt-audio-restore`: otherwise they stay in 16 kHz call quality). Headphones that connect always become the output, also after a Sunshine stream. `bt-agent` confirms pairings, only of devices chosen in this menu (game controllers need that). Click the IP address to copy it, the music to play/pause (right-click: next, mouse wheel: 5 s forward or back), the clock for the
full date; click the volume to mute it, right-click it for `pulsemixer`. The mouse wheel on the volume or the
brightness changes it (5 % per notch, with the on-screen bar), and with the pointer there the digit keys set it at
once: <kbd>1</kbd> = 10 % ... <kbd>9</kbd> = 90 %, <kbd>0</kbd> = 100 % (X11; until 5 s after the last mouse movement, so
that a pointer left there does not swallow what you type).

**System capsule:** CPU load `[temperature]`, GPU load `[temperature]`, memory, fan: each temperature right behind
the load it belongs to, red from 80 °C (CPU) / 83 °C (GPU); the fan red when it stops. GPU: NVIDIA (proprietary
driver) or AMD; Intel and nouveau have no load counter, a laptop leaves NVIDIA out (polling would keep a hybrid
laptop's graphics card awake). Click the GPU for `nvtop` (or `nvidia-smi`).

**Updates:** the number of pending package updates (yellow), hidden while the system is up to date. Checked every
2 hours without root (xbps, pacman with `pacman-contrib`, dnf, apt and apk as of their last sync); click it to run
the update in a floating terminal, right-click to count again.

Capsules without their hardware hide themselves: no WiFi adapter, Bluetooth adapter, backlight, battery, sound
output, temperature sensor, GPU or fan sensor, no capsule. `bar_hide` in `dotfiles.conf` leaves out others;
`temperature_sensor`, `fan_sensor` and `backlight` pick another sensor or device than the detected one
(`dotfiles list` shows what was found).

**When the bar gets too full** (a long song title, many workspaces, tray icons), Polybar would cut off the
right end, the clock first. `polybar-fit` measures both halves of the bar and hides capsules until everything
fits, in this order: CPU/GPU/memory/fan, then volume/brightness, then music and updates. They come back as soon as
there is room again. An empty capsule (the tray without icons) takes no gap.

**Nothing jumps.** Numbers are right-aligned in fields of fixed width, so `5%`, `12%` and `100%` take the same room and the
capsules on the left stay where they are.

**Nothing polls.** Every module updates when something changes:

| Module | Updated by |
| --- | --- |
| Workspaces | Polybar itself (i3 IPC) |
| Volume | the keys and the mouse wheel push the new value straight into the capsule; changes made elsewhere arrive through `polybar-watch` with `pactl subscribe` (output and server events; PipeWire or PulseAudio). A sound server that starts after the bar (at login) is picked up within a second or two |
| Brightness | the brightness keys and the mouse wheel (`polybar-msg ... send`, following the glide) |
| Local AI | `polybar-watch` with llama-swap's event stream (a robot while a model holds graphics memory; click: chat, right click: unload), the picture model within 30 s |
| Music | `playerctl --follow`: once per second while playing, nothing while paused |
| WiFi, IP, VPN, Bluetooth, battery | `polybar-watch` with `nmcli monitor`, `ip monitor`, `gdbus monitor` (bluez), `udevadm monitor` (charger, battery); plus a slow fallback refresh |
| CPU, memory, temperature, clock | sampled inside Polybar (reads `/proc`, starts no programs) |
| GPU, fan | `bar-sys`: reads `/sys` every 2 s / 5 s; NVIDIA has no file for it: one `nvidia-smi -lms` each for load and temperature that keeps running |
| Updates | `polybar-watch`: the package manager every 2 hours, and right after an update from the capsule |
| Overflow (`polybar-fit`) | inotify on the module outputs, i3 IPC events, X events of the tray |

## WiFi and VPN

**WiFi:** click the WiFi capsule (or start "wifi" in Rofi) and pick a network (`●` connected, a lock icon for
secured ones). A saved profile is used as it is; for a new network, or when the saved password is rejected, Rofi
asks for the password (three attempts). WPA-Enterprise networks (eduroam) need `nm-connection-editor`.

**VPN:** <kbd>Super</kbd> <kbd>v</kbd> or a click on the shield opens the menu: every VPN profile NetworkManager knows
(`●` connected, `◐` connecting), select one to connect or disconnect. One tunnel is up at a time.

- **Add a VPN…** imports a WireGuard `.conf` (built into NetworkManager), an OpenVPN `.ovpn` or a Cisco `.pcf`
  (with the NetworkManager plugin) from Downloads, Documents, Desktop or a path; asks for the name and missing
  passwords. **FRITZ!Box (IPsec)** sets up older boxes (FRITZ!OS before 7.50) step by step; newer boxes export a
  WireGuard file. Other types (OpenConnect, L2TP, IKEv2) open `nm-connection-editor`.
- **Manage profiles…** switches autoconnect on or off and removes profiles.
- On the shell: `vpn list`, `vpn status`, `vpn up [NAME]`, `vpn down [NAME]`, `vpn toggle`,
  `vpn import [--dry-run] FILE [NAME]`, `vpn fritzbox`, `vpn autoconnect NAME on|off`, `vpn remove NAME`
  (`vpn --help`).

New VPN profiles never connect on their own. Tunnels that carry all traffic use only their own DNS servers, and a
WireGuard full tunnel also takes IPv6, so neither can leak around it. `PreUp`/`PostUp` hooks in WireGuard files
and OpenVPN scripts are never run.

> [!NOTE]
> New WiFi and VPN profiles are stored system-wide, with their keys readable by root only. Adding one, or storing a
> new password, therefore asks for your login password in a polkit dialog (once per change). Connecting and
> disconnecting need no password.

## Settings

Two files: [`dotfiles.conf`](dotfiles.conf) in the repository holds the defaults and documents every key; your
own values go into `~/.config/dotfiles.conf` (only the keys you change; it wins, and `git pull` never touches it).

```bash
dotfiles edit                     # opens ~/.config/dotfiles.conf (created if missing), applies after saving
dotfiles set accent blue          # changes one key there
dotfiles apply                    # after editing by hand
```

`dotfiles apply` checks every value (unknown keys and invalid values are reported, nothing is changed then),
renders `templates/*` into `~/.config/dotfiles/`, draws the cursor theme into `~/.local/share/icons/dotfiles`, and reloads i3,
Polybar, dunst and tmux. Alacritty, Rofi and fzf pick the change up by themselves, Neovim, GTK programs, Firefox and
open shells on their next start (also the new cursor). Idle times and the keyboard layout are applied immediately.

| Group | Keys |
| --- | --- |
| Colors | `accent` (gruvbox name like `red`, `blue`, `aqua` or `#rrggbb`), `accent_text`, `bg`, `surface`, `overlay`, `fg`, `subtle`, `muted` |
| Scale | `scale` (`auto` or a number like `1.25`), `auto_dpi`, `firefox_scale` (see [Monitors and scale](#monitors-and-scale)) |
| Fonts | `font` (a Nerd Font), `font_size_terminal`, `font_size_bar`, `font_size_menu`, `font_size_notify`, `font_size_window` |
| Layout | `bar_height`, `border_width`, `gaps`, `terminal_opacity`, `terminal_padding_x`, `terminal_padding_y`, `cursor_style` (`light`, `dark`, `accent`), `cursor_size` |
| Bar | `bar_hide` (capsules to leave out), `temperature_sensor` (`auto`, `none` or a sensor name), `fan_sensor` (`auto`, `none` or e.g. `nct6797:fan2`), `backlight` (`auto`, `none`, `ddc` for external monitors over DDC/CI, or a device) |
| Input | `mouse_acceleration` (`flat`, `adaptive`), `mouse_speed`, `touchpad_tap`, `touchpad_natural_scroll`, `touchpad_acceleration`, `touchpad_speed` (`auto` leaves a setting to libinput or your Xorg config), `keyboard_layout` (`auto` = the system's), `display_key` (what the XF86Display key does: `display`, `bluetooth`, `none`) |
| Behaviour | `terminal`, `wallpaper` (empty: the background color), `screenshot_dir` (`auto`: your pictures folder), `compositor` (`auto`, `glx`, `egl`, `xrender`, `off`; with NVIDIA picom runs without frame pacing: no hang and no flicker when a window is moved or resized), `wobbly_windows` (`off`, `1` to `5`: windows bend while they are moved, like in Compiz; needs the patched `picom` of [void-custom](https://git.pi/floppyist/void-custom)), `vrr` (`auto`, `on`, `game`: G-SYNC / FreeSync always or only while a game runs, see below), `screensaver_after`, `lock_after`, `display_off_after` |

**Variable refresh rate** (`vrr`, NVIDIA on X11): `on` switches G-SYNC Compatible on also for Adaptive-Sync /
FreeSync monitors NVIDIA has not validated; the desktop keeps the full refresh rate, because picom never gets VRR
(`__GL_GSYNC_ALLOWED=0`) and fullscreen games bypass it (`unredir-if-possible`). That is the recommended setting: VRR
changes are mode sets, with `on` nothing switches. `game` switches it on only while a game runs (for a compositor
that would use VRR): `vrr-game watch` (started by i3) sees every Steam game by itself (its `reaper SteamLaunch`
process), a game from elsewhere runs as `vrr-game COMMAND`; the monitor goes dark for a moment when a game, or its
launcher, starts and ends. Above the monitor's refresh rate VRR ends and the picture tears without V-Sync: in games
turn V-Sync on, or limit the frame rate a little below the refresh rate (117 at 120 Hz). Do not switch on NVIDIA's
G-SYNC indicator (`ShowGraphicsVisualIndicator`): Proton games with DXVK (Vulkan) stay black with it.

Other commands: `dotfiles check`, `dotfiles get accent`, `dotfiles list` (also shows what was detected:
`temperature_path`, `backlight_device`, `bar_modules_right`, ...).

Mouse and touchpad settings are set with `xinput` when the session starts and whenever a device is plugged in
(`input-setup watch`), as your user: no Xorg config in `/etc`. Machine-specific shell additions (PATH entries,
variables, aliases) go into `~/.config/bash/local.bash`, which `.bashrc` sources.

The configs include the generated files (`include ~/.config/dotfiles/i3.conf`, `include-file` in Polybar,
`@import` in Rofi and GTK, `import` in Alacritty, `source-file` in tmux, `FZF_DEFAULT_OPTS_FILE` for fzf, a drop-in in
`~/.config/dunst/dunstrc.d/`). Shell scripts read `~/.config/dotfiles/theme.sh`.
To change the design itself, edit the configs or the templates in `templates/`.

## Monitors and scale

**Scale.** All sizes in `dotfiles.conf` are at scale 1; `scale` multiplies all of them: fonts, the bar, Rofi,
notifications, borders, gaps, the cursor, the lock screen, the screenshot overlay, Firefox, GTK and Qt programs.
Fractional values work (`1.25`, `1.5`, `1.75`).

`scale = auto` (the default) makes **a window the same physical size on every monitor**, measured on the
primary monitor (the one with the bar). Its scale is its pixel density (resolution and size from the monitor itself)
divided by `auto_dpi` (175), in steps of 0.25:

| Primary monitor | dpi | scale |
| --- | --- | --- |
| 14" laptop, 1920×1080 | 158 | 1 |
| 13" laptop, 2560×1600 | 227 | 1.25 |
| 15.6" laptop, 3840×2160 | 282 | 1.5 |
| 24", 1920×1080 | 92 | 1 |
| 27", 2560×1440 | 109 | 1 |
| 27", 3840×2160 | 163 | 1 |

Lower `auto_dpi` makes everything larger, higher makes it smaller (at 125: 1.25, 1.75, 2.25, 1, 1, 1.25). The
scale can also be chosen in <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>p</kbd> → the monitor → Scale.

How it works: X11 has one DPI for the whole screen. The desktop is drawn at the primary monitor's scale
(`Xft.dpi`, pixel-sharp there), and every other monitor shows an area of the screen that the graphics card scales
to its panel by the ratio of the densities (`xrandr --scale`). Example: a 14" laptop (158 dpi) as the primary and a
24" 1080p monitor (92 dpi): the monitor is scaled down 1.71 times, and a window that is 10 cm wide on the laptop is
10 cm wide there too. Monitors of the same density (three identical ones, say) are never scaled. A scaled monitor
looks a little softer (the more, the larger the factor) and costs some GPU time. A fixed number (`scale = 1.5`) is
used on every monitor, and nothing is scaled.

Scaling needs a graphics driver that does it **without tearing**: TearFree in AMD's Xorg driver
(`xf86-video-amdgpu`, `xf86-video-ati` for old cards; the installer's Graphics module installs it). While a
monitor is scaled, `displays` turns TearFree on for every monitor (Xorg then draws the mouse pointer in software,
which also turns off the page flips the other monitors would rely on) and back to `auto` afterwards (a
`TearFree` option of your own in xorg.conf is overridden). Xorg's
modesetting driver (Intel, AMD without its driver, nouveau) and NVIDIA's copy a scaled picture out of step with the
monitor: it tears and the pointer flickers. With those every monitor shows the desktop 1:1 (sharp, no tearing, but a
window is larger on a less dense monitor); <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>p</kbd> says so.
`firefox_scale` makes Firefox larger or smaller than the rest (`1.1` = 10 % larger).

When the scale changes (a monitor plugged in, another resolution), i3 restarts in place (the windows stay), the
bar, Rofi, dunst and open terminals follow at once; Firefox, GTK and Qt programs on their next start. GTK draws
its widgets (not the text) only at whole factors: from scale 2 on that is `GDK_SCALE`, set when you log in.

**Arrange monitors** with <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>p</kbd> (or "Arrange" in <kbd>Super</kbd>
<kbd>p</kbd>): pick a monitor, then its resolution, refresh rate, scale, rotation, position (left of, right of,
above, below, mirror), make it the primary one (the bar) or turn it off/on. **Alignment** lines a monitor up with its
neighbour when they differ in height: top edges, centers or bottom edges level, or move it in 1 cm steps until the
pointer crosses the edge where the screens really meet. A change that could leave a screen dark is reverted after
15 s unless you confirm it. The layout is remembered for this set of monitors
(`~/.local/state/dotfiles/displays.json`) and comes back when you plug them in again and when you log in. A set
of monitors without a saved layout is extended side by side, the laptop panel first. On the shell:
`displays restore`, `displays save`, `displays scale` (the desktop scale and how each monitor is scaled).

## Wayland

The desktop has a second session: **sway** instead of i3, **Waybar** instead of Polybar, the same look, keys,
menus, scripts and `dotfiles.conf`. What it adds over X11:

- **HDR** per monitor: <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>p</kbd> → the monitor → HDR (only shown when the
  monitor reports HDR in its EDID). It needs sway 1.12 and its Vulkan renderer: with `renderer = auto` sway starts
  with Vulkan as soon as a saved layout has HDR on, so the first switch takes effect at the next login.
- **Every monitor sharp at its own scale** (sway scales per monitor; no GPU scaling, no TearFree needed). `scale =
  auto` gives each monitor its own `dpi / auto_dpi` (in 1/120 steps, the precision of Wayland's fractional scale),
  so a window has the same physical size everywhere; a number gives all of them that scale.

**Choosing:** the installer asks (X11, Wayland or both). `session = x11|wayland` in `dotfiles.conf` is what
logging in on tty1 starts (`start-session`); with both installed the other one starts by hand from a console:
`startx` or `start-sway`. `dotfiles set session wayland` switches the default.

What is different on Wayland:

| | X11 | Wayland |
| --- | --- | --- |
| Lock screen | `i3lock-color` via `xss-lock` | `dotfiles-lock` (GTK, `ext-session-lock`, the same look; checks the password with PAM) via `swayidle`; `swaylock` where gtk-session-lock is not packaged (Fedora, Alpine) |
| Dimming of windows without focus | `picom` | `sway-dim` (sway's opacity) |
| Mirroring monitors | `xrandr` | `wl-mirror` in a fullscreen window on the mirroring monitor |
| Screenshots | `scrot` | `grim`, the same region overlay (`snip`) |
| Clipboard | `xclip` | `wl-clipboard` (both through `clip`) |
| Mouse and touchpad | `xinput` | sway's `input` from the same `dotfiles.conf` keys |
| Programs without Wayland support | | run through Xwayland |

**NVIDIA:** sway runs on the proprietary driver (Void) with its kernel mode setting: the installer writes
`options nvidia_drm modeset=1` into `/etc/modprobe.d/` when you choose Wayland with it, `start-sway` passes
`--unsupported-gpu`. nouveau runs sway, but slowly and without HDR on most cards.

**Versions:** sway 1.12 (HDR) is in Arch and Void; Debian 13 has 1.10, Ubuntu 26.04, Fedora 43 and Alpine 3.23
have 1.11: everything but HDR works there. Waybar 0.12 or newer. sway writes its log to
`~/.local/state/dotfiles/sway.log`.

## Idle and lock

| When | What happens |
| --- | --- |
| 60 s idle | Screensaver (`nerdsaver`), any input ends it |
| 300 s idle | Screen locks, display turns off |
| (change) | `screensaver_after`, `lock_after`, `display_off_after` in `dotfiles.conf` |
| Suspend, lid close, `loginctl lock-session` | Screen locks **before** the system sleeps |

`xss-lock` owns the locking (see `config/i3/config`; on Wayland `swayidle`, started by `scripts/idle-setup`). While a window is fullscreen, or a program from `inhibit_procs`
in `config/nerdsaver/config` runs (opencode, pi), neither the screensaver nor the lock starts.
If sound is playing when the screensaver starts, it shows the `music` visualizer (needs `python3-numpy`; it captures the
speaker output with `parec`/`pw-record`) instead of rotating through all savers.
Notifications are paused while the screen is locked.

## Backup

Optional (`./install.sh modules backup`, Void only). Cron starts it once a day as soon as the PC is on; it stays silent
and shows a short message on the desktop when it is done. A failure also goes into the Signal chat; it then tries again every
hour.

- **What:** the home without caches and downloads ([`excludes`](config/backup/excludes)), `/etc`, game saves, the list
  of installed packages and, over SSH, a Gitea server and folders on other computers.
- **Where:** a [restic](https://restic.net) repository on `/mnt/backup-1`, then a copy on `/mnt/backup-2`. Both must be
  mounted disks, otherwise nothing is written. Each forgets old snapshots by itself (7 daily, 4 weekly, 12 monthly), and
  once a week a part of the data is read back.
- **Settings:** `~/.config/backup.conf` (template: [`backup.conf`](config/backup/backup.conf)), then run the module again.
- **Password:** made at the first run. **Keep the output of `sudo backup key` outside the PC**, without it nobody can
  read the backups.
- **Gitea server:** install [`gitea-export`](config/backup/gitea-export) there as `/usr/local/sbin/gitea-export` and
  allow only this command: `permit nopass USER as root cmd /usr/local/sbin/gitea-export args` in `/etc/doas.d`.
  Further folders of the server: one per line in `/etc/gitea-export.paths` there. On Alpine
  [`config/server/setup.sh`](config/server/setup.sh) does all of it.

```sh
sudo backup status                 # last run, snapshots
sudo backup run                    # back up now
sudo backup restic restore latest --tag pc --target /tmp/restore --include /home/me/images
sudo backup restic dump --tag gitea latest gitea.tar > gitea.tar
```

After losing the PC: install restic, connect one of the disks and run `restic -r /mnt/backup-1/restic restore latest
--tag pc --target /somewhere` with the password.

## Health watch

`health-watch` runs as root every 5 minutes and reports a problem **once** (again after a week, and when it is gone): on
the desktop and, when [the Signal chat](#security-notes) is set up, on the phone. Without a network the message is kept
and sent later (`signal-agent notify TEXT` does the same for scripts of your own).

| It watches | Reported when |
| --- | --- |
| Disks (SMART, hourly and after a backup; sleeping disks are not woken) | failing, unreadable sectors, more replaced sectors than at the first look, an SSD at 90 % of its life |
| Space and file systems | 90 % full, errors, only readable |
| Kernel messages | errors of disks, file systems, processor, memory or graphics card; a program ended because the memory was full |
| Temperatures, fans | CPU from 90 °C, GPU from 88 °C for 10 minutes; a fan that turned and stands still |
| Services, containers | not running or restarting over and over (not when you stopped them) |
| The last shutdown | there was none: a crash or a power cut |
| The backup | the last good one is older than 3 days (although the PC was on) |
| A server (`server = HOST` in `~/.config/health.conf`) | not reachable for 10 minutes, its disk 90 % full |

`sudo health-watch $USER --show` prints what it finds now. A PC that is off or hangs cannot report anything; it does so
after the next start.

**A server of its own (Alpine, Raspberry Pi):** [`config/server/setup.sh`](config/server/setup.sh) installs the same
watch there. It also looks at the OpenRC services, the voltage, pages that have to answer (`check = URL`) and network
outages (`network = yes`), both in `/etc/health.conf`. It reports into a Signal chat of its own, also while the PC is
off. That chat is only for reading: nothing you write there is carried out.

## Dependencies

The installer installs all of it (see [Installation](#installation)), in modules. The table lists Void Linux's
package names; [`install/pkgmap.sh`](install/pkgmap.sh) has the names on Arch, Debian, Ubuntu, Fedora and Alpine.
What a distribution does not package, or only in a version too old for this desktop, comes from its project with
a pinned version and SHA-256 ([`install/upstream.sh`](install/upstream.sh)):

| Program | Where | How |
| --- | --- | --- |
| `i3lock-color` 2.13.c.5 | Arch, Debian, Ubuntu, Fedora | built from source, installed into `/usr/local` |
| `xss-lock` 0.3.0 | Alpine | built from source, `/usr/local` |
| `xbanish` 1.8 | Arch (only in the AUR) | built from source, `/usr/local` |
| `fzf` 0.74.5, `neovim` 0.12.6, `tree-sitter` 0.27.1 | Debian 13 (fzf 0.60, Neovim 0.10, tree-sitter 0.22 are too old) | release binaries into `~/.local/opt`, linked into `~/.local/bin` |

| Module | Packages | It also |
| --- | --- | --- |
| **Desktop** (always) | X11: `xorg-minimal xinit xauth xrdb xsetroot xset xrandr setxkbmap xinput i3 picom polybar libdbusmenu-gtk3 feh xclip xbanish scrot xss-lock i3lock-color libXScrnSaver`; Wayland: `sway swaybg swayidle swaylock Waybar grim wl-clipboard wl-mirror xorg-server-xwayland xdg-desktop-portal-wlr gtk-layer-shell gtk-session-lock`; both: `rofi dunst libnotify alacritty dbus elogind polkit polkit-gnome python3 python3-gobject python3-cairo python3-numpy gtk+3 adwaita-icon-theme fontconfig dejavu-fonts-ttf desktop-file-utils git curl xz fzf tmux ncurses bash` (elsewhere also `procps`, `util-linux`, `iproute2`, ...; Debian and Fedora get `mate-polkit`, they have no `polkit-gnome`) | downloads JetBrainsMono Nerd Font, enables `dbus` and, except with runit (D-Bus starts it there), `elogind` (Alpine also `udev`), removes the Xorg mouse config of an earlier version (mouse and touchpad settings are set per user now), writes your console keymap into `~/.config/dotfiles.conf` as `keyboard_layout` when X has none, and `session`, links the files, generates the theme |
| **System update** | | updates the package manager and the whole system first |
| **Graphics drivers** | `mesa-dri`, plus for Intel `vulkan-loader mesa-vulkan-intel intel-video-accel`, for AMD `vulkan-loader mesa-vulkan-radeon mesa-vaapi xf86-video-amdgpu` (`xf86-video-ati` instead on the kernel driver radeon), for NVIDIA `mesa-vulkan-nouveau` or a proprietary driver (`nvidia`, `nvidia580`, `nvidia470`, with `void-repo-nonfree linux-headers`); `nvtop` for AMD and the proprietary NVIDIA driver | finds the GPUs itself (AMD's Xorg driver: TearFree, see [Monitors and scale](#monitors-and-scale)); removes the software pointer an earlier version installed; proprietary NVIDIA with Wayland: `nvidia_drm modeset=1`; with the proprietary driver `nvidia` on a desktop PC a GPU minimum clock at every boot (`/etc/rc.local`, `nvidia-smi -lgc 1200,max`: from its lowest power state the GPU ramps up too slowly, moving or resizing windows stutters; about 5 W) |
| **Audio** | `pipewire wireplumber alsa-pipewire pulseaudio-utils pulsemixer` | routes ALSA programs through PipeWire (Void; elsewhere its package does) |
| **Network** | `NetworkManager libnm NetworkManager-openvpn NetworkManager-vpnc network-manager-applet` | Void: replaces dhcpcd and wpa_supplicant, takes their WiFi networks along. Elsewhere: enabled when no other service manages the network, else a note how to switch |
| **Bluetooth** | `bluez libspa-bluetooth` | enables the Bluetooth service |
| **Laptop** | `brightnessctl` | udev rule for the backlight, your user in the group `video` |
| **Monitor brightness** (on without a backlight: desktop PCs) | `ddcutil` | loads `i2c-dev` now and at every boot: the brightness keys and capsule set external monitors over DDC/CI |
| **Games** | `gamemode` | `vm.max_map_count = 1048576` and, without systemd, 524288 open files per process (`/etc/sysctl.d/80-games.conf`, `/etc/security/limits.d/20-nofile.conf`): DayZ, Fallout 4 and others crash under Proton with the defaults. GameMode for every Steam game (`vrr-game watch` registers it): the CPU's energy preference at `performance` while a game runs and back afterwards (`cpu-epp`, udev rule `91-cpu-epp.rules`, your user in the group `gamemode`) |
| **Compressed swap** | `zramen` (systemd: `zram-generator`) | Swap in RAM, compressed with zstd (zram): a quarter of the RAM, at most 8 GiB, only taking memory for what is swapped out. When the RAM runs full, rarely used pages go there instead of the system freezing or the kernel killing the biggest program. `vm.swappiness = 100`, `vm.page-cluster = 0` (`/etc/sysctl.d/99-zram.conf`). Not on OpenRC |
| **Neovim** | `neovim git gcc make tree-sitter-cli ripgrep fd curl unzip nodejs openjdk21` | installs the plugins of `lazy-lock.json` |
| **Firefox** | `firefox noto-fonts-emoji` | puts the look into your profile |
| **Mail** | `neomutt` | sources the theme in your muttrc |
| **Music** | `mpv mpv-mpris playerctl ffmpeg chafa python3-Pillow` | Void: links the MPRIS plugin into `~/.config/mpv/scripts` (Void installs it where mpv does not look; without it the music capsule does not see mpv) |
| **Tools** | `htop xdg-utils`, `gitleaks` 8.30.1 into `~/.local/opt` | `git push` checks the new commits for passwords, keys and tokens in every repository (`git-check-secrets`, git 2.54 or newer), see [Security notes](#security-notes) |
| **Discord** (x86_64 with glibc) | Discord's own launcher 1.0.176 into `~/.local/opt`, with `libXScrnSaver nss` | it downloads the program on the first start and updates itself |
| **Agent through Signal** (optional, x86_64 with glibc) | `signal-cli` 0.14.11 into `~/.local/opt` | nothing runs before `signal-agent setup` links your account; see [Security notes](#security-notes) |
| **Streaming** | `obs`; on Void (x86_64, glibc) also Sunshine 2026.914.233613, the project's AppImage unpacked into `~/.local/opt` | Sunshine: udev rule and the module `uhid` for virtual input devices. It runs when you start it (Rofi: Sunshine); settings and pairing with Moonlight: `https://localhost:47990` |
| **Firewall** (Void only) | `nftables` | `/etc/nftables.conf`: outgoing everything, incoming only answers, ping, DHCP, and SSH, Steam and Sunshine from the home network; Docker containers reach the network, nothing new from outside reaches them. Rules that are there already are kept as `nftables.conf.before-dotfiles` |
| **Containers** | `docker docker-compose docker-buildx`, with the proprietary NVIDIA driver `nvidia-container-toolkit` | enables the service `docker`, your user in the group `docker`; NVIDIA: the runtime in `/etc/docker/daemon.json` (`--gpus all`) and the CDI description `/etc/cdi/nvidia.yaml` (`--device nvidia.com/gpu=all`), made again after a driver update |
| **Dual boot** (experimental; on when another system is found) | with GRUB: `os-prober ntfs-3g`; for a second Linux also `gnupg`, for Windows `dosfstools wimlib` | sets `GRUB_DISABLE_OS_PROBER=false`, makes the boot menu again and checks that Windows or another Linux is in it; notes on Fast Startup, the clock and the boot order, see [Dual boot](#dual-boot) |
| **Hardware fixes** (on when this machine needs one) | none | kernel parameters for special hardware, chosen in a screen of their own, see [Hardware fixes](#hardware-fixes) |
| **Custom kernel** (experimental; off by default; Void only) | `base-devel flex bison bc openssl-devel elfutils-devel zlib-devel pahole perl cpio kmod gnupg xz curl python3 dracut` | builds and installs a kernel for this machine, see [Custom kernel](#custom-kernel) |
| **Backup** (optional, Void only) | `restic smartmontools sqlite cronie` | `config/backup/backup` as `/usr/local/sbin/backup` and `/etc/cron.d/backup`, see [Backup](#backup) |
| **Health watch** (Void only) | `smartmontools cronie` | `config/health/health-watch` as `/usr/local/sbin/health-watch` and `/etc/cron.d/health`, see [Health watch](#health-watch) |
| **Login screen** (Void, X11) | `lightdm lightdm-gtk-greeter liblightdm-gobject` | `dotfiles-greeter`: the login in the look of the lock screen (Enter logs in, F11 restarts, F12 shuts down), copied to `/usr/local/lib/dotfiles-greeter` with font and colors: run the module again after changing them. Look at it: `dotfiles-greeter --demo`. The text login stays on Ctrl+Alt+F1; undo: `sudo rm /var/service/lightdm` |
| **Start the desktop on login** | | `start-session` after logging in on tty1: `startx` or `start-sway`, as `session` says |

Minimum versions: i3 4.22, sway 1.10 (HDR: 1.12), waybar 0.12, polybar 3.6, picom 12 (uses the `rules` syntax), rofi 1.7, dunst 1.9, scrot 1.7,
bash 5.1 (text objects; 5.3 for the duration capsule and the prompt without subshells), tmux 3.2,
alacritty 0.14 (`[general] import`), fzf 0.66 (`--gutter`), NetworkManager 1.20.

Other distributions: install the same programs with your package manager, then run `./install.sh`; without a known
package manager it leaves out packages and services and only sets up your home directory.

## Installation

> [!WARNING]
> `install.sh` is in daily use on **Void Linux** (glibc, runit, elogind). On **Arch, Debian 13, Ubuntu 26.04,
> Fedora 43+ and Alpine 3.23+** (pacman, apt, dnf, apk; systemd or OpenRC) the package lists and the builds were
> run in containers, but not yet on real hardware: services, the network switch and the first login. It changes
> system files as root (`/etc`, services, the network stack). Read the plan the installer shows before you confirm
> it, and use it at your own risk. Derivatives (Mint, Pop!_OS, EndeavourOS, ...) are treated like their base.

### 1. Get the repository

On a fresh system, as your user (it has to be allowed to use sudo: group `wheel`, on Debian and Ubuntu `sudo`;
Alpine: `apk add sudo bash` first):

```bash
sudo xbps-install -S git      # Arch: pacman -S git, Debian/Ubuntu: apt install git, Fedora: dnf install git, Alpine: apk add git
git clone https://github.com/floppyist/dotfiles ~/dotfiles
cd ~/dotfiles
```

Any directory works; everything is linked from where the repository is.

### 2. Run the installer

```bash
./install.sh
```

A full-screen installer in the colors of the desktop (it needs nothing but bash, also on the Linux console):

- **Complete installation** sets up everything for this machine; it asks for the session first (X11, Wayland or
  both). Modules it has no use for are left out (Bluetooth
  without an adapter, the backlight without one, starting X when a display manager is enabled).
- **Choose modules** lists the modules with what each one installs and changes; <kbd>Space</kbd> picks them.
- **Update links** only links new and moved files and generates the theme again, without packages or root: for
  after `git pull`.

Before anything changes it shows the plan: the new packages with their download size, what changes as root and
what in your home directory. sudo then asks for your password once. The steps run with a progress bar and their
live output; a step that fails can be retried or skipped, <kbd>Ctrl</kbd> <kbd>c</kbd> stops after the current step
(a running package manager is never interrupted). Every run writes a log to `~/.local/state/dotfiles/`.

The complete installation, in this order:

1. Updates the system, then installs the packages of all modules in one transaction (Alpine: enables the
   community repository first). The graphics drivers follow the GPUs it finds; with an NVIDIA card on Void it asks
   which driver (nouveau or proprietary; other distributions get nouveau, install the proprietary driver their way).
   Then it builds or downloads what the distribution lacks (see [Dependencies](#dependencies)).
2. Downloads JetBrainsMono Nerd Font (7 MB from the Nerd Fonts release, checked against a fixed SHA-256) into
   `~/.local/share/fonts`, instead of all Nerd Fonts from `nerd-fonts-ttf` (1.5 GB).
3. Enables `dbus`, `elogind` (not with runit: D-Bus starts it) and Bluetooth (where the init system does not have them anyway), installs the udev
   rule for the backlight, adds you to the group `video`, routes ALSA through PipeWire (Void), makes bash your login
   shell if it was `sh`.
4. Links every file of `config/` into `~/.config/` (file by file, e.g. `~/.config/i3/config`, so your own files in
   those directories stay), the dotfiles into `~/`, the scripts into `~/.local/bin/` and the launchers into
   `~/.local/share/applications/` (see [Launchers](#3-launchers)). Files in the way are kept as
   `*.bak-<timestamp>`, links to files that were removed from the repository are deleted.
5. Firefox: links `userChrome.css` and `userContent.css` into your profile (Firefox creates one first if there is
   none) and switches them on in `user.js`. neomutt: adds the theme to your muttrc (or creates `~/.config/mutt/muttrc`).
6. Runs `dotfiles apply` (theme files, cursor theme). Your console keymap becomes `keyboard_layout` in
   `~/.config/dotfiles.conf` when X has no layout of its own.
7. Installs the Neovim plugins at the versions of `lazy-lock.json`; language servers and Treesitter parsers follow
   on the first start.
8. Makes `~/.bash_profile` start the desktop after logging in on tty1 (`exec start-session`: logging out ends the
   login; the block of earlier versions that ran `startx` is replaced).
9. Last, NetworkManager: on Void it replaces dhcpcd and wpa_supplicant. Elsewhere it is enabled only when nothing
   else manages the network (systemd-networkd, iwd, ifupdown, ...); otherwise a note says how to switch.

> [!IMPORTANT]
> The switch to NetworkManager (Void) drops the connection for a few seconds. The WiFi networks of wpa_supplicant are
> copied to NetworkManager (as root-only files, the keys never on a command line); WPA-Enterprise networks need
> `nm-connection-editor`, networks saved by iwd are picked again in the WiFi menu.

Then restart the computer (the installer offers it at the end) and log in on tty1: the desktop starts. With a
display manager, pick a session that runs `~/.config/X11/xinitrc`. Every step checks first what is already done, so the
installer can run again at any time, also for a module added later.

Without the menus:

| Command | What it does |
| --- | --- |
| `./install.sh all` | the complete installation (`--skip network,neovim` leaves modules out, `--nvidia nvidia` picks the driver, `--session wayland` the session: `x11`, `wayland`, `both`, `both:wayland`) |
| `./install.sh modules audio,bluetooth` | these modules (and the desktop) |
| `./install.sh modules kernel --kernel-version 6.18.60` | the custom kernel (Void only, not part of `all`); without the version: the newest of the running series |
| `./install.sh modules dualboot --other-os arch [--disk /dev/sda]` | sets up a second system (`arch debian ubuntu fedora alpine windows`; Windows needs `--windows-iso FILE`), see [Dual boot](#dual-boot) |
| `./install.sh dualboot-clean` | removes the installer entry and installer partition of a second system again |
| `./install.sh modules fixes --fix amdgpu-dpm` | these hardware fixes (default: the ones this machine needs) |
| `./install.sh plan [modules]` | shows what would happen, changes nothing |
| `./install.sh list` | the modules and their state on this machine |
| `./install.sh links` | links and theme only (also what runs without a terminal) |

`all` and `modules` ask before they start; `-y` starts right away.

### Dual boot

> [!WARNING]
> **Experimental.** The detection and the boot menu part are in daily use; setting up a second system (partitioning,
> the ISO entries, the Windows setup) has not been run to the end on real hardware yet. It writes a partition table
> and the GRUB configuration: have a backup, and read the plan screen before you confirm. The installer saves the
> old partition table first (`~/.local/state/dotfiles/partition-table-*.sfdisk`).

The module **Dual boot** is on by default when the firmware lists another system (Windows Boot Manager, another
distribution) or there are NTFS partitions. With GRUB it installs `os-prober` and `ntfs-3g`, sets
`GRUB_DISABLE_OS_PROBER=false` (GRUB switches it off by default; the old file is kept as
`/etc/default/grub.dotfiles-bak`), makes the boot menu again and checks the `Found ...` lines of os-prober against the
firmware list. When a system is missing it says why. Unplug USB sticks first: os-prober would find the system on
an installer stick, and GRUB cannot boot it from there (`cannot find a GRUB drive`); the step stops then and asks
you to unplug it and retry. At the end it prints what you have to do by hand:

- Windows **Fast Startup** off (a partition Windows has not released cannot be read, os-prober skips it).
- The **clock**: Windows takes the hardware clock for local time, Linux for UTC (`RealTimeIsUniversal` in Windows).
- Windows updates may put their boot manager first in the firmware order (`efibootmgr -o`).

**A second system, set up for you.** In the installer the module asks which system you want (Arch, Debian, Ubuntu LTS,
Fedora, Alpine, Windows) and does the rest:

1. Looks for **unallocated** space on the internal disks (USB disks are never offered; nothing is shrunk, moved or
   deleted: free it first in Windows Disk Management or gparted) and lets you pick the disk. GRUB must be able to
   address it (`grub-probe`), checked before anything is written.
2. Makes a partition from the end of the largest free stretch (the old table is saved first, to
   `~/.local/state/dotfiles/partition-table-*.sfdisk`; `sudo sfdisk --no-reread DISK < FILE` puts it back). It works
   on the disk this system runs from: the new partition is added without re-reading the others. The rest of the
   space stays in one piece for the new system. The partition is recorded by its PARTUUID and file system UUID in
   `~/.local/state/dotfiles/dualboot.state`; a partition is never taken by its label.
3. Downloads the current ISO (as you, not as root) from the distribution's own https server (Ubuntu: the newest
   supported LTS), checks the distribution's signature (resumes after an interruption) and keeps it on that
   partition. Only a signature by the distribution's own key counts: Debian, Ubuntu and Fedora sign their checksum
   list, Arch and Alpine the ISO; the key fingerprints are pinned in `install/dualboot.sh`. Fedora signs every
   release with a new key, so its keys come from `fedoraproject.org` (not the download server) and the signer must be
   the key of exactly that release; Alpine is unpacked there like a boot stick. **Windows**: Microsoft has no stable download
   link, so you save the ISO in `~/Downloads` and the installer finds it; it copies the files to a FAT32 partition and
   splits `install.wim` for it (UEFI only).
4. Adds a GRUB entry (`/etc/grub.d/45_dotfiles_iso`, finds the partition by its file system UUID) that boots the
   installer from the disk, no USB stick.
5. You restart, choose the entry, and the distribution's own installer installs into the free space. Afterwards
   `./install.sh dualboot-clean` removes the entry and the installer partition (it asks first, and also offers
   partitions an earlier version left without a record: only unformatted ones or ones with its label, made after the
   first saved table), and `./install.sh modules dualboot` puts the new system in the menu. Running the installer
   again with the same system reuses the partition; another system needs `dualboot-clean` first.

Arch, Debian and Ubuntu boot through the `loopback.cfg` of their ISOs. The boot lines of Fedora and Alpine are written
from their documentation and **not tested on hardware**; the Windows setup is not either.

systemd-boot lists Windows by itself when its boot loader is on the same EFI partition. Order of the steps: dual boot
and fixes run before the custom kernel, so its boot menu contains every system and the kernel is the default.

### Hardware fixes

The module **Hardware fixes** is a short list of settings for special hardware, each with its own description and
"this machine needs it" marker (DMI product name). On is only what matches; you can tick others by hand. Kernel
parameters go into `GRUB_CMDLINE_LINUX_DEFAULT` (other boot loaders: you get the parameter to add).

| Fix | For |
| --- | --- |
| `amdgpu-dpm` (`amdgpu.dpm=0`) | iMac 27-inch late 2015 (`iMac17,1`, AMD graphics): without it booting and rebooting takes forever |

A new fix is a few lines in `install/modules.sh` (`FIXES`, `FIX_*`, `fix_match_<id>`).

### Custom kernel

> [!WARNING]
> **Experimental.** The build and the configuration checks work; installing the kernel (`/boot`, initramfs, boot
> entry, making it the default) has not been verified on every setup. The running kernel is never touched and stays
> in the boot menu as the way back; still, keep a rescue stick at hand.

The module **Custom kernel** (not selected by default, never part of `all`) runs `kernelforge/bin/kernelforge`: a
kernel for this machine only. It takes the configuration of the running kernel (`/proc/config.gz`), keeps the
modules that are loaded now (`localmodconfig`, so plug in the devices you use first; USB storage, common file
systems, Bluetooth, WireGuard and a few more are kept anyway, `--keep SYMBOL` adds more) and tunes it to the CPU
(`-march=native`, kernel 6.16 and newer). The installer asks which version: kernel.org's current ones or the newest
of the running series.

- The source comes from `cdn.kernel.org` over https; the signature of the tarball must be valid and from one of the
  pinned keys (Torvalds, Kroah-Hartman, Levin), else nothing is built.
- Download, configuration and build run as your user in `~/.cache/kernelforge` (about 8 GB, 10 to 40 minutes).
  Root (sudo) is used only to copy the result to `/lib/modules` and `/boot`, to build the initramfs
  (dracut, mkinitcpio, initramfs-tools) and to add the boot entry (GRUB; systemd-boot, an entry on the ESP).
- The new kernel is called `<version>-kf`, never a name that exists: nothing installed is overwritten, and if a step
  fails the files of this run are removed again. The installer makes it the default entry of the boot menu
  (`kernelforge --set-default`: GRUB gets `GRUB_DEFAULT=saved` + `grub-set-default`, the old file is kept as
  `/etc/default/grub.kernelforge-bak`; systemd-boot `bootctl set-default`). The old kernel stays the way back
  (Advanced options).
- Not for Secure Boot (the kernel is not signed) and without DKMS modules (NVIDIA: no build directory).
- Standalone: `kernelforge/bin/kernelforge --dry-run`, `--version`, `--no-install`, `--help`. Logs in
  `~/.local/state/kernelforge/`. Remove a kernel by hand: `/boot/*-<release>`, `/lib/modules/<release>`, the entry
  (`update-grub`).

> [!IMPORTANT]
> Everything is linked, not copied: editing the repository or switching git branches changes the running desktop
> (Alacritty reloads its config live, scripts and Rofi pick up changes on their next start).

`~/.local/bin` must be in your `$PATH`. `xinitrc` and `.bashrc` both export it. The `.desktop` launchers and the
scripts rely on this, so start i3 through `~/.config/X11/xinitrc` (`start-session` does: startx reads `XINITRC`).

neomutt: put your account settings above the two `source` lines in your muttrc, so the theme wins, and remove your
own `color`, `index_format`, `status_format`, `status_chars` and `to_chars` lines, the theme sets them.

### 3. Launchers

The installer links a launcher only if its program is installed, so Rofi never lists one that fails: the menus of
this repository (Bluetooth, WiFi, Display, VPN) always, the others (`pulsemixer`, `htop`, `neomutt`, Firefox,
Signal and the author's own tools `calculus` and `notice`) only where their program is found (the command of
`Exec=` and `TryExec=`). Run `./install.sh links` again after installing or removing a program: it adds or removes
the launcher.

Launchers of your own (games, programs you built) belong into `~/.local/share/applications/` directly, not into the
repository.

## Security notes

- The screen is locked before suspend (`xss-lock --transfer-sleep-lock`), so no content is visible on resume. If `i3lock-color` fails, plain `i3lock` is used; if that fails too, a critical notification says that the screen is **not** locked.
- Text that other people control (song titles from websites, WiFi names, Bluetooth device names, VPN profile names) is sanitized before it reaches Polybar, which would otherwise interpret `%{A:…:}` tags as clickable shell commands.
- The region screenshot overlay holds pointer and keyboard, which would keep `i3lock` from locking. It gives them up
  when logind announces suspend or a lock, and before the screensaver starts.
- System menus never act on typed text that matches no entry (`rofi -no-custom`), so a typo cannot select a random network or display mode.
- WiFi and VPN passwords and keys never appear on a command line, in the environment or in a notification: they go from Rofi's password field to NetworkManager over D-Bus (`wifi-connect` and `vpn` use libnm), and the profiles are stored root-only. Imported VPN files are parsed, never executed.
- The git prompt runs `git status` with `core.fsmonitor=false`, and not at all in a repository whose own config defines filter drivers or includes other files (the capsule then shows the branch and a `!`): both would let the repository start a program of its choice when you `cd` into it, e.g. an unpacked archive. Control characters in directory names are replaced in the prompt (no escape sequences from a crafted directory name).
- Runtime files (mpv IPC socket, screensaver log/lock, Polybar module outputs, the region screenshot) live in private directories under `$XDG_RUNTIME_DIR` (or `~/.cache`), never under predictable names in `/tmp`.
- Firefox hides the tab icons and the site identity box, which also show that a page uses the camera, microphone or screen: such a tab gets a red title instead (and a red line in the background). Pages without a secure connection show their address in red.
- The installer runs as your user and asks for sudo once; it drops the permission again when it ends (`sudo -k`). The font download and the programs from upstream (fzf, Neovim, tree-sitter, i3lock-color, xss-lock, xbanish) are checked against fixed SHA-256 sums, the kernel source and the ISOs of a second system against the pinned keys of their signers. A step that is running when you press <kbd>Ctrl</kbd> <kbd>c</kbd> or close the terminal finishes first, so a package transaction is never cut off halfway.
- `dotfiles.conf` values end up in configs that can run commands (i3, Polybar, tmux, shell), so `dotfiles apply` only accepts strict patterns (colors `#rrggbb`, numbers in a range, fonts and paths without quotes or shell characters).
- `git push` stops when the new commits contain a password, key or token (`git-check-secrets`: gitleaks with its rules and `config/git/secrets.toml`, which also finds secrets that read like words). A false alarm: `gitleaks:allow` in a comment on that line, or `git push --no-verify`. It reads text only: secrets in pictures or archives stay unseen. `git-check-secrets DIR` checks the whole history of a repository.
- A command typed with a leading space is not saved in the bash history.

**The agent through Signal** (`scripts/signal-agent`, optional): the coding agent `pi` on the PC, used from the phone in a
Signal group you are alone in. `signal-agent setup` shows a QR code for Signal's *Linked devices* and makes the
group; from then on it runs with the desktop session. It opens no port and only takes messages your own devices wrote
into that group; with a second member, an invitation or a group link it stops listening. The agent has the rights of your
user, not root (membership in the group `docker` is as good as root). So your phone's lock is what protects the PC;
when it is lost: `signal-agent remove`, or remove the linked device in Signal. The keys of the linked
device are in `~/.local/share/signal-cli`, readable only by you.

## Troubleshooting

- **WiFi or VPN: "not authorized":** adding a profile needs a polkit agent for the password dialog. `session-start` starts `polkit-gnome` (Debian, Fedora: `mate-polkit`); check that it is installed and running.
- **Brightness does not change or sticks at one value:** the keys write `/sys/class/backlight/<device>/brightness`, which needs the group `video` (the installer adds you: log in again once), else `brightnessctl`. `dotfiles get backlight_device` names the device in use; when the machine has two (e.g. `acpi_video0` and `amdgpu_bl0`) and only the other one works, set `backlight = <name>` in your dotfiles.conf and run `dotfiles apply`.
- **No volume capsule:** it hides without a sound output. `pactl info` must reach a server (PipeWire's `pipewire-pulse` or PulseAudio) and `pactl get-default-sink` name an output.
- **WiFi: a network keeps failing with a saved profile:** the menu asks for the password again when NetworkManager rejects the saved one. For other errors, `nmcli connection delete id "<name>"` and connect again.
- **The music capsule ignores mpv:** mpv needs the MPRIS plugin: `mkdir -p ~/.config/mpv/scripts && ln -s /usr/lib/mpv-mpris/mpris.so ~/.config/mpv/scripts/` (the installer's Music module does that), then restart mpv. `playerctl -l` lists the players it sees.
- **Everything too small or too large:** `displays scale` shows the primary monitor's density and how the others are scaled; change `auto_dpi`, choose a scale in <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>p</kbd> → the monitor → Scale, or set a number for all (`scale = 1.5`) and run `dotfiles apply`. Firefox only: `firefox_scale`.
- **Windows have different sizes on two monitors:** `displays scale` ends with "no TearFree driver": the driver cannot scale without tearing (see [Monitors and scale](#monitors-and-scale)). On AMD install `xf86-video-amdgpu` and log in again; `xrandr --props | grep TearFree` shows whether it is in use.
- **The mouse pointer flickers or the screen tears with several monitors:** remove `/etc/X11/xorg.conf.d/20-dotfiles-swcursor.conf` if it is there (an earlier version installed it; the Graphics module removes it) and log in again.
- **A monitor looks soft:** it is scaled because its density differs from the primary monitor's (see [Monitors and scale](#monitors-and-scale)). Make it the primary one, give both the same scale, or set `scale` to a number.
- **Polybar hides CPU, volume or music:** the bar is full (see [Polybar](#polybar)); `polybar-fit --explain` prints the measured widths.
- **Bluetooth "Failed to power on":** the Intel AX200 (`btusb`) can get stuck after rfkill cycles. Reload the driver with `sudo modprobe -r btusb && sudo modprobe btusb`, or reboot.
- **Idle lock after updating these dotfiles:** `xss-lock` only starts with the session. Log out and back in once (an i3 restart is not enough).
- **Previous Neovim colors:** set `colorscheme = "catppuccin-frappe"` in `config/nvim/lua/plugins/colorscheme.lua`.
- **Colors look like defaults (dunst, Rofi, Alacritty):** the generated files are missing. Run `dotfiles apply`.
- **Old mouse cursor in some programs:** programs load the cursor theme when they start, i3 when it restarts. After
  the first `dotfiles apply` log out and back in once. Programs started without the session environment use
  `~/.local/share/icons/default/index.theme`; put `Inherits=dotfiles` there to get the same cursor. `dotfiles apply`
  leaves a `~/.local/share/icons/dotfiles` alone that it did not create (it says so); rename that directory.
- **GTK program still light or unchanged:** GTK reads `~/.config/gtk-3.0/` only when a program starts; restart it. Tools like `lxappearance` replace the linked `settings.ini` with their own file, run `./install.sh links` again to restore the link (your file is kept as a backup).

## License

[MIT](LICENSE). Downloaded software keeps its own license: the JetBrainsMono Nerd Font (SIL OFL), the Linux kernel
and the distributions' ISOs that the installer fetches.
