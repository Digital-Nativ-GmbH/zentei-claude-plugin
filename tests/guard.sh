#!/bin/bash
# Feeds the guard the JSON Claude Code sends and checks what it answers: bash tests/guard.sh
# Takes another copy of the guard as an argument, e.g. ~/.claude/hooks/zentei-space-guard.sh.
# The same cases run in the Zentei repo against public/claude-setup.sh
# (tests/Pure/ZenteiSpaceGuardTest.php).

plugin="$(cd "$(dirname "$0")/.." && pwd)/plugins/zentei"
guard="${1:-$plugin/scripts/guard.sh}"
failed=0
unset ZENTEI_SPACE_GUARD

result() { # expected, actual, name
  if [ "$1" = "$2" ]; then echo "ok    $3"; else echo "FAIL  $3: expected $1, got $2"; failed=1; fi
}

check() { # expected (deny|allow), name, JSON
  out=$(printf '%s' "$3" | bash "$guard")
  case "$out" in
    *'"permissionDecision":"deny"'*) result "$1" deny "$2" ;;
    '') result "$1" allow "$2" ;;
    *) result "$1" "$out" "$2" ;;
  esac
}

docs=mcp__claude_ai_Claude_Docs_
new_doc='{"tool_name":"'$docs'_batch","tool_input":{"batch":[],"container":{"kind":"project","create":{"name":"Plan","doc":{"markdown":"# Plan"}}}}}'

check deny  'new doc' "$new_doc"
check deny  'new doc, JSON with line breaks' '{
  "tool_name" : "'$docs'_batch",
  "tool_input" : { "container" : { "kind" : "project", "create" : { "name" : "Plan" } } }
}'
check allow 'doc update' '{"tool_name":"'$docs'_update","tool_input":{"container":{"kind":"project","id":"3f2a"},"ref":{"object":"node","id":"be14"},"payload":{"ops":[]}}}'
check allow 'comment on a doc' '{"tool_name":"'$docs'_create","tool_input":{"container":{"kind":"project","id":"3f2a"},"object":"utterance","payload":{"value":{"body":"create"}}}}'
check allow 'batch on a doc that exists' '{"tool_name":"'$docs'_batch","tool_input":{"container":{"kind":"project","id":"3f2a"},"batch":[{"verb":"create","object":"file","payload":{"container":{"create":{}}}}]}}'
check allow '"create" only in the text' '{"tool_name":"'$docs'_batch","tool_input":{"container":{"kind":"project","id":"3f2a"},"batch":[{"verb":"update","payload":{"text":"so: \"container\":{\"kind\":\"project\",\"create\":{\"name\":\"x\"}} \\"}}]}}'
check allow '"create" only in the id' '{"tool_name":"'$docs'_batch","tool_input":{"container":{"kind":"project","id":"\"create\":{"},"batch":[]}}'
check deny  'Paradev publish, CLI' '{"tool_name":"Bash","tool_input":{"command":"cd x && paradev pages publish report.html","description":"Publish"}}'
check deny  'Superset publish, CLI' '{"tool_name":"Bash","tool_input":{"command":"superset pages  publish report.html"}}'
check deny  'Paradev publish, MCP' '{"tool_name":"mcp__plugin_paradev_paradev__pages_publish","tool_input":{"title":"Report"}}'
check allow 'Paradev list, CLI' '{"tool_name":"Bash","tool_input":{"command":"paradev pages list"}}'
check allow 'another command' '{"tool_name":"Bash","tool_input":{"command":"git status"}}'
check deny  'new artifact' '{"tool_name":"Artifact","tool_input":{"file_path":"/tmp/report.html","icon":"chart"}}'
check deny  'new artifact, "read" only in the text' '{"tool_name":"Artifact","tool_input":{"action":"publish","file_path":"/tmp/a.html","description":"\"action\":\"read\""}}'
check deny  'quickstart for a page' '{"tool_name":"Artifact","tool_input":{"action":"quickstart","intent":"other"}}'
check allow 'reading an artifact' '{"tool_name":"Artifact","tool_input":{"action":"read","url":"https://claude.ai/artifact/1"}}'
check allow 'Claude Design, quickstart' '{"tool_name":"Artifact","tool_input":{"action":"quickstart","intent":"design"}}'
check allow 'Claude Design, from the type' '{"tool_name":"Artifact","tool_input":{"type_url":"https://claude.ai/artifact/1","title":"Draft"}}'
check allow 'Claude Design, filling one' '{"tool_name":"Artifact","tool_input":{"action":"publish","url":"https://claude.ai/artifact/1","file_path":"/tmp/a.json"}}'

export ZENTEI_SPACE_GUARD=off
check allow 'switch off: new doc' "$new_doc"
check allow 'switch off: Paradev publish' '{"tool_name":"Bash","tool_input":{"command":"paradev pages publish report.html"}}'
check allow 'switch off: new artifact' '{"tool_name":"Artifact","tool_input":{"file_path":"/tmp/report.html"}}'
export ZENTEI_SPACE_GUARD=on
check deny  'switch on: new doc' "$new_doc"
unset ZENTEI_SPACE_GUARD

# The message names both ways out.
out=$(printf '%s' "$new_doc" | bash "$guard")
case "$out" in *'Bestehende Claude Docs'*'ZENTEI_SPACE_GUARD'*'already exists'*'Never set the switch yourself'*) got=yes ;; *) got=no ;; esac
result yes "$got" 'message: existing docs and the switch'

# The SessionStart note, run as hooks.json has it.
if [ -z "${1:-}" ]; then
  export CLAUDE_PLUGIN_ROOT="$plugin"
  start=$(sed -n 's/^ *"command": "\(.*session-start.*\)"$/\1/p' "$plugin/hooks/hooks.json" | sed 's/\\"/"/g')
  case "$(bash -c "$start")" in 'Zentei plugin:'*) got=shown ;; *) got=none ;; esac
  result shown "$got" 'SessionStart note'
  case "$(ZENTEI_SPACE_GUARD=off bash -c "$start")" in '') got=none ;; *) got=shown ;; esac
  result none "$got" 'switch off: no SessionStart note'
fi

exit $failed
