#!/bin/bash
# Zentei space guard (PreToolUse) of the Zentei plugin for Claude Code. The same guard ships
# with https://app.zentei.io/claude-setup.sh (the token way): change both.
# Pages and docs for people go to the Zentei Space, so content and comments stay on
# Zentei's own server. This denies publishing to Paradev Pages (CLI or MCP) and writing
# Claude Docs on claude.ai, and making claude.ai artifacts, and says where to publish
# instead. Claude Design stays allowed (2026-12-14): a visual design is made on its canvas,
# not in the Space.

INPUT=$(cat)
tool=$(printf '%s' "$INPUT" | grep -oE '"tool_name"[[:space:]]*:[[:space:]]*"[^"]*"' | head -n 1 | sed -E 's/.*"([^"]*)"$/\1/')

case "$tool" in
  Bash)
    printf '%s' "$INPUT" | grep -qE '(paradev|superset)[^"]*pages[[:space:]]+publish' || exit 0
    ;;
  Artifact)
    # Reading, listing or removing an artifact stays possible; making a page does not.
    printf '%s' "$INPUT" | grep -qE '"action"[[:space:]]*:[[:space:]]*"(read|list|open|delete|pin|unpin)"' && exit 0
    # Claude Design: asking for the Design type, making an artifact from a type (`type_url`) and
    # filling one that exists (`url`). A new plain page carries neither, so it stays denied. The
    # guard cannot see which type a `type_url` is: the texts say only the Design type is meant.
    if printf '%s' "$INPUT" | grep -qE '"action"[[:space:]]*:[[:space:]]*"quickstart"'; then
      printf '%s' "$INPUT" | grep -qE '"intent"[[:space:]]*:[[:space:]]*"design"' && exit 0
    else
      printf '%s' "$INPUT" | grep -qE '"(type_url|url)"[[:space:]]*:[[:space:]]*"https://claude\.ai/' && exit 0
    fi
    ;;
  *__pages_publish | mcp__claude_ai_Claude_Docs__create | mcp__claude_ai_Claude_Docs__batch | mcp__claude_ai_Claude_Docs__update)
    ;;
  *)
    exit 0
    ;;
esac

REASON='Pages and docs for people go to the Zentei Space, not to Paradev Pages or claude.ai (artifacts, Claude Docs): content and comments stay on Zentei'"'"'s own server. Use the zentei-space skill: list_projects, then publish_space_page with `project` (mcp__plugin_zentei_zentei__… with the Zentei plugin, mcp__zentei__… with a token). If those tools are missing, Zentei is not connected: with the plugin, tell the user to type /mcp, pick plugin:zentei:zentei and log in; otherwise to follow https://app.zentei.io/account/mcp. Then stop. Do not retry this call or route around this block. The one exception is Claude Design: for a visual design the Artifact tool works with quickstart with the intent `design` and the Design type it names.'
MESSAGE='⛔ Blockiert: Seiten und Docs gehören in den Zentei Space, nicht zu Paradev oder claude.ai. Fehlt dir die Zentei-Verbindung? Zwei Minuten: https://app.zentei.io/account/mcp'

printf '{"systemMessage":"%s","hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$MESSAGE" "$REASON"
exit 0
