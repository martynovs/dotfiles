# Dotfiles

Shell, editor and tool configuration for macOS and Linux, set up with [mise](https://mise.jdx.dev).
One command installs the tools and system packages, and links the config files.

## Install

You need `git` and `curl` (on macOS, `xcode-select --install` provides both).

```sh
git clone https://github.com/martynovs/dotfiles.git && cd dotfiles && ./install.sh
```

This installs mise if needed and runs `mise bootstrap`, so it changes the machine. The same command
updates an existing one, and VS Code Dev Containers runs it in new containers. Afterwards:

```sh
mise run pick-sets     # choose the optional sets: dev, java, dotnet
mise run git-identity  # set the Git name and email
```

`just mise-check` checks the config in a scratch home first, without touching the machine.

## What is in it

| Path | Contents |
| --- | --- |
| `config.toml`, `config.dev.toml` | the mise config: settings, dotfile links, shell setup, macOS defaults |
| `packages/` | packages, apps and tools, one file per topic |
| `tasks.toml` | setup tasks |
| `dot_config/`, `dot_claude/`, `dot_pi/`, `dot_codex/`, `dot_cargo/` | config files, linked or merged into the matching `~/.` folders |
| `bin/` | scripts, linked into `~/.local/bin` |
| `vscode/` | VS Code settings and keybindings |

Homebrew provides packages on macOS, and mise provides tools on Linux (which needs fish 4 or newer
from the distro). `packages/base.toml` installs everywhere; the `dev` set adds language runtimes and
development tools. Most tools are lazy: they install the first time you run them.

## Add a tool

Add a line to a file in `packages/`, then run `mise reshim`.

```toml
hyperfine = { version = "latest", lazy = true }                                    # registry name
"github:owner/repo" = { version = "latest", lazy = true, lazy_bins = ["command"] } # anything else
```
