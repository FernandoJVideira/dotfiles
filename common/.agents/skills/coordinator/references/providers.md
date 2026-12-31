# Providers: which model, and which tool

The only file of this skill that names models or provider-specific tools. Read it before the plan, and
before starting any agent.

## Roles and levels

| Role | Level |
|---|---|
| Coordinator (also plans and reviews the diff) | the provider's most powerful model, at medium effort |
| Worker (implementation; the read-only review worker is one) | the provider's latest mid-size model |
| Helper (research and mechanical runs) | the provider's latest small model |

Each role has its own provider. All of them can be one provider, or every role another: a Claude
coordinator with Codex workers and a Grok reviewer is a normal setup, and so is any other mix.

## Choosing

Take the first that applies, for each role:

1. What the user named for this task.
2. The user's standing team, a line in the project's instructions or in their own for every project
   (`AGENTS.md`, `CLAUDE.md`): `Coordinator team: worker = OpenAI; helper = Grok; review = Claude`. A role
   it leaves out falls to 3. A provider without a model means the level above from that provider.
3. The levels above, from the session's own provider.

Never use a provider that comes from none of the three, even when it is installed: it would get the
user's code and spend their plan. If a mix would clearly help (a reviewer from another provider than the
worker sees different mistakes), suggest it in one line. The plan names the provider and model of each slice.

- "Latest" is looked up in the models the session offers when the work starts.
- A model that is missing: say so and ask the user. Never swap it silently.
- A provider with fewer levels: use the nearest one and say so.
- These levels are the user's standing request, so set the worker's and helper's model when the start
  tool has a field for it. No way to choose it: say so and ask.

## The session's own model

A skill cannot change the model or effort the session runs on. When they differ from the coordinator
level, say it in one line before planning, with the way to change it: Claude Code `/model opus` and
`/effort medium`; Codex `/model` (model and reasoning effort); T3 Code the model picker.

## Model families

| Level | Claude | OpenAI | xAI | Google |
|---|---|---|---|---|
| Coordinator | Opus | Astra | Grok (its newest) | Gemini Pro |
| Worker | Sonnet | Sol | the same | Gemini Flash |
| Helper | Haiku | Luna | the same, at low effort if it has that setting | Gemini Flash-Lite |

xAI names one model for code and no smaller levels. OpenAI's Terra is described for visual understanding
and computer use: it is none of the three levels.
A newer line-up can change these families, so check the descriptions in the session's model list.

Any other provider: read its own model list or documentation. If the three levels are not clear from
that, ask the user.

## Starting an agent

Use the first route that can start the chosen provider and model:

1. **The session's own start tool**, for its own provider (table below).
2. **An app around the session that starts any provider**, such as T3 Code's `delegate_task`.
3. **The other provider's program, from the shell** ("From the shell" below).

None of them works: say which provider cannot be started and why, and ask. Never swap it silently.

## Tools

| Need | Claude Code | Codex | T3 Code |
|---|---|---|---|
| start a worker or helper | `Agent` | `spawn_agent` | `delegate_task`, also for another provider or an exact model |
| message or correct it | `SendMessage` | `followup_task` or `send_message`; older sets: `send_input` | `t3_thread_send` |
| list the agents, see state | `ListAgents` | `list_agents`, `wait_agent` | results arrive by themselves; `task_status` when needed |
| stop it | `TaskStop` | `interrupt_agent`; older sets: `close_agent` | `task_cancel` |
| plan approval | plan mode | the plan in the conversation, then a clear yes | the session's own way |
| ask the user | `AskUserQuestion` | `request_user_input` when offered, else in the conversation | the session's own way |
| watch files | `Monitor` | no such tool: check `git status` at each signal | the session's own way |

The session's own tool list wins over this table. No matching tool: do that step by hand (ask in the
conversation, check `git status`) or say that it cannot be done.

**A worker's messages.** A worker started with Claude Code's `Agent` reaches the coordinator with
`SendMessage` to `"main"`. One started with Codex's `spawn_agent` may use `send_message`, when its own
tools have it and the prompt gives the coordinator's agent name. Every other worker, and one that is
unsure, stops and returns a blocker as its report, and its CHECK-IN is no. Answer it with the tool in the "message or correct it" row.

**Claude Code**
- Workers: `subagent_type: "worker"`, `model: "sonnet"`. If the tool says `worker` is not an available
  agent type, use `"general-purpose"` with the same model and tell the user once at the end that no
  `worker` agent type is defined on this machine.
- Helpers: `model: "haiku"`, with `subagent_type: "Explore"` for read-only search and
  `"general-purpose"` for running commands.
- The short names `sonnet`, `haiku` and `opus` select a family, not an exact version. When the user
  names a version, use a tool that takes an exact id, such as T3 Code's, or say it cannot be done.
- Parallel: several `Agent` calls in one message. Own worktree: `isolation: "worktree"`.
- Plan mode's tools are deferred: `ToolSearch` with `select:EnterPlanMode,ExitPlanMode`, then
  `EnterPlanMode`. `ExitPlanMode` presents the plan and is the approval question.
- Its `Plan` agent type may only review your draft, on `model: "opus"`.
- Watcher: `Monitor` with `timeout_ms` 1800000, ended with `TaskStop`.

**Codex** (tool names found in the 0.180.0 program; it has two sets, and which one a session gets
depends on its version and settings)
- The model and effort fields of `spawn_agent` are not offered in every session. Custom agents
  (`~/.codex/agents/`) and `agents.default_subagent_model` set them too.

**Any other program** (Grok Build, Antigravity, OpenCode...): use the start, message, list and stop tools its
session offers. If there are none, use the routes above.

**T3 Code**
- `orchestrator_capabilities` lists the providers, exact model ids and their options. Use it for "latest".

## From the shell

| Program | One task | Limited to reading | Limited to editing the project | Continue the same agent |
|---|---|---|---|---|
| Claude Code | `claude -p --model <m> --output-format json` | `--permission-mode plan` | `--permission-mode acceptEdits`, plus `--allowedTools` for the checks | `--resume <session_id>` |
| Codex | `codex exec -m <m> -C <dir> --json -o <file>` | `-s read-only` | `-s workspace-write` | `codex exec resume <thread_id>` |
| Grok Build | `grok -p <prompt> -m <m> --cwd <dir> --output-format json` | `--sandbox read-only` | `--sandbox workspace` | `--resume <id>` |
| Antigravity (Gemini) | `agy -p <prompt> --model <m> --output-format json` | `--mode plan` | `--mode accept-edits` | `--conversation <id>` |

Claude's and Codex's rows were tried. The rest comes from their documentation, so
check the program's `--help` first, and for any program that is not listed.

- **Before the plan:** check that the program is there (`command -v`). It must be signed in already: the user
  does that, never you.
- **Prompt:** from a file on standard input where the program allows it, never pasted into a shell command
  (quotes and `$` would change it). Otherwise close standard input with `</dev/null`, or it may wait for more.
- **Permissions:** nobody can answer a question there, so give the limit in the command. Never use the
  switches that skip every check (`--dangerously-...`, `bypassPermissions`, `--always-approve`) unless the user
  asked for that. A worker that is refused something reports it as a blocker.
- **Your own sandbox** may stop the other program, which needs the network and its login. Ask for approval
  the normal way.
- **Run it in the background** and keep the session id in the ledger: it is the agent's address. Corrections
  continue that session. Give the same limit and model again. To stop it, end its process.
- **Trust the events, not the answer.** Exit code 0 only says that the program ran. A small model can answer
  without running anything, so give helpers exact commands, ask for raw output, and look in the JSON events for
  the command when the answer matters.
- Two agents that change the same repository at once need their own files or worktrees, as always.

## No way to start agents

Say so in one line and offer to do the work directly, without the coordinator.

## A worker of another provider

It gets no more permissions than the session has. It reads the same plan file and gets the same prompt
template, and its work gets the same review. It may have no skills: then its prompt gives the rules
instead of naming a skill it does not have. Codex and Grok Build read `~/.agents/skills`, like this one.
