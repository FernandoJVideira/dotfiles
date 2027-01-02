# Using the Claude Code skills

What each skill is for is in the README. This page is how to drive them, and [lists where each comes from](#where-the-skills-come-from).

A skill runs in two ways. Claude Code picks one on its own when the request matches the
skill's description ("build a settings page" brings in `vanta`), or you call it by name:
`/coordinator add CSV export to the invoices page`. Calling it by name is the reliable way when
it matters. A skill that was added or changed shows up from the next session on.

## coordinator: multi-file work

```
/coordinator add a "last seen" column to the members table, sortable, backed by the API
```

It's an opt-in mode, like caveman. Sessions start plain: type `/coordinator` yourself, alone or
with the first task, or start `hdev` with `HDEV_COORDINATOR=1`. It stays on: you don't type
the command again. The session starts with a pointer to the project's brief in the Brain
([brain.md](brain.md)); it looks notes up when past decisions could matter, and asks before it saves one.

It **discusses by default and builds only when you say to**: "implement", "build it", "go". Until
then it reads code, weighs options and records settled decisions, with no sub-agents and no edits. Once you say
go, it runs its workflow (discover, plan, implement, verify, review), and afterwards it is back to
discussing. Its workflow and prompt templates are only loaded at that point, which is most of the
token saving.

| Say | Effect |
|---|---|
| `/coordinator`, `/coordinator <task>` | Turns it on for the session |
| `/coordinator status` | Says whether it's on, and shows the project layout it found |
| "stop coordinator" | Turns it off; the agent edits code itself again |

"normal mode" and "stop caveman" only affect caveman, so they leave the coordinator on.

It works the same way with each provider. In Codex, call a skill as `$coordinator` or name it in plain
text, instead of `/coordinator`. The coordinator (which also plans and reviews) is meant to run
on the provider's most powerful model at medium effort, workers run on its latest mid-size model and
helpers on its latest small one. A skill can't change your session's model, so it tells you when to.

Any provider can take any role, and one run can mix them: "coordinate this, with Codex workers and a
Claude reviewer". To keep a mix, put a line in the project's `AGENTS.md`, or in your own for every
project:

```
Coordinator team: worker = OpenAI; helper = Grok; review = Claude
```

A role you leave out stays with the provider you are talking to, and no other provider ever gets your
code. The coordinator starts the others through T3 Code when it runs there, and otherwise through their
own programs (`claude`, `codex`, `grok`, `agy`), which must be installed and signed in.

It's also your architecture partner. Describe an idea or a problem ("how should I model
invites?", "I'm thinking of caching this in Pinia") and it discusses first, without starting
anything: it reads the relevant code, gives two or three options with costs and risks, recommends
one, and tells you plainly what holds up in your idea and what doesn't. The decision is yours; it
logs the choice and the reason, and builds what you picked. It explains the why behind each
decision in a few sentences. For more, say "teach me" or "explain as you go": you then get the
rejected alternatives, small examples, and a short "what we did and why" after each step.

Once work starts, it supervises the agents it spawned instead of waiting for their reports. It
keeps a table of who is doing what, and a watcher script (`references/watch-slices.py`) reports
edits outside a worker's files, two workers touching the same file, and workers that went quiet.
Workers message it only when blocked, stuck, or with a suggestion, which it judges on evidence
and answers once: its word is final for the agents, yours is final for it, and anything that
would grow the scope is listed for you as a follow-up. When something is off it guides the
worker, passes news between workers, stops a stuck or out-of-bounds one, or replaces it, and
tells you in one line which. If a worker is refused a permission, you hear about it; the
coordinator doesn't do the action for it.

It's built not to burn tokens: small tasks get one worker and no watcher, reports are capped at
15 lines, and every retry loop has a hard limit, after which it asks you.

Give it the outcome you want, not the steps. It works out the project layout first (monorepo,
client only, API and client in separate repos, or something else, such as shell or Nix), so open the session in the repo, or in the
parent folder when the API and the client are separate checkouts. Before spawning anyone it may
ask a question or two; those are the decisions that change the result, so answer them rather
than "you choose".

What you get at the end: the files changed per stack, the commands it ran with their results,
the assumptions it made, and what's left. It doesn't commit or push unless you ask, so say "and
commit it" in the request if you want that.

It handles Nuxt as well as plain Vue, with nothing to configure: file-based routes,
auto-imports, `useFetch` against `$fetch`, SSR, the Nitro `server/` folder, and `nuxi typecheck`.

For anything visual, put the look in the same request and it hands it to every frontend worker
(see the style brief below):

```
/coordinator build the billing settings page. style: accent=indigo density=compact
```

## vanta: interfaces with the Vanta UI kit

```
/vanta build the onboarding screen for new workspaces
```

It builds with `@fernandojvideira/vanta`, in Vue or Nuxt, and keeps the result minimal: one
accent, hierarchy from type and space, no card soup, no gradients or entrance animations on app
screens, and loading, empty and error states with real copy. It reads the project first, so new
screens match the existing ones.

### Changing the look

Say it in words:

```
/vanta redo the dashboard: warmer, rounder, more breathing room, teal accent
```

or as knobs on one line, which is exact:

```
/vanta build the pricing page. style: accent=teal neutral=stone radius=lg density=airy font=Geist motion=subtle
```

| Knob | Values | Default |
|---|---|---|
| `accent` | `mono`, a color name (`blue`, `indigo`, `violet`, `sky`, `cyan`, `teal`, `emerald`, `green`, `amber`, `orange`, `red`, `rose`), or a hex | `mono` |
| `neutral` | `zinc`, `neutral`, `stone` (warm), `slate` (cool), `gray` | `zinc` |
| `radius` | `none`, `sm`, `md`, `lg`, `xl` | `md` |
| `density` | `compact`, `comfortable`, `airy` | `comfortable` |
| `font` | `system` or a family name (a new dependency) | `system` |
| `type` | `quiet`, `editorial`, `bold` | `quiet` |
| `mode` | `light`, `dark`, `light-only`, `dark-only` | `light` |
| `motion` | `none`, `subtle`, `expressive` (landing pages only) | `subtle` |
| `depth` | `flat`, `soft` (the kit's shadows), `layered` | `flat` |
| `preset` | `quiet`, `tool`, `editorial`, `soft` (sets several knobs at once) | `quiet` |
| `reference` | a product to take the feel from: `reference="Linear"` | none |

It answers with the brief it resolved ("Brief: teal on stone, lg radius, airy, Geist..."), so a
misread shows up before any code. What each value changes, down to the CSS token, is in
`common/.agents/skills/vanta/references/style-brief.md`.

A brief applies to that task only. To make it the project's look, add "make it the default": the
skill writes a `/* style brief: ... */` line at the top of the app's main CSS, and every later
session, and every coordinator worker, starts from it. Change it the same way, or edit that line.

Asking for something the defaults avoid (a dark hero, a gradient, a glass navbar) is fine. Your
words win; the skill then just makes it a good one.

## caveman: shorter replies

| Say | Effect |
|---|---|
| `/caveman`, "caveman mode", "be brief" | Terse replies, every technical fact kept, for the rest of the session |
| `/caveman ultra` | Maximum compression (the `ultracave` skill) |
| `/caveman wenyan` | Classical Chinese, even fewer characters (the `megacave` skill) |
| `/caveman status` | Says which mode is on |
| "stop caveman", "normal mode" | Back to normal |

`/coordinator` turns caveman on for the coordinator too, and its sub-agents always reply in it, so
a whole run stays cheap. "stop caveman" switches it off for the coordinator's replies to you only.
Code, code comments, commit messages and error text are never compressed. The coordinator keeps
plain sentences for what it sends to agents, for questions it asks you, and for explanations when
you ask it to teach you. It tells workers to write code comments only where extremely necessary:
one short line, never restating the code.

## humanizer: prose that doesn't sound generated

```
/humanizer <paste the text>
```

returns a draft, the patterns still left in it, and the final version. Name a file instead and it
edits the file in place, prose only (code, commands, paths and links stay as they are):

```
/humanizer docs/herdr.md
```

Paste a sample of your own writing first and it matches that voice instead of a neutral one.
Its most useful habit here is cutting the same point said twice in different words. Use the
plain `humanizer`, not the `anthropic-skills:humanizer` your account also syncs: that one is the
older upstream version without this fork's changes.

## ponytail: less code, nothing important cut

| Say | Effect |
|---|---|
| `/ponytail`, "be lazy", "simplest solution" | The smallest change that fully solves the task, for the rest of the session |
| `/ponytail lite` | Builds what you asked, and names the smaller option in one line |
| `/ponytail ultra` | Also pushes back on parts of the request the need doesn't justify |
| "stop ponytail", "normal mode" | Back to normal |
| `/ponytail-review` | Reviews the uncommitted change, or the branch, PR or files you name |
| `/ponytail-audit` | Ranks a repo's (or a folder's) problems and says what to fix first |

Both reports number their findings, so you can answer "fix 2 and 5". Neither changes code.

Inside the coordinator you don't call them: it plans with `ponytail`, every worker runs it before
writing code, medium and large tasks end with a `ponytail-review` worker whose findings the
coordinator checks before sending them back, and asking it for an audit runs `ponytail-audit` in a
read-only worker. The findings you pick become the plan when you say to implement.

## grill-me: get your plan interviewed

| Say | Effect |
|---|---|
| `/grill-me` | Claude interviews you about a plan, decision or idea until nothing is left assumed |

It asks in rounds: every question that can be asked now, numbered, each with its recommended answer
worded so "yes" accepts it. Your answers unlock the next round. Facts it can look up (files, tools) it
finds itself; the decisions stay yours. It does nothing until you confirm you're done. `grill-me` is
the entry point (model invocation off, so it only runs when you type it) and calls `grilling`, which
holds the rules. From Matt Pocock's [skills](https://github.com/mattpocock/skills), unchanged.

## When a skill doesn't show up

1. Start a new session. Skills load at session start.
2. `ls -l ~/.claude/skills ~/.agents/skills`: each shared skill should lead into this repo's
   `common/.agents/skills`, as one link per folder (on the Mac, `~/.claude/skills` has real folders
   with a link per file). If one is missing, run `./bootstrap.sh` on Linux, or
   `sudo darwin-rebuild switch --flake .#mac` on the Mac. On SkeinOS a rebuild links them when its
   configuration imports `nix/nixos.nix`, except
   `brain` and `sync`, which need the notes vault. A skill of your own with the same name wins:
   the Linux installer leaves it and says so, and a switch stops and names the file.
3. Check that its `SKILL.md` starts with a `---` block holding `name` and `description`; a skill
   without them isn't listed.

## Where the skills come from

"Unknown" means that the skill's files and Git history do not say. This repository has no license file of its own.
The names are folder names; "same" means the skill was never renamed.

| Skill | Lives in | Origin | License | Old name |
|---|---|---|---|---|
| `brain` | here | written here | unknown | same |
| `sync` | here | written here | unknown | same |
| `coordinator` | here | written here | unknown | same |
| `teacher` | here | written here | unknown | same |
| `caveman` | here | [Julius Brussee](https://github.com/JuliusBrussee/caveman), v4.0.1, one rule changed | Apache-2.0, MIT for parts before 3.0 | same |
| `ultracave` | here | the same release, one rule changed | as `caveman` | same |
| `megacave` | here | the same release, one rule changed | as `caveman` | same |
| `grill-me` | here | [Matt Pocock](https://github.com/mattpocock/skills), unchanged | MIT | same |
| `grilling` | here | the same, unchanged | MIT | same |
| `humanizer` | here | [Siqi Chen](https://github.com/blader/humanizer), modified in a [fork](https://github.com/FernandoJVideira/humanizer) | MIT | same |
| `ponytail` | here | [Dietrich Gebert](https://github.com/DietrichGebert/ponytail), unchanged | MIT | same |
| `ponytail-review` | here | the same, unchanged | MIT | same |
| `ponytail-audit` | here | the same, unchanged | MIT | same |
| `vanta` | here | written for the Vanta kit, partly adapted from Anthropic's `frontend-design` and s1gmamale1's `apple-design-skills` | unknown for the skill; adapted sources Apache-2.0 and MIT | `vue-ui-design` |
| `skein` | Skein, `default/agents/skills` | unknown | unknown for the skill; Skein's license is MIT | `omadora` |
| `diagnose-crash` | Skein, `default/agents/skills` | adapted from Omarchy's `diagnose-crash` skill (David Heinemeier Hansson) | MIT, by Skein's license file, which names him | same |
| `diagnose-crash` | here, `linux/fedora/.claude/skills` | adapted from Omarchy's `diagnose-crash` skill (David Heinemeier Hansson) | unknown for this copy; Omarchy's is MIT, by Skein's license file | same |

Removed, with no new name unless said:

| Skill | What happened | Origin and license |
|---|---|---|
| `diagnose-crash` (Nobara) | removed when Nobara support was dropped | unknown |
| `nobara-desktop` | removed because it described an older desktop; `skein` covers it | unknown |
| `apple-design` | removed; what `vanta` needed is in its `references/gestures.md` | unknown |
| `brand-guide` | removed | unknown |
| `design-taste-frontend` | removed | unknown |

The last three are not in this repository's Git history. Anthropic's own skills come with the account and are not
listed.
