status is-interactive || exit

set -g agy_yolo_args --dangerously-skip-permissions
set -g claude_yolo_args --permission-mode bypassPermissions --allow-dangerously-skip-permissions --dangerously-skip-permissions

alias a  'antigravity $agy_yolo_args'
alias ar 'antigravity $agy_yolo_args --continue'

alias c  'claude $claude_yolo_args'
alias cr 'claude $claude_yolo_args -r'

alias p  'pi -r'

alias fr 'fh --resume'

alias oc  'opencode'
alias ocr 'opencode --resume'

alias omr 'omp --resume'

alias mcp 'bunx @modelcontextprotocol/inspector'

alias skl 'bunx skills'
