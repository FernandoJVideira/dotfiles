# Environment Hygiene & Project Lifecycle Audit Specification

**Document type:** Cross-cutting maintenance and lifecycle specification  
**Status:** Proposed target behavior; read-only audit first  
**Owners:** Skein AI Core (audit workflow and policy), Agent Brain (knowledge/project records), runtime adapters (native diagnostics/actions)  
**Primary reference implementation:** Claude Code  
**Research checked:** 2026-12-22 against Anthropic's current Claude Code documentation and changelog  
**Related documents:** `00-CLAUDE-IMPLEMENTATION-KICKOFF.md`, `01-SKEIN-AI-CORE-ORCHESTRATION-SPEC.md`, `02-AGENT-BRAIN-V2-SPEC.md`, `03-CLAUDE-CODE-REFERENCE-ADAPTER.md`

---

## 1. Purpose

Provide a controlled way to audit the user's agent environment and identify stale, duplicated, oversized, unused, conflicting, or orphaned configuration and memory. The audit must also identify projects that may be dormant, abandoned, duplicated, renamed, or no longer present on disk.

The goal is to reduce configuration and context bloat, avoid loading unnecessary instructions or memories, simplify agent setup, and make project lifecycle decisions explicit.

**The audit is advisory until the user approves an action.** It may discover and recommend that something be disabled, archived, consolidated, or purged, but it MUST NOT decide that a project is dead and remove or disable it on its own.

## 2. Core safety rule: audit first, ask per project, then act

The maintenance workflow MUST follow this sequence:

1. **Discover:** collect inventory and read-only evidence.
2. **Analyze:** detect duplication, staleness, bloat, broken references, inactive projects, and configuration conflicts.
3. **Recommend:** produce a report with evidence, confidence, risks, estimated impact, and reversible options.
4. **Ask:** present every affected project and ask the user what should happen to it. Do not treat silence, inactivity, or a broad request to "clean up" as approval to remove a project.
5. **Prepare:** create backups/snapshots and exact diffs for approved actions.
6. **Apply:** perform only the approved actions, at the approved scope.
7. **Verify:** check that intended integrations are disabled or cleaned up and that unrelated projects/configuration still work.
8. **Report:** list changes, preserved data, remaining recommendations, and rollback steps.

The first audit during implementation is strictly read-only. It must not modify Brain records, configuration files, project status, plugins, skills, memories, or session data.

## 3. Responsibility boundaries

### 3.1 Skein AI Core owns

- the cross-agent audit workflow and result model;
- inventory aggregation across supported runtime adapters and Brain;
- evidence/confidence evaluation and recommendation generation;
- per-project and per-configuration-item approval plans;
- staged apply, backup, verification, and rollback orchestration;
- a small, on-demand CLI/API entry point and any Skein UI presentation.

### 3.2 Agent Brain owns

- the canonical project registry and stable project identity;
- lifecycle metadata for Brain projects (`active`, `dormant`, `archived`, `merged`, `unknown` or equivalent);
- project briefs, decisions, topic records, handoffs, and archive references;
- Brain-specific integrity checks: duplicate records, stale facts, broken links, oversized briefs/indexes, orphan records, and cross-project references;
- non-destructive Brain archival and migration proposals.

Brain MUST NOT delete or disable an external agent's configuration or runtime state directly.

### 3.3 Runtime adapters own

- discovering runtime-specific configuration and state through documented interfaces;
- invoking native diagnostics where appropriate;
- mapping common recommendations to supported native actions;
- reporting unsupported actions and runtime/version limitations;
- preserving native permission prompts and user confirmation requirements.

### 3.4 User owns

- whether a project is active, dormant, archived, merged, or retired;
- whether project-specific memory or session history may be purged;
- whether a skill, agent, plugin, hook, MCP server, provider setting, or permission should be disabled or removed;
- any action that deletes source repositories, working files, credentials, or user-authored knowledge.

## 4. Scope of the audit

The audit SHOULD inventory the following areas when they exist and can be accessed safely.

### 4.1 Knowledge and memory

- Agent Brain index, project records, project briefs, decisions, topics, handoffs, logs, and archive.
- Runtime-native auto-memory directories and indexes.
- Global and project instruction files (`AGENTS.md`, `CLAUDE.md`, local variants, rules, imported instruction files).
- Subagent/agent persistent memory.
- Duplicated preferences or instructions copied across global memory, project files, and Brain.
- Old facts, stale file paths, obsolete commands, conflicting rules, and information now derivable from current source code.
- Oversized always-loaded indexes or memory files, including content that is loaded without a task-specific reason.

Do not assume that a memory is safe to remove merely because it is old. Historical preferences or decisions may remain useful. Age is one signal, not a deletion criterion.

### 4.2 Agent configuration and integrations

- Global and project settings, settings overrides, managed settings visibility, and configuration precedence.
- Hooks and lifecycle scripts, including missing targets, duplicate execution, unnecessary per-prompt work, and hidden model calls.
- Skills, commands, subagents, workflows, output styles, and plugins.
- MCP servers/connectors and their scopes, duplicate definitions, missing commands, stale endpoints, and authentication state (never print tokens).
- Agent harness installation sources, launchers, model/provider defaults, environment variables, and feature toggles.
- Project registrations, trust entries, project-specific configuration, and per-project auto-memory settings.
- Redundant or contradictory settings across global, project, local, and organization-managed scopes.

Managed/organization-enforced settings MUST be identified as managed and treated as read-only unless the user has authority and the correct management channel. Do not attempt to override organization policy.

### 4.3 Projects and workspaces

Discover projects from the union of:

- Agent Brain's project registry and aliases;
- supported runtime project/session registries;
- configured workspace roots explicitly provided by the user;
- local repositories already known to the user's existing tooling;
- project references found in global and project configuration.

Do not recursively scan the entire home directory or mounted disks by default. Workspace roots and scan boundaries must be explicit or inherited from a documented existing configuration.

For each candidate project, collect available evidence:

- stable project identity and aliases;
- local path exists/missing/moved/ambiguous;
- repository remotes and current branch, without exposing credentials embedded in remote URLs;
- recent local Git activity (latest commit and working-tree activity where available);
- latest known agent session date and approximate session count, using documented runtime interfaces where possible;
- Brain project status and last-updated metadata;
- project-specific memories, instructions, settings, skills, hooks, MCP configuration, and runtime registrations;
- references from other projects or shared configuration;
- whether the project appears to have been renamed, transferred, merged, or duplicated.

A project with no recent agent sessions is not necessarily dead. A local repository with an old last commit is not necessarily abandoned. If evidence is insufficient, classify the project as `unknown` or `needs-owner-decision`.

### 4.4 Session history and usage evidence

Use runtime-supported session analytics and metadata where possible. Do not make a custom parser for undocumented transcript internals the primary source of truth.

For Claude Code, consider `/insights` as an optional evidence source. As documented on 2026-12-22, it analyzes recent sessions on the current machine, up to 200 previously unanalyzed sessions per run, skips very short sessions, and writes a local HTML report covering projects worked on, usage patterns, friction points, and suggestions. It consumes usage through the configured provider/account, does not include sessions from other devices or claude.ai, and is unavailable in cloud sessions. Therefore:

- `/insights` is an optional, user-visible diagnostic, not a required automatic step;
- tell the user that it consumes usage before running it where confirmation is appropriate;
- do not claim it represents all devices or cloud sessions;
- treat its output as advisory, not as proof that a project is dead;
- keep reports local and do not commit them to Brain/Git by default.

## 5. Classification model

### 5.1 Project status

A project may receive one of these audit classifications:

| Status | Meaning |
|---|---|
| `active` | Recent activity or explicit owner confirmation indicates ongoing work. |
| `dormant-candidate` | Little or no recent evidence of work, but project existence/value is still plausible. |
| `missing-path` | Registered local path is not present; repository may have moved or been removed. |
| `duplicate-identity` | Multiple records or runtime entries may refer to the same project. |
| `merged-or-renamed-candidate` | Evidence suggests another project superseded or absorbed it. |
| `orphaned-config` | Runtime configuration references a project with no matching known project record/path. |
| `unknown` | Evidence is incomplete, conflicting, or unavailable. |

These are audit findings, not final lifecycle decisions. Only the owner can set the canonical project lifecycle status.

### 5.2 Configuration and memory findings

Each item SHOULD be classified as one or more of:

- `duplicate`;
- `conflicting`;
- `stale-reference`;
- `unused-candidate`;
- `oversized`;
- `always-loaded-but-rarely-relevant`;
- `unowned-or-unknown-source`;
- `orphaned`;
- `security-risk`;
- `healthy`;
- `unknown`.

Each finding must include:

- item identifier and exact path/scope;
- owning system/runtime;
- evidence and collection method;
- last-used/last-modified dates where available;
- confidence (`high`, `medium`, `low`, `unknown`);
- why it may be bloat or stale;
- dependencies/references discovered;
- recommendation and impact;
- reversibility and rollback method.

Do not claim an item is unused if the runtime exposes no reliable usage data. Use `no usage evidence found` or `unknown` instead.

## 6. Recommendations and allowed actions

Every recommendation must separate a reversible action from a destructive one.

### 6.1 Project-level choices

For each project, present clear choices such as:

1. **Keep active** — no lifecycle change; address only separately approved configuration findings.
2. **Mark dormant** — retain repository and all data, but mark it dormant in Brain and exclude it from automatic project suggestions/retrieval unless explicitly requested.
3. **Disable agent integration** — preserve the project and its memories, but disable selected project-specific hooks, auto-memory, skills, agents, MCP servers, or startup loading after a dependency review.
4. **Archive Brain records** — preserve the full project history in Brain's archive and keep a recoverable identity/redirect. Do not delete the source repository.
5. **Delete project memory** — permanently remove the selected project's canonical Brain records and its selected project-scoped runtime auto-memory from active and archived memory stores, indexes, aliases, and retrieval paths. This is a supported owner choice and requires an exact project-specific preview and approval. It does not delete the source repository, working directory, project instructions, global settings, credentials, or agent binaries.
6. **Purge runtime session history** — separately remove selected agent-specific transcripts, resume/rewind state, task/debug/file-history data, or prompt-history entries only after a native dry-run/preview and explicit approval for those additional data classes. If the native command bundles session history with auto-memory deletion, show that combined scope and obtain approval for both.
7. **Mark merged/renamed** — link the old project identity to the successor; preserve historic decisions and redirects.
8. **Leave unchanged / decide later** — valid response when the owner is unsure.

Do not assume these choices are mutually exclusive. The owner may keep the project but disable one integration, or mark it dormant while retaining memories.

### 6.2 Configuration-level choices

For each finding, recommend one of:

- keep;
- disable temporarily (reversible, data preserved);
- scope more narrowly;
- merge/consolidate duplicated instructions;
- move to on-demand skill/rule where supported;
- archive with a restore path;
- remove after backup and explicit approval;
- defer because usage/dependencies are unknown.

Prefer `disable` over `delete` only when both equally satisfy the owner's stated goal. If the owner wants a project forgotten or removed from Claude's working memory, present `delete-project-memory` as the matching option rather than steering the owner toward archive/disable.

### 6.3 Actions that are never authorized by an ordinary project-memory deletion

The following remain outside the scope of `delete-project-memory` and require separate explicit approval (or are prohibited as part of this workflow):

- Delete, move, rename, or rewrite a source repository, remote repository, or working directory.
- Delete project source files, generated assets, issue records, or external project data.
- Delete project-specific `AGENTS.md`, `CLAUDE.md`, rules, skills, hooks, MCP configuration, or other instructions/configuration unless separately listed and approved.
- Purge session transcripts, resume/rewind state, task/debug/file-history data, or prompt-history entries unless separately listed and approved.
- Disable or remove unrelated project registrations, hooks, MCP servers, skills, agents, plugins, or provider configuration.
- Change global auto-memory settings, retention settings, permission rules, managed settings, credentials, or global configuration as a side effect.
- Remove authentication, credential files, model files, agent binaries, or local runtime data unrelated to the selected project.
- Execute broad `--all`, `--yes`, recursive delete, or equivalent cleanup operations.
- Interpret the absence of activity as user consent.

The audit workflow MUST NOT perform any of these actions automatically. It MAY delete the precisely scoped Brain/runtime memory for a project after the owner has selected `delete-project-memory` and approved the exact deletion plan.

## 7. Approval protocol

The report must include a project decision table. Each project must have its own clearly named decision and proposed scope.

Example:

| Project | Evidence | Recommendation | Owner decision |
|---|---|---|---|
| `project-a` | No sessions in 180 days; repository path exists; Brain has accepted decisions | Dormant candidate; retain records | Ask owner |
| `project-b` | Path missing; remote alias points to renamed repository | Resolve identity / mark renamed | Ask owner |
| `project-c` | Active sessions; duplicate startup hook adds context | Keep active; review hook consolidation | Ask owner |

The agent MUST ask what the user wants to do with each project. It may group identical low-risk configuration recommendations, but must show every affected path and project and obtain explicit approval for that exact set.

A general statement such as "clean everything up" is not sufficient approval for project purge, archive, removal, or deletion. A user may approve one project and defer another. A `delete-project-memory` decision must identify the project and explicitly list the Brain and runtime memory stores to delete. It does not imply consent to delete session transcripts or source files.

Before applying approved work, show:

- exact files/entries that will change;
- whether the action is reversible;
- data that will be preserved and data that will be lost;
- required native commands;
- expected effects on sessions, memories, integrations, and future startup context;
- backup location and rollback steps;
- whether the operation removes only active/retrievable memory or also destroys the private rollback backup after verification;
- any cross-project references that must be removed, generalized, or retained with the owner's explicit choice.

## 8. Backups, apply, verification, and rollback

Before any approved write or deletion:

1. Check the Git working tree for affected repositories; do not overwrite unrelated changes.
2. Create a timestamped, private transaction backup or a dedicated Git branch/commit strategy appropriate to the repository. For a delete decision, the backup must be outside active Brain indexes, runtime memory discovery paths, and normal retrieval.
3. Never include secret values in audit reports or backups intended for Git.
4. Produce a unified diff or structured deletion manifest listing every exact file, registry entry, alias, index reference, and runtime store affected.
5. Apply only the approved items. Never widen a deletion because a tool reports additional adjacent data; stop and ask.
6. Validate syntax and use native runtime inspection commands after changes.
7. Verify unrelated projects, global instructions, credentials, plugins, and source repositories remain intact.
8. Provide rollback commands and exact backup locations. Ask whether the owner wants the isolated transaction backup retained for recovery or permanently removed after verification.

For declaratively managed configuration (Nix/Home Manager or other configuration management), modify the source configuration and present the diff. Do not make untracked imperative changes that will be overwritten by the next rebuild. The actual rebuild/apply step remains subject to the product specification's explicit approval rules.

## 9. Claude Code reference implementation: use Anthropic's native diagnostics

The adapter MUST use current Claude Code-native capabilities where available rather than reimplementing their behavior with an unverified transcript parser.

### 9.1 `/doctor prompt-audit`

As of 2026-12-22, Claude Code documents `/doctor prompt-audit` (also `/checkup prompt-audit`) for auditing instruction/configuration content. It checks `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, and the rules, skills, commands, subagents, and output styles under project and user `.claude` scopes by default. It looks for outdated prompting patterns, stale paths/commands, contradictory instruction files, and related configuration issues. The latest changelog also records that it was improved to check saved memories and identify harmful writing-style rules.

Requirements:

- Check the installed version (`claude --version`) and feature availability before invoking it; the documented minimum is Claude Code v2.1.283.
- Run it in read-only audit mode; collect its report and proposed diffs.
- Do not apply proposed edits without user approval.
- If the bundled `/claude-api` skill is disabled or unavailable, report the limitation and continue with a manual read-only audit.
- Use targeted paths when an isolated scope is preferable.

### 9.2 `/memory`, `/context`, `/doctor`

Use these for complementary evidence:

- `/memory` lists instruction/memory locations across user and project scopes, exposes auto-memory files and controls the auto-memory toggle.
- `/context` (and `/context all` where supported) shows what the current session has loaded and helps identify context-heavy instructions/memory.
- `/doctor` checks Claude Code setup and reports configuration problems; it is not a substitute for the project-by-project lifecycle audit.

Do not turn auto-memory off just because it is enabled. Evaluate whether it duplicates Brain or instructions, whether it is genuinely useful, and what would be lost before recommending a toggle change.

### 9.3 `/insights`

Treat `/insights` as optional session-usage analysis, not a configuration repair tool. It can help identify which projects appear in recent local sessions and recurring workflow friction. It costs provider usage and covers only sessions available on the current machine. Ask before running it when the usage cost or local transcript analysis would be unexpected.

### 9.4 `claude purge`

Use `claude purge <project-path> --dry-run` only after the owner has selected a project for runtime-state purge and after checking the native command/version.

The current documented command removes project-scoped local Claude Code state, including project transcripts and auto memory under `projects/`, per-session task/debug/file-history data, matching prompt-history lines, and the project's entry in `~/.claude.json`. This loses past session resume/continue/rewind history and that project's auto memory. It does **not** delete the source repository or its files.

Requirements:

- Always inspect and show the dry-run plan.
- Confirm that the target path and all listed state belong to the approved project.
- Explain separately whether the plan removes auto-memory, transcripts, resume/rewind history, task/debug/file-history data, prompt-history entries, or project registry metadata.
- If the owner approved deletion of project memory only, do not run a broader purge that also removes session history unless the owner separately approves that additional loss. Use a narrower documented operation where available; otherwise stop and present the limitation.
- Ask the user for explicit approval after presenting the exact plan and data-loss warning.
- Then use the interactive command without `--yes` or `--all`.
- Never batch-purge multiple projects under one broad confirmation unless the user explicitly approves the exact list and each project's deletion scope is shown.
- Re-check the installed version's behavior; Anthropic has shipped fixes to `claude purge` around shared project/worktree memory and similar project names.
- Do not confuse `claude purge` with archiving a Brain project or deleting a source repository.

### 9.5 Retention settings

Claude Code's `cleanupPeriodDays` governs age-based cleanup of session/application data (30 days by default in the current documentation). Auto-memory files under each project's `memory/` directory are excluded from that age-based sweep and remain until edited/deleted; `/memory` provides a way to inspect them. Do not assume changing transcript retention will shrink persistent memory. Any retention change requires user approval and a clear statement of what data it affects.

### 9.6 Harness code audit

If the user's setup contains custom agent harness/coordinator code, check whether the installed Claude Code version exposes `/claude-api harness-audit`. Anthropic's changelog describes it as finding harness code written for older models, including loop limits, subagent behavior, context management, injected reminders, and session-start code, and proposing fixes as a diff. Use it as an additional read-only diagnostic when available; do not apply the diff without approval.


### 9.7 Anthropic Dreams and local Dreaming-inspired reconciliation

Anthropic's November 2026 agent-memory research describes a hierarchy of session transcripts, memory notes, higher-level representations (such as linked wiki pages), and a small injected context layer. Its “dreaming” process reviews transcripts and existing memory to correct errors, merge duplicates, replace stale/contradicted entries, build useful representations, and decide what should be promoted into the next-session context. The research emphasizes that the always-loaded layer must remain small.

Anthropic's **Dreams API** is currently documented as a **Claude Managed Agents research preview**. It accepts an existing Managed Agents memory store and 1–100 Managed Agents session IDs, and creates a separate reorganized output memory store while leaving the input unchanged. The feature is not a built-in local Claude Code command and must not be represented as directly operating on local `~/.claude` auto-memory or standalone Claude Code transcripts.

The Anthropic Cookbook also documents a configurable dreaming dynamic workflow for Managed Agents. Treat it as a design reference, not a local Claude Code feature.

For local Claude Code, use the staged, local-first workflow in `06-MEMORY-RESET-AND-CURRENT-STATE-RECONCILIATION.md`. It may borrow the analyzer/consolidator pattern, but must keep transcripts private, produce a separate candidate memory output, preserve the original input, and obtain user review before applying any changes. Do not require Managed Agents API access.

### 9.8 Current-state reset and memory reconstitution

When the owner asks to refresh Claude's memory or reset the agent environment, the adapter MUST combine `/doctor prompt-audit`, `/memory`, `/context all`, and a scoped project/session inventory as appropriate. It must produce an evidence-based current-status draft and candidate memory tree before touching active memory. The user must confirm the current status and decide what to do with each affected project. Session purge is separate and requires the per-project dry-run/approval process in Section 9.4.

The reset is not a request to erase all session transcripts. Historical sessions remain private evidence unless the user separately approves their removal. The previous memory set must be backed up before an approved replacement is activated. However, the owner MAY explicitly choose to delete selected projects from canonical Brain memory and runtime auto-memory. For such a choice, remove the selected records from active and archived retrieval stores; keep only an isolated transaction backup for rollback unless the owner separately approves destroying that backup after verification.

## 10. Privacy and data-handling requirements

- Session transcripts may contain prompts, tool calls/results, file contents, and sensitive output. Treat them as private local data.
- Do not paste raw transcripts into Brain or commit them to Git as part of a maintenance audit.
- Prefer native summaries/reports or limited metadata. Do not parse undocumented JSONL formats as a stable interface.
- Do not print credential values, OAuth tokens, API keys, secret-bearing environment variables, or private remote URL credentials.
- Keep `/insights` reports local unless the user explicitly asks to share them.
- Report only the presence/location/type of a credential, never its value.
- Keep backups out of public repositories and apply restrictive local permissions where appropriate.

## 11. Audit report format

The audit result must contain:

1. **Executive summary:** largest sources of context/storage/configuration bloat.
2. **Scope and limitations:** roots scanned, runtimes inspected, data not available, local/cloud/device coverage.
3. **Memory report:** duplicates, conflicts, stale facts, oversized indexes, low-value records, missing provenance, and proposed actions.
4. **Configuration report:** instructions, settings, hooks, skills, agents, plugins, MCP servers, providers, permissions, and ownership/scope.
5. **Project lifecycle table:** one row per project with evidence, status, confidence, recommendation, risk, and an explicit owner decision field.
6. **Potential token/context savings:** measured before/after when possible; otherwise label as qualitative and do not invent estimates.
7. **Storage/session impact:** actual sizes/counts/age ranges when safely measured.
8. **Action plan:** grouped reversible actions and separate destructive actions.
9. **Backup and rollback plan.**
10. **Unresolved questions:** only those requiring owner judgment.

Every claim must distinguish `observed fact`, `inference`, and `recommendation`.

## 12. Acceptance criteria

- Audit can run read-only without changing any file or setting.
- Every project is listed with identity evidence and a confidence level.
- Inactivity is never treated as proof of abandonment.
- The user is asked what to do with every project recommended for lifecycle change.
- The user can choose `delete-project-memory` for any individual project; this removes that project's approved Brain/runtime memory records from active retrieval and indexes, including archived copies, without deleting source code.
- Disabling an integration preserves project source, Brain knowledge, and runtime data unless the user separately approves deletion/purge.
- Destructive deletion/purge requires a per-project preview, exact scope, explicit approval, and verification.
- Session history is not deleted by a memory-only decision unless the user separately approves the bundled session-history scope.
- A transaction backup is isolated from memory/retrieval; its retention or destruction is disclosed and decided by the owner.
- Claude Code adapter uses `/doctor prompt-audit` and native commands when available, with version checks and documented fallbacks.
- `/insights` is optional, local-machine scoped, and its usage cost/coverage limitations are disclosed.
- `/memory` and `/context` findings are incorporated without automatically disabling auto-memory.
- No secrets or raw transcripts are copied into reports or Brain.
- Changes to declarative configuration are diffed, backed up, and applied through the expected management flow.
- Rollback instructions are provided and tested for all applied non-destructive configuration changes.

## 13. Research references (checked 2026-12-22)

- Claude Code memory and instruction audit: https://code.claude.com/docs/en/memory
- Claude Code `.claude` directory, application data, retention and `claude purge`: https://code.claude.com/docs/en/claude-directory
- Claude Code session management and transcript storage: https://code.claude.com/docs/en/sessions
- Claude Code CLI reference: https://code.claude.com/docs/en/cli-reference
- Claude Code changelog: https://code.claude.com/docs/en/changelog

Key verified behaviors used by this specification:

- `/doctor prompt-audit` is documented for Claude Code v2.1.283+ and audits instruction files, rules, skills, commands, subagents, and output styles; the current changelog records its expanded checks of saved memories.
- `/memory` exposes memory/instruction locations and auto-memory controls.
- `/insights` analyzes recent local sessions and writes a local HTML report; its coverage and usage costs are limited as described above.
- `claude purge <path> --dry-run` previews project-local state removal; the actual command can remove project auto memory and session data, so it must never be treated as a harmless archive operation.
- Auto-memory files are not removed by the ordinary age-based transcript cleanup sweep.
- `/claude-api harness-audit` is available in documented recent Claude Code releases for reviewing custom harness code, subject to runtime/skill availability.


## 14. Classify projects by product/workstream, not just repository

The audit MUST distinguish product identities and repositories. In particular:

- Skein (desktop product) is not SkeinOS (distribution/ISO).
- Dotfiles is the personal Nix configuration workspace, not the SkeinOS product itself.
- Skein AI Core is a capability within Skein's AI architecture, not a separate project unless the actual repository audit reveals a separate maintained repository.
- Agent Brain is an independent knowledge system, not a child of Claude Code or Skein runtime memory.

A single repository may contain multiple workstreams, and one product may span multiple repositories. Do not mark an entire repository dormant or delete all its memory because one workstream is inactive. Present repository identity, product/workstream identity, owner-confirmed status and cross-project dependencies separately.

When auditing SkeinOS, include the four installer profiles as product requirements, not four separate projects: Minimal, Work/Development, Hybrid, Gaming. Keep profile choice separate from hardware detection and the optional AI toggle.

The audit must reflect the owner's actual workflow: the MacBook is the primary development workstation and the starting point for the initial Claude/Brain environment audit. The Linux desktop is audited separately for its own local Claude configuration, Linux-specific runtime integrations, and physical hardware validation requirements. Do not assume local Claude memories, sessions, hooks, settings, or project registrations are synchronized. The Nix learning roadmap starts on the MacBook with Home Manager, then nix-darwin, followed by NixOS in a suitable VM/test host and later physical validation on Linux.
