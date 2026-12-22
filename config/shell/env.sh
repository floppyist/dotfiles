# shellcheck shell=sh
# ~/.config/shell/env.sh  ·  where programs keep their files: the XDG base directories, and the
# programs that would put theirs straight into ~ otherwise. Sourced first by ~/.bashrc (every
# bash, before anything else) and by start-session, so the whole desktop has it.
# What has to stay in ~ (the program has no setting): .bashrc and .bash_profile (bash), .ssh,
# .pki (NSS: Steam, Chromium), .steam, .android (adb), .factorio.

export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

# X11: the session file and the cookie (startx), the resources (xinitrc), readline
export XINITRC="$XDG_CONFIG_HOME/X11/xinitrc"
[ -n "${XDG_RUNTIME_DIR:-}" ] && export XAUTHORITY="${XAUTHORITY:-$XDG_RUNTIME_DIR/Xauthority}"
export INPUTRC="$XDG_CONFIG_HOME/readline/inputrc"
# the cursor theme of `dotfiles apply` is in ~/.local/share/icons (older libXcursor and
# xcb-cursor only search ~/.icons without this)
export XCURSOR_PATH="$XDG_DATA_HOME/icons:$HOME/.icons:/usr/share/icons:/usr/share/pixmaps"

# Caches and data of single programs
export CUDA_CACHE_PATH="$XDG_CACHE_HOME/nv"              # ~/.nv (CUDA, NVIDIA's compute cache)
export NPM_CONFIG_CACHE="$XDG_CACHE_HOME/npm"            # ~/.npm (Node.js: language servers of Neovim)
export GRADLE_USER_HOME="$XDG_DATA_HOME/gradle"          # ~/.gradle (Java/Kotlin builds)
export WINEPREFIX="${WINEPREFIX:-$XDG_DATA_HOME/wine}"   # ~/.wine (Proton and Lutris set their own)
# ~/.pi (the pi coding agent): only once `./install.sh links` moved it (it does not while pi runs)
[ -d "$HOME/.pi/agent" ] || export PI_CODING_AGENT_DIR="$XDG_CONFIG_HOME/pi/agent"
export DOCKER_CONFIG="$XDG_CONFIG_HOME/docker"           # ~/.docker (docker login, buildx)
export CARGO_HOME="$XDG_DATA_HOME/cargo"                 # ~/.cargo (Rust)
export RUSTUP_HOME="$XDG_DATA_HOME/rustup"               # ~/.rustup
export PYTHON_HISTORY="$XDG_STATE_HOME/python/history"   # ~/.python_history (Python 3.13+)
