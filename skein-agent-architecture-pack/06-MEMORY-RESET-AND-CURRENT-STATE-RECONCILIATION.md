# Memory Reset & Current-State Reconciliation Specification

**Document type:** User-directed, one-time memory and configuration refresh; reusable maintenance workflow  
**Status:** Proposed target behavior; read-only audit and user review required before writes  
**Owners:** Skein AI Core (workflow/orchestration), Agent Brain (canonical knowledge), runtime adapters (native memory/configuration handling), user (current-state confirmation and lifecycle decisions)  
**Primary reference implementation:** Claude Code  
**Research checked:** 2026-12-22 against Anthropic's Claude Code documentation, changelog, agent-memory research, Managed Agents Dreams documentation, and Cookbook  
**Related documents:** `00-CLAUDE-IMPLEMENTATION-KICKOFF.md`, `01-SKEIN-AI-CORE-ORCHESTRATION-SPEC.md`, `02-AGENT-BRAIN-V2-SPEC.md`, `03-CLAUDE-CODE-REFERENCE-ADAPTER.md`, `05-ENVIRONMENT-HYGIENE-AND-PROJECT-LIFECYCLE-AUDIT.md`

---

## 1. Purpose

Provide a controlled way to reset and rebuild an agent's active working memory so it reflects the user's **current, explicitly confirmed situation**, current project portfolio, current preferences, and current tooling—not an accumulated mixture of outdated assumptions, duplicate notes, abandoned experiments, stale configuration, and historical project states.

This workflow is more than a cleanup pass. It is a **memory reconstitution** process:

1. inventory existing memory, instructions, sessions, projects, and agent configuration;
2. review historical sessions and saved memories for durable lessons and changes over time;
3. construct a proposed current-state profile and a clean candidate memory hierarchy;
4. ask the user to confirm or correct their present circumstances and decide what should happen to every questionable project;
5. compare the candidate against the current files and produce exact diffs;
6. only after approval, replace or disable approved active memory/configuration while preserving recoverable history.

The desired outcome is a clean, accurate starting point for future sessions—not the destruction of useful history.

## 2. Definition of “reset”

A reset means:

- replacing inaccurate or outdated **active memory summaries** with a user-confirmed current baseline;
- consolidating duplicated, contradictory, stale, or low-value memories;
- separating stable preferences from time-sensitive status and historical facts;
- keeping only concise, relevant information in automatically loaded instruction and memory files;
- moving dormant or historical project knowledge out of default retrieval without losing it when the owner chooses dormancy/archive;
- deleting a selected project's Brain and runtime auto-memory when the owner explicitly chooses deletion;
- disabling or narrowing approved unused configuration and integrations;
- documenting the resulting baseline and when it was last verified.

A reset does **not** mean:

- deleting all session transcripts as an implicit consequence of a general memory reset;
- indiscriminately deleting every old memory file;
- removing source repositories or project files as part of project-memory deletion;
- deleting credentials, plugins, providers, MCP servers, skills, or agent binaries indiscriminately;
- treating an old timestamp as proof that a project or memory is worthless;
- inventing a current user profile from incomplete historical conversations.

The system MUST distinguish four separate data classes:

| Data class | Meaning | Default treatment during reset |
|---|---|---|
| Session history | Raw past conversations and tool activity | Preserve; analyze selected records only |
| Runtime auto-memory | Model-created notes stored by a harness | Reconcile into a reviewed replacement; may delete selected project-scoped memory after explicit approval |
| Canonical Brain knowledge | Curated project records, decisions, reusable knowledge and handoffs | Preserve by default; may delete selected project records after explicit approval |
| Instructions/configuration | Rules, settings, hooks, skills, agents, plugins, MCP and launch behavior | Audit and propose scoped changes; do not silently modify |

## 3. Core principles

1. **Current user confirmation outranks historical inference.** A fact about the user's present situation is not current until confirmed by the user or verified from an explicitly authoritative live source.
2. **History is evidence, not current truth.** Old sessions explain how the current state came to be; they do not automatically define the current state.
3. **Preserve before replacing.** Snapshot relevant files and produce a candidate output separately from active memory.
4. **No silent project decisions.** Ask the user what to do with every project recommended for lifecycle change.
5. **Deletion is allowed when explicitly chosen.** Prefer disable, mark dormant, or archive only when those actions satisfy the owner's stated goal equally well. If the owner wants a project forgotten or removed from working memory, offer and honor `delete-project-memory`; after project-specific approval of the exact scope, delete its selected Brain/runtime memory rather than silently converting the request into an archive. Never infer consent from age or inactivity.
6. **Keep the injected layer small.** Only high-value, broadly applicable information belongs in always-loaded instructions or memory indexes.
7. **Store knowledge that future sessions cannot cheaply reconstruct.** Do not store facts already obvious from source code, Git, current project documentation, or live machine state.
8. **Separate enduring preferences from volatile status.** A stable preference and a temporary job/project status must not share the same freshness assumptions.
9. **Provenance is mandatory for reconstructed facts.** Important facts must retain a source, date, and confidence/verification state.
10. **Local-first and privacy-preserving.** Session transcripts and private user information remain local unless the user explicitly authorizes external processing.
11. **Agent-agnostic policy.** Skein AI Core defines the workflow; each runtime adapter maps it to documented native capabilities.
12. **No background cleanup.** Reset/reconciliation is user-invoked or explicitly scheduled by the owner; it is not part of ordinary task-start Brain triage.

## 4. Responsibility boundaries

### 4.1 Skein AI Core

Owns the cross-runtime workflow: inventory coordination, evidence/result contracts, analysis orchestration, current-state review flow, approval plans, backups, apply orchestration, verification, and rollback.

### 4.2 Agent Brain

Owns canonical knowledge, project identity, user-approved current-state records, historical decisions, topic pages, project status, and archive/redirect records. Brain produces candidate changes but does not purge external runtime data.

### 4.3 Runtime adapters

Discover and manage the memory/configuration belonging to each harness through documented interfaces. Adapters report unsupported capabilities and do not claim access to private or remote sessions they cannot inspect.

### 4.4 User

The user is the authority on current personal/work status, ongoing priorities, project lifecycle, and whether private memories or runtime state may be removed. The user approves every write or destructive action covered by this workflow.

## 5. Inputs and audit scope

The reset workflow SHOULD inventory, where present and accessible:

### 5.1 User and global memory/instructions

- shared `~/.agents/AGENTS.md` and `~/.agents/skills/`;
- Claude Code `~/.claude/CLAUDE.md`, global rules, skills, agents, commands and output styles;
- Claude Code user settings, global config, hooks, plugin/MCP configuration and environment-variable references (never values of secrets);
- native auto-memory directories and `MEMORY.md` indexes;
- user-specific profile/preferences in Agent Brain;
- imported files, symlinks and linked directories that affect loading.

### 5.2 Project memory/configuration

- Brain project registry, briefs, decisions, topics, handoffs and archive;
- project `AGENTS.md`, `CLAUDE.md`, `CLAUDE.local.md` and nested instruction files;
- `.claude/settings.json`, `.claude/settings.local.json`, `.claude/rules/`, skills, agents, commands, hooks and MCP declarations;
- per-project auto-memory settings and directories;
- runtime project registrations, trust entries and known workspace aliases.

### 5.3 Sessions and history

- recent local sessions available through the runtime's documented mechanisms;
- session dates, project/worktree association, titles and available summaries/usage metadata;
- selected transcript content when the user has approved the scope and the runtime exposes it safely;
- optional aggregate workflow insights such as Claude Code `/insights`.

Do not assume local Claude Code sessions include cloud sessions, sessions on other devices, or sessions from other harnesses. Report the scope actually available.

### 5.4 Configuration and installed integrations

- hooks and lifecycle scripts;
- skills, commands, agents/subagents, plugins and extensions;
- MCP servers/connectors and their scopes;
- model/provider defaults and endpoint metadata;
- launch scripts and wrappers (including coordinator defaults);
- permissions, sandbox and trust configuration;
- plugin marketplaces and installation/update sources;
- installed harnesses and package-manager ownership.

Do not read, print, copy into reports, or transmit credential values. Record only the presence, type, scope and secure storage location of credentials.

## 6. Current-state profile

The reset MUST create a proposed `CURRENT-STATUS-DRAFT.md` (or equivalent structured record) before rewriting active memory.

### 6.1 Suggested contents

The user should be able to confirm, correct, omit, or mark unknown each applicable category:

- **Current working profile:** role, current professional focus, experience level relevant to assistance, and preferred collaboration/teaching style.
- **Current priorities:** the few goals that matter now, their relative priority, and any known time horizon.
- **Project portfolio:** project purpose, owner-confirmed lifecycle status, user's role, current objective, and next milestone where relevant.
- **Technical environment:** machines, operating systems, primary tools, shells/editors/terminals, languages/stacks and deployment assumptions that are still current.
- **Working preferences:** response style, learning preferences, coding preferences, planning/delegation preferences, and approval boundaries.
- **Temporary context:** time-sensitive circumstances the user explicitly wants Claude to account for, with an explicit review/expiry date where appropriate.
- **Known non-goals:** paused ambitions, discontinued directions, or approaches the user no longer wants pursued.

Do not ask for or preserve sensitive personal details unless the user explicitly requests their inclusion and they are genuinely necessary for the workflow. Do not turn temporary circumstances into permanent identity statements.

### 6.2 Draft status labels

Every proposed fact MUST be marked as one of:

- `confirmed-current` — explicitly confirmed by the user during this reset;
- `verified-current` — verified from a current authoritative source (for example current repository configuration or live system state);
- `historical` — supported by past sessions but not confirmed as current;
- `inferred` — plausible interpretation that requires user confirmation;
- `unknown` — insufficient evidence;
- `superseded` — contradicted by a newer confirmed fact.

### 6.3 Provenance and freshness

For each important status item, retain as appropriate:

```yaml
status: confirmed-current
observed_at: 2026-12-22
verified_at: 2026-12-22
source: user-confirmation
confidence: high
review_after: 2027-03-22
```

Dates above are illustrative. Use actual timestamps and sources. Volatile facts SHOULD have a `review_after` date. Historical facts MUST NOT be silently promoted to current status.

### 6.4 User review

The agent should prepare the best evidence-based draft first, not ask the user to repeat everything from scratch. Then present:

1. the concise proposed current-state profile;
2. facts that appear outdated or contradictory;
3. facts that remain unverified;
4. a short set of targeted questions needed to make the profile accurate.

The user must be able to reject an entire category or say “do not retain this”. No candidate profile is written into active memory until the user reviews and approves it.

## 7. Project-by-project lifecycle decisions

Every project surfaced from Brain, runtime project registries, session history, configured workspaces, or shared configuration must appear in an inventory. The agent MUST ask the user what to do with each project that may be dormant, dead, duplicated, merged, or no longer relevant.

### 7.1 Project evidence

For each project, show:

- stable project identity, display name and known aliases;
- local repository/workspace path and whether it exists;
- remotes (sanitized to remove embedded credentials);
- last known Git activity where available;
- latest observed agent session and count/range where available;
- Brain status, last update and important preserved decisions;
- associated auto-memory, instructions, settings, skills, hooks, agents and MCP configuration;
- references from other projects or global configuration;
- likely successor/duplicate project if supported by evidence;
- confidence and gaps in available data.

Low activity, missing local paths, or old memory timestamps are not proof that a project is dead.

### 7.2 Choices to present for each project

The user may choose one or combine compatible actions:

- `keep-active`: retain current status and integrations;
- `keep-but-dormant`: retain repository/data but remove from default active-project suggestions and automatic retrieval;
- `disable-selected-integrations`: keep project and memories while disabling selected project-specific hooks, auto-memory, startup injection, MCP or other integrations;
- `archive-brain-records`: preserve full history in Brain archive with identity/redirect metadata;
- `delete-project-memory`: delete the selected project's canonical Brain records and chosen project-scoped runtime auto-memory from active stores, indexes, aliases, retrieval paths, and archived memory copies. This is a supported choice and must not be silently replaced with archive/retire. It does not delete source code, working directories, project instructions, global configuration, credentials, or unrelated runtime data;
- `delete-runtime-session-history`: separately delete transcripts, resume/rewind state, task/debug/file-history data, or prompt-history records after a native preview and explicit approval of those data classes;
- `merge-or-rename`: link old identity to the successor and preserve historical decisions;
- `retire-project-record`: remove from active registry while retaining recoverable archive/tombstone;
- `leave-unchanged` or `decide-later`.

Do not present “delete repository” as a routine cleanup option. Deleting source repositories, working directories, project files, or external project data is outside the normal reset workflow and requires a separate explicit request and exact-path confirmation. `delete-project-memory` is narrower: it removes only selected memory records and project-scoped runtime auto-memory, not the actual project.

### 7.3 Required interaction

Show every project as a distinct row/card with its own recommendation and owner decision. Include `delete-project-memory` as an explicit option, alongside keep, dormant, disable, archive, merge, and leave unchanged. Projects may be presented in manageable batches, but all unresolved projects must remain visible in the report. Silence, “clean up”, or approval of one project does not authorize actions on another.

## 8. Dreaming-inspired memory reconciliation

### 8.1 Anthropic's documented approach

Anthropic's November 6, 2026 research article describes an agent-memory hierarchy:

1. session transcripts as a searchable event log;
2. memory notes containing salient observations;
3. higher-level memory representations such as linked wiki pages;
4. a small injected layer used at session start.

Anthropic describes “dreaming” as a review process that revisits transcripts and memories to correct mistakes, merge duplicates, update stale notes, create useful representations, and decide what merits promotion into the small always-loaded layer. The research warns against storing everything and against letting the injected layer grow too large.

Anthropic's Managed Agents **Dreams API** is documented as a **research preview**, not a built-in local Claude Code command. It accepts a memory store and 1–100 Managed Agents session IDs, creates a separate reorganized output memory store, and leaves the input store unchanged. It is specific to Claude Managed Agents and requires the documented beta access/headers. Do not claim it directly processes a user's local `~/.claude` project memories or standalone Claude Code transcripts.

Anthropic's Cookbook also describes a configurable “dreaming” dynamic workflow that analyzes exported Managed Agents transcripts and organizes a wiki-style memory store. This is a useful design reference, not a local Claude Code feature.

### 8.2 Required local adaptation

For the user's local Claude Code setup, implement a **Dreaming-inspired local reconciliation workflow**, not a dependency on the Managed Agents Dreams API.

The local workflow SHOULD:

1. read the existing active auto-memory and Brain records without changing them;
2. collect only the user-approved transcript/session scope;
3. extract candidate facts, preferences, decisions, corrections, lessons and project-status changes with source/session/date references;
4. distinguish durable facts from temporary task state and already-derivable code facts;
5. identify duplicates, contradictions, superseded notes and unsupported claims;
6. check current project facts against live repositories/configuration when possible;
7. produce a new candidate memory tree and concise index separately from the input;
8. prepare a semantic change report and file-level diff;
9. ask the user to approve the current profile and affected project decisions, including any explicit `delete-project-memory` selections;
10. only then replace active memory with the approved candidate, apply approved per-project deletions, and isolate the prior state in a non-retrievable transaction backup. Do not create an archive copy for a project explicitly selected for deletion unless the user separately requests one.

For larger transcript corpora, Skein AI Core MAY use D2 orchestration with bounded analyzer tasks and one consolidation/organizer task. The result must remain source-grounded and deterministic enough to review. Do not spawn one worker per tiny session by default.

### 8.3 Transcript access and privacy

- Prefer documented runtime session/export APIs or native reports.
- Anthropic documents that local Claude Code sessions are stored as plaintext JSONL under `~/.claude/projects/`; treat these files as sensitive, private local records.
- Do not upload local transcripts to Anthropic Managed Agents, another provider, a hosted vector database, or a third-party service without explicit, informed user approval.
- Do not make undocumented transcript JSONL internals a permanent cross-runtime contract. If a one-time local importer is necessary, version-pin it, make it read-only, test it against the installed Claude Code version, and fail closed on unknown formats.
- Redact secrets and minimize copied tool output. Never migrate entire raw transcripts into the permanent Brain.
- If transcript access is unavailable or not approved, proceed from saved memories, Brain records, current repos and user confirmation; report that the historical review was partial.

### 8.4 Memory hierarchy after reconciliation

The proposed structure SHOULD separate:

- **Always-loaded instructions:** short behavioral constraints and universal preferences only;
- **Current status snapshot:** concise, dated, user-confirmed orientation, referenced only when relevant;
- **Memory index:** small list of available memory topics, not a narrative dump;
- **Topic memories:** focused files loaded on demand;
- **Project records:** per-project briefs and decisions, retrieved only for that project or relevant cross-project task;
- **Historical archive:** old memories and transcripts retained but excluded from default injection/retrieval, except for projects the owner explicitly selected for deletion; those project records are removed from active and archived memory indexes/stores.

Do not build an elaborate wiki if a few indexed Markdown files and search are sufficient. Any higher-level representation must remain smaller and more useful than the source material it summarizes.

## 9. Claude Code native diagnostics and limits

The Claude Code adapter MUST use current native functionality where it is available and verify its version first.

### 9.1 `/doctor prompt-audit`

Run `/doctor prompt-audit` (or its documented alias) as the primary instruction/prompt audit. Current Anthropic documentation says it examines `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, and project/user `.claude` rules, skills, commands, subagents and output styles. Anthropic's changelog records that it was expanded to inspect saved memories and flag harmful writing-style rules.

- Verify the installed Claude Code version; current documentation lists v2.1.283 or later as the minimum.
- Collect findings and proposed edits without applying them automatically.
- If the bundled capability is disabled/unavailable, report the limitation and use a read-only manual audit.
- The prompt audit does not replace a project lifecycle audit or a full settings/integration inventory.

### 9.2 `/memory`, `/context all`, and `/doctor`

- `/memory` lists memory/instruction locations across scopes, opens files for review, exposes auto-memory files, and allows the user to toggle auto memory.
- `/context all` shows what is actually loaded, including memory/instruction files and context contributors supported by the installed version.
- `/doctor` provides general setup diagnostics.
- Do not switch auto-memory off or on without explaining the effects and obtaining approval when the change is part of the reset.

### 9.3 Optional `/insights`

Use `/insights` only when the user approves its usage cost and understands its limits. It is a local-machine session-analysis source, not a complete record of sessions across all devices or cloud environments. Its findings are activity evidence, not a project lifecycle decision.

### 9.4 `claude purge`

`claude purge <project-path> --dry-run` is only a preview for a specifically selected project. It can remove local project transcripts and auto memory as well as associated project-scoped local state. It is not a memory-consolidation mechanism and must never be used for a broad reset.

- Ask for that project's lifecycle decision first.
- Show the dry-run output and exact paths/data that would be removed.
- Obtain explicit, separate approval for that project.
- Use the interactive command without `--yes` or `--all`.
- Never purge multiple projects under a vague global approval.

## 10. Reset execution phases

### Phase 0 — Read-only audit

Run the environment-hygiene workflow in `05-ENVIRONMENT-HYGIENE-AND-PROJECT-LIFECYCLE-AUDIT.md`. Inventory memories, instructions, settings, integrations, projects, sessions and loading costs. Run native diagnostics where available. Make no writes.

### Phase 1 — Preserve and scope

After the user approves the audit scope:

- create a timestamped private backup of affected memory and configuration files;
- record file hashes and exact paths;
- verify Git working trees and avoid overwriting unrelated changes;
- agree which local session/transcript windows may be reviewed;
- define scan boundaries explicitly;
- keep backups containing private/credential-bearing configuration out of Git and apply restrictive local permissions.

### Phase 2 — Build the evidence set

Collect relevant sources and tag each candidate fact with provenance, date, scope and confidence. Separate current repository facts from user-status facts and historical statements. Do not infer project lifecycle status from session counts alone.

### Phase 3 — Draft current status and project decisions

Produce:

- `CURRENT-STATUS-DRAFT.md`;
- a per-project decision matrix;
- a memory finding/merge/retirement list;
- a configuration hygiene report;
- a proposed new active memory tree;
- a summary of what is uncertain or unavailable.

Ask the user to confirm/correct current status and decide every project proposed for lifecycle change. No writes to active memory/configuration yet.

### Phase 4 — Dream and reconcile

Generate a candidate replacement memory set in a staging directory. Compare every candidate claim to its source. Resolve contradictions using the precedence rules in Section 3 and the user's confirmed responses. Produce a semantic diff (`added`, `updated`, `merged`, `superseded`, `archived`, `unchanged`) and a file diff.

### Phase 5 — Approval and apply

Ask the user to approve the exact groups of changes:

- current status/profile memory;
- global instructions;
- project-specific memories and lifecycle metadata;
- individual project-memory deletions (`delete-project-memory`) with exact Brain/runtime stores listed;
- skills/hooks/agents/MCP/plugins/settings/launchers;
- session-state/history deletion (`delete-runtime-session-history`), if separately requested;
- retention or destruction of isolated transaction backups.

Do not bundle destructive project actions into approval for ordinary memory consolidation. Apply only the approved items. Do not convert an approved deletion into an archive. If a runtime's native purge bundles auto-memory deletion with transcript/session-history deletion, obtain separate approval for the bundled history loss before invoking it.

### Phase 6 — Verify and report

- run `/doctor prompt-audit` again where supported;
- use `/memory` to inspect the resulting active memory/instructions;
- start a fresh test session and use `/context all` to confirm what loads;
- verify the current-status snapshot is concise and correctly dated;
- verify approved dormant projects no longer appear in default active suggestions/retrieval;
- verify active projects and their required instructions still work;
- verify integrations intentionally disabled remain disabled and unrelated integrations remain intact;
- test rollback from backups;
- report exact changes, preserved history, remaining unknowns, and rollback procedure.

## 11. Recommended artifact layout

The exact paths must be reconciled with the existing Brain layout and dotfiles before migration. The following is illustrative:

```text
Brain/
├── profile/
│   ├── current-status.md       # user-confirmed, dated, time-sensitive snapshot
│   └── preferences.md          # durable working preferences only
├── projects/
│   └── <stable-project-id>/
│       ├── project.yml         # owner-confirmed lifecycle status
│       ├── brief.md
│       ├── decisions/
│       └── topics/
├── knowledge/
├── sessions/                   # concise handoffs, not raw conversation dumps
├── archive/
│   ├── memory-reset/<date>/    # old memory snapshot + migration manifest
│   └── projects/               # archived project records/redirects
└── INDEX.md

reset-staging/<date>/           # private, uncommitted candidate output
├── inventory.md
├── CURRENT-STATUS-DRAFT.md
├── project-decisions.md
├── memory-candidates/
├── configuration-findings.md
├── semantic-diff.md
└── file-diff.patch
```

Do not commit private staging data, raw transcripts, credentials, or backups into a public/shared repository.

## 12. Acceptance criteria

The reset is complete only when:

- a current-state profile has been reviewed and explicitly approved by the user;
- unknown or unconfirmed facts remain labeled as such;
- stable preferences and temporary status are stored separately;
- every discovered project has an owner-confirmed decision or is explicitly left unchanged/undecided;
- projects selected for deletion have been removed from the approved Brain/runtime memory stores and all relevant active indexes/retrieval paths;
- no project is disabled, archived, purged or deleted based solely on inactivity;
- the active memory index is concise and does not inject the full history;
- stale/duplicate/conflicting memories are reconciled with source provenance and recoverable history;
- configuration changes are backed up, diffed, approved and verified;
- no credentials or raw private transcripts are exposed in reports or Git;
- no session history is purged unless separately approved for each exact project/path and data class;
- deleted projects do not reappear through active indexes, aliases, cross-project summaries, generated memory, or runtime auto-memory; any isolated rollback backup is outside normal retrieval;
- a fresh session loads the intended instructions and a bounded memory index;
- the reset can be rolled back from the preserved snapshot.

## 13. Non-goals

- Deleting all Claude Code sessions to make the assistant “forget” without an explicit, scoped user request.
- Treating project-memory deletion as permission to delete the source repository, project instructions, credentials, or unrelated runtime data.
- Using Managed Agents Dreams API as though it were a local Claude Code command.
- Building an always-running memory daemon or scheduled background cleanup by default.
- Automatically deciding which of the user's projects are dead.
- Replacing all Claude configuration with one generated file.
- Storing the user's entire biography or every conversation in Brain.
- Replacing Agent Brain's independent Git/Markdown storage with Anthropic Managed Agents memory stores.
- Treating the memory reset as a substitute for the wider repository and configuration audit.

## 14. Research references (checked 2026-12-22)

- Anthropic, **The components of agent memory** (2026-11-06): https://www.anthropic.com/research/components-of-agent-memory
- Anthropic Claude Platform, **Dreams** (Managed Agents research preview; separate output memory store): https://platform.claude.com/docs/en/managed-agents/dreams
- Anthropic Claude Cookbook, **Dreaming with a dynamic workflow** (2026-11-02): https://platform.claude.com/cookbook/managed-agents-cma-dreaming-with-a-dynamic-workflow
- Claude Code, **How Claude remembers your project** (`/memory`, auto memory layout and limits, `/doctor prompt-audit`): https://code.claude.com/docs/en/memory
- Claude Code, **How Claude Code works** (session and context behavior): https://code.claude.com/docs/en/how-claude-code-works
- Claude Code, **Changelog** (prompt-audit memory inspection, harness-audit and purge fixes): https://code.claude.com/docs/en/changelog


## 15. Preserve the Skein/SkeinOS distinction in the rebuilt memory

The replacement current-state profile MUST contain separate sections for the following identities and never collapse them into one generic "Skein project":

1. **Skein desktop product:** cross-platform desktop experience; Linux Hyprland + Quickshell/QML, native macOS integrations, visual design, UX, themes, desktop surfaces, Skein AI Core. Agent-led engineering; owner directs product outcomes.
2. **SkeinOS distribution:** NixOS-based system built around Skein; host configuration, hardware, profiles, installer, universal ISO, recovery and releases. Agent-led engineering plus practical Nix coaching for the owner.
3. **Dotfiles/configuration:** personal Flake, hosts, Home Manager, nix-darwin, shared user tools and deployment. Main hands-on workspace for learning how Nix manages the machines.
4. **Agent Brain:** independent durable memory and retrieval project.

Record the four SkeinOS installer profiles with their exact intent:

- `Minimal`: complete, lightweight Skein desktop and essential system utilities; no full development or gaming bundle.
- `Work/Development`: Minimal plus the audited development tools, runtimes, editors, toolchains, containers and work utilities.
- `Hybrid`: Work/Development plus Gaming, with package/service deduplication.
- `Gaming`: Minimal plus Steam, compatibility support, controllers and validated gaming stack; no full development toolchain by default.

Do not infer that a profile has been selected for a real host until verified from the host configuration or confirmed by the owner. Software profile, CPU/GPU hardware mapping and optional AI integration are independent dimensions. The AI foundation is available to every profile but is OFF by default on fresh installs.

### 15.1 Practical Nix learning status

The rebuilt user profile SHOULD record the owner's practical Nix capabilities and next learning step, not assign an ambition to become a Nix language expert. Useful capability checkpoints include: locate the Flake and host definition; identify NixOS vs Home Manager vs nix-darwin ownership; find/change a package or option; understand a diff; run evaluation/build checks; apply an approved rebuild; inspect generations; and recover/rollback.

Do not create a learning goal for QML/Quickshell unless the owner separately requests it. Skein visual/design and Quickshell implementation remain agent-led.

### 15.2 Machine order and work order

The MacBook is the owner's primary development workstation and the starting point for the initial Claude memory/configuration audit and primary current-state reconciliation. Audit its local Claude memories, settings, skills, hooks, sessions and project registrations first. Then separately audit the Linux desktop's local Claude/agent state and report differences for the owner to reconcile. Never assume local Claude state is synchronized across machines, and do not overwrite or delete Linux-local state as a side effect of resetting the Mac. The Nix learning roadmap also begins on the MacBook with Home Manager, then nix-darwin, followed by NixOS in a suitable VM/test host and physical SkeinOS validation on Linux before a universal ISO.
