---
name: brain
description: >
  Look up and save project memory in the Brain (the ~/Brain notes vault) with the `brain` command. Use at
  the start of a new task when past decisions, constraints or lessons could matter, to continue earlier
  work ("where were we", "resume", "handoff"), when a decision is settled or a lesson is worth keeping
  ("remember this", "save this decision", "write a handoff"), and on "lint the brain" or "check the notes".
  Not for follow-ups within a task that was already looked up.
---

# The Brain

A vault of Markdown notes (`$BRAIN_DIR`, or `~/Brain`) with one folder per project. The `brain` command finds
the project from the current folder. Every command explains itself with `brain --help`.

Two rules come before everything else:

- **The user's words and the current code beat the notes.** Point out a conflict when it matters.
- **Every write needs the user's yes**, each time, whatever kind of note it is.

## Triage and recall: at the start of a new task

1. Decide whether history could matter. A small, local edit does not need it: skip, and run nothing.
2. Otherwise run `brain find <words>` once, with the few words that name the subject.
3. Open only the notes it names, at the line it names. Never read the vault broadly.

| Outcome | What to do |
|---|---|
| `retrieve` | Read what is relevant. When you rely on a note, give its path and date |
| `skip` | Carry on without notes |
| `ambiguous` | More than one project matches. Ask which only if it matters to the task, then use `--project <id>` |
| `unavailable`, or no such command | Carry on. Say so only if the task depended on the notes |

A superseded or rejected decision is history, not a rule. Do not announce lookups that went fine, and do not
search again for follow-ups. Search other projects (`--all`) only when the user asks or the question spans them.

## Resume: to continue earlier work

`brain resume` prints the newest open handoff and lists the records it links to. Open only those the next step
needs. Check its "State" against the code first, because it may be old. If other handoffs are listed and it is not
clear which one is meant, ask.

## Capture: when something is worth keeping

Worth keeping: a settled decision with its reason, a lesson that was hard to find and will come up again, a
constraint on future work, a brief that a finished task made wrong, a handoff when the user pauses. Not worth
keeping: commits, pushes, test runs, recaps, ideas still being discussed, and what the code or its docs already say.

1. Say in one sentence what you would keep and why.
2. Send the text to `brain propose <record>`. To change a page, send the whole new page.
3. Read the entries it calls similar, and its warnings. If one already says the same, change that one or drop yours.
4. Show the user the proposed change and ask. Wait for the answer. A yes covers only the proposal that was shown;
   if the text changes, propose and ask again.
5. After the yes, run `brain save <proposal>` as a command of its own. Claude Code asks once more; that is meant.
6. Report the files it says it saved. If it refused, say so: nothing was saved.

```bash
brain propose projects/shop/decisions/export-xlsx --replaces projects/shop/decisions.md:5 <<'EOF'
---
status: accepted
date: 2026-04-19
---
# The invoice export is XLSX

What was decided, why, and what was considered instead.
EOF
```

| Record | What it holds | Frontmatter |
|---|---|---|
| `projects/<id>/brief` | goal, status, next steps, constraints, links to topics. Short | `updated` |
| `projects/<id>/decisions/<name>` | one decision, with its reason. `--replaces` when it takes the place of an older one | `status`, `date` |
| `projects/<id>/topics/<name>` | one durable how or why | `summary`, `updated` |
| `projects/<id>/handoffs/<date>-<name>` | the headings Goal, State, Unverified, Checks and Next. `status: done` when the work is finished | `date` |
| `knowledge/<name>` | a lesson that holds for several projects | `summary`, `updated` |

- Write plain, complete sentences for a reader who has not seen this session. Dates are `YYYY-MM-DD`.
- `decisions.md` holds older decisions, one per line. New ones get a file.
- Never put one project's facts in another's folder. Never write secrets: the vault syncs to a server.
- If the command is missing, do not write by hand. Tell the user what you would have kept.

## Lint: only when the user asks

`brain check` reports problems and changes nothing. Read the notes it names, and look for what it cannot see:
notes that contradict each other or the code. List what you would change and ask. Changes to pages go through
`propose` and `save`.

## A project's status: only when the user asks

`brain lifecycle <id> active|dormant|archive|delete` shows what would change, for one project at a time. Show it, ask,
and after the yes run `brain save <proposal>`. `brain undo <proposal>` puts it back. Never run `brain forget` unasked: it
deletes the backup for good.

## What the command does not write

These are edited by hand, after showing the change and getting the user's yes:

- **A new project:** `projects/<id>/project.yml` with `id`, `name`, `status` (`active`, `dormant` or `archived`),
  `remotes` (a list of `host/owner/repo`, lowercase) and `aliases` (folder names, used only without a remote), a
  `brief.md`, and its line in `INDEX.md`.
- **A conflict copy** (`*.conflict-<machine>.*` or `*.from-<machine>.*`): the other side of a sync conflict. Fold what
  is still true into the real page with `propose` and `save`, then ask before you delete the copy.

Leave `memory/` alone: it is Claude Code's own. Do not run git in the vault: a hook commits and syncs it. For the other
machine's latest notes, use the `sync` skill.
