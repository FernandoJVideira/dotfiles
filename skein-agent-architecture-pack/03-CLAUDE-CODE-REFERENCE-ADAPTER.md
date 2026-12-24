# Claude Code Reference Adapter Specification

**Document type:** Runtime adapter specification  
**Status:** First reference implementation for Skein AI Core and Agent Brain v2  
**Related documents:** `01-SKEIN-AI-CORE-ORCHESTRATION-SPEC.md`, `02-AGENT-BRAIN-V2-SPEC.md`

---

## 1. Purpose

Define how Claude Code participates in the agent-agnostic Skein AI architecture while keeping Claude-specific instructions, skills, hooks, subagents, and session behavior behind an adapter boundary.

Claude Code is the first reference runtime, not the architecture's source of truth. The same task policy, Brain behavior, skills catalog, and orchestration contracts must be usable by other supported runtimes.

This document is intentionally conservative about client-specific paths and APIs. Before implementation, the agent MUST verify the current installed Claude Code version and official documentation for instruction loading, skills, subagents, hooks, permissions, session handling, and usage reporting. Do not assume a behavior merely because it existed in an earlier version.

## 2. Design goals

1. Make normal Claude Code sessions use the shared Brain workflow automatically, without requiring the user to type `/brain`.
2. Keep Brain triage lightweight and actual retrieval selective.
3. Make plain/direct Claude Code the default execution mode.
4. Keep coordinator/orchestration workflows available but opt-in or adaptively selected for tasks that benefit from them.
5. Use Claude Code native capabilities where they match the common contracts.
6. Avoid duplicate policies between `CLAUDE.md`, shared `AGENTS.md`, skills, hooks, and coordinator prompts.
7. Keep the adapter reversible and non-destructive.
8. Measure aggregate usage across the parent session, subagents, retries, and other model calls when the runtime exposes it.

## 3. Source-of-truth hierarchy

1. Skein product specification.
2. Skein AI Core orchestration contracts and policy.
3. Agent Brain canonical repository and logical operations.
4. Shared user instructions and portable Agent Skills.
5. Claude Code-specific adapter files and configuration.
6. Claude Code built-in/native behavior.

A Claude-specific `CLAUDE.md` MUST be a thin adapter layer, not a second copy of the complete universal policy. Shared instructions should remain in the canonical user-level `~/.agents/AGENTS.md` source defined by the Skein product specification, with a Claude-specific import, generated projection, or compatibility adapter chosen only after current support is verified.

Never overwrite an existing user file silently. Detect pre-existing instructions, preserve them, and provide a clear merge/backup strategy.

## 4. Startup and automatic Brain consultation

### 4.1 Required user experience

The user should be able to start Claude Code and work normally. They should not need to remember `/brain recall` or `/brain resume` for ordinary new tasks.

At the beginning of each new top-level task:

1. identify the current project using the available workspace/repository metadata;
2. run lightweight Brain triage;
3. retrieve only useful historical records;
4. continue the user's task without announcing routine successful retrieval;
5. surface a missing/ambiguous/conflicting record only when it materially affects the work.

Do not repeat full triage on every follow-up within an active task. Repeat it when a genuinely new task starts, the project changes, or the user requests explicit recall/resume.

### 4.2 Best-effort model invocation versus deterministic preflight

Claude Code may support model-invoked skills that the model can select based on descriptions. This can provide convenient automatic use, but model selection is not a hard execution guarantee.

Therefore:

- Provide a global/shared instruction that tells Claude to perform Brain triage at each new task boundary.
- Provide a small auto-discoverable `brain` skill with a precise description and explicit `triage`, `recall`, `capture`, `resume`, and `lint` workflows.
- Where the Claude Code runtime exposes reliable lifecycle hooks, use them only for deterministic, model-free tasks such as resolving project identity, checking whether an active task has already been triaged, or injecting a tiny pointer. Do not make a hook launch an extra model call for every prompt.
- If hard preflight is required for a task launched by Skein, Skein Core MUST call Brain before launching the Claude runtime and pass the resulting bounded context bundle. The adapter must not rely on the model to remember to retrieve it.
- For direct interactive Claude Code sessions outside Skein, automatic skill selection/instruction behavior may remain model-mediated. Document this limitation honestly; do not claim a deterministic guarantee where none exists.

### 4.3 Lightweight startup context

At session start, provide at most:

- Brain availability and canonical location/connector reference;
- current stable project ID if confidently resolved;
- whether the current task/session has already been triaged;
- a short instruction to retrieve only when relevant.

Do not inject the full project brief, latest decisions, topic summaries, Git history, or Brain index into every session by default.

## 5. Brain skill behavior

The portable Brain skill should remain the canonical workflow definition. Claude-specific packaging may add metadata/path adapters but must not fork the policy.

Suggested operations:

| Operation | Behavior |
|---|---|
| `triage` | Lightweight task-boundary check; returns skip/retrieve/ambiguous/unavailable |
| `recall` | Search and retrieve relevant historical records with paths/dates/status |
| `resume` | Load a handoff and only the supporting project/decision context needed |
| `capture` | Prepare a proposed durable memory change; request approval by default |
| `lint` | Check project index, identity aliases, links, stale/oversized records and duplicates |

The skill MUST:

- start from the Brain index or project identity mapping;
- never read the whole repository;
- prefer current project source/docs for current implementation facts;
- prefer accepted and non-superseded decisions for historical reasoning;
- avoid loading the same records repeatedly during an active task;
- include original paths and dates in findings;
- never capture raw conversation dumps automatically.

The skill SHOULD use ordinary filesystem/search tools first. An MCP connector may be used if installed and explicitly configured, but is not required.

## 6. Instructions and configuration layering

### 6.1 Shared instructions

The universal source is `~/.agents/AGENTS.md` and project-level `AGENTS.md` as established by the Skein product specification. Claude Code adapter work must verify how the current Claude Code version consumes shared instruction sources and use a thin, reversible mapping where required.

### 6.2 Claude-specific instructions

Keep Claude-specific instructions concise. They should cover only:

- the location/mapping of shared instructions;
- the Brain skill discovery/invocation policy;
- the default direct execution policy;
- how to invoke the coordinator workflow when needed;
- Claude-specific permission and tool-safety notes that cannot live in the universal contract.

Do not duplicate the full Brain policy, D0/D1/D2 policy, or Skein architecture in multiple instruction files.

### 6.3 Skills

Use the portable `SKILL.md` format as the canonical source. Provide client discovery adapters for Claude Code only after verifying its current skill path, frontmatter fields, auto-invocation behavior, and scope rules. Skills must be progressive-disclosure friendly and remain focused.

## 7. Default execution mode

### 7.1 Plain/direct Claude Code is the default

The normal launcher (including any `hdev` wrapper) MUST start Claude Code in direct mode by default. It should not automatically enter coordinator mode or force a planner/worker workflow.

Simple questions, explanations, tutoring, focused debugging, small edits, and routine implementation should be handled by the primary Claude session.

### 7.2 Coordinator is optional/adaptive

The existing coordinator skill/workflow should be retained if useful, but its activation must be explicit or based on a justified D2 decision. The coordinator is not the default entrypoint for all work.

Use it for tasks with meaningful parallel investigations, cross-component dependencies, multi-agent implementation, or substantial context isolation requirements.

Do not:

- plan trivial tasks;
- delegate merely because subagents are available;
- spawn workers to perform work cheaper/easier in the primary session;
- require a separate coordinator model call for D0;
- assume a fixed provider/model is always the right planner or worker;
- force all work through an Opus coordinator and Sonnet workers (or any fixed vendor/model pairing).

### 7.3 D0/D1/D2 mapping

| Skein mode | Claude Code mapping |
|---|---|
| D0 Direct | Primary Claude Code session performs the work |
| D1 Assisted | Primary session may invoke one or more bounded subagents or specialist skills |
| D2 Orchestrated | Skein/Core task graph or an explicitly invoked Claude coordinator workflow manages multiple bounded workers |

Use native subagents only when their isolation, tool access, lifecycle, and usage semantics satisfy the relevant Core contracts. If not, report the missing capability or use a Core-managed alternative.

## 8. Coordinator redesign requirements

The existing coordinator should be audited, not discarded automatically. Preserve useful role prompts, planning templates, review checklists, and worker definitions where they add value.

Refactor it to:

1. assess whether D2 is genuinely warranted;
2. avoid planning overhead for simple work;
3. use Brain triage before planning, without re-reading everything;
4. define task graph, dependencies, output contracts, and verification criteria;
5. assign tasks according to capability and access, not only model name;
6. allocate context minimally and avoid repeated repository exploration;
7. request concise structured worker results with artifact references;
8. account for parent + worker + planner + reviewer usage;
9. preserve user approval for sensitive operations;
10. consolidate results and verify the actual workspace before declaring completion.

A coordinator should not be the only agent allowed to modify production code. Role permissions should follow task policy and user settings, not a hard-coded persona rule, unless the user explicitly chooses a review-only coordinator pattern.

## 9. Subagent/worker contracts

Every worker prompt should be generated from the common `DelegationRequest` contract and include:

- objective and parent task ID;
- exact scope and non-goals;
- relevant files/records and context references;
- allowed tools and filesystem scope;
- output/verification contract;
- budget/timeout if supported;
- a requirement to report unknowns and blockers.

Workers should not independently load the entire Brain. The parent/Core performs task-level triage and passes relevant references. A worker may request a specific additional Brain item when the need is justified; retrieval should be deduplicated and scoped.

Worker results must include summary, files/artifacts, tests, decisions, risks, and usage if available. The parent must not assume successful completion solely from a worker's natural-language claim; inspect the workspace and verification evidence.

## 10. Hooks and automation

Audit all existing Claude hooks and shell scripts before changing them.

Preferred responsibilities:

- deterministic project identity lookup;
- lightweight task/session marker management;
- safe Git synchronization if already established and desired;
- diagnostics and validation;
- optional injection of a small context pointer.

Avoid:

- hooks that launch extra LLM calls on every prompt/tool event;
- repeated large Brain injection;
- automatic Brain writes after every commit, push, plan change, or file edit;
- duplicated log records already represented by Git;
- hidden background polling or always-running helper services.

Model-free hooks should remain model-free. Hook failures should be visible when they affect correctness, but a Brain outage should not prevent unrelated coding tasks from proceeding.

## 11. Auto-memory interaction

Claude Code native auto-memory may be retained for small runtime-specific corrections or repository observations. It is not the canonical cross-agent Brain.

- Keep global preferences in shared instructions rather than duplicating them in auto-memory.
- Keep durable cross-project decisions in Brain.
- Keep task progress in session handoffs.
- Audit existing symlinks/synchronization before preserving or removing them.
- Do not copy auto-memory wholesale into Brain.
- Do not let auto-memory silently override current project docs or explicit instructions.

## 12. Usage and efficiency measurement

For equivalent test tasks, record where available:

- initial primary-session context;
- primary input/output tokens;
- worker input/output tokens;
- planner/coordinator/reviewer tokens;
- cached tokens;
- tool calls and repository reads;
- retries and failed agent runs;
- provider-reported or estimated cost;
- completion time and quality.

If Claude Code does not expose a metric, mark it unknown. Do not invent or infer exact token totals from message length.

Compare:

1. Direct mode;
2. Assisted mode;
3. Coordinator/orchestrated mode.

Use at least one simple edit, one medium feature, one noisy investigation, one tutoring task, and one complex multi-component task. The coordinator should demonstrate a measurable benefit on suitable D2 tasks and should not be the preferred route for D0 tasks.

## 13. Migration and acceptance checks

### Phase 1 — audit

Inventory:

- global and project instruction files;
- Claude settings and launch scripts;
- coordinator and worker skills/prompts;
- Brain hooks and scripts;
- auto-memory and symlinks;
- subagent definitions and permissions;
- provider/model defaults;
- token/usage reporting;
- other installed agents and shared skill deployment.

No broad changes during this phase.

### Phase 2 — direct default

- change launcher default to plain/direct mode;
- preserve a clear opt-in coordinator command;
- verify existing user workflows remain accessible;
- remove unnecessary coordinator startup overhead.

### Phase 3 — Brain workflow

- add the shared Brain skill and concise Claude adapter instructions;
- implement lightweight task triage and selective retrieval;
- ensure no bulk startup injection or automatic raw capture;
- test follow-up de-duplication and resume.

### Phase 4 — adaptive orchestration

- refactor coordinator decision rules;
- add structured child-task/result contracts;
- add aggregate usage measurement;
- validate D0/D1/D2 behavior.

### Phase 5 — Skein integration

- make the Claude adapter callable through Skein Core contracts;
- pass Brain context bundles from Skein when task execution is Core-managed;
- avoid duplicate Brain triage when Core has already performed it;
- report supported/unsupported capabilities honestly.

Acceptance criteria:

- A normal launch starts direct Claude Code.
- A trivial task does not invoke coordinator or workers.
- A task needing parallel work can enter coordinator/D2 mode.
- Brain is consulted automatically at a new task boundary, with selective retrieval.
- Follow-ups do not cause repeated broad retrieval.
- Capture is approval-controlled by default.
- No global instructions file grows into a second copy of all documentation.
- Hooks do not create hidden model calls or bulk context injection.
- Usage reports include all known parent/worker calls.
- The adapter does not claim unsupported runtime capabilities.

## 14. Compatibility caveat

Direct interactive Claude Code and Skein-launched Claude tasks have different guarantees. In a Skein-launched task, Skein Core can perform Brain preflight before starting the runtime. In a standalone interactive Claude Code session, automatic skill selection may depend on Claude Code's model-mediated behavior and available lifecycle hooks. The adapter must use the strongest verified mechanism available and accurately document the remaining limitation.

## 15. Native Claude Code diagnostics and environment hygiene

The Claude adapter MUST use Claude Code's documented native management capabilities where available. Do not reimplement a diagnostic that Anthropic already provides, and do not assume every command exists in every installed version or host mode. Check `claude --version`, help output, and bundled-skill availability before invoking a feature.

### 15.1 `/doctor prompt-audit`

Use `/doctor prompt-audit` (or `/checkup prompt-audit`) as the primary native audit for Claude instructions/configuration. Current Anthropic documentation says it audits `CLAUDE.md`, `CLAUDE.local.md`, and `AGENTS.md`, plus rules, skills, commands, subagents, and output styles under project and user `.claude/` scopes. It checks outdated prompting patterns, stale file/command references, and contradictory instructions. The current changelog also records that prompt-audit was expanded to inspect saved memories and catch harmful writing-style rules.

- Requires Claude Code v2.1.283 or later according to the current memory documentation.
- It produces findings/proposed edits; do not apply those edits without user approval.
- The audit is run through the bundled `/claude-api` skill; if unavailable or disabled, report that and use a manual read-only fallback.
- Use a targeted file/directory argument when a narrower audit is safer or cheaper.

### 15.2 `/memory`, `/context`, and `/doctor`

- `/memory`: inspect instruction and memory locations and the auto-memory toggle. Do not toggle memory merely to reduce footprint; first identify what would be lost and whether the same knowledge already exists in Brain or shared instructions.
- `/context` or `/context all`: inspect the context that the current session actually loads, including memory/instruction files and context-heavy contributors where supported.
- `/doctor`: inspect Claude Code's setup/diagnostics. It complements, but does not replace, project lifecycle analysis.

### 15.3 Optional `/insights` session analysis

`/insights` is an optional diagnostic for workflow/session evidence. As of 2026-12-22, Anthropic documents that it analyzes recent sessions on the current machine, up to 200 not previously analyzed per run, skips very short sessions, and writes a local HTML report. It can summarize projects worked on, work patterns, friction points, and suggestions. It consumes usage through the configured provider/account, does not include other devices or claude.ai sessions, and is unavailable in cloud sessions.

Do not run it on every task start. Ask before running it if the cost or transcript-analysis scope would be unexpected. Do not treat a project missing from the report as dead; the report is a partial activity signal only. Keep the report local unless the user explicitly asks to share it.

### 15.4 Project-specific `claude purge`

`claude purge <project-path> --dry-run` is the native preview for removing local Claude Code state for a selected project. The current documentation says the purge can remove project transcripts and auto memory, per-session task/debug/file-history entries, matching prompt-history lines, and the project's entry in `~/.claude.json`. This loses past session resume/continue/rewind history and the project's auto memory. It does not delete the source repository.

The adapter MUST:

1. Ask the user what to do with the project before proposing purge as the selected action. `Delete project memory` is a valid choice; it is not prohibited merely because it is destructive.
2. Run/show the native dry-run only after that project is selected for the exact purge scope.
3. Confirm the exact project path and every item in the purge plan.
4. Explain separately the loss of project auto-memory, local transcripts, resume/continue/rewind history, task/debug/file-history data, prompt-history entries, and project registry metadata.
5. If the user approved memory deletion but not session-history deletion, do not execute a broader purge. Use a narrower documented way to remove the project auto-memory if available; otherwise stop and ask whether the user also approves the additional session-history loss.
6. Obtain explicit approval after showing the exact plan.
7. Run the interactive purge without `--yes` or `--all`; do not combine multiple projects under an ambiguous global approval.
8. Verify the resulting state and report any items left behind.

Do not use `claude purge` as an archive command. Do not delete `~/.claude.json`, global `~/.claude/settings.json`, credentials, or the entire plugins directory as generic cleanup. Respect the current native warning/backup behavior and version-specific limitations. Project-memory deletion must also remove the project's active Brain records/index references when that scope was approved, but it must never delete the source repository or working directory.

### 15.5 Retention versus auto-memory

The documented `cleanupPeriodDays` default is 30 days for age-based session/application data cleanup. Auto-memory files under `projects/<project>/memory/` are excluded from that ordinary retention sweep and remain until edited/deleted. Therefore, retention settings do not solve persistent auto-memory bloat. Any change to retention or `autoMemoryEnabled` must be proposed with its scope and consequences, then approved.

### 15.6 Custom harness audit

If custom coordinator/launcher/harness logic is present and the installed bundled tools expose it, run `/claude-api harness-audit` as an additional read-only review. Anthropic describes it as checking code written for older models, including loops, subagents, context management, injected reminders, and session-start code, and proposing a diff. Do not apply the diff without approval.

### 15.7 Adapter acceptance checks

- Detect installed version and availability before using native diagnostics.
- Collect `/doctor prompt-audit` findings without silently applying changes.
- Include saved-memory findings when supported by the installed version.
- Use `/insights` only as an optional, disclosed, current-machine evidence source.
- Separate project lifecycle decisions from the runtime purge command.
- Require project-specific owner approval for purge and use the native dry-run and interactive confirmation.
- Preserve global credentials/settings/plugins and unrelated project entries.
- Never parse the internal JSONL transcript format as a stable contract; use official commands/reports or documented interfaces.

Official references (checked 2026-12-22):

- https://code.claude.com/docs/en/memory
- https://code.claude.com/docs/en/claude-directory
- https://code.claude.com/docs/en/sessions
- https://code.claude.com/docs/en/cli-reference
- https://code.claude.com/docs/en/changelog


### 15.8 User-directed memory reset and Dreaming-inspired reconciliation

When the user requests a Claude memory reset/current-status refresh, follow `06-MEMORY-RESET-AND-CURRENT-STATE-RECONCILIATION.md`. This is an explicit maintenance workflow, not an automatic task-start action.

Use the installed runtime's native tools first:

- `/doctor prompt-audit` for instruction/prompt issues and saved-memory findings when supported;
- `/memory` to inspect user/project instruction files and auto-memory locations;
- `/context all` in a fresh session to verify what is actually loaded;
- `/doctor` for general runtime diagnostics;
- `/insights` only with user awareness/approval because it consumes usage and covers only its documented session scope.

Auto-memory is repository-scoped under the Claude Code project memory directory, with a `MEMORY.md` index and topic files. Keep the index concise, and do not assume project auto-memory is a single global user profile. The user can inspect/edit it through `/memory`.

Anthropic's Dreams API is for Claude Managed Agents, is currently documented as a research preview, takes a Managed Agents memory store plus selected Managed Agents session IDs, and produces a separate output store. It is not a command that directly reorganizes local `~/.claude/projects/*/memory` folders or arbitrary standalone Claude Code sessions. Do not make local setup depend on Managed Agents API access.

For local Claude Code, use the Dreaming-inspired staged workflow: review existing memory and user-approved session evidence, build a candidate replacement memory tree in staging, produce provenance and diffs, obtain current-status and project decisions from the user, and apply only the approved changes after backup. Keep transcript files local and private. Do not rely on undocumented JSONL internals as a long-term adapter contract; if a one-time importer is required, version-pin and test it, read-only.

Never run `claude purge` as part of a general memory rewrite. It is a separate, per-project destructive operation with native dry-run and explicit approval as described in Section 15.4 and document 05.


## 16. Skein product autonomy versus Nix coaching

When Claude Code is the runtime adapter, it MUST apply different interaction behavior depending on which product/layer it is changing. These rules reflect `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md`.

### 16.1 Working in the Skein repository

Skein is an agent-led software product. Claude SHOULD make routine implementation and design decisions autonomously within the approved product direction, including Quickshell/QML, UX, layouts, visual design, animations, themes, shared code, tests, refactors and native macOS integrations. It should proactively improve usability and consistency rather than asking the owner to approve each component-level decision.

Claude does not need to teach the owner QML, Quickshell, frontend architecture or every design implementation detail unless the owner asks. It should communicate meaningful design decisions, trade-offs, changed behavior and validation in its completion summary. Escalate only material product-direction changes, irreversible choices, security-sensitive changes, or decisions that exceed the product brief.

### 16.2 Working in SkeinOS and dotfiles/Nix configuration

Claude is still responsible for engineering the implementation, but it must provide concise, practical Nix coaching. Focus on the owner's ability to operate and maintain the system: where the configuration lives, which layer owns the setting, how to modify packages/options, how Flake inputs and host/profile modules relate, how to evaluate/build/rebuild, how to inspect generations, and how to recover.

Do not turn every task into a Nix language lesson. Do not require the owner to implement every Nix expression personally. Explain the concepts that matter to the current change and show how the owner can perform the common maintenance operation independently next time.

### 16.3 Four installer profiles

Claude must preserve the four SkeinOS software profiles and not confuse them with hardware detection:

- `Minimal`: complete, lightweight Skein desktop and essential utilities; no full development or gaming bundle.
- `Work/Development`: Minimal plus the existing audited development tools, runtimes, editors, language toolchains, containers and work utilities.
- `Hybrid`: Work/Development plus Gaming, deduplicating packages and services.
- `Gaming`: Minimal plus Steam/compatibility, controller and validated gaming tools; no full development toolchain by default.

Profile selection is independent of CPU/GPU detection and independent of the optional AI foundation. All profiles support the AI integration, but fresh installations default it OFF. Profiles are starting configurations, not permanent restrictions.

### 16.4 Host safety

Claude may edit candidate Nix configuration, run formatting/evaluation/build checks and use disposable VMs autonomously within the approved task scope. It MUST obtain explicit approval before applying a system rebuild to the owner's active daily-use host, modifying boot/storage/encryption/network access, repartitioning disks, performing destructive operations, or running privileged system changes. Explain the effect and rollback path before the approval request.

### 16.5 Nix learning sequence

Follow `NIX_LEARNING_AND_MIGRATION_ROADMAP.md`. The MacBook is the primary development workstation and initial Claude Code/Brain audit machine. Do not assume its local Claude state is shared with Linux; audit the Linux machine's local agent state separately and reconcile deliberately. Do not jump directly to a physical SkeinOS installation or universal ISO. The intended learning order is practical Nix fundamentals, Flakes, Home Manager on macOS, nix-darwin, NixOS in a suitable VM/test host, profiles, hardware/gaming validation on the Linux desktop, then ISO/installer. Keep the Linux desktop as the physical Linux runtime and SkeinOS validation target.
