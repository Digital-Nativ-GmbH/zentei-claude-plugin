#!/bin/bash
# Zentei space guard (PreToolUse) of the Zentei plugin for Claude Code. The same guard ships
# with https://app.zentei.io/claude-setup.sh (the token way): change both.
# Pages and docs for people go to the Zentei Space, so content and comments stay on
# Zentei's own server. This denies publishing to Paradev Pages (CLI or MCP), making new
# Claude Docs on claude.ai, and making claude.ai artifacts, and says where to publish
# instead. A Claude Doc that exists can be edited. Claude Design stays allowed (2026-12-14):
# a visual design is made on its canvas, not in the Space.

INPUT=$(cat)

# The switch for a project that does not use Zentei: "env" in its .claude/settings.local.json.
[ "${ZENTEI_SPACE_GUARD:-}" = off ] && exit 0

# The hook's JSON as one `path=value` line per value, three levels deep (tool_input.container.create):
# grep cuts it into tokens, awk follows the nesting. So a word inside a doc's text is never taken for
# a key. Only grep and awk, because neither jq nor Node nor Python comes with every machine.
export LC_ALL=C
fields=$(printf '%s' "$INPUT" | grep -oE '"[^"\\]*(\\.[^"\\]*)*"|[][{}:,]|[^][{}:,"[:space:]]+' | awk '
  /^[{[]$/ { if (d && d < 4) print path() "=" $0; type[++d] = $0; key[d] = ""; name = ($0 == "{"); next }
  /^[]}]$/ { d--; name = 0; next }
  /^[:,]$/ { name = ($0 == "," && type[d] == "{"); next }
  name     { key[d] = substr($0, 2, length($0) - 2); name = 0; next }
  d < 4    { print path() "=" $0 }
  function path(  i, p) { p = key[1]; for (i = 2; i <= d; i++) p = p "." key[i]; return p }')

has() { printf '%s\n' "$fields" | grep -qE "^$1"; }

tool=$(printf '%s\n' "$fields" | sed -n 's/^tool_name="\(.*\)"$/\1/p')

case "$tool" in
  Bash)
    has 'tool_input\.command=.*(paradev|superset)[^"]*pages[[:space:]]+publish' || exit 0
    ;;
  Artifact)
    # Reading, listing or removing an artifact stays possible; making a page does not.
    has 'tool_input\.action="(read|list|open|delete|pin|unpin)"' && exit 0
    # Claude Design: asking for the Design type, making an artifact from a type (`type_url`) and
    # filling one that exists (`url`). A new plain page carries neither, so it stays denied. The
    # guard cannot see which type a `type_url` is: the texts say only the Design type is meant.
    if has 'tool_input\.action="quickstart"'; then
      has 'tool_input\.intent="design"' && exit 0
    else
      has 'tool_input\.(type_url|url)="https://claude\.ai/' && exit 0
    fi
    ;;
  mcp__claude_ai_Claude_Docs__batch)
    # Only `container.create` makes a new doc. Everything else edits one that exists, and so do
    # the `update` and `create` tools (`create` adds a tab, a block or a comment to a doc).
    has 'tool_input\.container\.create=[^n]' || exit 0 # [^n]: null makes nothing
    ;;
  *__pages_publish)
    ;;
  *)
    exit 0
    ;;
esac

REASON='Pages and new docs for people go to the Zentei Space, not to Paradev Pages or claude.ai (artifacts, new Claude Docs): content and comments stay on Zentei'"'"'s own server. Use the zentei-space skill: list_projects, then publish_space_page with `project` (mcp__plugin_zentei_zentei__… with the Zentei plugin, mcp__zentei__… with a token). If those tools are missing, Zentei is not connected: with the plugin, tell the user to type /mcp, pick plugin:zentei:zentei and log in; otherwise to follow https://app.zentei.io/account/mcp. Then stop. Do not retry this call or route around this block. Two things stay allowed: editing a Claude Doc that already exists (its text, tabs and comments), and Claude Design: for a visual design the Artifact tool works with quickstart with the intent `design` and the Design type it names. If this project does not use Zentei, or its instructions rule Zentei out, do not publish to Zentei either. Tell the user that the guard can be switched off for this project with {\"env\": {\"ZENTEI_SPACE_GUARD\": \"off\"}} in its .claude/settings.local.json and a restart of Claude Code, and ask what they want. Never set the switch yourself.'
MESSAGE='⛔ Blockiert: Seiten und neue Docs gehören in den Zentei Space, nicht zu Paradev oder claude.ai. Bestehende Claude Docs darf Claude weiter bearbeiten. Fehlt dir die Zentei-Verbindung? Zwei Minuten: https://app.zentei.io/account/mcp. Nutzt dieses Projekt Zentei nicht? Dann schalte den Guard hier ab: \"env\": {\"ZENTEI_SPACE_GUARD\": \"off\"} in .claude/settings.local.json, danach Claude Code neu starten.'

printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$MESSAGE" "$REASON"
exit 0
