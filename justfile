# Run shellcheck on all shell scripts
shellcheck:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}"
    # Pick scripts by their first line: sh, bash or dash, directly or through env.
    shebang='^#!.*[/ ](ba|da)?sh([[:space:]]|$)'
    files=()
    while IFS= read -r -d '' f; do
        [[ -f $f ]] || continue
        IFS= read -r first <"$f" || true
        [[ $first =~ $shebang ]] && files+=("$f")
    done < <(git ls-files -z --cached --others --exclude-standard)
    echo "checking ${#files[@]} scripts"
    shellcheck -x "${files[@]}"

# Check the mise setup: config loading, tool commands, dotfile sources and tasks
mise-check:
    #!/usr/bin/env bash
    set -euo pipefail
    root="{{ justfile_directory() }}"
    work="$root/tmp/mise-check"
    cfg="$work/home/.config/mise"
    mkdir -p "$cfg" "$work/system"
    # Like a real machine: only these two are linked, and the config deploys the rest.
    ln -sfn "$root/config.toml" "$cfg/config.toml"
    ln -sfn "$root/tasks.toml" "$cfg/tasks.toml"
    # Read only this repo's config, and keep everything mise writes inside ./tmp.
    run() {
        (cd "$root" && env -i PATH="$PATH" HOME="$work/home" MISE_ENV=dev \
            MISE_CONFIG_DIR="$cfg" MISE_SYSTEM_CONFIG_DIR="$work/system" \
            MISE_DATA_DIR="$work/data" MISE_CACHE_DIR="$work/cache" MISE_STATE_DIR="$work/state" \
            MISE_CEILING_PATHS="$(dirname "$root")" mise "$@")
    }
    # A warning counts as a failure: mise only warns about unknown keys.
    check() {
        local label=$1; shift
        if ! run "$@" >"$work/out.log" 2>&1 || grep -q -E '^mise (WARN|ERROR)' "$work/out.log"; then
            echo "FAIL  $label (mise $*)"
            cat "$work/out.log"
            exit 1
        fi
        echo "ok    $label"
    }
    check "config deploys itself" dot apply --yes
    check "config files load" config ls
    check "tool command names" reshim --force
    check "dotfile sources" dot apply --dry-run
    check "task definitions" tasks validate

# Copy portable Codex settings into the repo, without project paths or hook approvals
codex-pull:
    #!/usr/bin/env bash
    set -euo pipefail
    root="{{ justfile_directory() }}"
    live="$HOME/.codex/config.toml"
    repo="$root/dot_codex/config.toml"
    out="$root/tmp/codex-config.toml"
    if [[ -L $live ]]; then
        echo "$live is a link; make it a regular file first." >&2
        exit 1
    fi
    if [[ ! -f $live || ! -r $live ]]; then
        echo "Cannot read $live; run Codex once, or apply the dotfiles first." >&2
        exit 1
    fi
    mkdir -p "$root/tmp"
    {
        printf '# Settings merged into ~/.codex/config.toml. Codex keeps its own entries there (trusted\n'
        printf '# projects, hook approvals, notices), so the file is merged, never linked.\n'
        printf '# Update from the live file with `just codex-pull`.\n\n'
        # Only these sections are copied; anything else stays on this machine.
        awk '
            /^\[/ {
                keep = ($0 ~ /^\[(tui|notice|features)\]$/ || $0 ~ /^\[(marketplaces|plugins)\./)
                if (keep) { print ""; print } else { print $0 > "/dev/stderr" }
                section = 1
                next
            }
            /^screen_reader_detection_done[ \t]*=/ || /^[ \t]*$/ { next }
            !section || keep
        ' "$live" 2>"$root/tmp/codex-skipped.txt"
    } >"$out"
    # Local paths, approvals, secret-like names or values, and credentials inside a URL.
    private='/Users/|/home/|trusted_hash|trust_level'
    # A secret-like word has to end the key name: "x_token_limit" is an ordinary setting.
    private+='|((api|access|private|_)_?key|token|secret|password|passwd|bearer|credentials?|authorization)"?[[:space:]]*='
    private+='|(^|[^A-Za-z0-9_-])(sk-|gh[pousr]_|github_pat_|glpat-|xox[bp]-)[A-Za-z0-9_-]{16,}|://[^/"[:space:]]*@'
    if grep -n -i -E "$private" "$out"; then
        echo "Not copied: the lines above look private. See $out." >&2
        exit 1
    fi
    echo "left on this machine: $(sed -E 's/^\[([A-Za-z_]+).*/\1/' "$root/tmp/codex-skipped.txt" | sort | uniq -c | awk '{printf "%s(%s) ", $2, $1}')"
    if cmp -s "$out" "$repo"; then
        echo "dot_codex/config.toml is already up to date"
    else
        diff -u "$repo" "$out" | tail -n +3 || true
        cp "$out" "$repo"
    fi
