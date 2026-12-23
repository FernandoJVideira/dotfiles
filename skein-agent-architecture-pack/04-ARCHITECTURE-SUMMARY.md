# Skein Ecosystem — Architecture & Execution Summary

**Purpose:** Quick orientation to the product boundaries, AI architecture, memory reset, Nix learning goals and implementation sequence. This is a summary; detailed requirements live in the linked specifications.

## The decision in one sentence

Build Skein as an agent-led cross-platform desktop product; build SkeinOS as a NixOS distribution around Skein while teaching the owner practical Nix system-management skills; keep dotfiles as the declarative personal configuration workspace; and put provider-neutral agent management/orchestration in Skein AI Core with Agent Brain as an independent knowledge system.


## SkeinOS product north star

**SkeinOS is a lightweight, gaming-capable, NixOS-based Linux distribution built around the Skein desktop environment, designed to provide a complete, personalized computing experience without unnecessary system complexity.** It should feel like a cohesive, finished operating system—not a loose collection of Linux components. Skein remains the independent desktop product; SkeinOS is the NixOS distribution that assembles and deploys it.

The universal installer offers four composable software starting profiles: `Minimal` (a complete, lean desktop), `Work/Development` (Minimal plus the audited development toolchain), `Hybrid` (Development + Gaming, deduplicated), and `Gaming` (Minimal plus the validated gaming stack). Profile choice is independent of CPU/GPU detection and the optional AI toggle. The intended Linux release is one universal ISO with hardware-aware declarative installation and documented recovery.

See `09-SKEINOS-PRODUCT-VISION.md` for the complete product vision and success test.

## Four distinct responsibilities

| Component | What it is | Who owns what |
|---|---|---|
| **Skein** | Cross-platform desktop software and design system. Linux: Hyprland + Quickshell/QML. macOS: native integrations. | Agent owns routine UX, design, implementation, refactoring and testing within the product direction. Owner directs the product, not every implementation detail. |
| **SkeinOS** | Future NixOS distribution built around Skein, including OS base, hardware, profiles, installer, universal ISO, recovery and release. | Agent engineers it; owner learns how to operate and maintain the Nix-managed system. |
| **Dotfiles** | Personal Flake, hosts, Home Manager, nix-darwin, shared user tools and configuration. | Agent implements; owner learns practical configuration management and operations. |
| **Agent Brain** | Independent Git-backed durable knowledge and continuity system. | Owns memory, decisions, project identity, retrieval, capture and handoffs; remains usable without Skein or Claude. |

**Skein AI Core** is the shared provider-/harness-neutral agent-management and orchestration layer within Skein's AI architecture. It is not a fifth competing product. Runtime adapters translate Core contracts into the capabilities of individual agent clients.

## Skein versus SkeinOS

Skein is the desktop product and remains independently usable without Nix/NixOS. The agent should exercise high implementation autonomy over Quickshell/QML, visual design, UX, themes, interactions, shared code and native macOS integrations. The owner does not need to learn those technologies to direct the product.

SkeinOS is the operating system/distribution layer. It owns NixOS, boot, kernel, firmware, drivers, hardware, system services, profiles, installer, ISO, recovery and releases. The agent also owns implementation here, but must explain practical Nix operations as relevant. The owner should understand where configuration lives, how to change packages/options, how to evaluate/build/apply, and how to inspect generations and roll back. Do not turn this into a requirement to master the Nix language.

## Four SkeinOS installer profiles

All profiles share the base and Skein desktop. They are composable starting configurations, not separate operating systems or permanent restrictions.

| Profile | Meaning |
|---|---|
| **Minimal** | Complete, lightweight Skein desktop, required system/hardware support and essential utilities. No full development or gaming bundle. |
| **Work/Development** | Minimal plus the existing audited development tools, runtimes, editors, language toolchains, containers and work utilities. |
| **Hybrid** | Work/Development plus Gaming, deduplicating packages/services. |
| **Gaming** | Minimal plus Steam, compatibility/32-bit graphics, controllers and validated gaming tools such as Gamescope, GameMode and MangoHud where appropriate. No full developer stack by default. |

Three axes must remain separate:

1. **Software profile:** Minimal / Work/Development / Hybrid / Gaming.
2. **Hardware mapping:** detected CPU, GPU(s), topology and driver configuration.
3. **Skein AI integration:** independent opt-in toggle, OFF on fresh installs. Every profile supports it; choosing a profile never implies consent.

## Two mandatory final installation deliverables

The end state has two distinct outputs:

1. **SkeinOS Universal ISO:** a bootable NixOS-based Linux installer with hardware detection, the four composable installer profiles (`Minimal`, `Work/Development`, `Hybrid`, `Gaming`) and the independent AI toggle.
2. **Skein macOS Bootstrap:** a versioned, runnable macOS setup script that preflights the Mac, installs Nix if required, obtains/validates the dotfiles Flake, prepares nix-darwin and Home Manager, previews changes and applies them only with explicit approval. It must be idempotent, recoverable and safe to rerun.

The MacBook is the primary development workstation and the macOS bootstrap target. The Linux desktop remains the physical SkeinOS/ISO validation target. Primary workstation does not mean only deliverable. See `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md` for detailed acceptance requirements.

## Agent execution model

| Mode | Meaning | Typical use |
|---|---|---|
| **D0 Direct** | One primary agent executes. Default. | Questions, tutoring, small fixes, focused debugging and routine work. |
| **D1 Assisted** | Primary agent delegates bounded investigation/review when useful. | Moderate tasks with one or more useful independent subtasks. |
| **D2 Orchestrated** | Skein AI Core coordinates a task graph and multiple agents. | Large cross-component work, parallel investigations, complex implementation. |

Coordinator is not mandatory. Optimize total usage, quality and latency, not just primary-session context. Runtime capabilities are negotiated; unsupported features degrade gracefully.

## Memory and environment reset

The reset workflow audits Brain, Claude memories, instructions, skills, hooks, integrations, project registrations and available session evidence. It drafts a current-state profile and asks the owner what to do with every project. Explicitly approved project-memory deletion is allowed within the reviewed scope; source repositories, working directories and session transcripts are separate scopes. Do not silently delete or preserve unwanted project memories.

## Nix learning and migration sequence

Follow `NIX_LEARNING_AND_MIGRATION_ROADMAP.md`. The MacBook is the primary development workstation, so begin the repository/Claude environment audit and primary memory reconciliation there. Audit the Linux desktop separately for machine-local Claude state and Linux-specific runtime/hardware configuration; do not assume local memories or settings are synchronized. The Nix learning/migration sequence is practical Nix fundamentals, Flake, Home Manager on macOS, nix-darwin, NixOS + Skein in a suitable VM/test host, profiles, hardware/gaming validation on the Linux desktop, and finally the universal ISO. Do not replace the daily-use Linux installation early.

The owner learns practical Nix operations in context. The agent does not need to teach QML/Quickshell or every Skein implementation detail.

## Implementation order

1. Read the parent Skein product specification, architecture pack and Nix learning roadmap.
2. Perform read-only audit of `skein`, `dotfiles`, Agent Brain and the primary Claude environment.
3. Deliver architecture/ownership inventory, profile matrix, Nix learning plan and memory reset proposal.
4. Review the current-state profile and make project-by-project memory/configuration decisions with the owner.
5. Apply only approved memory/configuration changes with backups, diffs and verification.
6. Agree shared AI Core contracts, then implement Brain integration, D0, D1, D2 and the Claude adapter incrementally.
7. Progress Nix migration according to the roadmap; maintain Skein product work as agent-led development.
8. Validate cross-platform integration, opt-in AI, safety, profile composition, rollback and performance.

## Document authority

1. `SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md` — parent product authority and detailed requirements.
2. `09-SKEINOS-PRODUCT-VISION.md` — canonical concise product north star and end-user experience.
3. `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md` — product autonomy and learning boundaries.
4. `NIX_LEARNING_AND_MIGRATION_ROADMAP.md` — staged practical Nix learning/migration plan.
5. `01`–`06` — AI Core, Brain, adapter, environment hygiene and memory reset specifications.
6. `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md` — binding definition and acceptance tests for both final installation artifacts.
7. `00-CLAUDE-IMPLEMENTATION-KICKOFF.md` — master instructions and first task sequence.

When documents conflict, report the conflict rather than silently inventing a resolution.
