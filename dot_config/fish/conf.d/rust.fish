status is-interactive || exit

type -q rusty-man; and alias rman rusty-man

function carr -d "run cargo target, select one if empty" -a target
    if test -z "$target"
        cargo-selector selector -i
    else
        cargo run $argv
    end
end 

function cargo_cleanup -d "Select cargo-installed crates to uninstall"
    for dependency in cargo gum
        command -q $dependency; or begin
            echo "cargo_cleanup: $dependency is required" >&2
            return 1
        end
    end

    # One line per crate: name, version and the programs it installed.
    set -l crates (cargo install --list | awk '
        /^[^ ]/ { if (name != "") print name " " ver "  (" bins ")"; name = $1; ver = $2; sub(/:$/, "", ver); bins = ""; next }
        { sub(/^ +/, ""); bins = bins (bins == "" ? "" : ", ") $0 }
        END { if (name != "") print name " " ver "  (" bins ")" }')
    if test (count $crates) -eq 0
        echo "No cargo-installed crates."
        return 0
    end

    set -l picked (gum choose --no-limit --height 20 --header "Cargo installs: select crates to uninstall" $crates)
    or return 1
    if test (count $picked) -eq 0
        echo "Nothing selected."
        return 0
    end

    for crate in $picked
        cargo uninstall (string split -f1 ' ' -- $crate)
    end
end
