# Providers: which model, and which tool

The only file of this skill that names models or provider-specific tools. Read it before the plan, and
before starting any agent.

## Roles and levels

| Role | Level |
|---|---|
| Coordinator (also plans and reviews the diff) | the provider's most powerful model, at medium effort |
| Worker (implementation; the read-only review worker is one) | the provider's latest mid-size model |
| Helper (research and mechanical runs) | the provider's latest small model |

## Choosing

1. What the user named for this task.
2. Otherwise the levels above, from the session's own provider. Mix providers only when the user asks.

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

| Level | Claude | OpenAI |
|---|---|---|
| Coordinator | Opus | Astra |
| Worker | Sonnet | Sol |
| Helper | Haiku | Luna |

OpenAI's Terra is described for visual understanding and computer use: it is none of the three levels.
A newer line-up can change these families, so check the descriptions in the session's model list.

Any other provider: read its own model list or documentation. If the three levels are not clear from
that, ask the user.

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

**T3 Code**
- `orchestrator_capabilities` lists the providers, exact model ids and their options. Use it for "latest".

## No way to start agents

Say so in one line and offer to do the work directly, without the coordinator.

## A worker of another provider

It gets no more permissions than the session has. It may have no skills: then its prompt gives the rules
instead of naming a skill it does not have.
