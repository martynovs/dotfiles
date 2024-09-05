status is-interactive || exit

# editor
type -q code; and abbr -a c. "code ."; and set -gx EDITOR code
type -q nvim; and alias v nvim; and set -gx EDITOR nvim
type -q hx;   and alias e hx;   and set -gx EDITOR hx

# task runner
if type -q just
    alias j   just
    alias jl  "just --list"
    alias jr  "just run"
    alias jd  "just down"
    alias jb  "just build"
    alias jt  "just test"
    alias jty "just typecheck"
    alias ji  "just install"
end

# replace nodejs stuff with bun
if type -q bun
    alias node bun
    alias npx  bunx
    alias npm "bunx npm"
end

# interactive json/yaml preview
if type -q fx
    set -gx FX_THEME '3'
    alias json fx
    alias yaml "fx --yaml"
end

# colorized tail
type -q tspin; and alias tail tspin

# better 'loc'
type -q tokei; and alias loc tokei

# Markdown Presentation Ecosystem for ai agents
# alias marp "bunx @marp-team/marp-cli@latest"

# colored markdown preview
type -q glow; and alias md "glow -s tokyo-night -p"
