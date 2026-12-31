# The `brain` command

The Claude hooks and the `brain` skill use it; [brain.md](brain.md) describes how. The Mac gets it from Nix (`nix/brain.nix`),
and the Linux installers build it into `~/.local/bin` (`lib/brain.sh`). This page is the contract the code is written against; the spec it comes from is
`skein-agent-architecture-pack/02-AGENT-BRAIN-V2-SPEC.md`.

`brain` finds, proposes and saves notes in the Brain, and changes the status of a project or deletes it. It runs, answers and exits: no server, no model, no network, no
index file and no log of what was asked. It knows nothing about Claude or Skein, and the notes stay plain Markdown that
works without it. Hooks keep doing the Git sync.

It is one Go program with no dependencies outside the standard library. It lives in this repository, in its own folder
`brain/`, so that it can move to a repository of its own. It is not kept in the Brain, which syncs without review: a bad
edit to a program there would run on every machine.

## Commands

| Command | What it does | Spec 02, 9 |
|---|---|---|
| `brain project [folder]` | The project of a folder: name, id, status, brief | `discover`, `resolve_project` |
| `brain find <words>` | Whether anything is relevant, and where | `triage`, `retrieve` |
| `brain propose <record>` | Checks new text and shows the change, without making it | `propose_capture`, `create_handoff` |
| `brain save <proposal>` | Makes an approved change | `apply_capture` |
| `brain lifecycle <id> <change>` | Shows what making a project active or dormant, archiving or deleting it does | 15.2 |
| `brain undo <proposal>` | Puts a saved lifecycle change back | |
| `brain forget <proposal>` | Deletes the backup of a saved lifecycle change | 15.2 |
| `brain resume [handoff]` | The latest open handoff of the project and the records it links to | `resume` |
| `brain check` | Reports problems and changes nothing | `lint` |

The vault is `$BRAIN_DIR`, or `~/Brain`. Every command takes `--json`: the same answer for
programs, with a `schema_version`. Commands that read a project's notes take `--project <id>`, to use that project instead
of the folder's.

### Outcomes

Reading commands start their output with the outcome, and each outcome has its exit code.

| Outcome | Exit code | Meaning |
|---|---|---|
| `retrieve` | 0 | Something relevant was found |
| `skip` | 1 | Nothing relevant: carry on without notes |
| `ambiguous` | 2 | More than one project matches. They are listed and none is searched |
| `unavailable` | 3 | There is no readable Brain: carry on without it |

`project` uses 0, 1, 2 and 3 in the same way: one project, none, several, no Brain. It calls the first two `found` and
`none`. `propose`, `save`, `lifecycle`, `undo` and `forget` exit with 0 when they did their work and 4 when they refused. `check` exits with 0 when it
found nothing and 5 when it found something. Wrong use of any command is 64.

## `brain project`

```text
$ brain project
dotfiles (Dotfiles), active
brief: projects/dotfiles/brief.md, updated 2026-12-20
```

A folder is matched by its `origin` remote against `remotes` in `project.yml`, or its name against
`aliases` when it has no remote. A home folder never matches, and nothing is guessed. `--list` shows every project, archived ones last. A `project.yml` that cannot be read is reported on
standard error and left out.

With `--json` the answer has `schema_version`, `outcome`, `vault` (the full path) and `projects`, a list that is empty when
there is none. Each project has `id`, `name`, `status` and `path`, and `brief` and `brief_updated` when it has them. Paths
are relative to the vault.

## `brain find`

```text
$ brain find invoice export format
retrieve: 2 of 2 matches in shop, knowledge

projects/shop/decisions.md:5   decision, 2026-03-10, accepted
  chose CSV for the invoice export over XLSX because the accountant's program only reads…
  matches: invoice, export, format
projects/shop/topics/exports.md:12  topic, 2026-04-02
  Every export format is written by its own job, so that a slow one…
  matches: export, format

Also in: billing (2). Add --all to see them.
```

- A result is one entry: a dated bullet, a section of a page, or a decision file. It is never a whole page.
- At most 5 results and 2 KB. The first line says how many matches there were, so nothing is cut silently.
- Each result has its path, date, status, a short extract and the words that matched. The reader opens the path for more.
- An entry matches when it has at least half of the words, rare words counting for more. For a task written as a whole
  sentence, two or more words are enough when they are rare enough together. Other forms of a word count too (`caching`
  finds `cached`), and words that say nothing about the subject are ignored, such as `why`, `the`, `now` and `without`.
  A single letter or digit is ignored too. The best match comes first.
- Words that are in no note at all are named, as in `In no note: kubernetes`. The results then answer only the rest.
- It searches the current project and `knowledge/`. Other projects are only counted, until `--all` or `--project`. In a
  folder without a project it searches `knowledge/` and counts the rest.
- Archived projects, `archive/`, `history/` and `memory/` are left out until `--archive`.
- Replaced and rejected decisions come last, and a replaced one names its replacement when the note does.
- Undated entries, and conflict copies left by the sync, are marked as such.
- On `skip`, no text of any note is printed.
- A value that looks like a password, key or token is printed as `[hidden: GitHub token]`, here and in `brain resume`,
  because agents put this text in their prompts. The file itself still has it, and a password in an unusual form is not
  recognised, so take it out when `brain check` names it.

With `--json` the answer has `schema_version`, `outcome`, `vault`, `searched`, `total`, `results`, `elsewhere` (the counts
of other projects), `unknown` (the words in no note) and, when the outcome is `ambiguous`, `projects`. A result has `path`,
`line`, `kind`, `in` (the project, `knowledge` or `archive`), `extract` and `matches`, and `date`, `status`, `superseded_by`
and `conflict` when they apply.

The command keeps no record of earlier calls, so it cannot tell a new task from a follow-up. The agent, or Skein AI Core,
calls it once for a new task and not again for follow-ups.

## `brain propose` and `brain save`

The text is read from standard input. The record's path says what it is.

| Path | Kind |
|---|---|
| `projects/<id>/brief.md` | the brief |
| `projects/<id>/decisions/<name>.md` | a decision |
| `projects/<id>/topics/<name>.md` | a topic |
| `projects/<id>/handoffs/<date>-<name>.md` | a handoff |
| `knowledge/<name>.md` | knowledge shared by projects |

```text
$ brain propose projects/shop/decisions/export-xlsx --replaces projects/shop/decisions.md:5 < text.md
proposal 7f3a90c2: new decision, projects/shop/decisions/export-xlsx.md
  similar: projects/shop/topics/exports.md:12  Every export format is written by its own job…

projects/shop/decisions/export-xlsx.md
+ (every line of the text)

projects/shop/decisions.md
  …
- - 2026-03-10 | chose CSV for the invoice export
+ - 2026-03-10 | chose CSV for the invoice export (superseded by shop/export-xlsx)
  …

Nothing is written yet. After the owner's yes: brain save 7f3a90c2

$ brain save 7f3a90c2
saved: /home/you/Brain/projects/shop/decisions/export-xlsx.md
saved: /home/you/Brain/projects/shop/decisions.md
```

**Every write needs the owner's yes**, for all five kinds. An agent shows the proposal, waits, then runs `save`. The
command cannot see who approved, so an agent's permission settings must ask for `brain save`, and for `brain undo` and
`brain forget`. Claude Code's do
(`common/.claude/startup-settings.json`).

`propose`:

- shows every line that would change, in every file;
- refuses text that looks like it holds a secret (it names the line, never the secret), text with invisible or control
  characters, a path outside the table, a link that leads elsewhere, an unknown project and text over 128 KB;
- refuses a page without a date: `date` for a decision or a handoff, `updated` for the others. A decision also needs a
  status and a title, and a handoff's name starts with its date;
- warns about pages that are too long, links that lead nowhere, a conflict copy of the same record, and a change to an
  accepted decision;
- names up to three entries with most of the words of the title, which may already say the same. It compares words, so it
  does not notice that two notes contradict each other: the agent reads the entries;
- keeps the proposal outside the Brain, in `~/.local/state/brain` (or `$XDG_STATE_HOME/brain`), readable only by the user.
  It is removed when it is saved, and otherwise by the first `propose` or `save` after 7 days.

The proposal's id is made from its content, so a yes to an id is a yes to exactly what was shown.

`--replaces <record>` is for a decision that changed. The proposal then also marks the old one as superseded, and the new
one names it in `supersedes`. The old one is given by its id, its path or, in an old list, its `path:line` as `find` prints
it. Only a dated bullet of an old list can be marked this way.

`save`:

- refuses when a file it would change is no longer what it was at the time of the proposal, so that two sessions cannot
  overwrite each other;
- writes each file whole or not at all. When one file cannot be written, the others go back to what they were;
- adds a new page of `knowledge/` to `INDEX.md`, which was part of the proposal;
- says `saved` only after reading the result back, and names links that lead nowhere;
- prints full paths. The sync hook recognises a write by the vault's path in a tool call.

With `--json`, `propose` answers with `schema_version`, `outcome` (`proposed`, `refused` or `unavailable`), `proposal`,
`record`, `kind`, `new`, `files` (each with `path` and `diff`), `similar`, `warnings` and `reasons` (why it refused). `save`
answers with `schema_version`, `outcome` (`saved`, `refused` or `unavailable`), `files`, `warnings` and `reasons`, and with
`backup` for a lifecycle change.

### A decision

```markdown
---
id: skein/ai-off-by-default
status: accepted
date: 2026-12-24
---
# The AI integration is off until turned on

What was decided, why, and what was considered instead.
```

The status is `proposed`, `accepted`, `superseded` or `rejected`. A superseded decision also has `superseded_by`, and
only `--replaces` sets that status. The id is the project and the file name, and does not change; `propose` adds it when the
text has none.

The old `decisions.md` lists stay as they are. `find` reads them line by line and treats an entry as accepted unless it says
`(superseded by <id>)`. Only new decisions get a file.

## `brain lifecycle`, `brain undo` and `brain forget`

```text
$ brain lifecycle shop archive
proposal 7f3a90c2: archive shop

INDEX.md
  …
(the lines that change, in every file)

move: projects/shop to archive/projects/shop
stays as it is: knowledge/mail.md:4  the shop sends its mails through a queue

Nothing is written yet. After the owner's yes: brain save 7f3a90c2

$ brain save 7f3a90c2
saved: (each file)
backup: /home/you/.local/state/brain/backups/7f3a90c2
undo: brain undo 7f3a90c2
```

`lifecycle` writes nothing in the Brain. It makes a proposal that `save` carries out, with the owner's yes like any other.

| Change | What it does |
|---|---|
| `active`, `dormant` | Sets `status` and `status_confirmed` in `project.yml` and moves the project's line in `INDEX.md`. An archived project comes back from `archive/projects/`, and its links with it |
| `archive` | Moves `projects/<id>` to `archive/projects/<id>`, sets the status and `archived`, moves the index line and changes the links |
| `delete` | Removes the project's folder, archived or not, and its index line. The vault's Git history still has the notes |

- When a folder moves, links to it in other notes change, and so do relative links in the moved notes that would lead
  elsewhere. Code, hidden files, links behind a symlink and notes that are not UTF-8 are left as they are.
- Other lines that name the project by its id or link into its folder are listed as mentions and stay as they are.
- Files that are not text, hidden files and symlinks in the folder are moved as they are, with their modes. A symlink is
  never followed.
- A project that already is what was asked, an unknown id and a target folder that exists are refused.
- `save` works the change out again and refuses when anything differs from what was shown: a changed file, one that was
  added to or removed from a folder that moves or goes, or a new mention or link. It first makes a backup, then does
  everything or nothing.
- `undo` puts the change back, all of it or none, also after a `save` that was stopped halfway. Only the files that the
  change wrote are written. One that was changed since is merged with `git merge-file`, so that later cleanups of other
  projects are kept. A moved folder goes back with everything that is in it now.
- When `INDEX.md` alone does not merge, for example after a change to a neighbouring line, `undo` puts back everything
  else, leaves `INDEX.md` as it is and warns with the project's old line, to be put in by hand.
- `delete` sets the folder aside before it removes it. If it then holds something that is not in the backup, because a
  file arrived at the last moment, it is kept and `save` and `undo` warn with its full path.
- `undo` refuses, and changes nothing, when a file does not merge (or there is no git), when one is gone, when a moved
  folder is in both places or in neither, or when there is a folder where a deleted one was that differs from it. Later
  changes to other projects may then have to be undone first.
- The backup is in `<state folder>/backups/<proposal>/`, readable only by the user, and does not expire. It is not synced,
  so `undo` works only on the machine that made the change. `undo` keeps it; only `forget` deletes it, for good.

With `--json`, `lifecycle` answers with `schema_version`, `outcome` (`proposed`, `refused` or `unavailable`), `proposal`,
`project`, `change`, `edits` (each with `path` and `diff`), `moves` (each with `from` and `to`), `deletes`, `mentions` (each
with `path`, `line` and `text`), `warnings` and `reasons`. `undo` and `forget` answer with `schema_version`, `outcome`
(`undone` or `forgotten`, `refused` or `unavailable`), `files` (the full paths put back), `warnings` and `reasons`.

## `brain resume`

```text
$ brain resume
resume: projects/shop/handoffs/2026-04-20-exports.md, 2026-04-20
brief: projects/shop/brief.md, updated 2026-04-02

# Exports to XLSX

## Goal
(the rest of the handoff)

Links to:
  projects/shop/decisions/export-xlsx.md  The invoice export is XLSX, 2026-04-19, accepted

Other open handoffs:
  projects/shop/handoffs/2026-03-01-mails.md, 2026-03-01, possibly stale
```

It prints the project's newest open handoff and the path, title, date and status of each record it links to, but not the
text of those records. `brain resume <handoff>` prints another one. A replaced decision names its replacement, and a link
that leads nowhere says so.

- The newest is the one with the latest date. Two of the same day are in the order of their names, because the sync does
  not keep the time of a file. The others are listed, so the agent can ask.
- One older than 14 days, or without a date, is marked as possibly stale.
- At most 8000 bytes are printed, and a cut is said.
- A conflict copy is listed and never chosen by itself.
- Without an open handoff the outcome is `none`, with exit code 1.

With `--json` the answer has `schema_version`, `outcome` (`resume`, `none`, `ambiguous` or `unavailable`), `vault`,
`projects`, `handoff`, `text`, `cut`, `links` and `others`.

### A handoff

```markdown
---
date: 2026-04-20
---
# Exports to XLSX

## Goal
## State
## Unverified
## Checks
## Next
```

State says how far the work is, with links to the files and to the decisions that were made. Unverified also holds what
blocks the work. Checks says what ran and what it printed. `propose` warns when a heading is missing. When the work is
finished, the handoff gets `status: done`, through `propose` and `save` like any change, and `resume` leaves it out. A
decision or a lesson worth keeping is proposed as a record of its own.

## `brain check`

```text
$ brain check
2 problems

projects/shop/brief.md:9  broken link: topics/old-name.md
  suggestion: edit (certain)
projects/shop/topics/fonts.md  nothing links here
  suggestion: edit (likely)
```

It reads the whole Brain, or one project with `--project`, and changes nothing. Each finding has its path, the evidence, a
suggestion (`edit`, `merge`, `keep` or `unknown`) and whether it is `certain` or `likely`. The owner decides.

| Problem | What is reported |
|---|---|
| likely secret | the place and the kind, never the secret. Every text file is searched, `archive/` and `history/` too |
| not checked | a file that cannot be read or is over 1 MB |
| conflict copy | a second version that the sync kept |
| project identity | a folder without a `project.yml`, a project without a brief, an id, remote or alias of two projects |
| not in INDEX.md | a project that the index does not link to |
| broken link | a link to no file. In `archive/`, `history/` and `memory/` the suggestion is `keep` |
| decision record | a decision file with a wrong id or status, or that names a decision which is not there |
| replaced line is back | a line of `decisions.md` that is also there with "(superseded by …)". The sync keeps the lines of both machines, so the old one can return |
| no date | a brief, topic, decision, handoff or page of `knowledge/` without one |
| stale | the brief of an active project after 90 days, an open handoff after 14 |
| too long | over 4000 bytes for a brief, 5000 for a decision, 6000 for a handoff, 12000 for a topic or knowledge |
| nothing links here | a topic or a page of `knowledge/` that no note links to or names by its path |
| likely duplicate | two entries that share at least half of their words, replaced ones left out |

The outcome is `clean`, with exit code 0, or a list of problems, with 5. With `--json` the answer has `schema_version`,
`outcome` (`clean`, `problems` or `unavailable`), `vault` and `findings`. A finding has `path`, `problem`, `evidence`,
`confidence` and `suggestion`, and `line` when it applies.

## Differences from the spec

1. **`triage` and `retrieve` are one command.** The spec wants a `skip` that reads no project records. Here the agent skips
   by not calling `find`. When it does call it, the command searches the files, but on `skip` none of their text reaches the
   agent.
2. **Nothing in the command recognises a new task.** The agent's instructions do, and later Skein AI Core.
3. **Every decision belongs to a project.** A choice that holds for several projects is a page of `knowledge/`, which has a
   date and no status (02, 4.4).
4. **`check` reports only what the files show.** Contradictions, facts that the code already tells, repeated documentation
   and records without a source need a reader. Local paths are not checked, because each machine has its own (02, 15).
5. **Deleting a project's memory (02, 15.2) leaves the Git history.** `lifecycle delete` removes the notes and keeps a local
   backup until `forget`. Older versions stay in the vault's history.
