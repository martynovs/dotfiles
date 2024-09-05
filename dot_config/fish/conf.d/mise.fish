status is-interactive || exit

function mise_cleanup -d "Select installed mise tools to uninstall; tools no config asks for are preselected"
    for dependency in mise gum jq
        command -q $dependency; or begin
            echo "mise_cleanup: $dependency is required" >&2
            return 1
        end
    end

    set -l tools
    set -l unused
    for line in (mise ls --installed --json | jq -r 'to_entries[] | .key as $tool | .value[] | select(.installed) | [$tool, .version, (if .source then "used" else "unused" end), .install_path] | @tsv')
        set -l field (string split \t -- $line)
        # An install path that is a link points somewhere mise does not own, such as ~/.cargo/bin.
        if test -L $field[4]
            echo "Skipping $field[1]@$field[2]: its install path is a link to "(path resolve -- $field[4]) >&2
            continue
        end
        set -l tool "$field[1]@$field[2]  ($field[3])"
        set -a tools $tool
        test $field[3] = unused; and set -a unused $tool
    end
    if test (count $tools) -eq 0
        echo "No installed mise tools."
        return 0
    end

    set -l picked (gum choose --no-limit --height 20 --selected=(string join , -- $unused) \
        --header "Mise installs: select tools to uninstall (unused = no config asks for it)" $tools)
    or return 1
    if test (count $picked) -eq 0
        echo "Nothing selected."
        return 0
    end

    for tool in $picked
        mise uninstall (string split -f1 ' ' -- $tool)
    end
end
