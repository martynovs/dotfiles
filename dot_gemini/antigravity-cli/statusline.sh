#!/bin/bash
# Use a minimal PATH so we bypass mise shims (e.g. jq) and long PATH scans.
PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"

# shellcheck disable=SC2016  # jq variables, not shell expansions
JQ_HELPERS='
  def effort_from_parens:
    (try capture("\\((?<p>[^()]*)\\)[^()]*$").p catch "")
    | ascii_downcase
    | if test("^(low|medium|high|xhigh|max)$") then . else "" end;

  def short_model:
    (sub(" *\\(.*\\)"; "")) as $base
    | if $base == "Orchestrator" then "Orc"
      else
        ($base | split(" ") | map(select(. != ""))
          | (if length > 0 and (.[0] == "Claude" or .[0] == "Gemini") then .[1:] else . end)
          | map(select(test("^[0-9]+(\\.[0-9]+)*$") | not))
          | join(" ")) as $short
        | if $short == "" then $base else $short end
      end;
'

{
  IFS= read -r MODEL_TEXT
  IFS= read -r EFFORT
  IFS= read -r MODE
  IFS= read -r CWD
  IFS= read -r CWD_CLEAN
  IFS= read -r CTX_USED
} < <(jq -r "$JQ_HELPERS"'
  (.model.display_name // .model.id // "") as $model
  | (.model.effort // "" | ascii_downcase) as $raw_effort
  | ($model | short_model) as $base
  | (if $raw_effort != "" then $raw_effort
     elif $base != "Orc" then ($model | effort_from_parens)
     else "" end) as $effort
  | (.workspace.current_dir // .cwd // "") as $cwd
  | (
      if (.context_window.context_window_size // 0) > 0 and (.context_window.current_usage != null) then
        (((.context_window.current_usage.input_tokens // 0)
          + (.context_window.current_usage.cache_read_input_tokens // 0)
          + (.context_window.current_usage.cache_creation_input_tokens // 0))
         * 100 / .context_window.context_window_size | floor)
      else
        (.context_window.used_percentage // 0 | floor)
      end
    ) as $ctx
  | $base,
    $effort,
    (.cycle_mode // ""),
    $cwd,
    ($cwd | sub("/\\.worktrees/[^/]*"; "")),
    ($ctx | tostring)
' 2>/dev/null)
case "$CTX_USED" in
  ''|*[!0-9]*) CTX_USED=0 ;;
esac

GREY=$'\033[01;38;2;180;180;180m'
GREEN=$'\033[01;38;2;74;158;106m'
BLUE=$'\033[01;38;2;97;175;239m'
YELLOW=$'\033[01;33m'
RED=$'\033[01;31m'
RESET=$'\033[00m'

MODE_ICON=""
case "$MODE" in
  plan) MODE_ICON="⏸" ;;
  accept-edits) MODE_ICON="⏵" ;;
  auto) MODE_ICON="⏵⏵" ;;
  "") MODE_ICON="●" ;;
  *) MODE_ICON="$MODE" ;;
esac

if [ "$MODEL_TEXT" = "Orc" ] && [ -r "$HOME/.gemini/antigravity-cli/settings.json" ]; then
  {
    IFS= read -r SUB
    IFS= read -r SUB_EFFORT
  } < <(jq -r "$JQ_HELPERS"'
    (.orchestrator.planner // "") as $p
    | ($p | short_model), ($p | effort_from_parens)
  ' "$HOME/.gemini/antigravity-cli/settings.json" 2>/dev/null)
  [ -n "$SUB" ] && [ "$SUB" != "$MODEL_TEXT" ] && MODEL_TEXT="${MODEL_TEXT} ${SUB}"
  [ -z "$EFFORT" ] && EFFORT="$SUB_EFFORT"
fi

case "$EFFORT" in
  low) EFFORT="lo" ;;
  medium) EFFORT="med" ;;
  high) EFFORT="hi" ;;
  xhigh) EFFORT="xhi" ;;
  max) EFFORT="max" ;;
esac

[ -n "$EFFORT" ] && [ -n "$MODEL_TEXT" ] && MODEL_TEXT="${MODEL_TEXT}:${EFFORT}"

MODEL_SEG=""
[ -n "$MODE_ICON" ] && MODEL_SEG="${YELLOW}${MODE_ICON}${RESET}"
[ -n "$MODEL_TEXT" ] && MODEL_SEG="${MODEL_SEG:+$MODEL_SEG }${MODEL_TEXT}"

if [ "$CTX_USED" -ge 85 ]; then CTX_COLOR="$RED"
elif [ "$CTX_USED" -ge 70 ]; then CTX_COLOR="$YELLOW"
elif [ "$CTX_USED" -ge 50 ]; then CTX_COLOR="$GREEN"
else CTX_COLOR="$GREY"
fi
CTX_INFO="${CTX_COLOR}${CTX_USED}%${RESET}"

GIT_INFO=""
GIT_BRANCH=""
if [ -n "$CWD" ]; then
  STAGED=0
  MODIFIED=0
  DELETED=0
  UNTRACKED=0

  while IFS= read -r line; do
    case "$line" in
      "# branch.head "*)
        GIT_BRANCH="${line#"# branch.head "}"
        ;;
      "1 "*|"2 "*|"u "*)
        xy="${line:2:2}"
        x="${xy:0:1}"
        y="${xy:1:1}"
        if [ "$x" != "." ]; then
          STAGED=$((STAGED + 1))
        elif [ "$y" = "M" ]; then
          MODIFIED=$((MODIFIED + 1))
        elif [ "$y" = "D" ]; then
          DELETED=$((DELETED + 1))
        fi
        ;;
      "? "*)
        UNTRACKED=$((UNTRACKED + 1))
        ;;
    esac
  done < <(git -C "$CWD" --no-optional-locks status --porcelain=v2 --branch 2>/dev/null)

  if [ -n "$GIT_BRANCH" ] && [ "$GIT_BRANCH" != "(detached)" ]; then
    GIT_ICON=""
    if [ -f "$CWD/.git" ] && [ -r "$CWD/.git" ]; then
      IFS= read -r gitdir_line < "$CWD/.git"
      case "$gitdir_line" in
        *"/worktrees/"*) GIT_ICON="⎇" ;;
      esac
    elif [ ! -d "$CWD/.git" ]; then
      case "$(git -C "$CWD" --no-optional-locks rev-parse --git-dir 2>/dev/null)" in
        *"/worktrees/"*) GIT_ICON="⎇" ;;
      esac
    fi

    ADDED=0
    REMOVED=0
    if [ $((STAGED + MODIFIED + DELETED)) -gt 0 ]; then
      while IFS=$'\t' read -r a r _; do
        case "$a" in
          ''|*[!0-9]*) ;;
          *) ADDED=$((ADDED + a)) ;;
        esac
        case "$r" in
          ''|*[!0-9]*) ;;
          *) REMOVED=$((REMOVED + r)) ;;
        esac
      done < <(git -C "$CWD" --no-optional-locks diff HEAD --numstat 2>/dev/null)
    fi

    # Untracked files are invisible to `git diff`, so count their lines separately
    # (respecting .gitignore via --exclude-standard). Kept out of the tracked total.
    # Cap file count and total size to avoid timing out on huge unignored dirs/binaries.
    UNTRACKED_ADDED=0
    if [ "$UNTRACKED" -gt 0 ]; then
      untracked_files=()
      untracked_too_many=0
      while IFS= read -r -d '' f; do
        if [ "${#untracked_files[@]}" -ge 100 ]; then
          untracked_too_many=1
          break
        fi
        [ -f "$CWD/$f" ] && untracked_files+=("$CWD/$f")
      done < <(git -C "$CWD" --no-optional-locks ls-files --others --exclude-standard -z 2>/dev/null)

      if [ "$untracked_too_many" -eq 0 ] && [ "${#untracked_files[@]}" -gt 0 ]; then
        total_bytes=0
        while IFS= read -r sz; do
          case "$sz" in
            ''|*[!0-9]*) ;;
            *) total_bytes=$((total_bytes + sz)) ;;
          esac
        done < <(stat -L -f '%z' -- "${untracked_files[@]}" 2>/dev/null)
        if [ "$total_bytes" -le 5242880 ]; then
          read -r UNTRACKED_ADDED < <(cat -- "${untracked_files[@]}" 2>/dev/null | wc -l)
        fi
      fi
    fi

    FILES=""
    [ "$STAGED" -gt 0 ]    && FILES="${FILES}${GREEN}+${STAGED}${RESET} "
    [ "$MODIFIED" -gt 0 ]  && FILES="${FILES}${YELLOW}~${MODIFIED}${RESET} "
    [ "$DELETED" -gt 0 ]   && FILES="${FILES}${RED}-${DELETED}${RESET} "
    [ "$UNTRACKED" -gt 0 ] && FILES="${FILES}${BLUE}?${UNTRACKED}${RESET} "

    LINES=""
    [ "$ADDED" -gt 0 ]                && LINES="${GREEN}+${ADDED}${RESET}"
    [ "$REMOVED" -gt 0 ]              && LINES="${LINES:+$LINES }${RED}-${REMOVED}${RESET}"
    [ "${UNTRACKED_ADDED:-0}" -gt 0 ] && LINES="${LINES:+$LINES }${BLUE}+${UNTRACKED_ADDED}${RESET}"

    GIT_STATE="${FILES% }"
    [ -n "$FILES" ] && [ -n "$LINES" ] && GIT_STATE="${GIT_STATE} : ${LINES}"
    [ -z "$FILES" ] && GIT_STATE="$LINES"

    [ "${#GIT_BRANCH}" -gt 33 ] && GIT_BRANCH="${GIT_BRANCH:0:32}…"

    GIT_INFO="${GREEN}$GIT_ICON${RESET} $GIT_BRANCH${GIT_STATE:+ $GIT_STATE}"
  fi
fi

CWD_DISPLAY="${CWD_CLEAN:-$CWD}"
# shellcheck disable=SC2088  # literal ~ for display, expansion not wanted
case "$CWD_DISPLAY" in
  "$HOME") CWD_DISPLAY="~" ;;
  "$HOME"/*) CWD_DISPLAY="~/${CWD_DISPLAY#"$HOME"/}" ;;
esac

TIME_INFO="${GREY}$(date +%H:%M)${RESET}"

echo " ${MODEL_SEG:+$MODEL_SEG }$CTX_INFO | $CWD_DISPLAY${GIT_INFO:+ | $GIT_INFO} | $TIME_INFO"
