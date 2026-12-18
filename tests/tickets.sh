#!/bin/bash
# Feeds the ticket hook the JSON Claude Code sends before a call and checks when it stops it:
# bash tests/tickets.sh

plugin="$(cd "$(dirname "$0")/.." && pwd)/plugins/zentei"
failed=0
unset ZENTEI_SPACE_GUARD ZENTEI_TICKETS
export TMPDIR="$(mktemp -d)"
repo="$TMPDIR/repo" && git init -q "$repo" && git -C "$repo" remote add origin https://user:secret@github.com/Acme/site.git
mkdir "$TMPDIR/notes"

call() { # session, tool, tool_input
  printf '{"session_id":"%s","cwd":"%s","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":%s}' "$1" "${cwd:-$repo}" "$2" "$3" | bash "$plugin/scripts/tickets.sh"
}

check() { # expected (stop|pass), name, session, tool, tool_input
  out=$(call "$3" "$4" "$5")
  case "$out" in *'"permissionDecision":"deny"'*) got=stop ;; '') got=pass ;; *) got=$out ;; esac
  [ "$got" = "$1" ] && echo "ok    $2" || { echo "FAIL  $2: expected $1, got $got"; failed=1; }
}

edit='{"file_path":"'$repo'/a.php","old_string":"x","new_string":"y"}'
check stop 'first edit' a Edit "$edit"
check pass 'the same edit again' a Edit "$edit"
check pass 'a commit later in that session' a Bash '{"command":"git commit -m x"}'
check stop 'another session' b Edit "$edit"
check stop 'a new file in a new folder' c Write '{"file_path":"'$repo'/new/deep/a.php","content":"x"}'
check stop 'a notebook' d NotebookEdit '{"notebook_path":"'$repo'/a.ipynb","new_source":"x"}'
check pass 'reading commands' e Bash '{"command":"git status && git log"}'
check stop 'edited by command, stopped at the commit' e Bash '{"command":"git add a && git -c user.name=x commit -m \"ZEN-1\""}'
check stop 'pull request' f Bash '{"command":"gh pr create --fill"}'
check pass 'a file outside every repository' g Write '{"file_path":"'$TMPDIR'/notes/a.md","content":"x"}'
check pass 'a text that only names the keys' g Write '{"content":"{\"file_path\":\"'$repo'/a.php\"}","file_path":"'$TMPDIR'/notes/a.md"}'
check stop 'and then one inside' g Edit "$edit"
check pass 'no session id' '' Edit "$edit"
check pass 'reading the ticket' m mcp__plugin_zentei_zentei__get_task '{"project":"site","ref":"#ZEN-1"}'
check pass 'and then the edit' m Edit "$edit"
git init -q "$TMPDIR/local"
check pass 'a repository without a remote' h Edit '{"file_path":"'$TMPDIR'/local/a.php"}'
cwd="$TMPDIR/notes" check pass 'a commit elsewhere' h Bash '{"command":"git commit -m x"}'

out=$(call i Edit "$edit")
case "$out" in *secret*) echo 'FAIL  the login in the address stays out'; failed=1 ;; *'(github.com/Acme/site)'*) echo 'ok    the repository is named, without its login' ;; *) echo "FAIL  the repository is named: $out"; failed=1 ;; esac
if command -v python3 >/dev/null; then
  call j Edit "$edit" | python3 -c 'import json,sys; assert "list_tasks" in json.load(sys.stdin)["hookSpecificOutput"]["permissionDecisionReason"]' && echo 'ok    the answer is JSON' || { echo 'FAIL  the answer is JSON'; failed=1; }
fi

(TMPDIR="$TMPDIR/missing"; check pass 'no place for the marker: nobody is locked out' k Edit "$edit"; exit $failed) || failed=1

export ZENTEI_TICKETS=off
check pass 'ZENTEI_TICKETS=off' l Edit "$edit"
unset ZENTEI_TICKETS
export ZENTEI_SPACE_GUARD=off
check pass 'ZENTEI_SPACE_GUARD=off' l Edit "$edit"
unset ZENTEI_SPACE_GUARD

# The SessionStart note, run as hooks.json has it.
export CLAUDE_PLUGIN_ROOT="$plugin"
start=$(sed -n 's/^ *"command": "\(.*tickets\.md.*\)"$/\1/p' "$plugin/hooks/hooks.json" | sed 's/\\"/"/g')
[ -n "$(bash -c "$start")" ] && [ -z "$(ZENTEI_TICKETS=off bash -c "$start")" ] && [ -z "$(ZENTEI_SPACE_GUARD=off bash -c "$start")" ] && echo 'ok    SessionStart note and its switches' || { echo 'FAIL  SessionStart note and its switches'; failed=1; }

exit $failed
