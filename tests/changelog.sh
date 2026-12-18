#!/bin/bash
# Feeds the changelog hook the JSON Claude Code sends after a Bash call and checks whether it speaks up:
# bash tests/changelog.sh

hook="$(cd "$(dirname "$0")/.." && pwd)/plugins/zentei/scripts/changelog.sh"
failed=0
unset ZENTEI_SPACE_GUARD ZENTEI_CHANGELOG
# A folder without a remote: the repository has to come from git's report, unless a case says otherwise.
cd "$(mktemp -d)" && git init -q

after() { # command, output
  printf '{"session_id":"1","hook_event_name":"PostToolUse","tool_name":"Bash","tool_input":{"command":"%s","description":"Push"},"tool_response":{"stdout":"%s","stderr":"","interrupted":false,"isImage":false}}' "$1" "$2" | bash "$hook"
}

check() { # expected (text the answer holds, or - for silence), name, command, output
  out=$(after "$3" "$4")
  case "$1" in
    -) [ -z "$out" ] ;;
    *) printf '%s' "$out" | grep -qF -- "$1" ;;
  esac && echo "ok    $2" || { echo "FAIL  $2: expected $1, got ${out:-silence}"; failed=1; }
}

to='To https://github.com/Acme/site.git\n'
check 'changelog.repository is Acme/site ' 'push to main' 'git push origin HEAD:main 2>&1 | tail -8' "$to   1a2b3c4d5..6e7f8a9b0  HEAD -> main"
check '(1a2b3c4d5..6e7f8a9b0)' 'the range is named' 'git push' "$to   1a2b3c4d5..6e7f8a9b0  main -> main\n"
check 'Acme/site' 'push over ssh, to master' 'cd x && git push' 'To github.com:Acme/site.git\n   1a2b3c4d5..6e7f8a9b0  master -> master'
check 'Acme/site' 'git -C' 'git -C /tmp/site push origin main' "$to   1a2b3c4d5..6e7f8a9b0  main -> main"
check 'Acme/site' 'git with a setting' 'git -c core.hooksPath=/dev/null push' "$to   1a2b3c4d5..6e7f8a9b0  main -> main"
check - 'push of a branch' 'git push -u origin HEAD' "$to * [new branch]      HEAD -> feature"
check - 'push to a branch that only starts like main' 'git push' "$to   1a2b3c4d5..6e7f8a9b0  HEAD -> main-nav"
check - 'rejected push' 'git push origin main | tail -3' "$to ! [rejected]        main -> main (fetch first)"
check - 'nothing to push' 'git push' 'Everything up-to-date'
check - 'a report only read' 'cat push.log' "$to   1a2b3c4d5..6e7f8a9b0  HEAD -> main"
check - 'another command' 'git status' ''
check - 'push without a repository on GitHub' 'git push' '   1a2b3c4d5..6e7f8a9b0  main -> main'

git remote add origin git@github.com:Acme/other.git
check 'Acme/other' 'report cut short: the remote of the folder' 'git push | tail -1' '   1a2b3c4d5..6e7f8a9b0  main -> main'
check 'Acme/other' 'merged pull request' 'gh pr merge 12 --squash' ''
git update-ref refs/remotes/origin/live "$(git commit-tree "$(git hash-object -t tree -w /dev/null)" -m x)" && git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/live
check 'Acme/site' 'another default branch' 'git push' "$to   1a2b3c4d5..6e7f8a9b0  live -> live"

# The answer is JSON Claude Code can read.
if command -v python3 >/dev/null; then
  after 'git push' "$to   1a2b3c4d5..6e7f8a9b0  main -> main" | python3 -c 'import json,sys; o=json.load(sys.stdin)["hookSpecificOutput"]; assert o["hookEventName"]=="PostToolUse" and "log_changes" in o["additionalContext"]' && echo 'ok    the answer is JSON' || { echo 'FAIL  the answer is JSON'; failed=1; }
fi

check 'Then the tickets' 'the tickets of the push' 'git push' "$to   1a2b3c4d5..6e7f8a9b0  main -> main"
case "$(ZENTEI_TICKETS=off after 'git push' "$to   1a2b3c4d5..6e7f8a9b0  main -> main")" in *'Then the tickets'*) echo 'FAIL  ZENTEI_TICKETS=off'; failed=1 ;; *log_changes*) echo 'ok    ZENTEI_TICKETS=off leaves the changelog' ;; *) echo 'FAIL  ZENTEI_TICKETS=off'; failed=1 ;; esac

export ZENTEI_CHANGELOG=off
check - 'ZENTEI_CHANGELOG=off' 'git push' "$to   1a2b3c4d5..6e7f8a9b0  main -> main"
unset ZENTEI_CHANGELOG
export ZENTEI_SPACE_GUARD=off
check - 'ZENTEI_SPACE_GUARD=off' 'git push' "$to   1a2b3c4d5..6e7f8a9b0  main -> main"

exit $failed
