#!/bin/bash
input=$(cat)
{
  read -r MODEL
  read -r EFFORT
  read -r MODE
  read -r CWD
  read -r CTX_USED
} < <(printf '%s' "$input" | jq -r '
  (.model.display_name // .model.id // ""),
  (.model.effort // ""),
  (.cycle_mode // ""),
  (.workspace.current_dir // .cwd // ""),
  (
    if (.context_window.context_window_size // 0) > 0 and (.context_window.current_usage != null) then
      (((.context_window.current_usage.input_tokens // 0)
        + (.context_window.current_usage.cache_read_input_tokens // 0)
        + (.context_window.current_usage.cache_creation_input_tokens // 0))
       * 100 / .context_window.context_window_size | floor)
    else
      (.context_window.used_percentage // 0 | floor)
    end
  )
')
CTX_USED="${CTX_USED:-0}"

GREY=$'\033[01;38;2;180;180;180m'
GREEN=$'\033[01;38;2;74;158;106m'
BLUE=$'\033[01;38;2;97;175;239m'
YELLOW=$'\033[01;33m'
RED=$'\033[01;31m'
RESET=$'\033[00m'

effort_from_parens() {
  local p
  p=$(printf '%s' "$1" | sed -n 's/.*(\(.*\)).*/\1/p' | tr '[:upper:]' '[:lower:]')
  case "$p" in
    low|medium|high|xhigh|max) printf '%s' "$p" ;;
  esac
}

short_model() {
  local base short
  base=$(printf '%s' "$1" | sed 's/ *(.*)//')
  if [ "$base" = "Orchestrator" ]; then
    printf 'Orc'
    return
  fi
  short=$(printf '%s' "$base" | awk '{
    out = ""
    for (i = 1; i <= NF; i++) {
      if (i == 1 && ($i == "Claude" || $i == "Gemini")) continue
      if ($i ~ /^[0-9]+(\.[0-9]+)*$/) continue
      out = (out == "" ? $i : out " " $i)
    }
    print out
  }')
  printf '%s' "${short:-$base}"
}

MODE_ICON=""
case "$MODE" in
  plan) MODE_ICON="⏸" ;;
  accept-edits) MODE_ICON="⏵" ;;
  auto) MODE_ICON="⏵⏵" ;;
  "") MODE_ICON="●" ;;
  *) MODE_ICON="$MODE" ;;
esac

[ -n "$EFFORT" ] && EFFORT=$(printf '%s' "$EFFORT" | tr '[:upper:]' '[:lower:]')
BASE=$(short_model "$MODEL")
SUB=""
if [ "$BASE" = "Orc" ]; then
  SUB_RAW=$(jq -r '.orchestrator.planner // ""' "$HOME/.gemini/antigravity-cli/settings.json" 2>/dev/null)
  SUB=$(short_model "$SUB_RAW")
  [ -z "$EFFORT" ] && EFFORT=$(effort_from_parens "$SUB_RAW")
else
  [ -z "$EFFORT" ] && EFFORT=$(effort_from_parens "$MODEL")
fi

case "$EFFORT" in
  low) EFFORT="lo" ;;
  medium) EFFORT="med" ;;
  high) EFFORT="hi" ;;
  xhigh) EFFORT="xhi" ;;
  max) EFFORT="max" ;;
esac

MODEL_TEXT="$BASE"
[ -n "$SUB" ] && [ "$SUB" != "$BASE" ] && MODEL_TEXT="${MODEL_TEXT:+$MODEL_TEXT }${SUB}"
[ -n "$EFFORT" ] && [ -n "$MODEL_TEXT" ] && MODEL_TEXT="${MODEL_TEXT}:${EFFORT}"

MODEL_SEG=""
[ -n "$MODE_ICON" ] && MODEL_SEG="${YELLOW}${MODE_ICON}${RESET}"
[ -n "$MODEL_TEXT" ] && MODEL_SEG="${MODEL_SEG:+$MODEL_SEG }${MODEL_TEXT}"

color_for_pct() {
  local pct="${1:-0}"
  if [ "$pct" -ge 85 ]; then printf '%s' "$RED"
  elif [ "$pct" -ge 70 ]; then printf '%s' "$YELLOW"
  elif [ "$pct" -ge 50 ]; then printf '%s' "$GREEN"
  else printf '%s' "$GREY"
  fi
}

CTX_INFO="$(color_for_pct "$CTX_USED")${CTX_USED}%${RESET}"

GIT_INFO=""
GIT_BRANCH=""
[ -n "$CWD" ] && GIT_BRANCH=$(git -C "$CWD" branch --show-current 2>/dev/null)
if [ -n "$GIT_BRANCH" ]; then
  case "$(git -C "$CWD" rev-parse --git-dir 2>/dev/null)" in
    *"/worktrees/"*) GIT_ICON="⎇" ;;
    *) GIT_ICON="" ;;
  esac

  PORCELAIN=$(git -C "$CWD" status --porcelain 2>/dev/null)

  STAGED=$(printf '%s\n' "$PORCELAIN" | grep -cE '^[^? ]' || true)
  MODIFIED=$(printf '%s\n' "$PORCELAIN" | grep -cE '^ M' || true)
  DELETED=$(printf '%s\n' "$PORCELAIN" | grep -cE '^ D' || true)
  UNTRACKED=$(printf '%s\n' "$PORCELAIN" | grep -cE '^\?\?' || true)

  read -r ADDED REMOVED < <(
    git -C "$CWD" diff HEAD --numstat 2>/dev/null |
    awk '{a+=$1; r+=$2} END {print a+0, r+0}'
  )

  # Untracked files are invisible to `git diff`, so count their lines separately
  # (respecting .gitignore via --exclude-standard). Kept out of the tracked total.
  UNTRACKED_ADDED=0
  if [ "${UNTRACKED:-0}" -gt 0 ]; then
    UNTRACKED_ADDED=$(
      cd "$CWD" 2>/dev/null &&
      git ls-files --others --exclude-standard -z 2>/dev/null |
      xargs -0 cat 2>/dev/null | wc -l | tr -d ' '
    )
  fi

  FILES=""
  [ "${STAGED:-0}" -gt 0 ]    && FILES="${FILES}${GREEN}+${STAGED}${RESET} "
  [ "${MODIFIED:-0}" -gt 0 ]  && FILES="${FILES}${YELLOW}~${MODIFIED}${RESET} "
  [ "${DELETED:-0}" -gt 0 ]   && FILES="${FILES}${RED}-${DELETED}${RESET} "
  [ "${UNTRACKED:-0}" -gt 0 ] && FILES="${FILES}${BLUE}?${UNTRACKED}${RESET} "

  LINES=""
  [ "${ADDED:-0}" -gt 0 ]           && LINES="${GREEN}+${ADDED}${RESET}"
  [ "${REMOVED:-0}" -gt 0 ]         && LINES="${LINES} ${RED}-${REMOVED}${RESET}"
  [ "${UNTRACKED_ADDED:-0}" -gt 0 ] && LINES="${LINES:+$LINES }${BLUE}+${UNTRACKED_ADDED}${RESET}"

  GIT_STATE="${FILES% }"
  [ -n "$FILES" ] && [ -n "$LINES" ] && GIT_STATE="${GIT_STATE} : ${LINES}"
  [ -z "$FILES" ] && GIT_STATE="$LINES"

  [ "${#GIT_BRANCH}" -gt 33 ] && GIT_BRANCH="${GIT_BRANCH:0:32}…"

  GIT_INFO="${GREEN}$GIT_ICON${RESET} $GIT_BRANCH${GIT_STATE:+ $GIT_STATE}"
fi

CWD_CLEAN=$(printf '%s' "$CWD" | sed -e 's|/\.worktrees/[^/]*||')
CWD_DISPLAY="${CWD_CLEAN:-$CWD}"
# shellcheck disable=SC2088  # literal ~ for display, expansion not wanted
case "$CWD_DISPLAY" in
  "$HOME") CWD_DISPLAY="~" ;;
  "$HOME"/*) CWD_DISPLAY="~/${CWD_DISPLAY#"$HOME"/}" ;;
esac

TIME_INFO="${GREY}$(date +%H:%M)${RESET}"

echo " ${MODEL_SEG:+$MODEL_SEG }$CTX_INFO | $CWD_DISPLAY${GIT_INFO:+ | $GIT_INFO} | $TIME_INFO"
