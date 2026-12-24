# Implementation Kickoff — Skein AI Core, Agent Brain v2 & Claude Code Adapter

**Audience:** Claude Code or another coding agent working in the existing `FernandoJVideira/skein`, `FernandoJVideira/dotfiles`, and Agent Brain repositories.  
**Purpose:** Start the implementation program using the attached architecture documents and the existing Skein product specification.  
**Initial task:** Audit and architecture reconciliation only. Do not begin broad implementation until the audit and plan have been reviewed.

---

## 1. Read these documents first

Treat these documents as one coordinated specification package:

1. `SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md` — parent product direction and existing boundaries. This is the highest-level authority.
2. `04-ARCHITECTURE-SUMMARY.md` — short explanation of the intended result.
3. `01-SKEIN-AI-CORE-ORCHESTRATION-SPEC.md` — platform-independent agent management and orchestration.
4. `02-AGENT-BRAIN-V2-SPEC.md` — canonical knowledge model and retrieval/capture workflow.
5. `03-CLAUDE-CODE-REFERENCE-ADAPTER.md` — first runtime-specific implementation.
6. `05-ENVIRONMENT-HYGIENE-AND-PROJECT-LIFECYCLE-AUDIT.md` — read-only audit, project decision workflow, safe configuration cleanup, and native Claude Code diagnostics.
7. `06-MEMORY-RESET-AND-CURRENT-STATE-RECONCILIATION.md` — user-directed memory reset, current-status confirmation, Dreaming-inspired reconciliation, and safe application/rollback.
8. `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md` — definitive separation between Skein, SkeinOS, dotfiles, Brain, agent autonomy, and the owner's practical Nix learning goals.
9. `NIX_LEARNING_AND_MIGRATION_ROADMAP.md` — the staged Nix learning and migration curriculum. This document is authoritative for the order of Nix learning/migration work.
10. `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md` — binding definition of the two final installation deliverables: the SkeinOS universal ISO and a runnable macOS bootstrap script.
11. `09-SKEINOS-PRODUCT-VISION.md` — canonical product north star describing the intended SkeinOS experience, the distinction between Skein and SkeinOS, the four installer profiles, hardware-aware universal ISO, optional AI foundation, and product success criteria. Read this before evaluating product/design trade-offs.

The architecture documents supplement the original Skein product specification. They do not replace it. `09-SKEINOS-PRODUCT-VISION.md` is the concise north star for the intended end-user experience; the original product specification and detailed technical documents contain the binding requirements and constraints. The product-boundary/learning specification clarifies how to execute the product vision; the Nix roadmap determines the safe learning and migration sequence.

### 1.1 Primary workstation and machine roles

The **MacBook is the owner's primary development workstation and the starting point for this project** because most day-to-day work happens there. Start Claude Code, the initial repository audit, the primary Claude memory/configuration reconciliation, and the first implementation planning on the MacBook.

The Linux desktop remains a first-class product platform and the primary physical validation target for Linux-specific Skein behavior and SkeinOS hardware/gaming work. It is the secondary workstation in the day-to-day workflow, not a lesser product target.

Keep these roles distinct:

- **MacBook — primary development/control workstation:** main working environment, primary Claude Code environment, main repository workspace where available, Brain maintenance, Skein cross-platform/core development, Home Manager and nix-darwin learning/migration.
- **Linux desktop — secondary development and validation machine:** Linux-native Quickshell/Hyprland runtime validation, physical CPU/GPU/driver/gaming tests, NixOS/SkeinOS hardware validation, and an independent audit of its local agent configuration when needed.
- **NixOS VM or suitable Linux test host — safe system-development target:** NixOS module/profile experiments and rollback practice. Choose VM architecture/host based on the actual Mac CPU architecture and the intended SkeinOS target; do not assume an ARM macOS VM validates an x86_64 gaming installation.

The initial audit MUST begin on the MacBook. Audit its local Claude configuration and memories as the primary user environment. Then separately inventory the Linux machine's local Claude/agent state and reconcile differences deliberately. Do not assume local Claude memories, sessions, hooks, application settings, or project registrations are automatically synchronized between machines. Do not blindly overwrite one machine's local configuration with the other's.

If a repository working copy is missing from the MacBook, report that and propose a safe way to obtain or inspect it; do not silently assume the Linux machine is the primary workspace. Identify the authoritative Git remotes and uncommitted local changes on both machines before choosing a source of truth.

## 2. Mission

Use `09-SKEINOS-PRODUCT-VISION.md` as the product north star throughout discovery, design, implementation, testing, and release. The agent should understand the intended experience—not merely satisfy isolated technical checklists. Every substantial product or architecture proposal should explain how it advances that vision while respecting the detailed specifications.


Evolve Skein's existing AI architecture into a provider- and agent-harness-neutral system with:

- a shared **Skein AI Core** for agent discovery, capabilities, task routing, execution modes, delegation, lifecycle, context allocation, skills, and usage accounting;
- an independently usable **Agent Brain** for durable knowledge, automatic task-start triage, selective retrieval, deliberate capture, and handoffs;
- runtime adapters that map shared contracts to Claude Code and later to other verified agent harnesses;
- a direct-by-default workflow with adaptive delegation rather than mandatory coordinator orchestration;
- consistent Linux and macOS integration that preserves the parent Skein spec's opt-in, security, performance, and deployment requirements;
- a controlled environment-hygiene and memory-reconstitution workflow that audits memories, instructions, runtime configuration, session metadata, and stale project registrations; drafts an updated user-confirmed current-state profile; and asks the owner what to do with each affected project;
- a clear division between agent-led Skein product engineering and owner-focused practical Nix learning while implementing SkeinOS;
- a guided, staged execution plan that tells the owner what happens next, what decisions are needed, what they will learn about Nix, and what must not yet be applied to a live machine;
- two concrete final installation deliverables: a bootable SkeinOS universal ISO for Linux and a versioned, runnable macOS bootstrap/setup script for the existing MacBook.

### 2.1 Product and learning boundaries

Treat `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md` as the operational rulebook and `NIX_LEARNING_AND_MIGRATION_ROADMAP.md` as the Nix learning/migration sequence.

- **Skein is the desktop software product.** The agent owns routine design and engineering of Quickshell/QML, UX, visual design, shared code, integrations, tests, and refactoring within the approved product vision. Do not turn Skein implementation into a tutorial. The owner directs product goals and reviews significant product-direction changes, not every component-level decision.
- **SkeinOS is the NixOS distribution built around Skein.** The agent engineers the OS, hardware modules, profiles, installer, ISO and release workflow. The agent also teaches the owner the practical Nix knowledge required to operate and maintain the system.
- **Dotfiles is the personal Nix configuration and learning workspace.** It owns the Flake, host definitions, Home Manager modules, nix-darwin configuration and shared user environment. Nix explanations should focus on how to inspect, change, evaluate, build, apply and recover this configuration.
- **Agent Brain remains an independent knowledge system.** It is not replaced by Skein AI Core or by any agent's native memory.

The owner does not want to learn QML, Quickshell or every Skein implementation detail as a prerequisite to the agent building Skein. The owner does want practical Nix/NixOS literacy: where configuration lives, how packages and options are managed, how hosts/profiles/modules fit together, how to evaluate and rebuild, and how to roll back. Avoid treating Nix language mastery as a project goal.

Skein and SkeinOS have different autonomy/approval boundaries. Routine Skein implementation may proceed autonomously within the product requirements. Nix configuration files may be edited and evaluated in branches, VMs or build environments; applying system-changing configuration to a live host, changing boot/storage/encryption/network access, repartitioning, destructive operations, or switching the owner's daily-use system requires explicit approval and an explained recovery path.

Do not build a parallel orchestration product next to Skein AI Core. The orchestration responsibilities defined here belong inside the existing Skein AI Core architecture described in the parent product specification.

## 3. Non-negotiable architectural decisions

1. **Skein AI Core is the orchestration authority.** Do not make Claude Code's coordinator skill, `CLAUDE.md`, or a particular runtime API the source of truth.
2. **Agent Brain stays independent.** It remains a Git-backed, human-readable knowledge system and must remain usable without Skein, MCP, or Claude Code.
3. **Direct mode is default.** Do not route every task through a coordinator.
4. **D0/D1/D2 are platform-independent policies.** D0 = direct; D1 = assisted/limited delegation; D2 = orchestrated task graph.
5. **Coordinator is optional.** It is a role/workflow used when D2 adds value, not a mandatory first model call or default agent personality.
6. **Automatic Brain consultation is required; bulk context injection is not.** Every new top-level task gets lightweight Brain triage. Retrieve only relevant records.
7. **Capture is deliberate.** Do not automatically save every prompt, conversation, commit, push, tool call, or file edit to canonical Brain.
8. **Skills are portable capabilities, not the orchestration protocol.** Use the Agent Skills format as the skills baseline; define separate task and result contracts.
9. **Runtime adapters advertise real capabilities.** Do not assume all agents support subagents, hooks, usage reporting, persistent sessions, or cancellation.
10. **Measure total usage.** Include planner, primary, worker, reviewer, retries, and tool/runtime overhead where measurable.
11. **No forced provider or model.** Do not hardcode a provider/model pairing as a global architecture rule.
12. **Parent product requirements remain binding.** AI remains opt-in and OFF by default on fresh installs; Linux/macOS use native presentation; Nix is not a Skein runtime dependency; no secrets in Git/Nix store; no implicit root; no permanent AI daemon by default.
13. **Environment hygiene is approval-first, not deletion-prohibited.** Audit memories/configurations/projects read-only, present evidence and recommendations, and ask the owner what to do with every project. Claude MAY delete a selected project's Brain/runtime memory after explicit project-specific approval of the exact deletion scope, preview, and consequences. It must never infer consent from inactivity or a general request to clean up.
14. **Memory reset supports both reconciliation and intentional forgetting.** Build a candidate current-state profile and candidate replacement memories separately. Preserve recoverable backups before applying approved changes, but allow the owner to choose deletion of selected project memories rather than forcing archival. Raw session history, project instructions/configuration, and source repositories are separate deletion scopes.
15. **Both final installation artifacts are mandatory.** Deliver a tested SkeinOS universal ISO for Linux and a tested, versioned, runnable macOS bootstrap/setup script for the existing MacBook. The MacBook's primary-workstation role does not replace the ISO target.

## 4. First assignment: audit only

Before changing code, inspect the actual repositories and current machine configuration. Begin on the MacBook, which is the owner's primary development workstation. Inspect the Linux desktop as a separate validation machine, including its local configuration where accessible. Do not infer implementation from the spec or from prior discussions.

### 4.1 Repositories and configuration to inspect

- `FernandoJVideira/skein`;
- `FernandoJVideira/dotfiles`;
- the current Agent Brain Git repository;
- relevant user-level Claude Code configuration and launch wrappers;
- any existing Codex/OpenCode/Gemini/other agent configuration that is already installed or managed;
- known project/workspace roots and runtime project registries, including local Claude Code project entries, auto-memory folders, and session metadata;
- existing skills, instructions, hooks, scripts, provider configuration, MCP configuration, usage/status integrations, and native UI/CLI integration.

Do not print secrets. Do not dump credential values. Record only whether and where secure credential mechanisms are configured.

### 4.2 Skein audit

Inspect the existing AI-related code in addition to the general product architecture:

- locate current Skein AI Core/shared-core modules, if any;
- agent discovery and install/launch/update/remove flows;
- providers, models, subscriptions/accounts and local inference support;
- Linux Quickshell Agents UI and macOS entry point;
- CLI/API commands and their actual syntax;
- skill catalog, skill deployment, path adapters, and migration state;
- settings and AI enable/disable behavior;
- runtime lifecycle, IPC, background processes, polling and event handling;
- permission/approval boundaries;
- usage/status reporting and its data sources;
- tests, packaging and documentation.

### 4.3 Dotfiles audit

Inspect:

- `~/.agents/AGENTS.md` source and deployment;
- `~/.agents/skills/` source and deployment;
- per-harness path adapters and generated files;
- Home Manager modules and platform-specific overrides;
- agent binary/package management;
- provider/MCP configuration (without exposing secrets);
- any duplicated or conflicting instruction files;
- activation, rollback and AI opt-in behavior.

### 4.4 Brain audit

Inspect the entire existing Brain layout and all integrations:

- project folders, stable identity rules, index completeness;
- `state.md`/brief, decisions, logs, topic pages, handoffs and archives;
- project state sizes and any truncation limits;
- current startup injection path and loaded token estimate;
- hook lifecycle and scripts for start/prompt/tool/end/sync;
- all automatic write/capture behavior;
- Git commit/push/sync behavior and conflict handling;
- Claude auto-memory and symlinks/mirrors;
- duplicate records and stale/orphaned project entries;
- any MCP/CLI/filesystem retrieval implementation;
- a proposed user-level current-status snapshot, clearly separating confirmed, historical, inferred, and unknown facts;
- a list of memories that should be consolidated, superseded, archived, or retained, with provenance.

### 4.5 Claude Code workflow audit

Inspect:

- global and project instructions;
- current launcher (`hdev` or equivalent) and default startup mode;
- coordinator prompt/skill and all worker agents;
- skill invocation descriptions and whether they can be model-invoked;
- hooks and any hidden model calls;
- Claude Code native hygiene diagnostics available in the installed version (`/doctor prompt-audit`, `/memory`, `/context`, optional `/insights`, and `claude purge --dry-run` only as a preview);
- session/handoff behavior;
- subagent capability and permission scopes;
- configured provider/model defaults;
- available usage reporting and limitations;
- applicability/limitations of Anthropic Dreams for local Claude Code versus Managed Agents;
- the local session-history scope available for a Dreaming-inspired reconciliation.

Verify current Claude Code behavior and documented paths against the installed version and official documentation. Do not rely on stale assumptions.

## 5. Audit deliverables

Return a written audit report before implementing broad changes. It must include:

1. **Current architecture diagram** showing Skein, current AI core, Brain, dotfiles, runtime clients, UI surfaces, and data flows.
2. **Repository ownership map** showing which responsibility currently lives in Skein, dotfiles, Brain, Claude config, or elsewhere.
3. **Feature inventory** for all existing AI features and workflows, with `present`, `partial`, `missing`, `unknown`, or `deprecated` status.
4. **Agent/runtime matrix** listing harnesses, providers/models where known, installation source, platform support, and verified capabilities.
5. **Skills/instructions inventory** including owner, purpose, source, dependencies, platform/client compatibility, license/attribution, and migration status.
6. **Brain loading/writing diagram** showing precisely what gets read and written at each lifecycle event.
7. **Token/usage baseline** for a fresh session and representative simple/complex tasks, marking unavailable values as unknown rather than estimating them as facts.
8. **Coordinator cost/benefit analysis** distinguishing primary context savings from total aggregate usage.
9. **Security and lifecycle review** covering secrets, permissions, hooks, background services, MCP, local models, and Nix deployment.
10. **Gap and conflict register** mapping each finding to the parent product spec and the three technical specifications.
11. **Migration plan** with order, dependencies, backups, compatibility requirements, rollback, and test plan.
12. **Questions requiring owner decisions**, limited to decisions that cannot be safely resolved from the repositories/specifications.
13. **Environment hygiene report** listing all discovered projects, memories, instruction files, settings, hooks, skills, agents, plugins, MCP servers, and orphan/duplicate registrations; include observed evidence, confidence, recommended action, and a blank owner-decision field for every project.

Every claim about the existing implementation must cite a file path, symbol, configuration key, command, or test. Clearly label proposed changes separately from existing facts.

14. **Current-state reset proposal** containing a `CURRENT-STATUS-DRAFT.md`, an evidence/provenance map, a per-project decision matrix, a candidate clean memory hierarchy, configuration findings, and a proposed semantic/file diff. Do not write it into active memory during the audit.
15. **Dreams applicability note** distinguishing Anthropic Managed Agents Dreams research preview from local Claude Code auto-memory and describing the supported local adaptation.

## 6. Architecture reconciliation requirements

Before writing implementation code, map the desired architecture to existing Skein structures.

Specifically answer:

- Where should the orchestration engine live within the actual Skein AI Core codebase?
- Which parts of the existing AI Core already satisfy the agent registry, skills, instructions, provider, or adapter requirements?
- What is the smallest coherent Brain connector boundary?
- Can Brain operations be called through a local CLI/library before any MCP or daemon is considered?
- Which task/runtime contracts are genuinely missing?
- How should Core-managed orchestration coexist with harness-native subagents?
- Which agent capabilities are real and verified for each installed runtime?
- How does Core avoid duplicate Brain triage when it has already preflighted a task?
- Where should the environment-hygiene audit live, and how can it remain on-demand and read-only until approval?
- Which runtime-native diagnostics (including Claude Code memory/config/session audits) are available in the installed versions and which require manual fallback?
- How are project decisions represented so dormant/archived projects remain recoverable, while owner-approved memory deletion can fully remove selected projects from active Brain/runtime memory?
- What is the lowest-overhead way to provide D0 before adding D1 and D2?
- Which UI/CLI changes are needed now, and which can wait?

Do not introduce A2A, a vector database, embeddings, a network service, or a permanent daemon unless the audit demonstrates a concrete requirement and compares simpler alternatives.

## 7. Implementation plan after audit approval

### 7.0 Product execution and Nix learning sequence

The overall program must follow two connected but distinct workstreams:

**Skein product work:** The agent can proceed autonomously on audited, approved Skein engineering tasks. It should report design rationale and validation, but is not expected to teach QML/Quickshell or explain every implementation detail.

**Nix/SkeinOS work:** Follow `NIX_LEARNING_AND_MIGRATION_ROADMAP.md`. The MacBook is both the primary development workstation and the first Nix learning/migration target: learn practical Nix fundamentals, introduce Home Manager, then nix-darwin. The initial Claude memory/environment audit also begins on the MacBook. Audit the Linux machine separately for its local configuration, then use a suitable NixOS VM/test host before applying anything to the daily-use Linux installation. Keep the Linux desktop as the physical SkeinOS hardware and gaming validation target.

Do not jump directly to a universal ISO. Progress through the roadmap's staged milestones. Keep the four SkeinOS software profiles composable and separate from CPU/GPU detection and the optional AI foundation:

- `Minimal`: complete, lightweight Skein desktop and essential system utilities; no full development or gaming bundle.
- `Work/Development`: Minimal plus the existing development tools, runtimes, editors, toolchains, containers and work utilities found in the audited dotfiles profile.
- `Hybrid`: Work/Development plus Gaming, with packages/services deduplicated.
- `Gaming`: Minimal plus Steam, compatibility/32-bit graphics, controller and validated gaming tools such as Gamescope, GameMode and MangoHud where appropriate; no full development toolchain by default.

Profile choice is independent of CPU/GPU detection and independent of the Skein AI integration toggle. All four profiles support the same AI foundation, but fresh installs default it OFF. Profiles are starting configurations, not permanent restrictions; users should be able to add capabilities declaratively later without reinstalling.

### 7.0.1 How to guide the owner through the work

Do not hand the owner a giant undifferentiated task list and expect them to manage the project. After the audit, maintain a phased roadmap but guide execution one useful step at a time. For each next step, state:

1. the recommended action and why it is next;
2. which product/repository/machine it affects;
3. prerequisites and risks;
4. the exact commands or UI actions the owner should perform, where needed;
5. what the agent will implement autonomously;
6. what the owner should understand or decide;
7. how to verify success and recover if it fails.

Do not ask the owner to approve routine Skein implementation details. For Nix tasks, explain the practical system-management concept relevant to the change, but do not over-teach or require the owner to write the Nix code. Ask for explicit approval only at the protected live-host/destructive boundaries defined in document 07 and the Nix roadmap. When a genuine product or project decision is needed, ask a focused question and explain the options rather than presenting an unnecessarily large questionnaire.

Do not begin these phases until the audit report and architecture mapping are complete and reviewed.

### Phase 0 — user memory reset and current-state reconciliation

- After the read-only audit has been reviewed, run the workflow in `06-MEMORY-RESET-AND-CURRENT-STATE-RECONCILIATION.md`.
- Build the evidence-based current-status draft and obtain user confirmation.
- Present a project-by-project lifecycle decision table; wait for the owner's decisions.
- Produce a Dreaming-inspired candidate replacement memory set and exact diffs.
- Back up and apply only the exact memory/configuration changes the owner approves.
- Preserve raw session history and old memories by default. Allow project-memory deletion as an explicit per-project choice; session transcript deletion remains a separately previewed scope unless the user approves the combined native purge.

### Phase 1 — contracts and boundaries

- Define and version the minimal common task, agent capability, context, delegation, event, result, usage, session, and handoff contracts.
- Add schema validation and contract tests.
- Avoid speculative fields and broad abstractions without a current consumer.
- Document which existing Skein modules are retained, extended, or replaced.

### Phase 2 — Brain v2 foundation

- Back up/branch current Brain before migration.
- Establish stable project identity and complete index mapping.
- Reduce startup context to tiny metadata/pointers.
- Implement automatic task-start triage and selective retrieval.
- Preserve all current knowledge and provide mapping/redirects.
- Add deliberate capture proposals and handoffs.
- Retain or adjust model-free Git sync only after validating its safety and value.

### Phase 3 — Skein AI Core D0

- Implement a direct execution path through one verified adapter.
- Perform Brain preflight before runtime launch where Core controls task creation.
- Pass a bounded context bundle and explicit task envelope.
- Support result normalization and error/unsupported-capability reporting.
- Make D0 the normal/default route.

### Phase 4 — D1 assisted execution

- Add bounded child-task delegation.
- Reuse harness-native subagents when their behavior meets the Core contract.
- Add scoped context, permissions, output contracts, cancellation/timeouts where supported, and deduplication of exploration.
- Track aggregate usage across primary and child agents.

### Phase 5 — D2 orchestration

- Add validated task graphs, dependencies, optional planning, worker assignment, retry/approval policies, result consolidation, and verification.
- Keep the coordinator optional and adaptive.
- Ensure D2 demonstrates a real benefit over D0/D1 for selected task classes.

### Phase 6 — Claude Code reference adapter

- Set normal launcher behavior to direct mode.
- Make Brain skill automatic where supported; document the model-mediated limitation in standalone interactive sessions.
- Use hooks only for cheap deterministic lifecycle tasks; do not add per-prompt model calls or bulk context injection.
- Retain coordinator as opt-in/adaptive D2 workflow.
- Validate usage and behavior against the baseline.

### Phase 7 — environment hygiene and lifecycle decisions

- Implement the read-only inventory/report first.
- Integrate runtime-native diagnostics such as Claude Code `/doctor prompt-audit`, `/memory`, `/context`, and optional `/insights` where supported.
- Use the user-directed reset workflow in `06-MEMORY-RESET-AND-CURRENT-STATE-RECONCILIATION.md` to refresh active memories after owner review.
- Present a project-by-project decision table and wait for owner choices.
- Add backup/diff/approval/apply/verify/rollback flows for explicitly approved actions.
- Support explicit per-project deletion of Brain records and project-scoped runtime auto-memory. Require exact path inventory, backup, diff, and project-specific approval. If a runtime-native purge also deletes transcripts/session resume state, disclose this and obtain separate approval for that additional scope.

### Phase 8 — cross-platform and other adapters

- Preserve Skein's opt-in AI foundation and Linux/macOS native UI boundaries.
- Add further agent adapters only after auditing current client support and implementing capability negotiation.
- Keep shared contracts independent of the first adapter.

### Phase 9 — runnable macOS bootstrap artifact

- Follow `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md`.
- Build one documented macOS bootstrap entry point, preferably a shell script, that configures the existing Mac using the dotfiles Flake, nix-darwin and Home Manager.
- Support preflight, read-only check, dry-run, review of changes, explicit approval before live activation, idempotent reruns and rollback.
- Test on the declared supported Mac architecture(s), including both fresh-Nix and existing-Nix cases where applicable.
- Keep the Flake as the source of truth; the script must not duplicate configuration logic.

### Phase 10 — SkeinOS universal ISO artifact

- Build the universal ISO only after the NixOS base, Skein Linux desktop, four profiles and hardware paths are validated.
- Test live boot, installer, hardware detection, profile selection, declarative installation, first boot and recovery on the declared support matrix.
- Package the ISO separately from the macOS bootstrap and provide platform-specific installation/recovery guidance.

## 8. Required test scenarios

0. **Memory reset:** create an evidence-based current-status draft and candidate memory set; request user confirmation and project-by-project decisions; verify that no active files change before approval and that rollback is possible.

At minimum, test:

1. **Simple explanation:** D0; no coordinator; Brain triage returns skip or tiny recall.
2. **Small code edit:** D0; no worker; project instructions/source are primary.
3. **Historical decision question:** Brain retrieves one or more relevant decisions with dates/status.
4. **Resume task:** handoff is retrieved; unrelated history is not loaded.
5. **Tutoring:** direct interactive teaching; no forced delegation.
6. **Noisy investigation:** D1 may isolate log/research context; parent receives concise findings.
7. **Parallel architectural investigation:** D2 uses a task graph and independently scoped agents.
8. **Runtime lacks subagents:** graceful fallback to D0 or supported external execution; no false capability claim.
9. **Brain unavailable:** task continues with current repository context and reports the limitation only if relevant.
10. **AI foundation disabled:** no Skein-managed AI UI/adapters/background activity; user data and third-party clients remain untouched.
11. **Nix-managed toggle:** changes are reviewable and require explicit apply approval.
12. **Secrets/permissions:** no credential leakage; no implicit root; child scopes do not widen parent permissions.
13. **Usage comparison:** aggregate usage includes planner/workers/retries whenever reported.

## 9. Acceptance criteria

The work is not complete until:

- Skein AI Core remains the single orchestration authority.
- Brain is independently usable and automatically consulted with selective retrieval.
- Stable project identity is implemented without losing existing records.
- Plain/direct execution is the default for Claude Code.
- Coordinator use is optional/adaptive and measurably helpful for D2 tasks.
- D0/D1/D2 behavior is documented and tested independently of Claude-specific concepts.
- Agent adapters report capabilities honestly and degrade gracefully.
- Shared skills/instructions remain portable and non-destructive.
- Linux/macOS and AI opt-in constraints from the parent Skein specification remain intact.
- Security, usage accounting, lifecycle, and rollback are tested.
- Documentation distinguishes implemented features from planned or unsupported capabilities.
- A user-directed current-state reset can reconcile current memory and can delete individually selected project memories after explicit approval; raw session history and project status are not silently changed.

## 10. Change management and safety

- The initial audit is read-only. No settings, memories, Brain records, project registrations, skills, hooks, plugins, MCP servers, sessions, or repositories may be changed. The subsequent memory reset is a separate approved phase: draft first, ask about every project, show diffs, then apply only approved changes.
- Project inactivity is only a signal. Ask the owner what to do with each project recommended for change.
- Prefer reversible disable/archive actions when they meet the owner's goal, but do not block owner-approved deletion. A `delete-project-memory` decision authorizes deletion only of the exact Brain and project-scoped runtime memory stores listed in the reviewed plan; it does not authorize deletion of the source repository or working directory.
- Never run `claude purge --all`, `claude purge --yes`, broad recursive deletion, or equivalent automated cleanup. For a selected Claude project, first show `claude purge <path> --dry-run`. Explain every affected data class, including auto-memory and any local session resume/rewind/transcript history. Obtain explicit project-specific approval for the exact combined scope before running the interactive purge. If the owner wants memory deleted but session history retained, use a narrower documented mechanism or stop and explain that the native purge is broader than requested.
- After approved project-memory deletion, remove its records from active Brain indexes, project registries, aliases, topic indexes, and retrieval paths; do not leave a searchable tombstone or archived copy unless the owner selected archive instead. Keep any transaction backup outside active memory/retrieval, and disclose its location and retention. Offer permanent removal of that backup as a separate explicit choice.
- Never delete global Claude files such as credentials, settings, or the plugins directory as a generic cleanup step.

- Work in small, reviewable commits/patches.
- Do not delete, flatten, or rewrite Brain data without a verified backup and explicit approval. Owner-approved `delete-project-memory` is an allowed operation; its scope must be limited to the selected project's memory records and documented cross-references.
- Do not replace working Skein UI or existing macOS tools without a documented rationale and approval.
- Do not switch the user's active NixOS/nix-darwin configuration or perform destructive host operations without explicit approval.
- Do not install agent clients, authenticate providers, download local models, enable MCP servers, or grant broad permissions without explicit user consent.
- Do not print or commit credentials.
- At each phase, report changed files, validation results, remaining risks, and rollback steps.
- If an implementation requirement is ambiguous or conflicts with the parent spec, stop that part and report options rather than silently inventing a new product decision.

### Final installation artifact acceptance

- A universal SkeinOS ISO is built and tested on the declared Linux support matrix.
- A single documented macOS bootstrap entry point is implemented, versioned and run-tested on the supported Mac architecture(s).
- The macOS script supports read-only preflight and dry-run, detects existing Nix/configuration, preserves local changes, and requires explicit approval before nix-darwin activation.
- The macOS script is idempotent and has a verified backup/rollback path.
- Release documentation, checksums/integrity metadata and platform-specific setup/recovery instructions exist for both outputs.
- The ISO and macOS bootstrap have independent acceptance status; neither can be inferred complete from the other.

## 11. First response expected from the coding agent

The first response must be the audit plan and repository inventory approach. The agent must demonstrate that it understands the product north star in `09-SKEINOS-PRODUCT-VISION.md`, including the distinction between Skein and SkeinOS and the four installer profiles. Start the work on the MacBook, the owner's primary development workstation. After inspection, return the audit deliverables in Section 5, including the user-status draft and reset proposal. Also explain the separation between Skein product engineering and SkeinOS/Nix learning, confirm the four installer profile meanings, and provide a practical next-step roadmap that distinguishes the Mac-first primary environment audit and Home Manager/nix-darwin learning sequence from the later Linux-specific physical validation work. The report must inventory the Linux machine separately and identify local Claude state that is not shared with the Mac. End with one recommended immediate next action, exact instructions/commands where applicable, what the owner needs to decide or learn, and how to verify/roll back; do not dump every future task as an immediate to-do list. **Do not modify files during the initial audit.** Do not replace active memories or alter project lifecycle/configuration until the owner has reviewed the report, confirmed current status, decided what to do with every affected project, and approved exact diffs. End with a proposed sequence of small implementation pull requests/commits and the exact first implementation slice for owner review.
