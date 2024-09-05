# remove greeting
set -g fish_greeting

status is-interactive || exit

# Homebrew's vendor_conf.d/direnv.fish (sorted before this file) already hooks
# direnv; hooking again would cost another ~7ms. Other installs (e.g. Linux
# distro packages) ship no such file, so hook here when it hasn't happened.
if command -q direnv
    functions -q __direnv_export_eval; or direnv hook fish | source
    set -g direnv_fish_mode eval_on_arrow
    set -x DIRENV_LOG_FORMAT ""
end

# fix ghostty TERM
[ "$TERM" = "xterm-ghostty" ]; and set -gx TERM "xterm-256color"

# reload shell
alias re "exec fish"

# press '?' to show help for command in commandline
bind \? 'test -z "$HELP_LESS"; and set -l HELP_LESS "less -R"; \
         set -l cmd (commandline --cut-at-cursor); \
         test -n "$cmd"; and eval "$cmd --help | $HELP_LESS"; \
         commandline -f repaint'

# switch from shell to background task (works with hx/nvim/tmux)
bind ctrl-z "fg 2>/dev/null; commandline -f repaint"

# smart find
if type -q fzf
    set -gx fzf_preview_dir_cmd "eza -l --no-user --color=always --icons=always"
    set -gx fzf_preview_file_cmd "bat -p --color=always --theme='OneHalfDark' --line-range :500"
    bind ctrl-b "_fzf_search_brew_installed"
    bind ctrl-g "_fzf_search_brew_global"
    bind ctrl-f "_fzf_search_directory"
    bind ctrl-r "_fzf_search_history"
    bind ctrl-v "$_fzf_search_vars_command"
    bind ctrl-] "_fzf_search_processes"
end

# colored 'cat', 'man' and help
if type -q bat
    alias cat "bat -p"
    function jcat --description "colored 'cat' for json, reads files or stdin"
        jq -C . $argv | bat -p
        return $pipestatus[1]
    end
    set -g HELP_LESS "bat -p -l help"
    set -gx MANPAGER "sh -c 'col -bx | bat -p -l man'"

    type -q batman; and alias man batman
    # static output of `batpipe` (spawning it costs ~50ms per shell); it
    # would pin a versioned Cellar path, so use the stable PATH one instead
    if set -l batpipe (type -p batpipe)
        set -gx LESSOPEN "|$batpipe %s"
        set -e LESSCLOSE
        set -gx LESS "$LESS -R"
        set -gx BATPIPE color
    end
end

if type -q moor
    function jcat --description "colored 'cat' for json, reads files or stdin"
        jq -C . $argv | moor -quit-if-one-screen -statusbar plain
        return $pipestatus[1]
    end
    set -gx PAGER "moor -statusbar plain"
end

# nice prompt
if type -q starship
    function starship_transient_prompt_func
        starship module character
    end
    function starship_transient_rprompt_func
        starship module time
    end
    # --print-full-init pipes the init straight in. Without it `starship init
    # fish` emits `source (starship init fish --print-full-init | psub)`, and a
    # psub that fails to make its temp dir prints nothing — leaving `source`
    # with no argument, which then blocks forever reading stdin. That hangs
    # every new tmux pane at this line and skips the rest of this file.
    starship init fish --print-full-init | source
    enable_transience
end

# show exit code if command failed with error
function __fish_print_exit_error_code --on-event fish_postexec
    set -l code $status
    if test $code -ne 0
        set -l red (set_color --bold red)
        set -l norm (set_color normal)
        echo "Exit code: $red$code$norm"
    end
end

function fish_command_not_found
    set -l input (string trim $argv[1])
    if string match -rq '^\s*[\w\-_]+?://\S+$' -- $input
        set -l url $input
        if type -q xdg-open
            xdg-open $url >/dev/null 2>&1 &
        else if type -q open
            open $url >/dev/null 2>&1 &
        end
        return 0
    else
        printf 'fish: Unknown command: %s\n' $argv[1]
        return 127
    end
end
