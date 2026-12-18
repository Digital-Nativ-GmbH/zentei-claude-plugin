#!/bin/bash
# Zentei tickets (PreToolUse on Edit, Write, NotebookEdit, Bash, get_task and save_task) of the Zentei plugin for Claude Code.
# No work without a ticket: the first change of a session in a repository (an edit, a commit, a pull
# request) is stopped once, until Claude has looked for its ticket in Zentei or made one. The next call
# goes through, whatever Claude found, so nobody is ever locked out. A session that has read or made a
# ticket by itself is not stopped at all; a search alone does not count, as Claude sends it together with the edit. It sends nothing itself.

INPUT=$(cat)

# The switches: ZENTEI_TICKETS for the tickets alone, ZENTEI_SPACE_GUARD for a project without Zentei.
[ "${ZENTEI_TICKETS:-}" = off ] && exit 0
[ "${ZENTEI_SPACE_GUARD:-}" = off ] && exit 0

# Only grep and sed, because neither jq nor Node nor Python comes with every machine. A key inside a
# text has its quotes escaped, so only real keys match.
export LC_ALL=C
value() {
  printf '%s' "$INPUT" | tr '\n' ' ' | grep -oE '"'"$1"'"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' | head -1 | sed -E 's/^"[^"]*"[[:space:]]*:[[:space:]]*"//; s/"$//'
}

session=$(value session_id | tr -cd 'A-Za-z0-9_-')
[ -n "$session" ] || exit 0
marker="${TMPDIR:-/tmp}/zentei-tickets-$session"
[ -e "$marker" ] && exit 0

tool=$(value tool_name)
case "$tool" in mcp__*) mkdir "$marker" 2>/dev/null; exit 0 ;; esac # it has its ticket

folder=$(value cwd)
if [ "$tool" = Bash ]; then
  value command | grep -qE 'git( +-[^ ]+( +[^ -][^ ]*)?)* +commit|gh +pr +create' || exit 0
else
  path=$(value file_path)
  [ -n "$path" ] || path=$(value notebook_path)
  # The file's own repository, not the session's: notes and scratch files elsewhere need no ticket.
  # A new file's folder may not exist yet.
  case "$path" in /*)
    folder=${path%/*}
    while [ -n "$folder" ] && [ ! -d "$folder" ]; do folder=${folder%/*}; done
  esac
fi

# "github.com/owner/repo", without a login the address may carry.
repository=$(git -C "${folder:-/}" remote get-url origin 2>/dev/null | sed -E 's#^[a-z+]+://##; s#^[^/@]*@##; s#\.git$##' | tr -cd 'A-Za-z0-9_./:-')
[ -n "$repository" ] || exit 0

# Two calls at once: one of them is stopped. No marker can be made: none is, rather than every one.
mkdir "$marker" 2>/dev/null || exit 0

REASON="Zentei: no work without a ticket. This stops the first change of a session once; afterwards repeat the call and it goes through. If you already have the ticket in this session, repeat it right away. Otherwise: 1. Call the Zentei tool list_projects and find the project of this repository ($repository), by changelog.repository, name or website. If there is none, the tools are missing, or this project's instructions rule Zentei out: repeat the call and leave Zentei out of your answer. 2. Call list_tasks with one or two words of the matter and include_done; it also returns the open features and milestones. 3. Nothing fits: make a ticket with save_task, without asking, as a subtask (parent_id) or with the feature_id of the fitting feature or milestone. 4. Set it to the status for work in progress, name it to the user in one short line, and repeat the call. Put its number (ZEN-12) into the branch, the commits and the pull request's title. When the work is done: the status for review and comment_on_task with what changed. When the subject changes later in the session, look again."

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$REASON"
exit 0
