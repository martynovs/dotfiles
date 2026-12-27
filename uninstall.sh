#!/bin/sh
# Machine cleanup: unapplies dotfiles, strips mise shell hooks, restores the login shell,
# and removes mise along with its config, tools, cache, and state.
# Run from a clone (`./uninstall.sh`) or via curl:
#   curl -fsSL https://raw.githubusercontent.com/martynovs/dotfiles/main/uninstall.sh | sh
# Does not remove system packages installed via apt/dnf/Homebrew.

set -eu

strip_blocks() {
    file=$1
    [ -f "$file" ] || return 0
    grep -q '^# >>> mise:' "$file" || return 0
    tmp=$(mktemp)
    sed '/^# >>> mise:[^ ]* >>>/,/^# <<< mise:[^ ]* <<</d' "$file" >"$tmp"
    cat "$tmp" >"$file"
    rm -f "$tmp"
}

main() {
    : "${HOME:=/root}"
    export HOME
    export PATH="$HOME/.local/bin:$PATH"

    mise=$(command -v mise 2>/dev/null || true)
    [ -n "$mise" ] || mise="$HOME/.local/bin/mise"

    # 1. Unapply managed dotfiles and blocks while mise still has its config.
    if [ -x "$mise" ]; then
        "$mise" dot unapply --force --yes </dev/null || true
    fi

    # 2. Remove mise blocks from shell startup files while preserving file permissions.
    for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.zshenv" "$HOME/.profile"; do
        strip_blocks "$rc"
    done

    # Remove shell files that are now empty or whitespace-only.
    for rc in "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.zshenv"; do
        if [ -f "$rc" ] && ! grep -q '[^[:space:]]' "$rc"; then
            rm -f "$rc"
        fi
    done

    # 3. Remove cloned bootstrap repos and any now-empty parent directories.
    rm -rf "$HOME/.tmux/plugins/tpm"
    rmdir "$HOME/.tmux/plugins" "$HOME/.tmux" 2>/dev/null || true

    # 4. Restore login shell if it is currently fish.
    user=$(id -un)
    if [ "$(uname -s)" = Darwin ]; then
        current_shell=$(dscl . -read "/Users/$user" UserShell 2>/dev/null | awk '{print $2}' || true)
        default_shell=/bin/zsh
    else
        current_shell=$(getent passwd "$user" 2>/dev/null | cut -d: -f7 || true)
        default_shell=/bin/bash
    fi
    case "$current_shell" in
        */fish)
            if [ -x "$default_shell" ]; then
                if [ "$(id -u)" -eq 0 ]; then
                    chsh -s "$default_shell" </dev/null || true
                elif [ -r /dev/tty ]; then
                    chsh -s "$default_shell" </dev/tty || true
                fi
            fi
            ;;
    esac

    # 5. Remove mise, its tools, shims, bootstrap repo, cache, state, and config.
    if [ -x "$mise" ]; then
        "$mise" implode --config --yes </dev/null || true
    fi
    rm -rf "$HOME/.config/mise" "$HOME/.local/share/mise" "$HOME/.local/state/mise" "$HOME/.cache/mise"
    rm -f "$HOME/.local/bin/mise"
    if [ "$(id -u)" -eq 0 ]; then
        rm -rf /var/lib/mise /var/db/mise
    fi
}

main "$@"
