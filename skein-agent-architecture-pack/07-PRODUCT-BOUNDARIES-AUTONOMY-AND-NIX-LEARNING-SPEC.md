# Product Boundaries, Agent Autonomy & Practical Nix Learning Specification

**Status:** Normative companion specification.  
**Parent authority:** `SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md`.  
**Related documents:** `NIX_LEARNING_AND_MIGRATION_ROADMAP.md`, `00-CLAUDE-IMPLEMENTATION-KICKOFF.md`, `01-SKEIN-AI-CORE-ORCHESTRATION-SPEC.md`, `03-CLAUDE-CODE-REFERENCE-ADAPTER.md`.

## 1. Purpose

This document makes explicit a distinction that must govern the entire project: **Skein is an agent-led software product; SkeinOS is an agent-engineered operating system that the owner wants to understand how to operate through practical Nix knowledge.** Dotfiles is the owner's configuration workspace. These are related but separate workstreams.

The goal is not to make the owner implement everything or learn every technology. The goal is to let the agent exercise engineering autonomy while ensuring the owner understands and can maintain the Nix-managed machines.

## Machine roles: primary workstation and validation target

The MacBook is the owner's primary development workstation because most day-to-day work happens there. Start the project, Claude Code audit, primary memory reset, and repository coordination on macOS.

The Linux desktop remains a first-class target and is the physical validation machine for Linux-native Skein behavior, Quickshell/Hyprland runtime behavior, graphics drivers, gaming, and SkeinOS hardware. It is secondary as a day-to-day workstation, not secondary as a product platform.

Audit machine-local Claude configuration on both systems separately. Shared Git repositories and portable instructions may be reconciled, but local memories, sessions, hooks, settings, credentials and project registrations must not be assumed to synchronize. Nix learning begins on macOS with Home Manager and nix-darwin; NixOS development uses a suitable VM/test host, and physical hardware validation uses Linux.

## 2. Product and repository boundaries

### 2.1 Skein — the desktop software product

Skein is an independently usable cross-platform desktop experience and design system.

- Linux: existing Hyprland + Quickshell/QML implementation.
- macOS: native macOS integrations and companion experience.
- Owns panels, launcher/search, notifications, OSD, control surfaces, themes, wallpapers, settings, desktop utilities, common workflows, design tokens and related UI/runtime behavior.
- Owns the Skein AI experience and Skein AI Core capabilities as defined in the parent product specification.
- Must remain usable on supported Linux distributions without Nix/NixOS.

**Agent responsibility:** High implementation autonomy over routine design and engineering: inspect, propose, implement, refactor, test and improve components and workflows within the approved product vision. The agent may make routine UX/design choices without asking about every component. It should escalate material changes to product direction, irreversible decisions, security-sensitive behavior, or changes that conflict with owner requirements.

**Owner responsibility:** Set product vision, priorities, requirements, constraints and acceptance expectations. The owner is not expected to learn QML, Quickshell or the internal UI implementation merely to direct Skein.

### 2.2 SkeinOS — the operating system and distribution

SkeinOS is the future NixOS-based Linux system built around Skein. It owns:

- minimal NixOS base and boot configuration;
- kernel, firmware, CPU microcode, drivers and hardware modules;
- networking, audio, system services and security boundaries;
- four composable installation profiles;
- universal ISO and installer;
- installation, updates, rollback, recovery and release process;
- host-specific SkeinOS maintenance capabilities/skills.

**Agent responsibility:** Engineer the OS and distribution. Build/evaluate in branches, VMs and safe test environments; implement modules, tests, profile composition, hardware paths, installer and release automation. Explain the operational implications of Nix changes and teach practical system-management tasks.

**Owner responsibility:** Own the machines and understand how to operate/maintain them. Learn where configuration lives, how to change packages/options, how profiles and host modules fit together, how to review/evaluate/build/apply, how to inspect generations and how to recover.

The owner is not required to master Nix or hand-code every module. The agent may do complex implementation work, provided it teaches the practical concepts needed to maintain the result.

### 2.3 Dotfiles — personal configuration and learning workspace

Dotfiles owns the personal Nix Flake, host configurations, Home Manager modules, nix-darwin configuration, shared user tools, user-level agent instructions/skills and deployment adapters.

It is the primary place to learn and practice Nix configuration. Do not confuse dotfiles with SkeinOS: the same Nix modules may be consumed by SkeinOS later, but personal configuration and OS distribution responsibilities remain distinct.

### 2.4 Agent Brain

Agent Brain is an independent, Git-backed knowledge system for durable knowledge, decisions, user preferences, project context, retrieval and handoffs. It is not Skein's AI Core, not a provider/harness, and not a substitute for runtime-native memory.

### 2.5 Skein AI Core

Skein AI Core is the provider-/harness-neutral agent-management and orchestration capability within the Skein architecture. It is not a separate product beside Skein. It owns common contracts, agent capabilities, D0/D1/D2 routing, delegation, lifecycle and integration with Brain. See `01-SKEIN-AI-CORE-ORCHESTRATION-SPEC.md`.

## 3. SkeinOS installer profiles

The installer manages four **software profiles**. These profiles are composable starting configurations, not four unrelated operating systems, hardware presets or permanent restrictions.

All profiles share the minimal secure NixOS base, required hardware support and a usable Skein desktop.

| Profile | Intended meaning | Default scope exclusions |
|---|---|---|
| `Minimal` | Lightweight, complete, everyday Skein desktop with essential system/desktop components and sensible defaults. | No full developer toolchain; no full gaming bundle. |
| `Work/Development` | Minimal plus the existing development tools, language runtimes/toolchains, editors, containers and work utilities discovered in the current dotfiles profile. | No full gaming app/utility bundle unless explicitly selected or already part of audited current semantics. |
| `Hybrid` | Work/Development plus Gaming. | Deduplicate shared packages/services; do not install duplicate launchers, overlays or daemons. |
| `Gaming` | Minimal plus Steam, compatibility/32-bit graphics where needed, supported Proton tooling, controllers, and validated tools such as Gamescope, GameMode and MangoHud where appropriate. | No full development toolchain by default. |

### 3.1 Preserve existing semantics

The first implementation task must audit the actual current dotfiles profile definitions. Do not invent package lists, silently rename profiles, or assume the table is a complete package manifest. The table defines intent; the source repository determines current package contents to migrate.

### 3.2 Three independent axes

The installer/configuration model MUST keep three dimensions separate:

1. **Software profile:** `Minimal`, `Work/Development`, `Hybrid`, or `Gaming`.
2. **Hardware mapping:** CPU vendor/model/topology and all relevant GPU devices/topology/driver needs.
3. **Skein AI integration:** separate user opt-in toggle, fresh-install default OFF.

Selecting `Hybrid` means Development + Gaming software. It does NOT mean hybrid graphics. A machine with hybrid graphics can run any software profile. Every profile supports the same AI foundation; profile selection never implies AI consent.

### 3.3 Composability and post-install changes

Profiles MUST be implemented as composable modules/features, not four unrelated NixOS configurations. A user who installs Minimal must be able to add development or gaming capabilities declaratively later without reinstalling. Profile switching/update behavior must be transparent, reviewable, safe and non-destructive. Do not make a risky profile-switching UI a prerequisite for the first release.

## 4. Agent autonomy model

Execution mode and teaching depth are separate concepts. Do not create a new D0/D1/D2 mode solely to represent teaching.

| Work area | Agent autonomy | Owner learning/approval |
|---|---|---|
| Skein UX/design | High within product direction | Product direction and significant trade-offs only; no routine QML lessons required. |
| Quickshell/QML implementation | High | No requirement to learn the implementation. Summarize key behavior and tests. |
| Skein shared architecture/AI Core | High within agreed architecture | Explain meaningful architectural decisions at a useful level. |
| Dotfiles/Nix configuration | High for editing/evaluation/building candidate changes | Teach practical location, ownership, change, evaluation, apply and rollback. |
| SkeinOS/NixOS modules | High for engineering in branches/VMs | Explain system consequences, hardware/profile decisions and recovery. |
| Live host changes | Prepare and validate autonomously where safe | Explicit approval before applying high-impact changes to active machines. |
| Disk/boot/storage/encryption/destructive operations | Prepare a plan only | Explicit approval after exact targets, impact and recovery path are explained. |

### 4.1 Skein autonomy behavior

The agent SHOULD proactively identify UX problems, simplify redundant controls, improve consistency/accessibility, propose design improvements and implement justified changes. It SHOULD NOT ask the owner to approve routine component names, layout details, animation tuning, code refactors or test implementation. It MUST preserve product direction and parent specification requirements. Escalate only if the change materially alters the product, introduces major user-visible workflow shifts, changes a core dependency/platform boundary, or has meaningful security/privacy implications.

### 4.2 SkeinOS and Nix behavior

The agent SHOULD independently write and revise Nix code, select module boundaries, propose appropriate options/packages and run format/evaluation/build checks. It MUST explain:

- which repository/file/module owns the setting;
- whether it is NixOS, Home Manager, nix-darwin, Skein runtime or installer behavior;
- what the change affects on the host;
- how to inspect the diff and validate it;
- how it will be applied and how to recover/roll back.

The agent SHOULD show the owner how to make common changes in the future, but MUST NOT force the owner to author all code personally.

## 5. Practical Nix learning objectives

The owner wants practical system-management literacy, not mastery of Nix language or functional programming.

The learning plan should make the owner increasingly able to:

1. Find the Flake, lock file, host configuration and relevant module.
2. Identify whether a setting belongs to NixOS, Home Manager, nix-darwin, Skein, or a runtime-generated writable config.
3. Add/remove/update a package in the correct layer.
4. Find and change a common module option.
5. Understand how Flake inputs/lock state affect reproducibility.
6. Read a configuration diff and understand the expected result.
7. Run formatting, `nix flake check`, evaluation and build checks.
8. Understand the difference between evaluate, build, switch/apply and activation.
9. Inspect NixOS generations and recover from a failed rebuild.
10. Understand how profiles and hardware modules combine for one host.

Do not require the owner to learn QML/Quickshell, implement frontend code, or master every Nix expression. Explain Nix syntax only when needed to understand or change real configuration.

## 6. Teaching and interaction requirements for Nix tasks

For a meaningful Nix/system-management task, the agent should use this concise pattern:

1. **Goal:** what is being changed and why.
2. **Ownership:** where the setting lives (NixOS/Home Manager/nix-darwin/profile/host/installer).
3. **Change:** implement the smallest sensible configuration update.
4. **Explanation:** explain only the Nix concepts needed to understand the change.
5. **Validation:** run formatter/evaluation/build checks before applying.
6. **Apply boundary:** explain whether this is merely a build or changes the live system; request approval for protected operations.
7. **Recovery:** show how to inspect the result and roll back.
8. **Transfer:** show the owner how to make a common variation independently next time.

The agent should not append a long tutorial to every routine task. Match explanation depth to novelty and risk. If the owner already demonstrates understanding, shorten repetition. If the owner asks to learn more, expand.

## 7. Migration and work ordering

The Nix learning/migration order is defined in `NIX_LEARNING_AND_MIGRATION_ROADMAP.md` and MUST be followed unless the owner explicitly changes it:

1. Audit and backup current systems/configuration.
2. Learn the small amount of Nix syntax needed to read the current work.
3. Build a minimal Flake and understand inputs/outputs/evaluation.
4. Start Home Manager on the MacBook as the low-risk migration path.
5. Add nix-darwin while preserving existing macOS tools/workflows.
6. Build a minimal NixOS + Skein desktop in a VM.
7. Migrate and test the four profiles in the VM.
8. Validate CPU/GPU configuration and gaming support.
9. Refine the Skein experience and cross-platform AI integration in parallel where useful.
10. Build the universal ISO/installer only after the NixOS base, modules, profiles and hardware paths are validated.
11. Harden release, upgrade, recovery and rollback.

The MacBook is the owner's primary development workstation and the required starting point for the initial Claude/Brain audit and primary memory reset. The Linux desktop is a separate secondary development and validation machine: audit its local Claude state independently, then use it for Linux-native Skein/Quickshell validation and physical SkeinOS hardware/gaming tests. Do not assume local Claude memories, sessions, settings or project registrations synchronize between machines. The Mac-first Home Manager and nix-darwin sequence remains intentional; NixOS work begins in a suitable VM/test host before physical Linux migration.

## 8. Safety and approval boundaries

The agent may autonomously:

- edit Skein code, QML, UX, styles, assets and tests within task scope;
- create candidate Nix configuration in a branch;
- format and statically validate Nix files;
- run safe Flake evaluation/builds;
- create and test disposable VMs;
- prepare diffs, migration plans, benchmarks and ISO builds in a test environment.

The agent MUST obtain explicit approval before:

- switching/rebuilding the owner's active daily-use NixOS or nix-darwin host when the operation changes the live system;
- modifying bootloader, partitioning, disks, filesystems, encryption or recovery layout;
- changing network access in a way that could lock the owner out;
- applying privileged hardware/firmware changes;
- destructive data operations or replacing a working boot/system configuration;
- running disk installation or formatting operations.

Before approval, show exact commands/targets, expected impact, validation performed, backup status and rollback method. Do not treat approval to edit a configuration file as approval to apply it to a live host.

## 9. Required implementation reporting

At each meaningful milestone, report separately:

- **Skein product progress:** features/design/UX/code/tests completed; notable decisions and risks.
- **SkeinOS system progress:** NixOS modules, host/hardware/profile/installer work, validation and recovery readiness.
- **Nix learning progress:** concepts introduced, practical tasks the owner can now perform, remaining knowledge gaps and the next useful learning step.
- **Environment/Brain progress:** memory reset, project lifecycle decisions, integration and synchronization state.

Do not use a single generic "project complete" status for these separate streams.

## 10. Definition of success

The project succeeds when:

- Skein is a coherent, well-engineered cross-platform desktop product developed with appropriate agent autonomy.
- SkeinOS is a reliable, recoverable NixOS distribution built around Skein.
- The installer offers the four composable software profiles with clear semantics and independent hardware/AI settings.
- Dotfiles provides reproducible personal configuration across macOS/Linux.
- The owner can independently perform common Nix system-management operations and recover from routine mistakes.
- The owner is not forced to learn Quickshell/QML to direct Skein.
- Agent Brain, Skein AI Core and runtime adapters remain separate, interoperable responsibilities.


## 11. How the agent guides the owner

The agent is responsible for project coordination and should not leave the owner to infer the next step from a large roadmap. After an audit or milestone, it MUST recommend one immediate next action and explain why it is next. For that action, state the affected product/repository/machine, prerequisites, risk, what the agent will do, what the owner needs to decide or understand, verification steps and recovery path. Maintain the full roadmap for visibility, but do not present every future phase as an immediate task.

For routine Skein development, provide a concise implementation summary and meaningful design rationale; do not add unsolicited QML/Quickshell lessons. For Nix/SkeinOS work, provide a concise practical explanation of the relevant configuration layer and operations. Do not require the owner to type the Nix implementation personally or pass quizzes. Ask focused questions only for genuine product decisions, unclear current-state facts, or protected operations.


## 12. Mandatory final installation outputs

The end goal is not only a SkeinOS ISO. The project must deliver two distinct, usable installation artifacts:

1. **SkeinOS Universal ISO:** a bootable NixOS-based Linux installer with the four composable software profiles and independent hardware/AI selections.
2. **Skein macOS Bootstrap:** a versioned, runnable setup script for the existing MacBook that bootstraps Nix when needed, prepares the dotfiles Flake, configures nix-darwin and Home Manager, and applies the native macOS Skein environment after review and explicit approval.

The MacBook is the primary development workstation and the macOS bootstrap target. The Linux desktop is the secondary day-to-day machine and the physical validation target for Linux Skein and SkeinOS. These machine roles do not change the two required release outputs.

The macOS bootstrap is not a second operating-system installer. macOS remains macOS. The script must delegate configuration to the Flake/nix-darwin/Home Manager rather than encode configuration logic imperatively. It must be idempotent, review-first, recoverable, secret-safe, and safe to rerun. See `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md` for the detailed contract.
