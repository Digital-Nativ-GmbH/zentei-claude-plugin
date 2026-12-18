# Zentei for Claude Code

Connects Claude Code to [Zentei](https://app.zentei.io) and keeps pages for people in the Zentei Space,
so content and comments stay on Zentei's own server.

- **Connection**: Zentei's MCP server (`https://app.zentei.io/api/mcp`). You log in through the browser;
  there is no token to copy. Claude Code keeps the login on your machine and renews it by itself.
- **Skill `zentei-space`**: publish HTML pages and Markdown docs to the Space and work through the
  comments people pin to them.
- **Guard**: blocks making claude.ai artifacts, publishing Paradev Pages and making new Claude Docs, and
  points to the Space instead. Editing a Claude Doc that exists still works, and so do reading an artifact
  someone sent you and Claude Design (artifacts made from the Design type).

- **Changelog**: when a push reaches the main branch, or Claude merges a pull request, Claude adds what is
  new to the project's changelog in Zentei. Only for a repository connected to a Zentei project (Settings ›
  GitHub), where the changelog can also be switched off for everyone. Pushes made outside Claude Code are
  caught up with the next one.
- **Tickets**: no work without a ticket. Before its first change in a repository Claude looks for the ticket, feature or milestone in the project's Werkstatt, makes a ticket if there is none, and keeps
  its status up to date. The next call goes through, also where the repository has no project in Zentei.

## Switch it off for a project

In a project that does not use Zentei, put this into `.claude/settings.local.json` and restart Claude Code:

```json
{ "env": { "ZENTEI_SPACE_GUARD": "off" } }
```

The guard then lets everything through, the note at the start of a session stays away, and no changelog is
written and no ticket asked for. To switch off only the changelog, use `"ZENTEI_CHANGELOG": "off"`, only the
tickets `"ZENTEI_TICKETS": "off"`.

## Install

```sh
claude mcp remove --scope user zentei >/dev/null 2>&1   # a Zentei entry with a token would hide the plugin
claude plugin marketplace add Digital-Nativ-GmbH/zentei-claude-plugin
claude plugin install zentei@zentei
```

Then restart Claude Code, type `/mcp`, pick `plugin:zentei:zentei` and log in. Zentei opens in your
browser, where you allow access once. Your Zentei account needs the API add-on.

## Update, disconnect, remove

```sh
claude plugin marketplace update zentei   # newest version
claude plugin uninstall zentei@zentei     # remove
```

Disconnect the login under Account › AI agents: https://app.zentei.io/account/mcp

## Test

```sh
bash tests/guard.sh
bash tests/changelog.sh
bash tests/tickets.sh
```

This repository holds no secrets: every user logs in with their own Zentei account.
