# The Brain: project memory for Claude

The goal is fewer tokens per project without losing quality. Claude starts every session with only a
pointer to the project's brief and reads more when past decisions could matter, so it doesn't
re-discover what was decided. The memory is an
Obsidian-style vault of plain markdown, `~/Brain` (set `BRAIN_DIR` to move it). It is a git repo, and the
session hooks keep it in step across machines through your server.

The design is adapted from Karpathy's "LLM wiki"
([gist](https://gist.github.com/karpathy/442a6bf555914893e9891c11519de94f)): instead of re-deriving
everything each session, Claude keeps a small persistent wiki up to date, so the memory compounds. The
original has a layer of raw sources; this one leaves it out, because the conversation itself is the
source. Claude proposes what is settled, writes it after your yes, and you read it (Obsidian is the viewer).

Notes are searched, proposed, saved and checked with the `brain` command: [brain-command.md](brain-command.md). The hooks use it
to find a folder's project and do the Git sync themselves. The `brain` skill holds the steps and the rules for Claude.

## On each machine

On Linux the bootstrap does everything. On the Mac a switch adds and removes the hooks and settings with
`skein.ai.enable`, and the rest is still being moved to Nix (`TODO.md`). It sets up the vault (cloned from the server when the
machine has none, otherwise started and pushed), the `brain` command (built from `brain/` on Linux, Nix on the Mac), the hooks, the skill overrides, `gopls` and
`typescript-language-server` (mise; Nix on the Mac), Anthropic's `gopls-lsp` and `typescript-lsp` plugins, and Obsidian
itself (Nix on the Mac, Arch package, Fedora Flatpak `md.obsidian.Obsidian`). Nothing to set up by hand,
except that the machine reaches the server through the Proton Pass SSH agent (the installer asks for
the tokens that log it in; the hooks use its socket even when the session was started from the desktop
app, and never prompt). Without that access the vault stays local, the session tells you, and a rerun of
`./bootstrap.sh` links it.

Which remote the vault syncs to is decided once, the first time a machine's vault is linked:

1. `BRAIN_REMOTE` in the environment (`none` keeps the vault on that machine only), for unattended runs.
2. The remote saved on the machine, `~/.config/dotfiles/brain-remote`.
3. The owner's default, `BRAIN_DEFAULT_REMOTE` in `lib/claude.sh`, when it answers. It is a private repo,
   so answering proves the access, and the owner is never asked anything.
4. Otherwise the installer says the default isn't reachable and asks for a remote of your own (an empty
   private repo, such as `git@host:you/brain.git`). It must answer, and it is then saved. Enter keeps
   the vault on this machine, and the next `./bootstrap.sh` asks again.

The vault is always built from scratch, never downloaded from a template: its notes are loaded into
Claude's context at every session start, so unreviewed text from a template repo would end up there. A
forker only needs to set their own `BRAIN_DEFAULT_REMOTE`. If you are the owner and the bootstrap asks
anyway, your server wasn't reachable (usually the Proton token was skipped); press Enter and rerun once
the agent is up. A vault that has a first commit keeps its origin and is never asked about again.

## How the sync works

Sync happens in the background while you work, as well as at the session boundaries:

- **After a note is written**: a `PostToolUse` hook (`brain-sync.sh`) notices when a tool call touched
  the vault. After a few seconds of quiet it commits, rebases onto the server's changes and pushes, in
  the background. It prints nothing, so it costs no tokens, and a tool call that does not touch the
  vault costs it a few milliseconds.
- **Each prompt**: a `UserPromptSubmit` hook (`brain-prompt.sh`) checks the server in the background at
  most every 2 minutes (`BRAIN_FETCH_INTERVAL` seconds to change it), syncs when either side has something new, and
  tells Claude with one short line only when `INDEX.md`, `knowledge/`, `profile/` or the current project's notes changed.
- **Force a sync**: the `/sync` skill commits, rebases onto the server and pushes right now, ignoring the
  2-minute throttle. Use it in a session that was open before the hooks were registered (it has no
  prompt hook) or to get the other machine's notes at once. It reports what changed and re-reads the
  notes the session relies on.
- **Session start** (`startup` and `resume`): the hook commits any loose edits, pulls the server's
  changes (a rebase), and pushes anything still waiting. A `/clear` or a compaction doesn't pull.
- **Dotfiles behind**: at `startup` and `resume` the hook (`brain-update.sh`) tells Claude once if the
  dotfiles repo is behind its remote, so the machine gets pulled and re-bootstrapped. It fetches in the
  background at most every 6 hours, so a new commit shows up at the session after the fetch.
- **Session end and compaction**: the hook commits the notes and pushes in the background (a
  `SessionEnd` hook only has 1.5 s, and a push can take longer). Start and end are the safety net.
- **Offline or no SSH**: every step stays quiet and the session uses the local copy. A later sync
  retries and pushes whatever was missed. When the server cannot be reached and changes have waited for more than a
  day, the session start says so, because a key that stopped working looks the same as no network.
- **Two machines or sessions at once**: the server's notes and yours are merged in a temporary checkout inside
  `.git`, and the result is put in the vault in one step. That step refuses to touch a note that was written in the
  meantime; the note is committed and merged first. A machine that goes off halfway leaves the vault as it was. If
  the other machine pushes first, the sync starts over. While you are in the middle of a merge or rebase of your own,
  or not on a branch, the hooks change nothing, and the next prompt says so, once.
- **Same lines changed on two machines**: `decisions.md` merges by union, so lines added on
  both sides are all kept. Any other clash is resolved by keeping the version committed later
  (`updated:` is the fallback, the local one wins a tie) and saving the other as `<name>.conflict-<host>.<ext>`, with a number when an earlier copy is
  still there. Nothing is lost and the vault is never left unmerged; Claude tells you, and folds the conflict file into the page after your yes.
- **Claude Code's auto-memory**: each project's own memory lives in `memory/` inside its project
  folder in the vault, and `~/.claude/projects/<dir>/memory` (where `<dir>` is the path with every
  non-alphanumeric character as `-`) is a symlink to it, made at the first session start in a folder
  that matches a project. A dangling link into the vault (left by another machine under an old
  project name) is repointed; a link anywhere else is left alone. An existing local directory is merged
  in (same-name files that differ keep the vault's and save yours as `<name>.from-<host>.<ext>`), so
  memories from this machine appear in the vault, and so in git.
- One gap: the other machine only sees the notes once the first has pushed. If you switch within seconds
  of the last write, or the push failed, run `git -C ~/Brain push` on the first machine.
- `.obsidian/` is not synced (per-machine settings, and plugin data that can hold credentials). Open
  `~/Brain` in Obsidian on each machine to read; Claude owns the files, so edits you make there may be
  rewritten.
  Don't also run LiveSync on this folder: two syncers fight over the files.

## How a session goes

1. `hdev` opens the project in Herdr and starts a plain Claude in the agent pane
   (`HDEV_COORDINATOR=1` starts it with the coordinator on).
2. A SessionStart hook (`~/.claude/hooks/brain-start.sh`) finds the project (see below) and gives the
   session a pointer of a few lines: the vault path and, for a match, the project's name, status and
   `brief.md` path. No notes are loaded. For an unknown folder it says no project matches; for an
   ambiguous one it names the candidates. Without the `brain` command it says so, and the session goes on.
3. When past decisions could matter to a new task, Claude runs `brain find` and opens only the notes it names.
   Follow-up requests do not need another look. `brain resume` continues earlier work from a handoff.
4. **Claude writes only after your yes.** For a settled decision, a reusable lesson, a handoff, or a brief that a
   finished task changed, it shows the change with `brain propose` and asks. Then `brain save` makes the change, and
   Claude Code asks once more before it runs, because of the `ask` rule in `startup-settings.json`. That question comes
   in every permission mode except `dontAsk`, which refuses the command.
5. `brain-sync.sh` commits and pushes those writes in the background. When the session ends (or is
   compacted) `brain-end.sh` (no model, no network wait) commits the vault and pushes it. It writes no notes.

Two limits. Whether a task needs the notes is Claude's judgement, from its instructions, so it can miss one; no hook
forces the lookup. And the `ask` rules cover only `brain save`, `brain undo` and `brain forget`: that Claude does not
edit files in `~/Brain` directly is an instruction, not a lock. A rule for those edits would also stop Claude Code's own auto-memory at every write.

Reading does not ask: the `allow` rules in the same file let every session read all of `~/Brain`, the notes of other
projects too, and run `brain find` and `brain project`. A vault that `BRAIN_DIR` puts elsewhere needs a `Read` rule of its own.

### How a folder finds its project

`brain project` compares the folder's `origin` remote, normalised to lowercase `host/owner/repo` (scp-like,
`ssh://` and `https://` forms alike, credentials and ports dropped), with the `remotes` of every
`project.yml` in `projects/` and `archive/projects/`. Only a folder with no remote is compared by name:
the lowercased name of its git top level (or of the folder itself) against `aliases`. The project's `id`
never matches by name, and `$HOME` never matches. Exactly one match is a project; none is unknown; more
than one is ambiguous. Nothing is guessed.

## The vault

```
Brain/
  INDEX.md                  catalog: one line per project and page; read first
  profile/                  current status and preferences
  knowledge/<name>.md       lessons that hold across projects
  projects/<id>/            active and dormant projects
  archive/projects/<id>/    archived projects, same shape
    project.yml             id, name, status, remotes, aliases
    brief.md                short: goal, status, next, constraints (frontmatter `updated:`)
    decisions.md            "- date | chose X over Y because Z", one bullet per line, appended
    topics/<name>.md        one durable how or why per page; project-map.md holds the Project Map
    history/                old status pages, not loaded by default
    memory/                 Claude Code's own auto-memory (MEMORY.md index plus notes), symlinked from ~/.claude
```

Machines share one folder per project because the match is by git remote, so the Mac and Linux find
the same one. Notes are plain and complete sentences, written for a reader who hasn't seen the session.
**No secrets go in the vault**: it syncs to a server.

Claude writes the vault from your conversations, with your yes. Read it in Obsidian, but write nothing there.
Pages cost nothing until Claude opens one. "Lint the brain" makes it run `brain check` and look for
contradictions. It lists what it would change and asks.

## What loads every session (the token budget)

| Piece | Cost | Notes |
|---|---|---|
| Brain hook | under 700 bytes | the vault path and, for a matching project, its name, status and brief path; no notes are loaded. Silent without a vault |
| Dotfiles-behind note | nothing unless the repo is behind, then about 40 tokens | `brain-update.sh`: one line at session start |
| Prompt hook | nothing unless notes changed, then under 400 bytes | `brain-prompt.sh`: one line naming the changed notes (`INDEX.md`, `knowledge/`, `profile/`, the current project's) |
| `coordinator` skill | about 2k tokens | was 6.4k: the workflow and prompt templates now load only on "implement" |
| Skill listing | names plus descriptions | `common/.claude/skill-overrides.json` lists overlapping third-party skills by name only; `humanizer` is invoked by hand |
| Built-in tools and connectors | about 18k tokens saved | `common/.claude/startup-settings.json` turns off Artifact (about 13k) and the claude.ai connectors (about 5k), and compacts conversations at 200k tokens. It also holds the permission rules for the Brain. Never deny `ToolSearch`: every deferred tool would then load at once |
| Plugin skills | per plugin | not affected by `skillOverrides`: turn plugins you don't use for coding off in `/plugin`, and the claude.ai ones in its settings |

Measure with `claude -p "ok" --output-format json` (the `usage` block); `/context` reads low. `/skill-doctor` and
`/usage` help find the cause.

## Code intelligence

`gopls` and `typescript-language-server` are installed with mise (Nix on the Mac), and Anthropic's `gopls-lsp` and
`typescript-lsp` plugins are on (`claude plugin install gopls-lsp@claude-plugins-official`). Claude
looks symbols up through the language server and sees type errors after an edit, instead of grepping and
reading files. There is no official Vue plugin yet.

## RTK, shorter command output (opt-in)

[RTK](https://github.com/rtk-ai/rtk) rewrites commands such as `git status` or `go test` so Claude reads a
compact version of their output. Reviewed before use: Apache-2.0 `rtk-oss` build only, pinned to
1.1.0 and checked against the release's checksums, the hook fails open, telemetry is off by default, and
the proxy daemon (which sits between Claude and the API) is not used. Its rewrites make Claude Code ask
for permission unless a rule allows them, so try it on one project first and compare `/usage`. It is
**not** run by the bootstrap. When you want it:

```bash
bash -c 'source lib/claude.sh; install_rtk'
```

To take it out, delete the `PreToolUse` entry ending in `rtk hook claude` from `~/.claude/settings.json`
(a copy of the file from before is `settings.json.pre-rtk`) and `~/.local/bin/rtk`.

## Files

`common/.claude/hooks/brain-{lib,start,end,sync,prompt,memory,update}.sh` the hooks (`tests/brain-hooks.sh` and `tests/brain-sync.sh` test them). On the Mac, Nix also links them into `~/.codex/hooks`, where Codex runs them if its own `hooks.json` names them. `lib/brain.sh` builds the command on Linux. `lib/claude.sh` creates the vault, merges the
hooks, the skill overrides and the startup settings into `~/.claude/settings.json` (leaving Herdr's hook alone; on the Mac, `claude_integration off` takes them out again, tested by `tests/claude-settings.sh`) and holds
`install_rtk`. `common/.agents/skills/coordinator/` the skill: `SKILL.md` (discuss, memory, the gate),
`references/implement.md` (workflow, caps, prompts), `providers.md` (roles, models and tools per provider), `oversight.md`, `nuxt.md`,
`watch-slices.py`.
`common/.agents/skills/brain/SKILL.md` the `brain` skill: looking up, resuming, saving and checking notes.
`common/.agents/skills/sync/SKILL.md` the `/sync` skill (forced sync of the vault in an open session).
`common/.agents/AGENTS.md` holds the standing preferences shared by every agent, and `common/.claude/CLAUDE.md` only imports it (linked to `~/.claude/CLAUDE.md`). Codex does not follow `@` lines, so `~/.codex/AGENTS.md` links to the shared file itself. On Linux, a machine that already has its own `~/.claude/CLAUDE.md` loses it to the link, since the bootstrap links with `ln -sf`, so copy anything you want to keep into this file first.
