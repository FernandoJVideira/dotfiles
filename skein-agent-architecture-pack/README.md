# Skein Agent Architecture & NixOS Learning Pack

This package is the implementation handoff for evolving Skein, SkeinOS, Skein AI Core, Agent Brain and the personal Nix configuration environment.

## Start here

- `00-CLAUDE-IMPLEMENTATION-KICKOFF.md` — master instruction to give Claude Code. It requires an audit-first approach and tells Claude how to guide the owner through the next steps.

## Architecture and operations

- `01-SKEIN-AI-CORE-ORCHESTRATION-SPEC.md` — provider-/harness-neutral agent management, D0/D1/D2, delegation, lifecycle, context and usage contracts.
- `02-AGENT-BRAIN-V2-SPEC.md` — durable knowledge, automatic selective retrieval, deliberate capture, handoffs and project identity.
- `03-CLAUDE-CODE-REFERENCE-ADAPTER.md` — first runtime adapter and Claude Code-specific setup.
- `04-ARCHITECTURE-SUMMARY.md` — concise architecture overview and implementation sequence.
- `05-ENVIRONMENT-HYGIENE-AND-PROJECT-LIFECYCLE-AUDIT.md` — read-only audit, project-by-project decisions and approved cleanup/deletion.
- `06-MEMORY-RESET-AND-CURRENT-STATE-RECONCILIATION.md` — current-status reconstruction and approved memory reset.
- `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md` — definitive separation between Skein, SkeinOS, dotfiles and Brain; agent autonomy; practical Nix learning expectations; four installer profiles.
- `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md` — binding requirements for both final install artifacts: the SkeinOS universal ISO and runnable macOS bootstrap script.
- `09-SKEINOS-PRODUCT-VISION.md` — canonical product north star for the intended SkeinOS experience, Skein/SkeinOS distinction, four installer profiles, universal ISO, gaming, optional AI, and product success criteria.

## Parent product and learning specifications

- `SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md` — original parent product/system specification; remains the product authority.
- `NIX_LEARNING_AND_MIGRATION_ROADMAP.md` — owner's staged, practical Nix learning and migration curriculum. It is the authority for the safe Nix learning/migration sequence.

## Product vision

Read `09-SKEINOS-PRODUCT-VISION.md` before making product/design trade-offs. It explains the intended end-user experience: SkeinOS should feel like a coherent, complete, lightweight and gaming-capable operating system built around the independent Skein desktop—not a loose collection of Linux components. The document is the concise north star; detailed requirements remain in the parent product specification and the relevant implementation specs.

## Key product distinction

- **Skein** is the desktop software product. The agent has high implementation autonomy over UX, visual design, Quickshell/QML, shared functionality and tests. The owner sets product direction and does not need to learn QML/Quickshell.
- **SkeinOS** is the NixOS distribution built around Skein. The agent engineers it and teaches the owner practical Nix system-management skills.
- **Dotfiles** is the Flake/host/Home Manager/nix-darwin personal configuration workspace.
- **Agent Brain** is independent persistent knowledge.
- **Skein AI Core** is the agent-management/orchestration capability within Skein's AI architecture.

## Required final outputs

The project must ship **both** a bootable SkeinOS universal ISO for supported Linux hardware and a versioned, runnable macOS bootstrap/setup script for the existing MacBook. The Mac is the primary development workstation and the target of the macOS script; Linux remains the physical SkeinOS hardware/ISO validation target. The macOS script must use the Nix Flake, nix-darwin and Home Manager as the source of truth, and must be tested, idempotent, review-first and recoverable. See document 08.

## Installer profiles

The four software profiles are `Minimal`, `Work/Development`, `Hybrid`, and `Gaming`. They are composable starting configurations. Hardware detection and the optional Skein AI integration toggle are separate dimensions. Fresh installations default AI integration to OFF. See the parent product specification and document 07 for exact semantics.

## Recommended use

Give Claude the complete package, including `09-SKEINOS-PRODUCT-VISION.md`, and begin with `00-CLAUDE-IMPLEMENTATION-KICKOFF.md` on the MacBook, which is the owner's primary development workstation. The first deliverable is a read-only audit of the Mac's primary Claude environment and the available repositories. Then audit the Linux desktop's local Claude/agent configuration separately; do not assume memories or local settings synchronize. The Nix migration follows the Mac-first Home Manager -> nix-darwin -> suitable NixOS VM/test host progression. Build and validate the runnable macOS bootstrap as part of the Mac track. The Linux desktop remains the physical Linux/SkeinOS hardware and gaming validation target. Build the universal ISO only after the NixOS base, Skein, profiles and hardware configuration are validated. Do not begin with a physical NixOS replacement or ISO.

No file in this pack proves that a feature already exists. The repositories must be inspected before implementation.
