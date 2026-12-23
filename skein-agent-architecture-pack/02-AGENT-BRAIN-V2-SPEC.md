# Agent Brain v2 Specification

**Document type:** Knowledge and memory system specification  
**Status:** Proposed target architecture; preserve and audit existing data before migration  
**Integrates with:** Skein AI Core (optional consumer), any compatible agent, direct human use  
**Related documents:** `01-SKEIN-AI-CORE-ORCHESTRATION-SPEC.md`, `03-CLAUDE-CODE-REFERENCE-ADAPTER.md`

---

## Machine deployment context

The MacBook is the owner's primary development workstation and the starting point for this project. The Linux desktop remains a first-class Linux runtime and physical SkeinOS validation target. Keep the architecture and stored knowledge machine-independent; treat local Claude/runtime state as machine-specific and reconcile each host separately. This deployment context must not introduce platform-specific assumptions into shared Brain or orchestration contracts.

## 1. Purpose

Define Agent Brain as a portable, independently usable, Git-backed knowledge system for the user's projects and agent workflows.

Brain exists to preserve durable knowledge that cannot be reliably reconstructed from the current source tree alone: decisions and their reasoning, project context, cross-project discoveries, known constraints, and concise task handoffs.

Brain is not an agent runtime, coordinator, task scheduler, source-code mirror, conversation archive, or mandatory service. It should make agents more context-aware without forcing them to ingest a large repository on every task.

## 2. Design principles

1. **Knowledge, not activity:** Store durable decisions and useful discoveries, not every action, prompt, commit, or tool call.
2. **Automatic consultation, selective retrieval:** Every new top-level task gets a lightweight Brain triage. Only relevant records are read.
3. **Small by default:** Keep always-loaded pointers and indexes small; retrieve detail progressively.
4. **Git-first and human-readable:** Markdown and simple metadata remain the canonical source of truth.
5. **Agent-agnostic:** No Claude-specific path, memory format, skill mechanism, or runtime is required by the canonical Brain data model.
6. **Project-aware:** Stable project identity must survive renames, repository transfers, and multiple checkouts.
7. **Provenance and freshness:** Records carry dates, source context, status, and relationships where useful.
8. **No silent memory mutation:** Capture is deliberate and approval-controlled by default.
9. **Current source wins for current facts:** Brain records historical reasoning; current repositories define current implementation.
10. **Simple retrieval first:** Use index/search/filesystem tools before adding embeddings, a database, or an MCP server.

## 3. Responsibilities and boundaries

### Brain owns

- stable project identity and repository aliases;
- project briefs and durable project context;
- decision records and their rationale;
- reusable cross-project technical knowledge;
- topic notes and references;
- concise session handoffs and resume metadata;
- retrieval and capture semantics;
- integrity checks, migration, archive policy, and project/memory hygiene reporting.

### Brain does not own

- agent registration, selection, launching, or scheduling;
- D0/D1/D2 execution policy;
- model/provider configuration or credentials;
- live task orchestration or worker status;
- current code/documentation that already exists in the project repository;
- raw conversation dumps or a duplicate Git commit log.

Skein AI Core may consume Brain through a connector. Other tools and agents may use Brain independently through the same logical operations. Brain MUST NOT require Skein to function.

## 4. Canonical storage model

The existing repository must be audited before changing its layout. The following is a target model, not an instruction to delete or rename existing files immediately.

```text
Brain/
├── README.md
├── INDEX.md
├── schema/                     # optional metadata/schema documentation
├── projects/
│   └── <stable-project-id>/
│       ├── project.yml         # identity and repository aliases
│       ├── brief.md            # concise durable/current orientation
│       ├── decisions/
│       │   └── <decision-id>.md
│       ├── topics/
│       │   └── <topic>.md
│       └── handoffs/           # optional, if project-scoped
├── knowledge/
│   ├── engineering/
│   ├── architecture/
│   └── infrastructure/
├── sessions/
│   └── <session-id>.md
└── archive/
```

Do not move everything to this layout automatically. During migration, preserve existing content, maintain redirects/aliases where useful, and document mapping from old files (`state.md`, `decisions.md`, `log.md`, topic pages, auto-memory mirrors, or existing folders) to the target model.

### 4.1 INDEX.md

The index is a compact directory, not an encyclopedia. It SHOULD contain:

- the purpose and usage of Brain;
- project IDs and human-readable names;
- repository aliases and pointers to project briefs;
- links to major knowledge areas;
- brief retrieval hints.

It MUST be complete enough to locate all active projects and MUST NOT contain long project histories or full decisions.

### 4.2 Project identity

Each project needs a stable identifier independent of its current remote URL or local folder name.

Illustrative metadata:

```yaml
schema_version: "1.0"
id: "acme-planner"
name: "Planner"
status: "active"
repositories:
  - host: "git.example.com"
    path: "Acme/planner"
local_aliases:
  - "planner-hub"
related_projects: []
```

The exact fields must be validated during the audit. A repository may have multiple remotes, forks, mirrors, or checkouts. Identity resolution SHOULD use explicit metadata/aliases first, then a verified remote mapping. Folder-name fallback alone is insufficient for a confident cross-project match.

### 4.3 Project brief

The brief SHOULD be short (target 10–15 lines; no arbitrary truncation of meaningful content). Include only:

- what the project is;
- current durable direction/status;
- important constraints;
- current unresolved question, if still valid;
- links to current project docs and decisions.

Do not duplicate the README, architecture documentation, source files, task board, or recent Git history. Do not treat a brief as the canonical source for volatile implementation details.

### 4.4 Decision records

Each significant decision SHOULD be independently addressable and include:

- stable ID and title;
- date created/updated;
- status (`proposed`, `accepted`, `superseded`, `rejected`);
- scope (project or cross-project);
- context/problem;
- decision;
- rationale and considered alternatives when useful;
- consequences/trade-offs;
- related records and current implementation references.

When a decision changes, do not silently rewrite history. Mark the old record superseded and link to the replacement.

### 4.5 Knowledge/topic records

Use topic pages for reusable discoveries, conventions, explanations, and references that are likely to be useful again. Separate general engineering knowledge from a single project's decisions. Avoid storing generic facts that can be cheaply looked up or are already documented in an authoritative source.

### 4.6 Session handoffs

A handoff is an operational snapshot for resuming a task, not a permanent decision record. It SHOULD contain:

- objective;
- current state/progress;
- changed files or artifact references;
- decisions made during the task;
- blockers and unverified assumptions;
- tests/checks run;
- next concrete steps;
- project/session identifiers and date.

A handoff can expire or be archived. Promote durable discoveries into decision/knowledge records separately.

### 4.7 Logs and archives

Do not use a model-written activity log as a substitute for Git. If an existing `log.md` has useful historical annotations, preserve and archive it during migration. Do not duplicate every commit, push, tool call, or file edit as Brain knowledge.

Archives must remain searchable or discoverable through an index, but should not be retrieved by default.

## 5. Automatic consultation lifecycle

### 5.1 Requirement

Brain MUST be consulted automatically at the beginning of every new top-level task. The consultation begins with a lightweight triage operation; it does not mean reading all Brain files or invoking an expensive model call.

### 5.2 Task boundary

A new task is a distinct objective, a project switch, an explicit resume/recall request, or a materially changed task. Ordinary follow-up questions and intermediate steps within the same task MUST NOT trigger a full new retrieval cycle.

The runtime integration should track the active task/session where possible. If it cannot confidently determine a boundary, prefer a cheap triage or reuse current task context rather than broad retrieval.

### 5.3 Triage inputs

Use available, non-secret metadata:

- user request/objective;
- current working directory and repository identity;
- explicit project selection;
- active session/handoff identifier if supplied;
- known project aliases.

Do not upload or persist entire prompts merely to classify a task. Do not infer an identity when repository mapping is ambiguous.

### 5.4 Triage outcomes

The operation returns one of:

- `skip`: no historical Brain records are likely to improve the task;
- `retrieve`: return a small set of relevant records;
- `ambiguous`: project or topic is uncertain; ask only when the ambiguity materially affects the work, otherwise continue without cross-project recall;
- `unavailable`: Brain cannot be reached; continue using current project context.

The agent should not announce every successful lightweight triage. It should report missing or conflicting context only when that affects the result.

### 5.5 Retrieval sequence

1. Resolve project identity.
2. Read the compact index or project pointer.
3. Search relevant titles/keywords/topics/decisions.
4. Read only the most relevant records.
5. Check dates/status and relationships.
6. Compare historical claims with current project files when the task concerns current implementation.
7. Return concise findings with source paths and dates.

No automatic whole-repository ingestion. No broad `cat` of all project states. No fixed list of the latest N decisions regardless of relevance.

## 6. Retrieval semantics and precedence

### 6.1 Source-of-truth precedence

1. Explicit current user request and constraints.
2. Current repository source and current project documentation for implementation facts.
3. Current project instructions and configuration.
4. Relevant accepted Brain decisions for historical intent/rationale.
5. Relevant knowledge/topic notes.
6. Session handoff for work continuity.
7. Client-native auto-memory, subject to freshness and duplication checks.

Brain is not allowed to override explicit current instructions or current source code. If a historical decision conflicts with the implementation, report the discrepancy rather than silently choosing one.

### 6.2 Relevance and freshness

Prefer records matching the project ID, task terms, component, and decision status. Accepted decisions are stronger evidence of historical intent than draft notes, but still may be superseded. Dates matter. A project brief is not proof that the code currently behaves as described.

### 6.3 Retrieval output

A retrieval result SHOULD include:

- concise findings;
- source paths/record IDs;
- dates and decision status;
- confidence or ambiguity;
- conflicts/staleness warnings;
- a reason each item is relevant.

It SHOULD NOT copy full documents into the active context unless the task needs the detail.

## 7. Capture and memory-writing policy

### 7.1 Default policy

Capture MUST be deliberate. The default is to propose durable knowledge and obtain user approval before writing it to canonical Brain records. A user-configured policy may allow narrowly scoped automatic capture later, but it must be explicit, auditable, and reversible.

### 7.2 Capture candidates

Good candidates:

- accepted architectural or product decisions and their rationale;
- a technical discovery that is non-obvious and likely to recur;
- a constraint or convention that affects future work;
- a cross-project pattern or reusable playbook;
- a meaningful project status change that will matter in later sessions;
- a concise handoff when the user asks to pause/resume or a task reaches a natural stopping point.

Do not capture by default:

- every commit, push, pull, file edit, or test run;
- transient thoughts and unaccepted proposals;
- full conversation transcripts;
- information already present in current documentation;
- credentials, secrets, private tokens, or unnecessary personal data;
- temporary tool output or large logs.

### 7.3 Capture workflow

1. Detect a candidate.
2. Explain briefly why it is durable/useful.
3. Identify the target record and proposed change.
4. Check for duplicates and conflicts.
5. Present the proposed content or concise diff.
6. Obtain approval under the default policy.
7. Write a structured record and update indexes/links.
8. Validate links/schema and report the exact files changed.

The system must never claim a capture succeeded before the write and validation complete.

## 8. Client-native memory integration

Client auto-memory (for example, an agent's own repository-scoped memory) may continue to exist as a lightweight execution convenience. It is not the canonical cross-agent Brain.

Rules:

- do not duplicate global preferences, project decisions, and session notes across every memory mechanism;
- do not blindly symlink or synchronize a client-specific memory directory into Brain without auditing content, ownership, and duplication;
- client-specific memory may retain small runtime observations/corrections;
- durable cross-agent knowledge belongs in Brain;
- provide an adapter/migration path if client memory contains valuable unique data;
- never assume all clients expose auto-memory or equivalent functionality.

## 9. Retrieval implementation strategy

Start with simple, inspectable tools:

- filesystem reads;
- a maintained `INDEX.md`;
- `ripgrep`/grep or equivalent lexical search;
- a small deterministic project identity resolver;
- optional frontmatter/YAML metadata validation.

Do not introduce a vector database, embeddings, hosted search service, or RAG framework until repeatable evaluation shows that index-plus-search fails on actual Brain queries. If embeddings are later added, Markdown remains the canonical source and every result must cite the original record.

MCP MAY expose Brain operations to compatible agents, but MCP is an adapter/transport, not Brain's storage model or a requirement for local use. A CLI/library interface may be simpler. The logical operations should remain transport-independent:

- `discover` — return index/project pointers;
- `resolve_project` — resolve a stable project identity;
- `triage` — decide skip/retrieve/ambiguous/unavailable;
- `retrieve` — return bounded relevant records;
- `propose_capture` — prepare a candidate change;
- `apply_capture` — apply an approved proposal;
- `create_handoff` — write a resumable state record;
- `resume` — retrieve the handoff and relevant durable context;
- `lint` — validate integrity, links, metadata, duplicates and orphans.

These are logical operations; names and transport are not frozen until audit and prototype.

## 10. Git synchronization and concurrency

Preserve useful existing model-free synchronization, but audit exactly what each hook/script does before changing it.

Requirements:

- do not invoke an LLM merely to sync Git;
- avoid frequent commits for generated noise;
- avoid recording the same event both in Git and a model-written activity log;
- handle concurrent changes and merge conflicts safely;
- do not silently discard local edits;
- keep credentials out of scripts, remotes, logs, and Brain content;
- respect the user's existing push/sync policy;
- make sync failures visible without blocking unrelated work unnecessarily.

The canonical repository must remain usable offline. Synchronization is a transport/backup behavior, not a prerequisite for retrieval.

## 11. Migration requirements

Migration MUST begin with an inventory and backup/branch. No destructive changes in the first audit.

Audit at minimum:

- current directory layout and all project folders;
- `INDEX.md` completeness;
- state/brief sizes and truncation behavior;
- decisions, topics, logs, archives and duplicates;
- project slug/remote identity rules;
- hooks/scripts that read/write/sync Brain;
- client auto-memory and symlinks;
- all consumers and startup injection paths.

Produce a mapping table for each existing record: keep, migrate, merge, archive, or retire. Preserve source links and original content. Do not silently drop records.

Possible migration mapping (must be validated against actual contents):

| Existing content | Target treatment |
|---|---|
| `INDEX.md` | Rebuild as complete compact directory, preserving old links where possible |
| `state.md` | Distill into `brief.md`; preserve old version in archive/history |
| `decisions.md` | Split into individual records only if useful; otherwise keep a valid decision index |
| `topics/` | Preserve and normalize metadata/links |
| `log.md` | Retain valuable annotations; stop duplicating raw Git activity |
| coordinator/task folders | Convert useful continuation state into session handoffs; archive transient material |
| client auto-memory | Keep runtime-only observations locally; migrate durable unique items after review |

## 12. Quality and acceptance criteria

### Automatic consultation

- Every new top-level task triggers a lightweight Brain triage through the selected runtime/integration path.
- The triage can return `skip` without reading project records.
- Follow-up messages do not repeatedly retrieve the same Brain content.
- A new project/task or explicit resume triggers the appropriate new lookup.
- If a runtime lacks automatic invocation facilities, its adapter or the host workflow performs the preflight where possible; the limitation is documented rather than claiming a guarantee it cannot provide.

### Selective retrieval

- Simple localized edits do not load unrelated Brain material.
- Historical architecture questions retrieve relevant accepted decisions and source paths.
- Cross-project design questions can retrieve applicable shared knowledge without dumping all projects.
- Ambiguous project identity never silently selects an unrelated project.
- Stale/superseded decisions are identified.

### Capture

- No raw conversation is automatically written to canonical Brain.
- Capture proposals are deduplicated and approval-controlled by default.
- Approved changes update indexes/links and preserve history.
- Secrets and unnecessary personal data are rejected.

### Integrity

- All active projects are indexed.
- Every active project has a stable ID and explicit repository aliases where applicable.
- Links resolve or are reported.
- Oversized content is not silently truncated; linter reports it.
- Concurrent sync cannot silently lose work.

### Portability

- Brain can be used without Skein, MCP, Claude Code, or any specific agent.
- At least one CLI/filesystem retrieval path exists.
- Skein Core and Claude adapter consume the same logical operations.

## 13. Rollout sequence

1. Audit and backup current Brain and all integrations.
2. Build inventory, project identity map, duplication analysis, and loading/write-path diagram.
3. Remove or disable bulk auto-injection only after confirming equivalent project discovery remains.
4. Implement stable identity and compact index/brief migration with backward compatibility.
5. Implement deterministic lightweight triage and selective recall.
6. Implement deliberate capture proposals and handoffs.
7. Add Skein Core connector and client-specific adapters.
8. Measure recall usefulness, retrieval overhead, and task quality on representative tasks.

## 14. Non-goals

- Rewriting the Brain repository from scratch.
- Automatically saving every conversation or tool action.
- Replacing Git/Markdown with a database by default.
- Requiring embeddings, vector search, MCP, or a resident daemon.
- Making Brain dependent on Skein.
- Treating historical notes as authoritative current implementation facts.

## 15. Project and knowledge hygiene

Brain MUST support a read-only audit of its own knowledge and project registry as part of the wider environment-hygiene workflow defined in `05-ENVIRONMENT-HYGIENE-AND-PROJECT-LIFECYCLE-AUDIT.md`.

The Brain audit SHOULD detect:

- projects missing from `INDEX.md` or duplicated under multiple identities;
- unresolved repository aliases, stale local paths, missing project folders, and likely rename/merge relationships;
- project briefs that are oversized, stale, or duplicating repository documentation;
- duplicate, conflicting, superseded, or unsupported memory records;
- broken links, orphan topic pages, missing decision references, and handoffs with no clear project/session association;
- facts that are likely derivable from current source code rather than worth preserving as durable memory;
- records lacking dates, provenance, scope, or status where those fields are needed to judge freshness.

Each finding MUST identify the exact record/path, evidence, confidence, and a proposed treatment (`keep`, `edit`, `merge`, `mark dormant`, `archive`, `retire`, `delete-project-memory`, or `unknown`). Do not delete, move, rewrite, or change the status of records during a read-only audit. An owner-approved `delete-project-memory` operation is supported after the audit, with an exact deletion manifest and verified backup.

### 15.1 Project lifecycle metadata

Brain project metadata SHOULD distinguish the owner-confirmed lifecycle status from an audit's inferred activity classification. For example:

- owner status: `active`, `dormant`, `archived`, `merged`, or `unknown`;
- audit classification: `active-evidence`, `dormant-candidate`, `missing-path`, `duplicate-identity`, `merged-or-renamed-candidate`, `orphaned-config`, or `unknown`.

Never overwrite an owner-confirmed status based only on low recent activity. Preserve aliases and redirect/tombstone records when a project is archived or merged so old decisions remain discoverable.

### 15.2 Archive, retirement, and deletion

Archiving a Brain project is a reversible knowledge-lifecycle operation, not deletion. It SHOULD preserve the original records and metadata, add an archive marker/date/reason, retain a stable identity or redirect, and remove the project from default active-project suggestions/retrieval unless explicitly requested.

`delete-project-memory` is a distinct, supported, owner-authorized operation. After explicit project-specific approval, it MUST remove the selected project's canonical Brain records (brief, state, decisions, topics, handoffs, logs, project metadata, aliases/redirects, and archived copies) from active Brain storage, indexes, and retrieval paths. It MUST also remove or revise cross-project references according to a reviewed diff so the deleted project is not indirectly reintroduced through global summaries or another project's notes. Do not leave a searchable tombstone or archive entry for a project explicitly selected for deletion unless the owner separately requests one.

Before deletion, create a private transaction backup outside the Brain repository's searchable/indexed paths. This backup exists only for rollback and must not be mounted, indexed, or retrieved as active knowledge. Disclose its path and ask whether to retain it after verification or permanently destroy it. Never commit the backup to the Brain Git repository.

Brain owns deletion of canonical Brain records only. Runtime adapters own runtime auto-memory and session-history deletion through their documented interfaces. Session transcripts, prompt history, resume/rewind state, project instructions, configuration, source repositories, and working directories are separate scopes and MUST NOT be deleted by a Brain-only memory deletion.

Retiring individual memories follows the capture/approval principles in Section 7. Duplicate facts may be proposed for merge, but the original material must remain recoverable until the user approves the consolidation and the migration is verified.

### 15.3 Explicit owner decision

For each project proposed for dormancy, archive, merge, memory deletion, or runtime purge, present its identity, activity evidence, exact Brain records affected, external runtime data affected, confidence, and options. Ask the owner what to do with that project. `No decision` is a valid outcome and means leave it unchanged.

Brain MUST NOT infer consent from inactivity, a missing path, a stale memory timestamp, or a broad request to reduce bloat. Once the owner explicitly selects `delete-project-memory` for a named project and approves the deletion manifest, Brain MAY delete its canonical records as specified above. Brain MUST NOT perform runtime-specific session purge or change external agent settings itself; those actions belong to the runtime adapter and require the matching approval scope.


### 15.4 Current-state profile and memory reset

Brain MUST support a dated, user-approved current-state profile distinct from durable preferences, project briefs, and historical session records. The reset/reconciliation process is specified in `06-MEMORY-RESET-AND-CURRENT-STATE-RECONCILIATION.md`.

The profile MUST distinguish `confirmed-current`, `verified-current`, `historical`, `inferred`, `unknown`, and `superseded` facts, with provenance and review dates for volatile facts. It must not promote old transcript statements to current status without user confirmation or a current authoritative source.

A reset MUST create a candidate profile and candidate memory tree separately from active storage. Preserve the previous memory set in a private transaction backup before applying approved changes. Keep raw session history separate from derived memory. Do not automatically delete histories or old project records; however, the user MAY explicitly select projects for `delete-project-memory` and approve the exact records/runtime stores to remove.

For projects, owner-confirmed lifecycle status is authoritative. The user must be asked what to do with every project proposed for dormancy, archive, merge, disablement, memory deletion, or runtime purge. `No decision` means leave it unchanged. An approved deletion removes the project from active and archived memory retrieval; the source repository and project instructions remain untouched unless separately approved.


## 16. Product taxonomy and current-state context

Brain project identity and current-state profiles MUST distinguish these related but separate workstreams:

- **Skein:** cross-platform desktop product and design system. Linux uses Hyprland + Quickshell/QML; macOS uses native integrations. Its product development is agent-led; the owner directs product goals and does not require QML/Quickshell tutoring.
- **SkeinOS:** future NixOS distribution built around Skein. Its work includes NixOS, host hardware, composable profiles, installer, universal ISO, recovery and releases. The owner wants practical Nix/NixOS system-management knowledge while the agent engineers it.
- **Dotfiles:** personal Nix Flake, host configurations, Home Manager, nix-darwin, user tools and shared configuration. It is the main practical Nix learning/workspace repository.
- **Agent Brain:** independent durable knowledge system; it must not be conflated with Skein's product memory or runtime-native auto-memory.
- **Skein AI Core:** agent-management/orchestration capability within Skein's AI architecture, not a separate competing product.

When summarizing current project status, keep the above separate even when they share repositories, milestones or terminology. A status change in one must not automatically imply a status change in another. Record cross-project dependencies explicitly.

Brain may store the four SkeinOS installer profiles as project knowledge, but MUST preserve their exact semantics from the parent product specification:

| Profile | Meaning |
|---|---|
| `Minimal` | Complete, lightweight Skein desktop and essential utilities; excludes full development and gaming bundles. |
| `Work/Development` | Minimal plus the existing development toolchains, runtimes, editors, containers and work tools established by the actual dotfiles audit. |
| `Hybrid` | Work/Development plus Gaming, with duplicate packages/services deduplicated. |
| `Gaming` | Minimal plus gaming stack and validated compatibility/tools; excludes the full development bundle by default. |

Profile is a software starting point. CPU/GPU detection is a separate axis, and the optional Skein AI foundation is a third independent setting. All profiles support AI, but fresh installs default AI OFF. Do not store an inferred profile selection as confirmed unless the owner or actual host configuration establishes it.

For the Nix learning status, record practical capabilities (for example: can locate a Home Manager option, add/remove a package, evaluate a Flake, review a diff, apply a rebuild, inspect generations, and roll back) rather than assuming the owner wants mastery of the Nix language. See `NIX_LEARNING_AND_MIGRATION_ROADMAP.md`.
