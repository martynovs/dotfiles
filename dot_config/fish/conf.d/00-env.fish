set -gx XDG_CONFIG_HOME ~/.config
set -gx XDG_CACHE_HOME ~/.cache

set -gx GOPATH ~/.go
fish_add_path ~/.go/bin
fish_add_path ~/.cargo/bin
fish_add_path ~/.local/bin
fish_add_path ~/.dotnet/tools
fish_add_path ~/.cache/.bun/bin

fish_add_path node_modules/.bin
fish_add_path .venv/bin

# Homebrew env. /opt/homebrew is checked first and handled statically (the
# output of `brew shellenv fish`; spawning brew costs ~16ms per shell). On macOS
# /home is an autofs mount, so probing /home/linuxbrew there costs ~30ms — it is
# only reached when /opt/homebrew is absent, i.e. on Linux.
# The folder is tested, not brew: mise installs formulae without installing brew.
if test -d /opt/homebrew/bin
    set -gx HOMEBREW_PREFIX /opt/homebrew
    set -gx HOMEBREW_CELLAR /opt/homebrew/Cellar
    set -gx HOMEBREW_REPOSITORY /opt/homebrew
    fish_add_path --global --move --path /opt/homebrew/bin /opt/homebrew/sbin
    if test -n "$MANPATH"
        set -gx MANPATH (string replace --regex '^:*(.*?):*$' ':$1' -- "$MANPATH")
    end
    set -q INFOPATH; or set INFOPATH ''
    set -gx INFOPATH /opt/homebrew/share/info $INFOPATH
    fish_add_path /opt/homebrew/opt/llvm/bin
    fish_add_path /opt/homebrew/opt/openjdk/bin
    fish_add_path /opt/homebrew/opt/pnpm@9/bin
    fish_add_path /opt/homebrew/opt/ruby/bin
    fish_add_path /opt/homebrew/opt/rustup/bin
else if test -x /home/linuxbrew/.linuxbrew/bin/brew
    set -l dir /home/linuxbrew/.linuxbrew
    eval ($dir/bin/brew shellenv)
    fish_add_path $dir/bin
    fish_add_path $dir/sbin
    fish_add_path $dir/opt/llvm/bin
    fish_add_path $dir/opt/openjdk/bin
end

# Activate mise after the PATH setup above, so later conf.d files see its tools.
# The variable stops Homebrew's vendor_conf.d/mise-activate.fish activating again.
set -g MISE_FISH_AUTO_ACTIVATE 0
if command -q mise
    if status is-interactive
        mise activate fish | source
    else
        mise activate fish --shims | source
    end
end
