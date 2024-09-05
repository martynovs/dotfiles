status is-interactive || exit

set -g claude_yolo_args --permission-mode bypassPermissions --allow-dangerously-skip-permissions --dangerously-skip-permissions

alias c  'claude $claude_yolo_args'
alias cr 'claude $claude_yolo_args -r'

alias p  'pi -r'

alias oc 'opencode'

alias mcp 'bunx @modelcontextprotocol/inspector'

alias skl 'bunx skills'
