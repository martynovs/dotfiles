#!/bin/sh
# Machine setup: installs mise if needed, links its config and runs `mise bootstrap`.
# Run it from a clone on a new Mac or Linux machine. VS Code Dev Containers clones this
# repository into new containers and runs it too ("dotfiles.installCommand" in VS Code settings).

set -eu

: "${HOME:=/root}"
export HOME
export PATH="$HOME/.local/bin:$PATH"

repo=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)
mise=$(command -v mise 2>/dev/null || true)
[ -n "$mise" ] || mise="$HOME/.local/bin/mise"

# A mise that came with the image may be older than config.toml allows.
required=$(sed -n 's/^min_version = "\([0-9.]*\)".*/\1/p' "$repo/config.toml")
current=
if [ -x "$mise" ]; then
    current=$(cd / && "$mise" --version 2>/dev/null | awk 'NR == 1 { print $1 }')
fi
if [ -z "$current" ] || [ "$(printf '%s\n%s\n' "$required" "$current" | sort -V | head -n 1)" != "$required" ]; then
    # Downloaded first: in a pipe, a failed download would go unnoticed.
    installer=$(mktemp)
    curl -fsSL https://mise.run -o "$installer"
    sh "$installer"
    rm -f "$installer"
fi

# Link the mise config files and conf.d (packages/) before bootstrap runs, so system packages
# load in the packages phase rather than waiting for dotfiles.
config="$HOME/.config/mise"
if [ -L "$config" ]; then
    rm "$config" # an older setup linked the whole directory
elif [ -d "$config" ] && [ ! -L "$config/config.toml" ]; then
    mv "$config" "$config.old"
fi
mkdir -p "$config"
ln -sfn "$repo/config.toml" "$config/config.toml"
ln -sfn "$repo/config.rust.toml" "$config/config.rust.toml"
ln -sfn "$repo/packages" "$config/conf.d"
# Links an earlier version of this setup made, to files that no longer exist.
for stale in config.dev.toml tasks.toml; do
    [ -L "$config/$stale" ] && rm "$config/$stale"
done

# mise reads tap casks such as orca with Ruby 3. macOS ships 2.6, and Homebrew's Ruby is keg-only,
# so it is installed first and put on PATH for this run only.
if [ "$(uname -s)" = Darwin ] && command -v brew >/dev/null 2>&1; then
    brew list ruby >/dev/null 2>&1 || brew install ruby
    PATH="$(brew --prefix ruby)/bin:$PATH"
    export PATH
fi

cd "$HOME"
if [ -f /.dockerenv ] || [ -f /run/.containerenv ] || [ -n "${REMOTE_CONTAINERS:-}${CODESPACES:-}" ]; then
    # Containers: the image chooses the shell, and changing it can ask for a password.
    # Files that came with the image give way to the ones from this repository.
    set -- --yes --force-dotfiles --skip user
else
    set --
fi
"$mise" bootstrap "$@"
