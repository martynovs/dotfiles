# Dotfiles

Shell, editor and tool configuration for macOS and Linux, set up with [mise](https://mise.jdx.dev).
One command installs the tools and system packages, and links the config files.

## Install

You need `git` and `curl` (on macOS, `xcode-select --install` provides both). With mise:

```sh
curl -fsSL https://mise.run | sh && ~/.local/bin/mise bootstrap --from https://github.com/martynovs/dotfiles.git --config-dir .
```

mise clones the repository into `~/.local/share/mise/bootstrap-repo` and uses it as `~/.config/mise`,
then runs `mise bootstrap`. This changes the machine. Update later with `mise bootstrap --update`.
On a new Mac the first run reports an error for `orca`: it needs the Ruby 3 that the same run installs.
Open a new terminal and run `mise bootstrap` again.

Or clone it yourself and run `install.sh`. It does the same, links the config files into
`~/.config/mise`, and is what VS Code Dev Containers runs in new containers:

```sh
git clone https://github.com/martynovs/dotfiles.git && cd dotfiles && ./install.sh
```

Afterwards, two `just` recipes (`just` is installed with the rest). Run them in the clone, which after
the mise one-liner is `~/.config/mise`:

```sh
just git-identity  # set the Git name and email
just pick-sets     # macOS: choose the optional package sets, rust and dotnet
```

`just mise-check` checks the config in a scratch home first, without touching the machine.

## Uninstall

Unapplies dotfiles, removes `mise:activate` shell blocks, restores the login shell if it is `fish`,
and removes `mise` with its config, tools, cache, and state (leaves system packages alone):

```sh
curl -fsSL https://raw.githubusercontent.com/martynovs/dotfiles/main/uninstall.sh | sh
```

## What is in it

| Path | Contents |
| --- | --- |
| `config.toml`, `config.rust.toml` | the mise config: settings, dotfile links, shell setup, macOS defaults; the second one loads with the `rust` set |
| `packages/` | packages, apps and tools, one file per topic |
| `dot_config/`, `dot_claude/`, `dot_pi/`, `dot_omp/`, `dot_codex/`, `dot_gemini/`, `dot_cargo/` | config files, linked or merged into the matching `~/.` folders |
| `bin/` | scripts, linked into `~/.local/bin` |
| `vscode/` | VS Code settings and keybindings |

Homebrew provides packages on macOS, and mise provides tools on Linux (which needs fish 4 or newer
from the distro). Everything installs everywhere except the optional sets, which exist only on macOS
and only limit Homebrew packages: `rust` (rustup, sccache and the cargo config) and `dotnet`. On
Linux the tools are lazy: they install the first time you run them.

## Add a tool

Add a line to a file in `packages/`, then run `mise reshim`.

```toml
hyperfine = { version = "latest", lazy = true }                                    # registry name
"github:owner/repo" = { version = "latest", lazy = true, lazy_bins = ["command"] } # anything else
```
