# SkeinOS — Product Vision & Agent North Star

**Status:** Canonical product-vision brief for the SkeinOS experience.  
**Audience:** Any agent, engineer, designer, maintainer, or contributor working on Skein or SkeinOS.  
**Purpose:** Communicate the intended product experience and engineering philosophy. This document complements, and does not replace, the detailed requirements in `SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md`.

---

## 1. The vision in one paragraph

**SkeinOS is a lightweight, gaming-capable, NixOS-based Linux distribution built around the Skein desktop environment, designed to provide a complete, personalized computing experience without unnecessary system complexity.**

It combines a deliberately integrated desktop, declarative system management, hardware-aware configuration, and a small set of useful installation profiles. It should feel like a cohesive operating system with its own identity—not like a collection of Linux components assembled for the user to finish configuring.

The system should be approachable for everyday use while remaining flexible and powerful for development, gaming, and advanced customization.

## 2. Product relationship: Skein and SkeinOS are distinct

### Skein — the desktop product

Skein is the independently usable desktop experience and customization ecosystem. It is not the operating system and must not require Nix at runtime.

- On Linux, Skein uses the existing Hyprland and Quickshell/QML foundation.
- On macOS, Skein provides a native companion experience using appropriate macOS integrations.
- Skein owns the desktop experience: panels, launcher/search, notifications, OSD, control surfaces, settings, wallpapers, themes, desktop utilities, shared visual language, and its own AI/Agents experience.
- Skein should remain usable on supported Linux distributions other than NixOS.
- The agent has substantial implementation autonomy over Skein's design, UX, QML/Quickshell implementation, architecture, refactoring, and testing within the owner's product direction and documented constraints. The owner does not need to learn QML or micromanage routine component decisions.

### SkeinOS — the operating system

SkeinOS is the future NixOS-based Linux distribution built around Skein.

It assembles:

- a minimal NixOS base;
- hardware-specific configuration for supported machines;
- one of four composable software profiles;
- the Skein Linux desktop;
- a declarative user environment;
- a straightforward first-run and installation experience;
- one universal installation ISO;
- documented updates, rollback, recovery, and release processes;
- an optional, provider-neutral Skein AI foundation.

SkeinOS owns OS-level concerns: boot, kernel, firmware, drivers, CPU/GPU configuration, audio, networking, system services, gaming packages, installer behavior, and hardware support.

The agent engineers SkeinOS, but also teaches the owner the practical Nix/NixOS skills needed to understand, operate, change, troubleshoot, and recover the system. The learning goal is practical system-management literacy—not mastery of the Nix language.

### Dotfiles — personal configuration and learning workspace

The dotfiles repository is the owner's declarative configuration workspace. It owns the Flake, host configurations, NixOS/nix-darwin configuration, Home Manager modules, shared user tools, and personal configuration. It is not Skein and is not the SkeinOS distribution itself.

Nix packages and deploys Skein; it does not own Skein's runtime behavior.

## 3. Core philosophy

### Minimal underneath, complete where it matters

Install and run only what the selected profile and detected hardware require. Minimalism must not remove essential security, accessibility, firmware, networking, audio, device, or hardware support. The result should feel finished and useful, not like an empty base system.

### Intuitive by default

Common tasks should be discoverable and predictable. Users should not need to understand Nix, Hyprland, Quickshell, or Linux internals to perform ordinary desktop tasks. Advanced configuration should be available without overwhelming the default experience.

### One cohesive product

Skein should provide consistent terminology, visual hierarchy, design tokens, interaction patterns, keyboard behavior, feedback, and themes across Linux and macOS where practical. The platforms should share product intent without pretending their operating systems are identical.

### Performance through engineering, not gimmicks

Prioritize responsiveness, stability, compatibility, and gaming frame-time consistency. Do not copy optimization tweaks or claim performance gains without repeatable measurements. Prefer supported defaults until evidence justifies a change.

### Declarative, reproducible, recoverable

The installed system should be inspectable and maintainable through Nix configuration. Updates and system changes should have clear validation and recovery paths. Runtime user state must remain outside immutable Nix store paths.

### Optional AI, never forced

The same provider-neutral Skein AI foundation should be available across all profiles and on both platforms, but enabling it is an explicit user choice. Fresh installations default to AI disabled. Enabling the foundation does not force an agent client, provider, subscription, model, local inference runtime, credential, or always-running daemon.

## 4. The four SkeinOS installer profiles

The universal installer offers four software starting profiles. They are composable configurations, not four unrelated operating systems and not permanent restrictions.

### Minimal

A lightweight, fully usable Skein desktop with the essential NixOS base, required hardware support, Skein and its dependencies, essential utilities, and sensible defaults.

It does not include the full development toolchain bundle or full gaming application/utility bundle.

### Work/Development

Everything required by Minimal, plus the development tools, runtimes, editors, language toolchains, containers, and work utilities defined by the audited existing dotfiles profile.

It does not automatically include the complete gaming application bundle unless the existing profile or an explicit user choice requires it.

### Hybrid

A combined Work/Development and Gaming workstation. It composes both feature sets over the common Minimal base, deduplicating packages and services.

**Hybrid means development plus gaming software. It does not mean hybrid graphics.**

### Gaming

Everything required by Minimal, plus Steam and the required compatibility/32-bit graphics support, supported Proton tooling, controller integration, and validated gaming components such as Gamescope, GameMode, and MangoHud where appropriate.

It does not include the full development toolchain by default.

### Profile rules

- Preserve the exact profile names: `Minimal`, `Work/Development`, `Hybrid`, and `Gaming`.
- Audit and migrate the real existing profile semantics and package lists; do not invent replacements.
- Model profiles as composable NixOS/Home Manager modules or feature sets.
- Users should be able to add capabilities after installation declaratively without reinstalling.
- Profile selection is independent of CPU/GPU hardware detection.
- Profile selection is independent of the Skein AI integration toggle.
- Every profile supports the same optional AI foundation; a profile choice is never consent to enable AI.

## 5. One universal ISO and hardware-aware installation

The planned Linux release artifact is **one universal SkeinOS installation ISO**, not separate AMD and NVIDIA ISOs.

The installer should:

1. Boot and scan the machine.
2. Detect CPU vendor/model/topology and all relevant GPU devices, including supported hybrid and multi-GPU configurations.
3. Let the user select Minimal, Work/Development, Hybrid, or Gaming.
4. Present the detected hardware and proposed configuration, allowing a safe manual override when detection is uncertain.
5. Keep hardware configuration separate from software profile selection.
6. Configure storage, encryption, user, hostname, locale, and other required installation settings.
7. Show a clear review of disk operations, profile, hardware mapping, and major package groups before destructive operations.
8. Generate an inspectable, declarative installed NixOS configuration.
9. Offer the separate Skein AI integration toggle, OFF by default on fresh installations.
10. Install, boot, verify, and provide clear recovery/rollback guidance.

The live ISO may need broader graphics support or a clearly identified safe-graphics fallback to boot across supported hardware. That must not cause every GPU driver to be installed in the final system. The installed system should receive only the appropriate driver path for its hardware.

Support claims must be grounded in tests on the declared hardware matrix, including representative AMD and NVIDIA systems. Ambiguous hardware must not be silently misconfigured.

## 6. Gaming and everyday computing

SkeinOS should be suitable for both ordinary daily computing and demanding gaming workloads.

Gaming support should be integrated rather than bolted on through a large collection of redundant tools. Depending on the selected profile and validated hardware, this may include Steam, Proton compatibility, 32-bit graphics, controller support, Gamescope, GameMode, MangoHud, and appropriate GPU configuration.

Do not install every overlay, launcher, recorder, monitoring tool, or gaming service by default. Keep optional components optional. Measure boot time, idle CPU/RAM, service/process count, closure/ISO size, game performance, frame-time consistency, suspend/resume, audio, controller behavior, networking, and stability.

## 7. AI and agent experience

SkeinOS participates in the wider Skein AI ecosystem but does not become an agent runtime or model provider.

When enabled, the Skein AI foundation provides the Agents/AI entry point, shared instructions, portable first-party skills, and supported agent-management integrations. It is provider- and harness-neutral, and individual agent applications, credentials, local models, and runtimes remain separately selected.

The AI integration must be lightweight and secure:

- fresh installations default to AI OFF;
- all four profiles support the same independent toggle;
- no provider, account, subscription, agent client, or model is forced;
- no API keys or credentials enter Git or the Nix store;
- agents receive no implicit root privileges;
- privileged operations and sensitive integrations require explicit user control;
- no local model weights or always-running inference service are installed or started by default;
- disabling Skein AI deactivates Skein-managed integrations without deleting third-party applications or user-owned data.

Skein AI Core owns shared agent management and orchestration. Agent Brain remains an independent persistent knowledge system. Runtime adapters translate the platform-neutral contracts into each compatible agent harness.

## 8. The macOS companion and final deliverables

macOS remains a first-class member of the Skein ecosystem. It remains macOS; it does not run the Linux Quickshell/Hyprland desktop stack or become SkeinOS.

The MacBook is the owner's primary development workstation and the target of a separately runnable Skein macOS bootstrap/setup script. The script configures the Mac using the dotfiles Flake, Nix, nix-darwin, and Home Manager, with preflight checks, previews, explicit approval before system activation, idempotency, and recovery guidance.

The project has two mandatory final installation deliverables:

1. **SkeinOS universal ISO** — a bootable NixOS-based Linux installer with hardware detection, four software profiles, declarative installation, and recovery guidance.
2. **Skein macOS bootstrap/setup script** — a versioned, tested, runnable Mac setup entry point using Nix, nix-darwin, Home Manager, and the dotfiles Flake.

The MacBook is the primary development workstation and macOS installation target. The Linux machine is the physical target for Linux Skein validation, SkeinOS hardware/gaming validation, and ISO testing. These workstation roles do not reduce either final deliverable's importance.

## 9. Development autonomy and learning boundary

The agent should be autonomous in routine Skein product engineering: design, UX, QML/Quickshell implementation, architecture, refactoring, testing, and improvement within the established product vision.

For SkeinOS and dotfiles, the agent should also engineer efficiently, but explain practical Nix decisions as they arise. The owner should learn how to:

- find and understand the relevant host, profile, and module configuration;
- add/remove packages and change common options;
- understand where system configuration ends and user configuration begins;
- evaluate and build configurations before applying them;
- understand rebuilds, generations, updates, and rollback;
- troubleshoot common evaluation, build, and system-activation failures.

Do not turn every task into a lecture. Do not require the owner to learn QML/Quickshell to direct Skein. Do not make Nix language mastery a prerequisite for building SkeinOS. Teach practical system-management literacy in context.

The agent may make routine code and configuration changes in branches, VMs, and build environments. Applying changes to a live machine, changing boot/storage/encryption/network access, repartitioning, destructive operations, or switching the owner's daily-use system requires explicit approval and an explained recovery path.

## 10. Product success test

When making a product or engineering decision, ask:

1. Does this make SkeinOS feel more like a coherent, finished operating system rather than a loose collection of components?
2. Does it make common use more intuitive without removing useful flexibility?
3. Does it preserve the distinction between Skein desktop software and SkeinOS system/distribution responsibilities?
4. Does it keep the four software profiles composable and independent of hardware detection and AI enablement?
5. Does it improve performance, reliability, security, gaming compatibility, or maintainability based on evidence?
6. Does it keep Nix as the declarative deployment/configuration mechanism without making Nix a Skein runtime dependency?
7. Does it preserve both final deliverables: the universal Linux ISO and runnable macOS bootstrap script?
8. Does it respect the intended autonomy boundary: agent-led Skein engineering and practical Nix learning for the owner?

If a change adds complexity without a clear user benefit, do not add it by default. If a detailed requirement is ambiguous or conflicts with this vision, report the ambiguity and ask for a decision rather than silently changing the product direction.

---

## 11. Relationship to the detailed specifications

This document communicates the product's north star and intended user experience. It does not replace the normative details in:

- `SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md` — cross-platform product/system requirements and ownership boundaries;
- `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md` — development autonomy and Nix learning expectations;
- `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md` — final installation artifact requirements;
- `NIX_LEARNING_AND_MIGRATION_ROADMAP.md` — staged practical Nix learning and migration sequence.

When the vision and a detailed technical requirement appear to conflict, preserve the product intent, identify the exact conflict, and request a decision. Do not silently override an explicit security, safety, hardware-support, or acceptance requirement.
