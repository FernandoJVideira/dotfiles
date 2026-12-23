# Project memory: the Brain

The Brain is a small vault of markdown (`~/Brain`, or `$BRAIN_DIR`), Obsidian-style, in git. You write
to it deliberately and only what a later session needs. The source is the conversation; the user mostly
reads it. This file is the schema.

A hook matches the session's folder to a project by the remotes and older names in `project.yml`, and
gives you the vault path and the path of the project's `brief.md`. It loads no notes. Open the brief
when past decisions could matter, then only the pages it points to.

## Layout

```
INDEX.md                    every project and page, one line each. Read it to find anything
profile/                    the owner's current status and preferences
knowledge/<name>.md         a lesson that holds across projects
projects/<id>/              active and dormant projects
archive/projects/<id>/      archived projects, same shape
```

Inside a project folder:

| File | What it holds |
|---|---|
| `project.yml` | `id`, `name`, `status` (`active`, `dormant` or `archived`), `remotes:` (lines `  - host/owner/repo`, lowercase; `remotes: []` when none) and `aliases:` (older folder names, used only for a checkout without a remote) |
| `brief.md` | short: goal, status, next steps, constraints, links to topics. Frontmatter `updated: YYYY-MM-DD` |
| `decisions.md` | one line per settled decision |
| `topics/<name>.md` | one durable how or why. `topics/project-map.md` holds the Project Map (layout, stacks, key paths, commands, conventions) and is linked from the brief |
| `history/` | old status pages. Not loaded by default, may be out of date |
| `memory/` | Claude Code's own auto-memory, symlinked from `~/.claude/projects/<dir>/memory` at session start. Do not restructure it |

A topic or knowledge page:

```
---
summary: <one line>
updated: <YYYY-MM-DD>
---
<short plain markdown: the conclusion and the why, [[wikilinks]] to related pages>
```

`decisions.md`: one bullet per decision, appended: `- YYYY-MM-DD | chose X over Y because Z`, on a single
line, under 30 words, reason included. A decision that is replaced is not erased: mark the old line
`(superseded YYYY-MM-DD)` and append the new one. Not decisions: tasks done (git has them), ideas still
being discussed.

## What to write, and when

- A decision is settled: append it to `decisions.md` at once.
- A lesson would help in another session: a topic page (this project) or `knowledge/` (holds across
  projects, once it shows up twice or the user asks). Index it in `INDEX.md`.
- A finished task changes the goal, status, next steps or constraints: update `brief.md` and its
  `updated` date. Keep it short; detail goes to a topic.
- A new project (no match, and the user wants one tracked): create `projects/<id>/` with `project.yml`,
  `brief.md`, and add its line to `INDEX.md`. Take the remote from `git remote get-url origin`, as
  `host/owner/repo` in lowercase.
- Never write commits, pushes, test runs or recaps. Git has them.
- Say in one line what you saved.

## Reading

To answer a question about a project's past, read `INDEX.md`, then the brief, then only the pages
needed. Do not read the vault broadly, and read another project's pages only when the user asks.
When an answer took real work and would be asked again, file it as a topic page.

## Lint

Only when the user asks ("lint the brain"). Check contradictions between pages and decisions, claims a
newer decision superseded, pages missing from `INDEX.md`, a `project.yml` that no longer matches a
remote, secrets. Files named `*.conflict-<host>.*` or `*.from-<host>.*` are the losing side of a sync
conflict: fold what is still true into the real page and delete them. Fix what is clear; list what needs
the user's call.

## Rules

- Write the why, not a transcript. Facts the code or git already shows do not go in.
- Never put secrets in the vault: no `.env` values, tokens, keys, passwords, URLs with credentials. It
  syncs to a server.
- Never write one project's facts into another's folder.
- Do not run git on the vault; a hook commits and pushes it.
