#!/usr/bin/env bash
# Checks the repository the way the CI does (.gitea/workflows/check.yml), also locally:
#   ShellCheck   every shell script, severity warning (.shellcheckrc: settings and exceptions)
#   bash -n      the syntax of every shell script
#   pyflakes     every Python script, plus py_compile
#   JSON         the JSON and JSONC files (comments removed)
#   dotfiles     `dotfiles check` of the defaults in dotfiles.conf, and a generated theme
#
# Needs shellcheck (0.10 or newer) and pyflakes:  pip install shellcheck-py pyflakes
# Usage: tests/lint.sh            exit status 0 when everything passes
set -u
cd "$(dirname "$0")/.." || exit 1

FAILED=()
step() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
ok()   { printf '   ok: %s\n' "$*"; }
bad()  { printf '\033[31m   FAILED: %s\033[0m\n' "$*"; FAILED+=("$1"); }

# Shell scripts: by shebang or shellcheck directive, and the files that are only sourced
mapfile -t SH < <(
    for f in install.sh install/*.sh scripts/* scripts/lib/*.sh kernelforge/bin/* kernelforge/lib/*.sh \
             config/polybar/launch.sh config/bash/*.bash config/shell/env.sh config/X11/xinitrc .bashrc tests/*.sh; do
        [[ -f $f ]] || continue
        first=$(head -n 1 "$f")
        if [[ $first == '#!'*sh* || $first == '# shellcheck shell='* || $f == *.sh || $f == *.bash || $f == .bashrc ]]; then
            echo "$f"
        fi
    done | sort -u)
mapfile -t PY < <(
    for f in scripts/* install/*; do
        [[ -f $f ]] && [[ $(head -n 1 "$f") == '#!'*python* ]] && echo "$f"
    done)

step "bash -n (${#SH[@]} shell scripts)"
n=0
for f in "${SH[@]}"; do bash -n "$f" || { bad "bash -n $f"; n=1; }; done
(( n )) || ok "syntax"

step "shellcheck"
if command -v shellcheck >/dev/null; then
    if shellcheck -S warning -f gcc "${SH[@]}"; then ok "$(shellcheck --version | sed -n 's/^version: //p')"
    else bad "shellcheck"; fi
else
    bad "shellcheck is not installed (pip install shellcheck-py)"
fi

step "Python (${#PY[@]} scripts)"
n=0
for f in "${PY[@]}"; do
    python3 -c 'import sys; compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")' "$f" ||
        { bad "compile $f"; n=1; }
done
if python3 -m pyflakes --version >/dev/null 2>&1; then
    python3 -m pyflakes "${PY[@]}" || { bad "pyflakes"; n=1; }
else
    bad "pyflakes is not installed (pip install pyflakes)"; n=1
fi
(( n )) || ok "compile, pyflakes"

step "JSON / JSONC"
n=0
while IFS= read -r -d '' f; do
    python3 - "$f" <<'EOF' || { bad "json $f"; n=1; }
import json, re, sys
text = open(sys.argv[1], encoding="utf-8").read()
if sys.argv[1].endswith(".jsonc"):
    text = re.sub(r"^\s*//.*$", "", text, flags=re.M)          # whole-line comments
    text = re.sub(r"\{\{[a-z0-9_]+\}\}", "0", text)              # template placeholders
json.loads(text)
EOF
done < <(git ls-files -z -- '*.json' '*.jsonc' 2>/dev/null || find . -name '*.json*' -not -path './.git/*' -print0)
(( n )) || ok "valid"

step "dotfiles check (the defaults, no user settings)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if HOME=$tmp XDG_CONFIG_HOME=$tmp/.config DOTFILES_SYSFS=$tmp/sys python3 scripts/dotfiles check; then
    ok "dotfiles.conf"
else
    bad "dotfiles check"
fi
find scripts install -name __pycache__ -type d -exec rm -rf {} + 2>/dev/null

if (( ${#FAILED[@]} )); then
    printf '\n\033[31m%d check(s) failed:\033[0m\n' "${#FAILED[@]}"
    printf '   %s\n' "${FAILED[@]}"
    exit 1
fi
printf '\n\033[32mall checks passed\033[0m\n'
