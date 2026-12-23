# Skein AI Core & Agent Orchestration Specification

**Document type:** Architecture specification  
**Status:** Proposed target architecture; implementation must begin with an audit  
**Parent product specification:** `SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md`  
**Related documents:** `02-AGENT-BRAIN-V2-SPEC.md`, `03-CLAUDE-CODE-REFERENCE-ADAPTER.md`

---

## Machine deployment context

The MacBook is the owner's primary development workstation and the starting point for this project. The Linux desktop remains a first-class Linux runtime and physical SkeinOS validation target. Keep the architecture and stored knowledge machine-independent; treat local Claude/runtime state as machine-specific and reconcile each host separately. This deployment context must not introduce platform-specific assumptions into shared Brain or orchestration contracts.

## 1. Purpose

Define the platform-independent agent-management and orchestration architecture within **Skein AI Core**. The design must work across different agent harnesses, model providers, operating systems, and execution capabilities without making one vendor's configuration format or runtime API the system's source of truth.

This specification extends the existing Skein product direction. It does not replace it. The parent product specification already defines Skein AI Core as the shared cross-platform component for configuration/schema, agent and skill metadata, adapter contracts, common operations, and an on-demand CLI/API. This document adds the missing task-execution, delegation, context-allocation, lifecycle, and usage-accounting policy.

## 2. Normative language and authority

The terms **MUST**, **MUST NOT**, **SHOULD**, **SHOULD NOT**, and **MAY** express requirement strength.

Authority order:

1. User-approved product decisions and the parent Skein product specification.
2. This specification and the Agent Brain specification.
3. Runtime-specific adapter specifications.
4. Individual client defaults and conventions.

If a lower-level document conflicts with the parent product specification, do not silently reconcile it. Report the conflict and propose a resolution. The repository audit determines what currently exists; this document describes a target, not proof of implementation.

## 3. Product principles

1. **Agent-agnostic:** Core policy and contracts MUST NOT depend on Claude Code, Codex, OpenCode, Gemini CLI, Cursor, or any single harness.
2. **Provider-neutral:** A harness, model provider, model, subscription/account, tool server, and local inference runtime are distinct entities.
3. **Direct by default:** One capable agent should handle ordinary work without mandatory planning, coordination, or delegation.
4. **Delegate for a reason:** Delegation is justified by parallelism, specialization, context isolation, independent verification, or a measurable quality/time benefit.
5. **Optimize total work:** Measure aggregate model/token/cost usage across all agents and retries, not merely the primary agent's context window.
6. **Context is explicit:** Every task has a bounded context plan and provenance. Do not indiscriminately pass entire histories or repositories to workers.
7. **Capabilities before assumptions:** Runtime features are negotiated. Unsupported capabilities degrade gracefully.
8. **User control:** The user can inspect, override, cancel, approve, and constrain execution where supported.
9. **Secure by default:** Least privilege, no implicit root, no secrets in prompts or logs, and explicit approval for sensitive actions.
10. **Lightweight:** Prefer a library/on-demand CLI and event-driven behavior. Do not introduce a permanent daemon or high-frequency polling without a demonstrated need.
11. **Portable skills:** Use the Agent Skills format as the baseline for reusable capabilities. Skills are not a substitute for task/orchestration contracts.
12. **Cross-platform:** Linux and macOS share contracts and policies while using platform-native presentation and integration mechanisms.

## 4. Responsibility boundaries

### 4.1 Skein

Owns the desktop product experience: Linux Quickshell surfaces, native macOS surfaces, settings, task visibility, user interactions, and shared design language.

### 4.2 Skein AI Core

Owns:

- agent/harness discovery metadata and registry;
- capability negotiation;
- common task, context, delegation, event, result, and usage contracts;
- D0/D1/D2 execution policy;
- task graph and orchestration lifecycle;
- routing and resource/budget policy;
- skill catalog metadata and supported deployment/integration operations;
- Brain connector contract and session-continuity integration;
- an on-demand CLI/API and library boundary where appropriate.

Core does **not** implement model inference, own provider credentials, or silently grant host privileges.

### 4.3 Agent Brain

Owns durable knowledge, project identity, decisions, retrieval, capture, and handoffs. It remains independently usable and MUST NOT depend on Skein to read or maintain its canonical data. See the Brain specification.

### 4.4 Runtime adapters

Own translation between Core contracts and a specific harness/runtime. They report supported capabilities, launch or attach to sessions, pass scoped context, receive events/results, cancel work where supported, and report usage where available.

An adapter MUST NOT silently redefine Core policy. Runtime-specific differences belong in adapter metadata and documented capability limitations.

### 4.5 Dotfiles / Home Manager

Own deployment of shared user instructions, personal skills, and per-client path/configuration adapters. They do not become the canonical store for orchestration policy.

### 4.6 SkeinOS

Owns the NixOS distribution and host-level concerns: NixOS base, boot, kernel, firmware, drivers, CPU/GPU hardware modules, networking, audio, system services, composable installer profiles, universal ISO, recovery, and release lifecycle. Skein AI Core can request a supported operation, but system-level execution must remain behind an explicit, approved host boundary.

SkeinOS is built around Skein; it is not the same product as Skein. Skein remains independently usable on supported Linux distributions and macOS.

### 4.7 Product autonomy and owner learning boundary

The Core's policies and user-facing workflow must preserve the distinct responsibilities defined in `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md`:

- For **Skein desktop engineering**, the agent should exercise high implementation autonomy across QML/Quickshell, UX, visual design, shared functionality, tests and refactoring within the owner-approved product direction. The owner is not required to learn those implementation technologies.
- For **SkeinOS and dotfiles/Nix work**, the agent should also implement efficiently, but it must teach practical system-management literacy as changes are made: where configuration lives, which layer owns it, how to change packages/options, how to evaluate/build/apply, and how to recover. It should not turn this into an academic Nix-language course.
- Learning/teaching preference is separate from execution mode. A task may be D0/direct and still include a concise Nix explanation. A complex Skein task may be D2 without becoming a tutorial.
- Core must preserve approval gates for live system switches, boot/storage/encryption/network changes, destructive actions, privilege escalation and other high-impact host changes. Writing a candidate Nix file or building/evaluating in a VM does not itself require the same approval as applying it to the active host.

Core SHOULD expose task metadata or interaction preferences that allow a runtime to distinguish `implementation autonomy` from `explanation depth`, without creating an unnecessary extra orchestration mode.

## 5. Terminology

- **Agent harness/runtime:** An application or CLI that hosts an agent loop and exposes some combination of instructions, tools, sessions, subagents, events, and usage.
- **Provider:** A service or local inference backend that serves a model.
- **Model:** A particular model identifier/version selected through a provider or runtime.
- **Agent:** A configured executable participant using a harness and model/provider configuration.
- **Agent role:** A task-scoped responsibility such as primary, researcher, implementer, reviewer, or planner. A role is not a product or runtime.
- **Skill:** A reusable, discoverable capability/instruction bundle, based on the portable Agent Skills format.
- **Task:** A user- or system-requested unit of work with constraints, context, budget, and expected result.
- **Task graph:** A set of tasks with dependencies and execution constraints.
- **Context bundle:** The bounded, provenance-bearing information made available to an agent for a task.
- **Session:** A continuing interaction/work context with a runtime, project, and lifecycle state.
- **Handoff:** A concise state record sufficient to resume work without replaying the full conversation.

## 6. High-level architecture

```text
Skein Linux UI / Skein macOS UI / CLI
                 |
                 v
            Skein AI Core
  +----------------------------------+
  | Agent Registry & Capabilities    |
  | Task Intake & Policy Router      |
  | D0 / D1 / D2 Orchestration       |
  | Context Planner & Brain Connector|
  | Skill Catalog & Integrations     |
  | Event / Session / Handoff Store  |
  | Budget & Usage Accounting        |
  +----------------------------------+
        |          |          |
        v          v          v
   Runtime A   Runtime B   Runtime C ...
        |          |          |
        +----------+----------+
                   |
             Brain connector
                   |
             Agent Brain
```

The diagram expresses logical responsibilities. It does not prescribe a process topology. Core SHOULD start as a library and/or on-demand CLI. If the desktop requires a resident component for concurrent tasks or live events, the audit must justify its lifecycle, resource use, permissions, and shutdown behavior before implementation.

## 7. Common contracts

Contracts MUST be versioned and serialized independently of a specific agent. JSON Schema is a reasonable initial representation, but the implementation audit may recommend another language-neutral schema format. Keep schemas small, documented, and backward-compatible where practical.

### 7.1 Required contract families

| Contract | Minimum responsibility |
|---|---|
| `AgentDescriptor` | Runtime identity and capabilities |
| `TaskEnvelope` | Objective, project, constraints, mode, context and expected output |
| `ContextBundle` | Bounded content/references with provenance and access policy |
| `DelegationRequest` | Child task, parent link, input references, output contract and budget |
| `TaskEvent` | Lifecycle/progress/approval/status events |
| `TaskResult` | Outcome, summary, artifacts, verification, limitations and usage |
| `UsageRecord` | Per-call/per-task measurable resource use, including unknown fields |
| `SessionRecord` | Session identity, runtime binding and resumable state |
| `HandoffRecord` | Objective, progress, decisions, blockers, next steps and references |

### 7.2 Task envelope — illustrative shape

This is a conceptual example, not a frozen API:

```yaml
schema_version: "1.0"
task:
  id: "task-unique-id"
  objective: "Implement the requested feature"
  project:
    id: "stable-project-id"
    repository: "optional/repo"
    working_directory: "/path/to/checkout"
  requested_mode: "auto" # auto | direct | assisted | orchestrated
  constraints:
    - "Follow the current project architecture"
  context_policy:
    brain: "automatic"
    project_instructions: "required"
    include_session_history: "when_relevant"
  output:
    kind: "implementation"
    require_summary: true
    require_verification: true
  budget:
    max_total_tokens: null
    max_cost: null
    max_parallel_agents: 2
```

The contract MUST distinguish `auto` from an explicit user mode. An explicit user choice takes precedence unless it conflicts with a safety or capability constraint; explain any inability to honor it.

### 7.3 Agent descriptor — illustrative shape

```yaml
agent:
  id: "agent-id"
  harness: "runtime-id"
  display_name: "Friendly name"
  provider: null
  model: null
capabilities:
  instructions: true
  skills: true
  tools: true
  subagents: false
  parallel_sessions: true
  lifecycle_events: false
  cancellation: true
  persistent_sessions: true
  usage_reporting: "partial" # none | partial | detailed
  context_limit: null
  filesystem_scope: "workspace"
  network_access: "disabled"
```

Capability fields MUST support `true`, `false`, or `unknown` where a simple boolean would create false certainty. Do not infer a feature from a harness name alone; verify against the installed version and runtime configuration.

### 7.4 Result contract

A result SHOULD include:

- task and parent-task identifiers;
- status: `succeeded`, `partial`, `failed`, `cancelled`, or `blocked`;
- concise summary;
- files/artifacts changed or produced;
- tests/checks run and outcomes;
- decisions and assumptions;
- unresolved issues and risks;
- usage records and confidence/availability;
- source/context references where relevant.

Workers MUST return the requested result shape. The parent MUST distinguish verified facts from agent assertions and unknown usage data.

## 8. Execution modes and routing policy

### 8.1 D0 — Direct

One primary agent receives the task, relevant project instructions, and any retrieved Brain context, then works directly.

Use D0 for:

- questions, explanations, tutoring, and interactive learning;
- small or localized code changes;
- focused debugging;
- routine tests or refactors;
- tasks with tightly coupled reasoning where delegation would add handoff cost.

D0 MUST be the default for an ordinary request. It MUST NOT instantiate a coordinator/planner agent simply to decide that the task is simple.

### 8.2 D1 — Assisted

One primary agent owns the task and may ask for narrowly scoped assistance. Typical uses include a bounded research question, independent code review, documentation lookup, or noisy log analysis.

Requirements:

- keep the primary agent accountable for the final outcome;
- define a clear child-task objective and expected output;
- pass only the necessary context;
- avoid duplicate repository exploration;
- use native subagents when their semantics satisfy the contract, or another adapter-supported execution path;
- skip delegation if the setup/handoff cost exceeds the likely value.

### 8.3 D2 — Orchestrated

Skein coordinates a multi-step task graph involving multiple agents or execution environments.

Use D2 when the task has meaningful independent work, multiple components, parallel investigations, dependencies, specialist needs, or a requirement for independent verification.

Requirements:

- create a task graph with dependencies and acceptance criteria;
- identify a primary/lead responsibility where needed;
- allocate agents based on capability, access, quality, latency, and cost;
- scope each child task and context bundle;
- track status, retries, blockers, approvals, and cancellation;
- consolidate results and verify integration;
- report aggregate resource use when available.

A separate LLM-based coordinator is optional, not mandatory. Core owns the task graph and execution policy. A model may propose a plan, but Core MUST validate it against constraints, permissions, capabilities, and budgets before scheduling.

### 8.4 Automatic mode selection

The router SHOULD evaluate:

1. task size and number of components;
2. whether work is independent/parallelizable;
3. expected context growth or noisy inputs;
4. need for specialist capabilities;
5. value of independent review;
6. latency and handoff overhead;
7. available agents and their capability claims;
8. total token/cost budget and user preferences;
9. access/security constraints.

The router MUST NOT use a single rigid task-length threshold as the only decision. It SHOULD use transparent policy rules with optional model-assisted classification for ambiguous tasks. Model-assisted classification itself has a cost and MUST NOT be invoked for every simple task.

The user MUST be able to request D0, D1, or D2 explicitly, subject to capability and safety constraints.

### 8.5 Coordinator semantics

“Coordinator” is an optional agent role or D2 workflow, not a default mode and not a mandatory always-on persona. The coordinator role may:

- clarify requirements when necessary;
- propose a plan/task graph;
- assign and monitor child tasks;
- resolve dependencies and consolidate findings;
- verify acceptance criteria.

It SHOULD NOT duplicate work that Core can do deterministically. It SHOULD NOT be a mandatory extra model call for D0. It MUST NOT force every implementation through a planning/delegation cycle.

## 9. Delegation and context allocation

Every delegated task MUST have:

- one objective;
- bounded scope and explicit non-goals;
- dependencies and inputs;
- required capabilities/tools;
- expected output format;
- verification criteria;
- resource budget or inherited budget;
- permission scope;
- deadline/timeout policy where supported.

Context MUST be assembled deliberately. Prefer references to files, commits, decisions, and task outputs over copying long conversation histories. A worker MUST receive only the context it needs to perform its task. Do not give every worker the same broad project dump.

A child agent's context is not automatically visible to the parent. The adapter/Core MUST return a concise structured result and artifact references. The parent should request more detail only when needed.

Avoid duplicate exploration by tracking files/documents already inspected and exposing useful findings to sibling tasks where permitted. Do not share secrets or sensitive context by default.

## 10. Agent selection and capability negotiation

Agent selection SHOULD consider:

- required capabilities and tools;
- harness/runtime availability and health;
- model/provider configured by the user;
- context capacity where known;
- session/subagent/parallelism support;
- data access and security permissions;
- user-selected defaults and exclusions;
- expected latency and cost.

Do not hardcode a specific model vendor or assume the most expensive model is the best coordinator. Prefer the least costly capable option where the user has configured a preference, but do not silently change a user's selected provider/model.

If no compatible agent exists, Core MUST explain the missing capability and offer a supported fallback (for example, execute D0, ask the user to select another agent, or mark the task unsupported). It MUST NOT pretend that an unsupported feature exists.

## 11. Context and Brain integration

Core MUST invoke the Brain integration at the beginning of each new top-level task through a lightweight triage operation. This is a workflow requirement, not a requirement to load the Brain repository into the prompt.

The Brain integration returns one of:

- `skip`: no durable historical context is likely useful;
- `retrieve`: one or more relevant records/references;
- `ambiguous`: project/task identity is not reliable; return minimal context and do not guess;
- `unavailable`: continue with current project context and report the limitation only if it materially affects the task.

Retrieval MUST be selective, project-aware, date-aware, and provenance-bearing. Do not re-run the full triage for every follow-up message within the same active task. Re-run when a genuinely new task starts, the project changes, the user requests recall/resume, or new information materially changes the context needs.

Context precedence:

1. Explicit current user instructions and task constraints.
2. Current repository source and current project documentation for implementation facts.
3. Current project instructions/configuration.
4. Relevant Brain decisions and knowledge for historical reasoning.
5. Session handoff for task continuity.
6. Runtime auto-memory, subject to freshness and duplication checks.

Brain MUST NOT override current code or explicit user instructions. Conflicts MUST be surfaced.

## 12. Skills and instructions

Use the Agent Skills format as the portable baseline: one directory per skill, `SKILL.md`, and optional scripts/references/assets. Discoverability and full content should use progressive disclosure where supported.

Shared user instructions follow the parent product specification's source-of-truth path `~/.agents/AGENTS.md`; project instructions use repository-level `AGENTS.md` files. Runtime adapters MAY generate/import/map these into client-specific instruction locations, but MUST NOT overwrite existing user content without a documented, reversible merge/precedence strategy.

Skills are capabilities, not autonomous agents. A skill may instruct an agent how to perform a workflow, but Core still owns task mode, permissions, scheduling, and resource accounting.

## 13. Session lifecycle and continuity

Core SHOULD model a task lifecycle with explicit states, for example:

`created -> triaged -> planned? -> queued -> running -> awaiting_approval? -> verifying -> completed | partial | failed | cancelled | blocked`

The question mark indicates optional stages. D0 should not be forced through a planning state that adds no value.

Core SHOULD support:

- start/resume task;
- attach to an existing runtime session where supported;
- emit progress/state events;
- pause/cancel where supported;
- capture a handoff;
- resume from a handoff without replaying the entire transcript.

A session record is operational state, not automatically durable knowledge. Durable decisions learned during a task may be proposed for Brain capture separately.

## 14. Usage, budgets, and performance measurement

The system MUST distinguish:

- primary-agent context-window consumption;
- aggregate model input/output tokens across all calls;
- cached tokens where reported;
- per-agent and per-task usage;
- estimated versus provider-reported cost;
- latency and wall-clock time;
- retries and failed calls;
- tool/runtime overhead where measurable.

If a runtime does not expose usage, mark it `unknown` or `partial`; never fabricate values. Do not compare totals from different providers as exact equivalents unless measurement semantics are understood.

Support soft budgets and optional hard limits at task and child-task level. A child should inherit an explicit share or a controlled part of the parent budget. On limit exhaustion, stop scheduling new work and return a clear partial/blocked result; never silently exceed a user-set hard limit.

Evaluation MUST compare task quality and total usage, not just prompt size. Use repeatable representative tasks: a simple edit, a medium feature, a multi-file investigation, a tutoring task, and a cross-component D2 task.

## 15. Security and permissions

- Agents run as the normal user unless the platform has a separately approved privileged mechanism.
- No implicit root/admin rights.
- Use least-privilege filesystem, network, tool, and workspace scopes.
- Secrets MUST NOT be embedded in prompts, Brain files, Git, logs, ordinary generated configuration, or Nix store paths.
- Credential access MUST use supported OS credential stores or protected user-owned mechanisms.
- MCP servers, browser/network tools, external integrations, and remote-agent access are opt-in and visible.
- Skill discovery/installation MUST NOT automatically execute bundled scripts.
- Destructive or system-changing actions require explicit user approval, visible scope, and rollback guidance where applicable.
- Cross-agent delegation MUST NOT broaden permissions by default. Child permissions are the intersection of requested scope, parent grant, and adapter capability.
- Persist only the minimum task/session data needed; define retention and deletion behavior.

## 16. Interoperability standards and transports

### 16.1 Agent Skills

Use the Agent Skills format as the baseline for portable skills. It does not define orchestration, agent discovery, task graphs, or usage accounting.

### 16.2 MCP

MCP MAY be used as one transport/integration mechanism for Brain tools/resources or other capabilities when supported. It MUST NOT be the only way Core can operate, and Skein MUST remain usable without MCP configured. A direct library/CLI integration may be simpler for local Brain access.

### 16.3 A2A

A2A MAY be evaluated later for collaboration with independently deployed/remote agents. It is not required for the initial implementation. The internal task/result contracts should be designed so a future A2A adapter can map them without redefining Core policy.

### 16.4 Transport independence

The logical contracts MUST be separable from transport. Local process invocation, filesystem-backed operation, MCP, or a future remote API are implementation choices. Do not add a network service or daemon just to satisfy an abstract portability goal.

## 17. Cross-platform and opt-in behavior

SkeinOS profile selection is a distribution/install concern, not an orchestration mode. Core and its agent integrations must work with all four independent software profiles (`Minimal`, `Work/Development`, `Hybrid`, `Gaming`) when the AI foundation is enabled. Profile selection MUST NOT imply AI consent. The AI foundation toggle is independent of profile and hardware detection, and defaults OFF on fresh installations. See the parent product specification and `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md` for exact profile meanings.


The parent Skein specification's AI foundation rules remain binding:

- AI integration is optional and OFF by default on fresh installations.
- The toggle is independent of Minimal, Work/Development, Hybrid, and Gaming profiles.
- Linux and macOS expose equivalent concepts through native UI and OS integrations.
- Enabling the foundation does not install every harness, choose a provider, authenticate, download models, or start inference.
- Disabling it hides/deactivates Skein-managed AI UI, adapters, and background activity without deleting user data or third-party agent installations.
- NixOS/nix-darwin changes that alter package closures or system configuration require a visible review and explicit apply approval.
- No permanent daemon or high-frequency polling by default.

## 18. Compatibility and evolution

- Version all schemas and adapters.
- Define required, optional, and unknown capabilities.
- Additive contract changes SHOULD remain backward-compatible.
- Adapters MUST declare the Core contract version they support.
- Unknown fields SHOULD be safely ignored where possible; unknown required capabilities MUST fail clearly.
- Maintain a compatibility matrix for tested harness versions and operating systems.
- Do not claim compatibility because a client supports a similarly named concept; test its semantics.

## 19. Testing and acceptance criteria

### Contract tests

- Validate every contract against its schema.
- Test version negotiation and unknown capability handling.
- Test malformed, partial, and missing usage data.

### Routing tests

- Simple question/edit selects D0 without a planner/coordinator call.
- Tutoring remains direct and interactive by default.
- A small task does not spawn workers solely because subagents exist.
- A bounded independent investigation can use D1.
- Independent multi-component work can form a valid D2 task graph.
- Explicit user mode overrides automatic routing where supported.
- Missing capabilities produce honest fallback behavior.

### Context tests

- Every new top-level task triggers Brain triage.
- Follow-up turns do not repeat broad retrieval unnecessarily.
- Only relevant Brain content is returned.
- Current source wins for current implementation facts.
- Ambiguous project identity does not cause a guessed cross-project retrieval.

### Lifecycle/security tests

- Child task scopes do not exceed parent permissions.
- Cancellation and failure states are reported accurately.
- Secrets do not appear in logs, prompts, reports, or Nix outputs.
- Sensitive operations require the appropriate approval.
- Disabled AI creates no Skein-managed AI background activity.

### Measurement tests

Compare D0, D1, and D2 on repeatable tasks. Record quality, total input/output tokens across every agent, cost where reliably available, latency, retries, and user friction. Do not declare a mode more efficient based only on the primary context window.

## 20. Implementation phases

1. **Audit:** Inventory current Skein AI Core, UI, dotfiles deployment, Brain, Claude setup, other agents, skills, providers, permissions, and usage sources.
2. **Architecture reconciliation:** Map existing code to these responsibilities; identify conflicts/gaps; agree contracts before major code changes.
3. **Contracts and D0:** Implement schemas/capability registry and a direct execution path with Brain triage.
4. **Brain integration:** Implement selective retrieval, provenance, and explicit capture proposals.
5. **D1:** Add bounded delegation, result contracts, and aggregate usage tracking.
6. **D2:** Add task graph orchestration, optional planner/coordination, dependencies, retries, cancellation and consolidation.
7. **Reference adapters:** Implement Claude Code first; add other adapters only after their capabilities and documented behavior are audited.
8. **Cross-platform integration:** Wire Linux/macOS native UI and on-demand Core operations, preserving opt-in and security requirements.
9. **Validation:** Test quality, usage, portability, disabled-state behavior, and failure/degradation paths.

## 21. Explicit non-goals

- Making Claude Code the source of truth.
- Making a coordinator mandatory or default.
- Requiring one model/provider/subscription.
- Requiring MCP or A2A for basic operation.
- Building a local model runtime or downloading model weights automatically.
- Introducing a permanent daemon before the use case is demonstrated.
- Building a vector database/RAG service before filesystem/index retrieval is measured and found insufficient.
- Treating all agent runtimes as feature-equivalent.
- Equating fewer main-session tokens with lower aggregate cost.

## 22. Environment hygiene and project lifecycle audit

Skein AI Core MUST provide an on-demand, read-only-first maintenance workflow for auditing memory, instructions, agent configuration, runtime registrations, and project lifecycle. The detailed requirements are in `05-ENVIRONMENT-HYGIENE-AND-PROJECT-LIFECYCLE-AUDIT.md`.

Core owns the provider-neutral workflow and approval model; Brain owns canonical project identity and Brain records; each runtime adapter supplies supported native diagnostics and safe actions. The audit must not turn inactivity into an automatic removal decision.

Requirements:

- Inventory projects across Brain, explicitly configured workspace roots, and supported runtime registries. Avoid whole-disk scans by default.
- Inspect duplication, conflict, staleness, context-loading cost, orphaned project entries, and available activity evidence.
- Label observations, inferences, and recommendations separately; include confidence and source evidence.
- Present a per-project decision table. Ask the owner what to do with every project proposed for lifecycle change.
- Prefer reversible `disable` or `mark dormant` actions when they meet the owner's goal, but support explicit per-project deletion of canonical Brain/runtime memory. Keep source repositories and project files outside that deletion scope.
- Require backups, exact deletion manifests/diffs, previews, explicit approvals, verification, and rollback. Keep transaction backups outside active retrieval; disclose retention and offer permanent backup removal after verification.
- Treat runtime session-history purge as a separate per-project operation; invoke runtime-native dry-run/preview first and obtain explicit approval for every additional data class (transcripts, resume/rewind state, prompt history) that the native purge removes.
- Never perform cleanup in the normal task-start Brain triage path. Hygiene audits are user-invoked or explicitly scheduled by the owner, not a background polling daemon.

For Claude Code, the reference adapter uses `/doctor prompt-audit`, `/memory`, `/context`, optional `/insights`, and `claude purge --dry-run` according to the version/availability and safety rules in the Claude adapter and hygiene specification. Other adapters map equivalent documented capabilities where available and report gaps honestly.


## 23. Memory reset and current-state reconciliation

Skein AI Core MUST support a user-invoked, agent-agnostic memory-reconciliation workflow as specified in `06-MEMORY-RESET-AND-CURRENT-STATE-RECONCILIATION.md`. This is a maintenance operation, not part of ordinary task-start Brain triage.

Core coordinates a read-only inventory, evidence analysis, user confirmation of the current-state profile, per-project lifecycle decisions, staged candidate-memory generation, explicit approvals, backups, apply, verification, and rollback. Brain owns canonical knowledge and project records; runtime adapters manage their own memory/configuration through documented interfaces.

The orchestration policy MUST distinguish raw session history from derived memory. It SHOULD use bounded analyzer/consolidation tasks for large transcript sets only when the available runtime supports them and the expected value justifies aggregate cost. It MUST NOT upload local transcripts or invoke cloud memory services without explicit user consent.

Anthropic's Managed Agents Dreams feature is a research-preview implementation for Managed Agents memory stores and sessions, not a generic local Claude Code reset interface. Core may use it only through a dedicated, explicitly enabled Managed Agents integration. Other runtimes use their own documented session/memory interfaces or a clearly scoped local reconciliation process.

No project may be disabled, archived, purged, or deleted based solely on inactivity. The user must decide what happens to each project surfaced for lifecycle change. An explicit `delete-project-memory` decision authorizes deletion only of the named project's Brain records and specifically approved project-scoped runtime memory; it never authorizes source-repository or working-directory deletion.
