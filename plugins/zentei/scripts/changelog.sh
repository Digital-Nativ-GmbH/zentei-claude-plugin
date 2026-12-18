#!/bin/bash
# Zentei changelog (PostToolUse on Bash) of the Zentei plugin for Claude Code.
# When a push reached the main branch, or a pull request was merged, this asks Claude to add what is new
# to the project's changelog in Zentei. It sends nothing itself: whether the repository belongs to a
# project that keeps a changelog, Claude reads from list_projects.

INPUT=$(cat)

# The switches: ZENTEI_CHANGELOG for the changelog alone, ZENTEI_SPACE_GUARD for a project without Zentei.
[ "${ZENTEI_CHANGELOG:-}" = off ] && exit 0
[ "${ZENTEI_SPACE_GUARD:-}" = off ] && exit 0

# Only grep and sed, because neither jq nor Node nor Python comes with every machine.
export LC_ALL=C
command=$(printf '%s' "$INPUT" | tr '\n' ' ' | grep -oE '"command"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' | head -1)

if printf '%s' "$command" | grep -qE 'git( +-[^ ]+( +[^ -][^ ]*)?)* +push'; then
  # The main branch: what the remote calls its default here, else main or master.
  main=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||; s/[^A-Za-z0-9_./-]//g; s/\./\\./g')
  # git's own report of a push that went through: "   1a2b3c4..5d6e7f8  HEAD -> main"
  range=$(printf '%s' "$INPUT" | grep -oE '[0-9a-f]{7,40}\.\.\.?[0-9a-f]{7,40} +[^ ]+ -> ('"${main:+$main|}"'main|master)([^A-Za-z0-9_./-]|$)' | head -1 | grep -oE '^[0-9a-f.]+')
  [ -n "$range" ] || exit 0
  what="A push just reached the main branch ($range)."
elif printf '%s' "$command" | grep -qE 'gh +pr +merge'; then
  what='A pull request was just merged (check that it is: with --auto it waits for its checks).'
else
  exit 0
fi

# "To https://github.com/owner/repo.git" in the report, else the folder's own remote.
repository=$(printf '%s' "$INPUT" | grep -oE 'To [^ \\"]*github\.com[:/][A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+' | head -1)
[ -n "$repository" ] || repository=$(git remote get-url origin 2>/dev/null)
repository=$(printf '%s' "$repository" | sed -nE 's#.*github\.com[:/]([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+).*#\1#p' | sed 's/\.git$//')
[ -n "$repository" ] || exit 0

# The push is also where a ticket gets forgotten: work that went to the main branch without a pull request
# moves nothing on the board by itself.
tickets=
[ "${ZENTEI_TICKETS:-}" = off ] || tickets=" Then the tickets of what this push or merge finished: give each the status for review and say in comment_on_task what changed and in which commit, unless GitHub or a person has closed it already; finished work without a ticket gets one now (list_tasks first, then save_task)."

printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"%s"}}\n' "Zentei changelog: $what Repository: $repository. Finish what you are doing, then, before you end your turn: call the Zentei tool list_projects and look for a project whose changelog.repository is $repository (ignore case). If there is one: read the commits after its changelog.last_commit (git log; without one, only what this push brought) up to the newest commit on the main branch, call log_changes once with one entry per change people notice, written for readers who do not code (nothing noticeable means an empty list), and say in one short line that the changelog was updated.$tickets If there is none, the tools are missing, or this project's instructions rule Zentei out: do nothing, do not ask again in this session, and leave Zentei and the changelog out of your answer altogether. The user knows; a note that nothing was logged only gets in the way."
exit 0
