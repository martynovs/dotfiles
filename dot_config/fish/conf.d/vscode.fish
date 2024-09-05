status is-interactive || exit

# Clean the recent lists of VS Code (macOS).
function __vscode_running
    pgrep -f "Visual Studio Code.app/Contents/MacOS/" >/dev/null
end

# profileAssociations in storage.json remembers the profile of every folder VS Code opened,
# including SSH and dev container ones. Raycast and other launchers list them as recents.
function __vscode_clean_associations
    set -l storage "$HOME/Library/Application Support/Code/User/globalStorage/storage.json"
    test -f $storage; or return 0

    set -l drop
    for key in (jq -r '.profileAssociations.workspaces // {} | keys[]' $storage)
        if string match -q 'vscode-remote://*' -- $key
            echo "Removing remote: "(string replace -r '^vscode-remote://([^/]*)' '$1' -- $key | string unescape --style=url)
            set -a drop $key
        else if string match -q 'file://*' -- $key
            set -l path (string replace 'file://' '' -- $key | string unescape --style=url)
            if not test -e $path
                echo "Removing: $path"
                set -a drop $key
            end
        end
    end
    if test (count $drop) -eq 0
        return 0
    end

    cp $storage $storage.bak
    set -l drop_json (printf '%s\n' $drop | jq -R . | jq -s -c .)
    set -l tmp (mktemp)
    if jq --argjson d "$drop_json" '.profileAssociations.workspaces |= with_entries(select(.key as $k | $d | index($k) | not))' $storage >$tmp
        mv $tmp $storage
        echo "Cleaned "(count $drop)" folder profile associations (backup: storage.json.bak)."
    else
        rm -f $tmp
        echo "Could not update storage.json; left it alone."
        return 1
    end
end

function vscode_clean_recent -d "Remove non-existent folders and files from VSCode recent projects"
    if __vscode_running
        echo "Close VS Code first: it rewrites its recent list when it exits."
        return 1
    end
    __vscode_clean_associations; or return 1

    # VS Code 1.118+ keeps the list in a database shared by all profiles; older versions
    # kept it per profile. Use the first one that has the list.
    set -l db
    for candidate in "$HOME/.vscode-shared/sharedStorage/state.vscdb" "$HOME/Library/Application Support/Code/User/globalStorage/state.vscdb"
        test -f $candidate; or continue
        if test -n "$(sqlite3 "$candidate" "SELECT 1 FROM ItemTable WHERE key = 'history.recentlyOpenedPathsList'")"
            set db $candidate
            break
        end
    end
    if test -z "$db"
        echo "No VS Code recent list found in the shared or the profile state database."
        return 1
    end

    set -l json (sqlite3 "$db" "SELECT value FROM ItemTable WHERE key = 'history.recentlyOpenedPathsList'")
    if test -z "$json"
        echo "No recent projects found."
        return 0
    end

    # echo $json | jq '.entries[]'

    set -l total (echo $json | jq '.entries | length')
    set -l keep
    set -l removed 0

    for i in (seq 0 (math "$total - 1"))
        set -l entry (echo $json | jq -c ".entries[$i]")

        if echo $entry | jq -e '.folderUri' > /dev/null 2>&1
            set -l path (echo $entry | jq -r '.folderUri' | string replace 'file://' '' | string replace -a '%20' ' ')
            if test -d $path
                set -a keep $i
            else
                echo "Removing: $path"
                set removed (math "$removed + 1")
            end
        else if echo $entry | jq -e '.workspace.configPath' > /dev/null 2>&1
            set -l path (echo $entry | jq -r '.workspace.configPath' | string replace 'file://' '' | string replace -a '%20' ' ')
            if test -f $path
                set -a keep $i
            else
                echo "Removing workspace: $path"
                set removed (math "$removed + 1")
            end
        else
            set -l path (echo $entry | jq -r '.fileUri // "unknown"' | string replace 'file://' '')
            echo "Removing file: $path"
            set removed (math "$removed + 1")
        end
    end

    if test $removed -eq 0
        echo "Nothing to remove."
        return 0
    end

    set -l keep_json (printf '%s\n' $keep | jq -s '.')
    set -l new_json (echo $json | jq --argjson k "$keep_json" '.entries = [.entries[$k[]]]')
    sqlite3 "$db" "UPDATE ItemTable SET value = '$(string replace -a "'" "''" -- $new_json)' WHERE key = 'history.recentlyOpenedPathsList'"
    echo "Done. Kept "(count $keep)", removed $removed."
end
