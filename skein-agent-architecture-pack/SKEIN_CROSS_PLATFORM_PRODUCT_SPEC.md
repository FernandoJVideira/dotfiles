# Skein & SkeinOS — Cross-Platform Product and System Specification

**Purpose:** Define the product direction, architecture, UX standards, system requirements, installer behavior, hardware handling, and delivery boundaries for Skein and the future SkeinOS system.

**Primary implementation audience:** Claude Code or another coding agent working in the existing `FernandoJVideira/skein` and `FernandoJVideira/dotfiles` repositories, and eventually a dedicated SkeinOS distribution repository.

**Status:** Product direction and requirements. This document is not proof that any feature, script, package, or integration already exists. The first implementation task must audit the actual repositories and report what is present before changing code.

---

## 1. Executive vision

The goal is to create one cohesive computing ecosystem across a Linux gaming desktop and a MacBook:

- **Skein** is the cross-platform desktop experience and design system. On Linux, it uses the existing Hyprland and Quickshell/QML foundation. On macOS, it uses native macOS integrations and the tools already present in the owner's setup.
- **SkeinOS** is the future NixOS-based Linux system: lean, responsive, gaming-capable, intuitive to install, and built around Skein.
- **Nix configuration** manages the owner's machines, shared user environment, platform-specific system configuration, and eventually SkeinOS installation/release outputs.
- **One universal SkeinOS ISO** detects hardware and asks the user to select one of four starting profiles: `Minimal`, `Work/Development`, `Hybrid`, or `Gaming`.
- **AI is a first-class, optional Skein/SkeinOS capability.** Every profile and both platforms must support the same AI foundation, but users explicitly choose whether to enable it through the installer or Skein Settings. When enabled, it provides the Agents experience, shared instructions, portable skills, and provider/harness integrations. When disabled, the AI-specific UI and integrations are omitted or inactive. Agent binaries, credentials, and local model runtimes always remain separately user-selectable.
- **The MacBook remains a first-class target from the beginning.** It is not a later port after the Linux ISO is complete. The same AI instructions, Skein skills, and compatible agent workflows should be available on macOS too.

The Linux system should be as lightweight and performant as practical without compromising hardware support, security, usability, or gaming compatibility. The interface should feel carefully designed, coherent, and predictable across the desktop. The macOS comparison is a standard for product-wide consistency and interaction quality, not an instruction to clone Apple's appearance or behavior.

### Primary development workstation and target-machine roles

The owner's **MacBook is the primary day-to-day development workstation** because most project work happens there. Repository coordination, shared Skein development, Skein AI Core work, Agent Brain maintenance, the primary Claude Code environment, and the initial Nix/Home Manager/nix-darwin migration should start on macOS.

The **Linux desktop remains a first-class product platform and the physical validation target** for Linux-native Skein behavior, Hyprland/Quickshell integration, graphics drivers, gaming, and SkeinOS hardware/installer validation. It is secondary as a daily workstation, not a lower-priority product target.

These roles do not imply that Linux-only desktop components run on macOS. Shared code and cross-platform work may be developed on the Mac, but Linux-specific runtime behavior must be tested on a suitable Linux VM or the physical Linux desktop. Hardware/gaming claims require validation on representative physical hardware. Local Claude memories, sessions and runtime settings are machine-specific unless a verified synchronization mechanism proves otherwise; audit and reconcile the Mac and Linux environments separately.

### Core product principles

1. **Minimal underneath, complete where it matters.** Install and run only what the selected profile and hardware actually need.
2. **Intuitive by default.** Common tasks should be obvious without requiring users to understand Nix, Hyprland, Quickshell, or Linux internals.
3. **Consistent as one product.** Shared terminology, design tokens, interaction rules, keyboard conventions, feedback, and themes across Linux and macOS where practical.
4. **Native implementation.** Use Hyprland and Quickshell on Linux; use appropriate native macOS integrations on macOS.
5. **Preserve what works; improve what does not.** Existing Skein is already visually close to the desired direction, but no current component or layout is frozen.
6. **Performance must be measured.** Do not assume a kernel, scheduler, CPU governor, driver flag, or gaming tweak is an improvement without repeatable evidence.
7. **Hardware detection and profile selection are separate decisions.** The system detects what the machine is; the user chooses what they want to do with it.
8. **Nix owns deployment, not Skein's runtime.** Skein must remain usable without Nix or NixOS.
9. **AI is a first-class opt-in capability across every profile and platform.** All profiles can enable the same Skein agent experience, shared instructions, and first-party skills, but AI must never be forced on users. Provide an explicit installer toggle and a reversible toggle in Skein Settings. Heavy agent clients and local inference engines are always separately selected and installed on demand.
10. **Provider-neutral and skill-portable.** Do not lock Skein to one model vendor or agent harness. Keep skills in a portable, documented format and adapt their discovery paths for each compatible client.
11. **AI must not compromise security or performance.** No credentials in the Nix store, no silent privileged execution, no always-running local model by default, and no background polling without a clear need.

---

## 2. Product boundaries and responsibilities

These are related projects, but they must not be collapsed into one codebase with unclear ownership.

### 2.1 Skein

Skein is an independently usable, cross-platform desktop experience and customization ecosystem.

**Linux edition**
- Built around the existing Hyprland and Quickshell/QML implementation.
- Owns the Linux desktop surfaces and interactions: panels, launcher/search, notifications, OSD, control surfaces, lock-screen integrations, wallpaper and theme workflows, desktop utilities, and related scripts that actually exist in the repository.
- Must remain installable on supported Linux distributions without requiring NixOS.
- Owns the Linux Agents/AI surface in Quickshell, Skein-aware agent workflows, and first-party Skein skills.

**macOS edition**
- A native companion experience that shares Skein's design language, themes, assets, terminology, and common workflows where practical.
- Must use and preserve the macOS tools already present in the owner's repositories and dotfiles after auditing them. Do not assume a specific window manager, bar, automation framework, or launcher.
- Must not attempt to run Hyprland or the Linux Quickshell desktop stack on macOS.
- Should feel like the macOS edition of the same ecosystem, while respecting macOS-native system behavior.
- Provides a native entry point to the shared AI/Agents experience and makes portable Skein skills/instructions available to compatible macOS agent clients.

### 2.2 SkeinOS

SkeinOS is the future NixOS-based system/distribution layer. It assembles:
- a minimal NixOS base;
- hardware-specific configuration;
- one of four composable installation profiles;
- the Skein Linux desktop;
- the shared user environment;
- a simple installer and first-run experience;
- a single universal installation ISO;
- documented updates, rollback, recovery, and release processes;
- an optional AI/Agents foundation that can be enabled independently of any profile, including SkeinOS system-maintenance and hardware/gaming skills when enabled.

SkeinOS owns OS-level concerns such as boot, kernel, firmware, drivers, audio, networking, system services, gaming packages, and installer behavior. These must not leak into Skein's cross-platform core.

### 2.3 Nix configuration and dotfiles

The existing `dotfiles` repository should evolve into the central Flake-based configuration for the owner's machines:
- NixOS host configuration for the Linux desktop;
- nix-darwin configuration for the MacBook;
- shared and platform-specific Home Manager modules;
- the four profile definitions and their platform-specific package mappings;
- Skein integration;
- initially, experimental NixOS image/installer outputs when appropriate;
- shared AI instructions, user-authored skills, selected agent client packages, and per-client Home Manager adapters.

Do not create a large number of repositories prematurely. Keep the existing repositories and responsibilities clear. A dedicated `SkeinOS` distribution repository may be introduced when image building, installer development, and public releases become substantial enough to justify it.

### 2.4 Ownership principle

> **Skein owns the experience. Nix owns declarative deployment. The operating system owns the hardware. SkeinOS owns the Linux distribution experience.**

Skein must not require Nix at runtime. Nix should package, configure, and deploy Skein without replacing its own application logic.

### 2.5 Product autonomy and owner learning responsibilities

Skein and SkeinOS are distinct products and MUST have different development/learning expectations.

**Skein — agent-led software product:** The owner sets product direction, requirements and constraints. The coding agent is expected to exercise high implementation autonomy over routine engineering and design work: Quickshell/QML, UX, layout, visual design, animations, themes, desktop interactions, shared functionality, native macOS integrations, refactoring and tests. The owner is not expected to learn QML/Quickshell or review every component-level implementation decision. The agent should communicate meaningful design decisions and escalate material product-direction changes, irreversible choices, or security-sensitive decisions.

**SkeinOS — agent-engineered operating system, owner-operable through practical Nix knowledge:** The agent is responsible for engineering the NixOS base, host modules, hardware configuration, profiles, installer, ISO, recovery and release workflow. The owner wants practical knowledge of how Nix manages the machine: where configuration lives, how to change packages/options, how host/profile/modules relate, how to evaluate/build/apply changes, and how to inspect generations and roll back. The owner does not need to master the Nix language or implement every expression personally.

**Dotfiles — configuration and learning workspace:** The dotfiles repository owns the personal Flake, host configurations, Home Manager, nix-darwin, shared user environment and deployment. It is the main place where the owner learns practical Nix configuration and system-management operations.

The agent may independently edit candidate Nix files and run formatting/evaluation/build checks in branches, VMs or disposable environments. Explicit owner approval is required before applying a rebuild to an active daily-use host, changing boot/storage/encryption/network access, repartitioning, performing destructive operations, or invoking privileged system changes. Before approval, explain what will change and how to recover.

Do not convert Skein development into a QML course. Do not convert Nix migration into an academic language course. Teach Nix concepts in context, with the goal of enabling the owner to perform routine system-management tasks independently. See `07-PRODUCT-BOUNDARIES-AUTONOMY-AND-NIX-LEARNING-SPEC.md` and `NIX_LEARNING_AND_MIGRATION_ROADMAP.md`.

---

## 3. Product goals

1. Evolve the existing Skein desktop rather than replacing it with an unrelated desktop shell.
2. Preserve useful current behavior, workflows, scripts, themes, and tools after first auditing them.
3. Refine UX and interaction consistency to achieve the coherence expected of a carefully designed desktop product.
4. Allow visual redesigns when they improve clarity, usability, accessibility, consistency, or product quality.
5. Keep Skein visually minimal, intuitive, calm, responsive, and purposeful.
6. Make Linux and macOS recognizably part of one ecosystem without forcing identical implementations.
7. Keep **Kitty as the owner's default terminal** on both Linux and macOS. Do not replace it with Ghostty or another terminal.
8. Make Skein independent of NixOS and usable on other supported Linux distributions.
9. Build SkeinOS on a minimal NixOS foundation with a low idle footprint and strong gaming compatibility.
10. Provide one universal ISO that detects hardware and offers four installation starting points.
11. Preserve the exact profile concepts already used in the dotfiles: `Minimal`, `Work/Development`, `Hybrid`, and `Gaming`.
12. Make profile selection and hardware detection independent and composable.
13. Make the installed system maintainable and recoverable through declarative configuration and NixOS generations.
14. Preserve and migrate the complete existing AI-agent ecosystem: agent launch/integration, shared instructions, skills, scripts, references, assets, provider setup, local-model support, and relevant UI/CLI workflows after auditing the actual repositories.
15. Make Skein's AI experience available on both Linux and macOS, with platform-native presentation and shared configuration/skills.

---

## 4. Non-goals and things not to do

- Do not rewrite Skein from scratch.
- Do not replace Quickshell with Waybar, Rofi, or another unrelated desktop stack.
- Do not replace existing macOS tools without first auditing them and explaining why a change is needed. Do not assume AeroSpace, Hyprspace, SketchyBar, Hammerspoon, or any other named tool is present.
- Do not replace Kitty with Ghostty.
- Do not turn Skein into the NixOS distribution or put the entire operating-system configuration in the Skein repository.
- Do not make Nix, NixOS, nix-darwin, or Home Manager runtime requirements for Skein.
- Do not clone macOS visually. The goal is macOS-level product consistency, not a macOS imitation.
- Do not freeze the current Skein design. Existing visuals are a strong starting point, but justified redesign is allowed.
- Do not make arbitrary visual changes just to modernize the interface.
- Do not add duplicate launchers, bars, notification daemons, settings tools, portals, audio controls, or background services.
- Do not add features, dashboards, settings pages, animations, or dependencies without a clear user benefit.
- Do not equate minimalism with removing essential accessibility, security, audio, networking, device, or hardware support.
- Do not install the full Work/Development and Gaming application sets in every profile.
- Do not create separate AMD and NVIDIA installation ISOs as the planned release model. The intended release model is one universal ISO. Separate images should be considered only as a documented fallback if a blocking technical limitation is demonstrated.
- Do not apply automatic overclocking, undervolting, aggressive power limits, or unverified CPU/GPU tweaks.
- Do not assume a custom kernel, scheduler, governor, or copied Nobara/CachyOS setting is automatically faster.
- Do not claim hardware support based only on package evaluation; verify on real supported hardware.
- Do not make any single AI provider, model vendor, subscription, or agent harness mandatory.
- Do not tie AI enablement to a particular profile. Every profile must support the same optional AI foundation.
- Do not force AI on users. Provide an explicit installer toggle and a reversible toggle in Skein Settings; on a fresh install, default the toggle to OFF unless the user actively enables it.
- When AI is disabled, omit or deactivate AI-specific UI, skill/instruction deployment, agent adapters, and AI integration packages/services. Do not remove third-party agent applications or delete user-owned instructions, skills, credentials, or agent data.
- Do not install every agent client, download local models, or start a local inference daemon by default. Enabling the AI foundation does not automatically select a provider, authenticate an account, install every agent client, download model weights, or start a local inference daemon.
- Do not put API keys, OAuth tokens, provider credentials, local-model secrets, or other private authentication material in Git, Flake inputs, derivations, or ordinary Nix store paths.
- Do not silently grant agents root access, execute privileged system changes without explicit user approval, or enable optional MCP/tool integrations without consent.
- Do not blindly copy upstream Omarchy code or skills. Audit their current source, license, attribution requirements, dependencies, and commands; preserve attribution and adapt Omarchy-specific references to Skein/SkeinOS where appropriate.

---

## 5. Required initial repository audit

Before making substantial changes, inspect the actual current repositories. Do not infer the contents of the repositories from this specification or from earlier discussions.

### 5.1 Audit `skein`

1. Read the README, license, contribution notes, architecture documentation, and setup instructions.
2. Inspect the complete directory tree, QML, scripts, services, assets, themes, and platform-specific folders.
3. Inventory the current Linux desktop surfaces and dependencies.
4. Inventory the current macOS implementation, if present, including its actual window manager, menu bar/status bar, automation tools, scripts, and theme integration.
5. Record the current commands and APIs, including the actual `skeinctl` syntax if it exists.
6. Identify writable paths, generated configuration, theme formats, wallpaper handling, environment variables, and runtime dependencies.
7. Identify existing tests, validation, packaging, and release workflows.
8. Audit the AI experience: agent panels/menus, launch commands, supported agent clients, provider/model setup, local model runtimes, status/usage integrations, shared instructions, skill directories, skill scripts/assets/references, and any agent-specific adapters.
9. Inventory every existing skill and instruction file, including generic `AGENTS.md` files and client-specific locations. Record purpose, owner, dependencies, supported clients, license/source, and whether it is Skein-, SkeinOS-, or user-specific. Do not omit a skill simply because it is not currently linked into the main UI.

### 5.2 Audit `dotfiles`

1. Read its README and inspect the whole directory structure.
2. Identify the existing profile implementation and preserve the names and intended semantics of:
   - `Minimal`
   - `Work/Development`
   - `Hybrid`
   - `Gaming`
3. Document exactly which packages, tools, services, scripts, and settings each current profile selects on Linux and macOS.
4. Identify common configuration versus Arch/Nobara/macOS-specific configuration.
5. Record existing theme commands and how themes are propagated to Kitty, Neovim, shell, bars, and other tools.
6. Identify bootstrap/install logic, package managers, assumptions, and any generated files.
7. Check for secrets or credentials; do not expose them in audit output.
8. Inventory AI-related dotfiles, agent configurations, global/project instructions, custom skills, provider configuration, model endpoints, MCP configuration, and any user-level usage/status data. Never print credential values.

### 5.3 Audit deliverables

Before broad refactoring, provide:
- repository and directory inventory;
- current feature matrix for Linux and macOS;
- profile comparison table for all four profiles and each platform;
- dependency and package inventory;
- ownership map: Skein, dotfiles/Home Manager, NixOS, nix-darwin, or future installer;
- known UX issues and a prioritized audit proposal;
- hardware and packaging risks;
- AI agent/client and provider inventory;
- complete skill/instruction inventory with licensing, dependencies, client compatibility, and migration status;
- staged migration plan.

The first audit must not make broad changes. Ask before destructive operations or replacing working workflows.

---

## 6. Skein product and UX requirements

### 6.1 Preserve the existing visual direction, but do not freeze it

The current Skein Linux desktop is already visually close to the owner's desired finished experience. Use it as the primary starting point and retain effective design decisions. However, the existing appearance is not a pixel-perfect constraint.

A component, panel, layout, navigation model, or visual treatment may be redesigned when the change has a clear rationale and improves one or more of:
- usability and task completion;
- clarity and information hierarchy;
- accessibility and readability;
- consistency across desktop surfaces;
- discoverability of common actions;
- interaction predictability;
- performance or responsiveness.

Do not preserve a poor interaction merely because it already exists. Equally, do not redesign a working component purely for novelty.

### 6.2 Product-wide consistency standard

The ambition is to make the Linux experience feel as deliberately integrated as a cohesive operating system such as macOS, while remaining a native Hyprland + Quickshell desktop.

Consistency includes:
- common terminology and labels;
- clear and predictable navigation;
- keyboard shortcuts and focus behavior;
- consistent opening, dismissal, escape, and back behavior;
- standard component states (default, hover, focus, active, disabled, loading, empty, error, success);
- consistent spacing, typography, iconography, color semantics, and motion;
- predictable feedback for actions and system state changes;
- consistent search and command behavior;
- coherent settings and menu placement.

This is a product-quality requirement, not a request to copy Apple's visual design or every macOS interaction convention.

### 6.3 Known UX audit priorities

The following are known areas to investigate. They are hypotheses for an audit, not pre-decided implementation solutions.

**Search**
- Establish what the current search searches: applications, commands, settings, files, web, or other sources.
- Decide which result categories belong in one search surface and which should be separate modes.
- Define ranking, source priority, grouping, result previews, icons, keyboard navigation, selection, and action behavior.
- Make empty, loading, no-results, and error states clear.
- Ensure search results execute the same underlying action as menus, shortcuts, or CLI commands.
- Avoid duplicated search fields or multiple launchers with overlapping responsibilities.

**Redundant and overlapping menus**
- Find duplicate entry points for the same action or setting.
- Give common tasks one obvious canonical location.
- Retain secondary shortcuts only when they materially improve access; they must invoke the same underlying action/state.
- Remove or consolidate menus that duplicate controls without adding value.
- Avoid hiding frequently used actions deep inside settings.

**Interaction consistency**
- Standardize focus, keyboard navigation, Escape/dismissal, click-outside behavior, transitions, notifications, and confirmation patterns.
- Ensure the same action behaves consistently when invoked from search, a menu, a keyboard shortcut, or the CLI.
- Make destructive or irreversible actions clearly distinguishable and confirm them appropriately.

### 6.4 Minimal and intuitive design principles

- Default to a calm, uncluttered desktop.
- Show the information and actions needed for the current task; disclose advanced controls progressively.
- Use sensible defaults and recognizable terminology.
- Keep visual hierarchy clear. Avoid excessive borders, decoration, nested panels, badges, motion, and status indicators.
- Animations should communicate state or provide useful feedback, not merely decorate.
- Ensure keyboard operation and accessible contrast, focus visibility, text sizing, and reduced-motion behavior where supported.
- Avoid redundant controls and parallel configuration surfaces.
- Make the desktop discoverable without making it feel crowded.

### 6.5 Design system

Define or consolidate a design system based on the audit. It should include:
- semantic color roles rather than hardcoded colors in every component;
- typography roles and font sizing;
- spacing, sizing, radii, borders, and elevation/shadow rules where appropriate;
- icon sizing and usage rules;
- motion durations and easing rules, including reduced-motion handling;
- component state conventions;
- menu, dialog, popover, tooltip, notification, and search patterns;
- naming and terminology guidelines.

Use the existing design language as the starting point. Changes are allowed when they improve coherence or usability. Document significant design changes and validate them across the complete desktop, not just in isolated screenshots.

### 6.6 Cross-platform consistency without identical implementations

Linux and macOS should share where practical:
- palette and theme definitions;
- typography and visual tokens;
- terminology and common concepts;
- Kitty, shell, editor, Git, and common development workflows;
- wallpaper and appearance preferences;
- predictable high-level keyboard/workflow conventions.

They may differ in:
- window manager and compositor;
- status bar and system tray integration;
- notifications and lock screen;
- OS-level settings and permissions;
- window/application lifecycle behavior;
- platform-specific controls and automation APIs.

Do not create fake parity where the platform cannot support a feature. Document the difference while retaining the shared design intent.

### 6.7 AI is a first-class, opt-in desktop capability

AI agent integration is an important part of Skein's identity and product direction, inspired by the agent-centric workflow that informed the existing project. However, AI must be a user-controlled feature, not a mandatory part of every installation. Some users do not want AI interfaces, agent integrations, skill deployment, or related components on their systems.

The Linux implementation should provide a native Skein Agents/AI surface integrated into Quickshell and the normal desktop workflow when the AI foundation is enabled. The macOS companion should provide an equivalent, platform-native entry point. The underlying agent clients remain independent tools; Skein provides a coherent integration and management experience rather than attempting to become a model or agent runtime itself.

The AI foundation is independent of the four installation profiles. `Minimal`, `Work/Development`, `Hybrid`, and `Gaming` must all support it, but none may force it on. The installer must expose an explicit **Enable Skein AI integration** toggle. The same setting must be available later in Skein Settings on Linux and macOS, so users can enable or disable the feature after installation.

**Recommended default:** OFF on a fresh installation. Explain the feature clearly and make enabling it straightforward. Do not interpret profile choice as consent to enable AI.

When enabled, the experience should include, subject to the actual repository audit:
- a discoverable Agents/AI panel or control surface, launcher entry, and keyboard-accessible entry point;
- a list of installed/available agent harnesses with clear install, launch, default-selection, update, and removal workflows where supported;
- a unified view of configured agents/providers and their available subscription, quota, balance, or local-usage status when documented interfaces or local records expose that information;
- a provider/model setup flow for supported subscriptions, API-backed services, OpenAI-compatible endpoints, and local models;
- a shared global agent-instructions experience and project-level instruction support;
- access to the shared Skein skill library, with skill discovery and documentation;
- useful Skein-aware starter actions (for example: customize Skein, create or adjust a theme, work on a desktop component, diagnose a desktop issue, or contribute to Skein) where those skills actually exist;
- a CLI/API counterpart for scripting and agent-driven workflows, using the existing Skein CLI conventions where possible;
- status or usage information only where it is exposed through supported local records or documented provider interfaces. Do not scrape private billing pages or invent usage data.

The panel should remain useful when the feature is enabled but no agent has been installed or authenticated: explain the available setup paths and allow the user to choose, skip, or defer setup. Do not force a default provider, account, model, or paid subscription.

**When disabled:**
- hide or remove Skein's Agents/AI panels, launcher entries, shortcuts, and AI-specific settings other than the master enable toggle;
- do not activate Skein-managed agent adapters, AI-specific services, polling, or background processes;
- do not deploy or activate Skein-managed shared AI instructions/skill discovery links for that user session;
- do not install AI-specific integration packages solely for the disabled feature;
- do not uninstall third-party agent applications or delete user-owned instructions, skills, credentials, model files, or agent data;
- preserve migrated skill/instruction data and configuration safely so the user can re-enable the feature without losing work.

Disabling Skein's AI foundation means disabling Skein's integration layer. It does not claim to disable or uninstall every independently installed third-party AI application on the machine.

AI integration must follow Skein's minimalism principles. Even when enabled, individual agent binaries, desktop AI apps, local inference engines, model downloads, background gateways, and provider-specific runtimes remain separately selected by the user and should not run unless needed. The feature must not require an always-running AI daemon.

### 6.7.1 AI foundation toggle behavior and configuration

The installer and Skein Settings must expose the same user-facing setting, for example `Enable Skein AI integration`.

Requirements:
- The setting is independent of the selected software profile and GPU/CPU hardware configuration.
- Fresh installations default to OFF. The user can explicitly enable it during installation.
- Skein Settings on Linux and macOS must allow enabling or disabling it later.
- The selected state must be visible, persistent, and represented as one declarative feature option where Nix manages the installation (for example, a boolean option such as `skein.features.ai.enable`; choose the final namespace during implementation). Keep this option independent from profile and hardware options.
- On NixOS/nix-darwin, if a change requires a package-closure or system-module rebuild, show what will change and request confirmation before applying the rebuild. Never silently mutate the Nix store or system configuration.
- Turning the feature OFF must be reversible and non-destructive. Preserve user-created skills, instructions, credentials, provider settings, and third-party agent installations.
- Turning it ON must restore the Skein UI, skill discovery, shared-instruction adapters, and supported agent integrations without forcing a model/provider selection or authentication.
- The UI must explain what the toggle enables, what stays installed when disabled, and what data is retained.
- Do not send telemetry, contact model providers, install agent clients, authenticate accounts, download models, or start local inference merely because the toggle is enabled.
- Users may separately choose agent clients, providers, local runtimes, MCP servers, and permissions after enabling the foundation.

The common product code may contain the capability, but a disabled installation must not expose or activate the AI experience. Keep the off-state lightweight and free of AI-specific background activity.

### 6.7.2 macOS AI foundation: native companion, shared core

macOS must provide the same Skein AI capabilities and user-facing concepts as SkeinOS, but it must use macOS-native integration points. There is no macOS ISO and no expectation that Quickshell, Hyprland, or Linux desktop services run on macOS.

**Shared Skein AI Core**

Treat Skein AI Core as a cross-platform component, separate from both operating systems and from either desktop UI. It should define and implement the reusable behavior that both platforms need:
- shared configuration schema and feature-state semantics;
- provider- and harness-neutral agent discovery metadata and adapter contracts;
- the canonical Skein first-party skill catalogue and metadata;
- shared instructions and skill provenance/version information;
- common operations for listing agents, checking availability, launching a selected client, and presenting supported status data;
- a small, documented CLI/API for scripting and UI integration where useful.

AI Core should be a library and/or on-demand CLI process unless the audit demonstrates a concrete need for a long-running process. Do not introduce a permanent daemon simply to keep the AI panel or menu-bar entry available. UI clients should invoke the core on demand or use an explicitly justified, lightweight IPC mechanism.

**macOS presentation and OS adapter**

- Provide an equivalent Agents/AI entry point through an appropriate native macOS surface. Audit the existing menu-bar, launcher, automation, and settings tools before choosing the implementation. A menu-bar item, native settings view, launcher action, or small native companion app may be appropriate; do not introduce all of them or duplicate existing controls.
- Use the existing macOS UI stack where it is suitable. If a new native helper is justified, prefer a small, native implementation and keep its responsibilities limited to UI, permissions, and calls into Skein AI Core.
- Do not attempt to run the Linux Quickshell Agents panel on macOS. Share design tokens, terminology, states, workflows, and configuration concepts, not Linux UI code that depends on Wayland or Quickshell.
- Provide the same conceptual features available on Linux: discover supported installed agents, choose a preferred agent where supported, launch an agent, inspect available skills, manage supported integrations, and configure providers. Clearly distinguish features that cannot be implemented identically on macOS.
- Use macOS Keychain or another supported macOS credential store for secrets when the provider/client supports it. Credentials must never be embedded in the Flake, derivations, Nix store paths, logs, or ordinary generated configuration.
- Request macOS permissions only when a specific enabled feature requires them. Explain why the permission is needed and what it allows. Do not request Accessibility, Automation, Full Disk Access, or other sensitive permissions merely to enable the basic AI foundation.
- Do not create a LaunchAgent or persistent background process by default. If a specific user-enabled integration genuinely requires a background process, explain its purpose, resource impact, lifecycle, and removal path, and make it separately opt-in.

**macOS configuration and toggle lifecycle**

- The initial macOS setup/onboarding flow must offer the same `Enable Skein AI integration` choice as the Linux installer. Fresh Skein-managed macOS configurations default to OFF unless the user actively enables it.
- Skein Settings on macOS must expose the same master toggle and explain what is enabled, what remains installed, and what data is retained when disabled.
- On a Nix-managed Mac, the declarative feature option is the source of truth. If changing the toggle changes Home Manager deployments, agent adapters, package closure, or nix-darwin configuration, stage the desired configuration change, show a review/diff, and require explicit user approval before applying `darwin-rebuild switch` (or the configured equivalent). Never silently run a system rebuild from a toggle click.
- The UI may immediately hide/disable Skein's AI surfaces while a disable operation is pending, but it must clearly show whether the declarative configuration has been applied. Do not claim the system is fully disabled until the relevant activation has succeeded.
- When enabling, deploy the shared skill/instruction adapters and optional Skein AI UI only after the user approves the configuration change. Do not install every agent client, authenticate a provider, download model weights, or enable a LaunchAgent automatically.
- When disabling, deactivate Skein-managed AI UI and adapters through the same reviewed configuration/apply path. Preserve the canonical skills, instructions, credentials in Keychain, provider preferences, third-party agent applications, and model files so that re-enabling is non-destructive.
- If Skein is used on a Mac without the Nix-managed setup, document a supported native/manual mode rather than pretending nix-darwin is present. Keep the same setting semantics and data-preservation guarantees.

**macOS acceptance checks**
- Test initial setup with AI OFF and with AI explicitly enabled.
- Test the Settings toggle in both directions and verify that a Nix-managed change requires a visible, user-approved apply step.
- Verify that shared skills and instructions are discoverable by each supported macOS agent through its documented path adapter.
- Verify credential access uses the appropriate macOS credential mechanism and that no secret appears in Nix outputs, logs, or generated files.
- Verify the basic AI experience works without Accessibility or Automation permission; request those permissions only for specific features that need them.
- Verify no AI-related LaunchAgent, model server, or periodic polling process appears unless separately enabled by the user.
- Verify disabling Skein AI does not uninstall or damage independently installed agents or delete user data.

### 6.8 Portable agent instructions and skills

Use a shared, provider-neutral instruction and skill source of truth:
- shared user instructions: `~/.agents/AGENTS.md`;
- shared user skill collection: `~/.agents/skills/`;
- project-specific instructions: repository-level `AGENTS.md` files;
- portable skills: one directory per skill containing a `SKILL.md` plus optional scripts, references, and assets.

Treat the Agent Skills format as the portability baseline. A skill should have the required metadata and a clear description of when it should be used. Keep skill instructions focused and use progressive disclosure: agents discover the skill from its metadata and load the full instructions/resources only when relevant.

Because compatible agents may use different discovery paths, Skein/dotfiles should provide small, auditable adapters or symlinks into each supported harness's documented locations. Do not assume every client supports the same global path. Do not overwrite an existing client-specific instruction file or a user's own skill. Detect conflicts, back up existing content, and provide a non-destructive merge/override strategy. A user-created skill with the same name should have a documented precedence rule.

Migrate every existing first-party and user-authored skill found during the audit, including its scripts, references, assets, and dependencies. This includes the Omarchy-derived skill set and any additional custom skills, not only the skills currently exposed in the Agents panel. For Omarchy-derived skills, check the upstream license and attribution, preserve required notices, adapt the commands and concepts to Skein/SkeinOS, and remove stale Omarchy-specific assumptions only after an equivalent Skein workflow exists. Where a skill is renamed from an Omarchy-specific name to a Skein name, document the mapping and preserve compatibility aliases where useful. Do not silently drop, flatten, or rewrite skills without documenting the change.

---

## 7. Shared Skein architecture

### 7.1 Shared core

Keep platform-independent data and concepts together where doing so reduces duplication:
- theme schema and palette sources;
- design tokens;
- shared assets and wallpapers;
- configuration validation;
- shared terminology and keybinding concepts;
- user-facing CLI commands and documented interfaces, where cross-platform behavior is meaningful.

Do not force all code into a shared core. UI and OS integrations that are genuinely platform-specific should remain in their platform implementations.

### 7.2 Linux implementation

- Keep Hyprland as the compositor/window-manager integration.
- Keep Quickshell/QML as the desktop UI foundation.
- Preserve and improve the existing panels, launcher/search, notifications, OSD, lock-screen integration, wallpaper/theme switching, and other current functionality after the audit.
- Keep integration with system services and hardware out of the platform-independent theme core.
- Do not replace existing functionality with unrelated desktop utilities unless there is a specific, demonstrated benefit and the owner approves.

### 7.3 macOS implementation

- Audit and preserve the tools currently used in the macOS setup.
- Use native macOS APIs and integrations for features such as window management, menu bar/status items, notifications, lock screen, application launching, settings, and the AI/Agents entry point where appropriate.
- Reuse shared design tokens, themes, assets, terminology, configuration schemas, and workflow concepts.
- Do not try to duplicate every Linux feature; prioritize equivalent user workflows and coherent appearance.
- Keep native macOS conventions where they improve reliability and usability.
- The macOS AI/Agents UI is a native presentation adapter over the shared Skein AI Core. It must not depend on Quickshell, Hyprland, Wayland, or Linux services.
- Use the audited existing menu-bar/launcher/settings environment where practical. Do not add a separate menu-bar app, launcher, settings application, and background daemon if one small native entry point is sufficient.
- Use nix-darwin and Home Manager to deploy the optional macOS integration when the user has chosen to enable it. Keep the AI foundation disabled by default in a fresh Skein-managed Mac configuration.
- Use macOS Keychain (or another appropriate native credential store) for supported secrets. Never put secrets in Nix expressions or the Nix store.
- Respect macOS permissions. Request each sensitive permission only when the user invokes a feature that needs it; the basic Agents/AI entry point must not require broad system permissions.
- Avoid persistent LaunchAgents and local inference processes by default. Agent clients should launch on demand; background integrations must be separately explained and opt-in.
- Make changes to Nix-managed AI enablement reviewable. If a Settings change affects nix-darwin/Home Manager deployment, show the proposed configuration change and require explicit approval before running the configured rebuild/apply command.

### 7.4 Runtime data and immutable deployment

Nix store paths are immutable. Theme switching and runtime customization must never attempt to modify files inside the Nix store.

- Nix provides immutable theme definitions, templates, scripts, and package assets.
- Skein writes active/generated configuration into appropriate writable user directories.
- Generated files should be validated and updated safely.
- Keep user-selected state (active theme, wallpaper, preferences) separate from package assets and source templates.

### 7.5 Performance and reliability

- Prefer event-driven updates over high-frequency polling.
- Avoid duplicated watchers, timers, background daemons, or services.
- Do not repeatedly regenerate configuration or assets when inputs have not changed.
- Load expensive resources only when needed where practical.
- Make optional integrations genuinely optional.
- Measure actual idle and interactive behavior before micro-optimizing.
- Avoid constant animation or polling that increases CPU/GPU use or laptop power consumption.

### 7.6 AI agent and skill architecture

Keep the user-facing AI experience in Skein, shared user configuration in dotfiles/Home Manager, and OS-level security/deployment in the host system. Introduce a platform-neutral **Skein AI Core** for reusable agent, skill, instruction, and provider-integration logic. Linux Quickshell and the macOS-native UI are presentation/platform adapters over this shared core; neither desktop UI should reimplement the same agent-discovery and skill-management rules independently.

**Skein owns:**
- the platform-neutral Skein AI Core: shared configuration/schema, agent and skill metadata, adapter contracts, common operations, and a documented on-demand CLI/API where appropriate;
- the Linux Quickshell Agents/AI panel and the macOS-native companion surface;
- common UI states and concepts for installed agents, selected/default agent, setup status, skills, and supported usage/status data;
- Skein-aware starter actions and integration points;
- first-party Skein skills that teach agents how to inspect, customize, develop, troubleshoot, and contribute to Skein.

**Dotfiles/Home Manager owns:**
- shared `AGENTS.md` user instructions and personal skills;
- deployment of shared instructions and skills to the user's home directory;
- supported per-agent configuration adapters and symlinks;
- user-selected agent client packages and non-secret preferences where suitable;
- shared AI configuration on Linux and macOS, with platform-specific package/path overrides.

**SkeinOS owns:**
- the NixOS-side installation and system integration of the AI foundation;
- SkeinOS-specific skills for system configuration, hardware diagnostics, gaming troubleshooting, recovery, and supported maintenance workflows;
- the security boundary for privileged operations and host-level tools.

**Agent clients and model providers remain independent.** Support a practical, audited catalog of harnesses (for example, Claude Code, OpenAI Codex, OpenCode, or other compatible clients) without hard-coding the product to one vendor. Keep the distinction between an agent harness, a model/provider, a subscription/account, and a local inference runtime clear in both UI and configuration. Where Nix or Homebrew manages an agent binary, use that package manager as the update source of truth and disable conflicting in-app self-updaters where supported. Do not silently install a second copy through a vendor shell installer.

**Local models:** support compatible local runtimes such as Ollama or LM Studio where practical, but keep them optional. Do not download models during OS installation. Detect/report relevant hardware capability where possible, but let the user choose whether to run local inference. Do not start a model server automatically unless the user enables it.

**Usage/status data:** use supported local usage records or documented APIs and provider adapters. Keep collection local by default. Clearly label unknown/unavailable data; never infer or fabricate token counts, balances, quotas, or subscription status.

**Security requirements:**
- never place provider credentials, OAuth tokens, API keys, or local endpoint secrets in the Nix store or version control;
- use OS credential stores/keychains or private user-owned files with restrictive permissions, selected according to platform support;
- agents run as the normal user and must not receive implicit root privileges;
- privileged operations require a separate, explicit user-approved path;
- show the command/action and scope before running system-changing operations where the client supports it;
- keep MCP servers, tool connectors, browser automation, and filesystem/network permissions opt-in and visible;
- do not expose secrets through logs, diagnostics, usage panels, or generated prompts;
- do not automatically execute scripts bundled in a skill merely because the skill is discovered or installed; inspect provenance and run scripts only when the user/agent task explicitly calls for them under the applicable permission model;
- provide plan/review-first guidance and a straightforward rollback path for system customization tasks.

**Lightweight behavior:** when AI is enabled, do not run a permanent AI daemon just to show the panel. Prefer on-demand process launch and event-driven status updates. When AI is disabled, omit or deactivate the integration UI, adapters, and AI-specific background activity. Agent binaries and local runtimes are optional in either state.
---

## 8. Shared user environment and terminal

The owner's default terminal is **Kitty** on both Linux and macOS.

Keep the shared user environment in the dotfiles/Home Manager layer, not inside Skein unless a specific file is truly part of Skein itself. Shared configuration should include where applicable:
- Kitty configuration, fonts, keybindings, and Skein theme integration;
- Zsh or the actual shell confirmed by repository audit;
- Neovim;
- Tmux;
- Git;
- common CLI utilities;
- shared fonts and application theme conventions.

Preserve existing behavior when migrating. Do not replace a tool merely because another one is easier to package. Use platform-specific overrides only where necessary.

---

## 9. SkeinOS system philosophy

### 9.1 Minimal and performant by design

SkeinOS must be built from a minimal NixOS base and add only what the selected installation profile and detected hardware require.

Requirements:
- no unrelated desktop environment;
- no duplicate bars, launchers, notification daemons, portals, audio services, or settings utilities;
- no unnecessary always-running daemons;
- no large default application bundle in Minimal;
- no duplicated package definitions across profiles;
- optional applications and services remain opt-in;
- a small, well-defined set of system services;
- essential security, accessibility, networking, firmware, audio, and device support must not be removed in the name of minimalism.

The installed system should feel complete and useful, not like an empty base installation requiring extensive manual configuration.

The Skein AI foundation is an optional desktop/system capability available on every profile. The installer and Skein Settings provide an independent enable/disable toggle; fresh installations default to OFF. When enabled, the Agents/AI surface, shared instructions, first-party skills, and supported agent discovery/management integration are available even in `Minimal`. When disabled, Skein does not expose or activate its AI integration layer. This toggle does **not** automatically install every AI client, provider SDK, local model runtime, model weight, or background agent service.

### 9.2 Performance policy

Use supported NixOS defaults as the baseline. Add hardware- or gaming-specific changes only when they are compatible with the supported hardware and shown to help.

Measure and record at least:
- boot time;
- idle RAM and CPU use after the desktop settles;
- number and purpose of active services/processes;
- installed system closure size and ISO size;
- GPU/Vulkan functionality;
- game FPS and, more importantly, frame-time consistency/stutter;
- controller, audio, suspend/resume, and network reliability;
- behavior under gaming and normal desktop workloads.

Do not publish absolute performance claims until a repeatable baseline and test method exist. Keep a documented baseline and compare changes against it.

### 9.3 CPU configuration and optimization

Detect CPU vendor, model, architecture/features, and core topology. Use this information for safe hardware-specific configuration where supported.

Allowed baseline behavior:
- select the correct supported CPU microcode configuration;
- use supported kernel drivers and standard CPU frequency/power-management facilities;
- respect hybrid-core topology and the normal Linux scheduler;
- apply conservative laptop/desktop power defaults appropriate to the detected platform;
- expose advanced performance choices as explicit options if needed.

Do not automatically:
- overclock or undervolt;
- change PBO, power limits, thermal limits, or voltage settings;
- force an aggressive CPU governor at all times;
- apply microarchitecture-specific compiler flags to general-purpose binaries without considering portability;
- choose a custom kernel/scheduler solely based on marketing claims.

Any CPU tuning beyond safe vendor/driver defaults must be benchmarked on representative hardware and must include a fallback.

---

## 10. Four installation profiles

The installer must offer the same four profile concepts already present in the owner's dotfiles. Audit the existing profile definitions and migrate their actual package and behavior semantics. Do not silently rename, merge, or redefine them.

These are composable software starting configurations, not four separate operating systems or hardware modes. All begin with the common usable Skein desktop/base. `Minimal` is the lean base; `Work/Development` adds the audited development set; `Gaming` adds the validated gaming set; `Hybrid` combines Work/Development and Gaming with duplication removed. Users should be able to add capabilities declaratively after installation. Profile selection is independent from CPU/GPU detection and independent from the optional AI enablement toggle.

All profiles share the minimal SkeinOS base and the Skein desktop. Profile selection determines the extra application sets and profile-specific configuration.

### 10.1 `Minimal`

Purpose: a lightweight, everyday Skein desktop with only essential system and desktop components.

- NixOS base and required hardware support;
- Skein desktop and dependencies;
- essential utilities and a small set of sensible defaults;
- no full development toolchain bundle;
- no full gaming application/utility bundle;
- no duplicate or optional background services;
- optional Skein AI integration, controlled by the independent installer/Settings toggle; when enabled, it exposes shared instructions, the first-party skill library, and an on-demand path to configure compatible agent clients;
- no AI-specific UI, integration packages, or background activity when the AI toggle is disabled.

Minimal must still be a usable desktop, not a bare command-line-only system, unless the current dotfiles profile explicitly defines otherwise. Confirm semantics during the audit.

### 10.2 `Work/Development`

Purpose: a productive environment for software development and technical work.

- everything required by the Minimal base;
- the existing development tools, runtimes, editors, language toolchains, containers, and utilities that the current Work/Development profile defines;
- development-related services only where required;
- no automatic inclusion of the full gaming application bundle unless it is part of the audited existing profile or explicitly selected;
- the same optional AI foundation as every other profile; development-focused agent workflows may be highlighted when AI is enabled.

Do not invent a large default developer stack. Port the current profile's real intent and package list, then identify optional components.

### 10.3 `Hybrid`

Purpose: a combined Work/Development and Gaming workstation.

- common Minimal base;
- the Work/Development feature set;
- the Gaming feature set;
- deduplicated packages and services;
- avoid duplicate launchers, overlays, monitoring utilities, or background processes;
- support the same independently optional AI foundation as the other profiles.

The `Hybrid` software profile is not the same thing as hybrid graphics hardware. These are separate concepts and must be represented separately in code and UI.

### 10.4 `Gaming`

Purpose: a gaming-focused Skein desktop with a lean default application set.

- everything required by the Minimal base;
- Steam and the required compatibility/32-bit graphics support;
- supported Proton tooling and controller integration;
- Gamescope, GameMode, and MangoHud where appropriate and validated;
- graphics and power configuration appropriate to the detected hardware;
- no full development toolchain bundle unless separately selected or required by the audited existing profile;
- support the same independently optional AI foundation as every other profile.

Additional launchers, recording tools, overlays, performance dashboards, and game stores should remain optional unless the current profile or a documented user need establishes that they belong in the default Gaming profile.

### 10.5 Profile composition and lifecycle

- Model profiles as composable NixOS/Home Manager modules or feature sets, not four unrelated operating-system configurations.
- Make the same AI foundation available to all four profiles, controlled by one independent opt-in setting; profile choice must neither enable nor disable it.
- Let profiles add AI-related recommendations or optional tools only when the AI foundation is enabled; never use profile selection as consent.
- The installer asks the user to select one starting profile.
- Store the selected profile declaratively in the installed configuration so it can be inspected and changed later.
- Keep hardware configuration separate from the software profile.
- Design modules so users can add optional capabilities after installation without reinstalling.
- A future profile-switching interface may update the declarative selection and rebuild the system, but must be safe, transparent, and must not delete user data. Do not make a risky profile-switching UI a prerequisite for the first release.
- Make the profile package lists traceable to the existing dotfiles profile definitions.

---

## 11. One universal SkeinOS ISO and installer

### 11.1 Release model

The intended release artifact is **one universal SkeinOS installation ISO**, not separate AMD and NVIDIA ISOs.

The ISO should:
- boot on documented supported AMD- and NVIDIA-GPU systems;
- detect hardware automatically;
- present the four software profiles;
- generate the correct persistent installed-system configuration;
- provide one consistent installer experience and release process;
- keep the final installed system free of unnecessary drivers and packages for hardware it does not use.

The live ISO may need a broader driver set or a safe graphics fallback to boot across hardware. This is an installer/live-environment cost, not a reason to install every GPU driver into the final system. Measure the live image size and document the trade-off.

If a single ISO encounters a genuine technical blocker, first investigate a safe-graphics live mode or a minimal installer path. Separate images are a fallback only after the blocker, user impact, and maintenance cost have been documented and approved.

### 11.2 Installer flow

The default installation flow should be short, clear, and difficult to misuse:

1. **Boot and hardware scan** — detect hardware and identify unsupported/ambiguous cases.
2. **Profile selection** — `Minimal`, `Work/Development`, `Hybrid`, or `Gaming`.
3. **Hardware summary** — show detected CPU/GPU devices and the driver/configuration that will be used. Allow an advanced override when auto-detection is wrong.
4. **Storage and installation settings** — disk, filesystem/partitioning, encryption, user, hostname, locale, keyboard, and network as appropriate.
5. **Review** — show profile, hardware mapping, disk operations, and main package groups before any destructive operation.
6. **Install** — write the selected profile and hardware modules to the installed declarative configuration.
7. **AI foundation toggle** — show an explicit `Enable Skein AI integration` toggle, default OFF on fresh installations. Explain that enabling it adds the Agents/AI surface, shared instructions, skill discovery, and supported agent-management integrations. The user may enable it now or later in Skein Settings.
8. **Optional agent setup** — only if the AI foundation is enabled, let the user choose specific agent harnesses/providers or defer setup. Do not install every client, authenticate an account, download model weights, or require network/provider authentication to install SkeinOS.
9. **First boot** — verify the graphics stack and bring up Skein. Show the Agents/AI surface only if the user enabled the AI foundation.

Do not overwhelm the default path with technical jargon. Advanced storage, boot, driver, and tuning options should be available progressively, with safe recommendations.

### 11.3 Hardware detection: GPU

Detect all relevant GPU devices, not just the first device returned by a command. Record vendor, device/model, PCI identity, architecture/generation where available, and whether the device is integrated or discrete.

**AMD GPU path**
- Use the supported in-kernel AMDGPU driver and required firmware.
- Use the supported Mesa graphics stack and RADV as the normal Vulkan path where appropriate.
- Enable 32-bit graphics support in installed Gaming and Hybrid profiles for Steam/compatibility.
- Do not add AMDVLK by default; only consider it for a documented compatibility requirement.

**NVIDIA GPU path**
- Select a supported NVIDIA driver branch matching the detected GPU generation and the pinned Nixpkgs/NixOS release.
- Prefer the open NVIDIA kernel modules only when supported by the selected driver and GPU generation; do not hardcode a generation rule without checking the pinned release documentation.
- Configure the supported Wayland/modesetting and Vulkan paths.
- Enable the required 32-bit graphics support in installed Gaming and Hybrid profiles.
- Keep proprietary NVIDIA components out of the final installed system when no NVIDIA GPU is present.

**Intel graphics and other devices**
- Detect Intel integrated/discrete graphics where present and provide a documented supported path where feasible.
- Do not mistake an Intel iGPU used for display/compute alongside an AMD/NVIDIA dGPU for an unsupported system automatically.
- Document which GPU vendors and generations are in the initial support matrix.

### 11.4 Hybrid and multi-GPU systems

Support or explicitly document systems such as:
- AMD iGPU + NVIDIA dGPU;
- Intel iGPU + NVIDIA dGPU;
- multiple AMD/NVIDIA adapters;
- desktop systems with more than one graphics card.

The installer must list all detected GPUs and choose a sensible primary/display/rendering configuration. If it cannot confidently determine the user's preferred configuration, ask rather than guessing.

Do not conflate hybrid graphics with the `Hybrid` software profile. The installer may show both independently.

### 11.5 Hardware detection: CPU

Detect CPU vendor, model, architecture/features, and core topology where available.

- Select supported AMD or Intel microcode configuration.
- Apply only conservative, supported kernel/CPU driver and power-management defaults.
- Respect hybrid-core topology on supported Intel systems.
- Use a sensible desktop/laptop power policy where detection is reliable.
- Do not overclock, undervolt, or change firmware-level tuning automatically.
- Report CPU tuning decisions in the installation summary.
- Keep CPU vendor independent of GPU vendor: AMD CPU + NVIDIA GPU and Intel CPU + AMD GPU are valid combinations.

### 11.6 Universal live ISO graphics strategy

A universal ISO must be tested on both AMD and NVIDIA systems. Evaluate two acceptable strategies:

1. Include the live graphics support needed for a fully graphical Skein installer on supported AMD and NVIDIA hardware; or
2. Provide a reliable generic/safe-graphics live mode and use detected hardware to generate the correct full driver configuration for the installed system.

Choose based on actual boot reliability, Wayland/Quickshell compatibility, image size, and maintenance burden. A working live desktop is desirable, but do not claim that the live session is fully accelerated if it is using fallback graphics.

The installed system must always receive the correct persistent GPU configuration; success in the live environment alone is insufficient.

### 11.7 Technical implementation requirements

- Use a single shared NixOS base and a shared set of hardware/profile modules.
- Hardware detection should generate or select declarative Nix configuration; avoid opaque imperative post-install mutations.
- Keep the selected profile and detected hardware choice visible in the resulting configuration.
- Ensure the installer can recover or report a clear error if detection fails.
- Do not silently install the wrong GPU driver or silently skip required CPU microcode.
- Validate the resulting Flake/NixOS configuration before applying it to the target disk where possible.
- Provide an advanced manual override with warnings and a safe default.
- Test the universal ISO in virtual machines and on representative physical AMD and NVIDIA systems.

---

## 12. macOS as a first-class companion

The MacBook remains macOS; do not attempt to turn it into NixOS or recreate the Linux desktop stack on it.

Use:
- `nix-darwin` for declarative macOS system configuration;
- Home Manager for shared user-level configuration;
- the existing macOS Skein integrations and tools after auditing them;
- the shared Skein theme/design system for visual consistency.

The same four profile concepts should be represented in the shared configuration model where useful. Their package mappings are platform-specific:
- `Minimal` maps to the lean shared user environment and essential macOS tools;
- `Work/Development` adds the macOS-compatible development toolchain and utilities;
- `Hybrid` combines applicable development and macOS-compatible gaming tools without importing Linux-only packages;
- `Gaming` maps only to gaming tools and applications that are actually useful and supported on macOS.

Do not pretend the macOS profiles are identical to the Linux profiles. Document package differences while preserving profile intent and naming. The Linux ISO profile selector is not a macOS installer; the Mac's profile is selected through its Nix configuration and can be changed declaratively.

Kitty remains the default terminal on the MacBook as well as Linux.

---

## 13. Proposed repository ownership and structure

Keep the existing repositories and migrate incrementally.

### 13.1 `skein`

Owns:
- shared Skein design tokens, themes, assets, and configuration schema;
- Linux Hyprland/Quickshell implementation;
- macOS-native integrations;
- Skein CLI/runtime behavior;
- packaging metadata and optional Nix packaging integration;
- UI/UX tests and documentation;
- first-party Skein-specific portable Agent Skills, including their `SKILL.md`, scripts, references, and assets.

### 13.2 `dotfiles`

Owns:
- `flake.nix` and `flake.lock`;
- NixOS host configuration;
- nix-darwin host configuration;
- shared and platform-specific Home Manager modules;
- the four named profiles and their package mappings;
- Kitty, shell, Neovim, Tmux, Git, fonts, and personal user settings;
- Skein package/module consumption;
- personal/shared agent instructions, user-authored skills, and Home Manager deployment/adapters for supported AI clients.

### 13.3 Future `skeinos` distribution layer

Create when appropriate for:
- universal ISO and installer;
- default release configuration and branding;
- hardware detection and configuration generation;
- release automation, testing, checksums, and update guidance;
- public documentation and recovery procedures;
- SkeinOS-specific portable skills for NixOS configuration, hardware/gaming diagnostics, and supported recovery workflows.

The initial installer work may live in the dotfiles repository while the design is experimental. Do not prematurely duplicate NixOS modules between repositories. Prefer reusable Nix modules/packages or a clearly versioned Skein input.

### 13.4 Illustrative layout

This is a conceptual target, not a demand to move every existing file immediately:

```text
 dotfiles/
 ├── flake.nix
 ├── flake.lock
 ├── hosts/
 │   ├── desktop/
 │   └── macbook/
 ├── profiles/
 │   ├── minimal.nix
 │   ├── work-development.nix
 │   ├── hybrid.nix
 │   └── gaming.nix
 ├── modules/
 │   ├── nixos/
 │   │   ├── base/
 │   │   ├── hardware/
 │   │   ├── graphics/
 │   │   ├── gaming/
 │   │   └── development/
 │   ├── darwin/
 │   └── home/
 │       ├── shared/
 │       │   ├── agents/       # shared instructions, personal skills, client adapters
 │       │   └── ...
 │       ├── linux/
 │       └── macos/
 └── installer/              # experimental until the system is validated

 skein/
 ├── core/                    # shared schema, tokens, themes, assets
 ├── linux/                   # existing Hyprland + Quickshell/QML implementation
 ├── macos/                   # audited native implementation
 ├── skills/                  # first-party portable Skein Agent Skills
 ├── packaging/
 └── docs/

 skeinos/                     # future distribution/release repository
 ├── flake.nix
 ├── installer/
 ├── hardware-detection/
 ├── images/
 ├── profiles/
 ├── release/
 ├── skills/                  # SkeinOS/NixOS operations and diagnostics skills
 └── docs/
```

---

## 14. Delivery sequence

Do not begin with the ISO. Establish the shared experience and a working NixOS desktop first.

### Stage A — Repository and profile audit

Deliver the audits described in Section 5, including the exact current profile semantics. No broad refactor yet.

### Stage B — Skein UX and design-system refinement

- Review current Linux and macOS experiences.
- Prioritize search, redundant menus, interaction consistency, accessibility, and terminology.
- Preserve effective visuals; redesign where there is a clear UX/design-system benefit.
- Define shared design tokens and theme schema.
- Implement small changes and validate complete user flows.

### Stage C — Shared Nix foundation and Mac first

- Learn Nix fundamentals and Flakes.
- Add Home Manager to the dotfiles Flake.
- Migrate common user tools to macOS first, including Kitty, shell, Git, Neovim, and Tmux.
- Add nix-darwin while preserving existing macOS tools and workflows.
- Connect the Mac Skein integration to the shared theme system.

### Stage D — NixOS base in a VM

- Build a minimal NixOS configuration.
- Add boot, networking, firmware, audio, graphics, and required system services.
- Boot into Skein without an unrelated desktop environment.
- Confirm recovery and rollback.

### Stage E — Migrate the four profiles

- Port the existing `Minimal`, `Work/Development`, `Hybrid`, and `Gaming` definitions from the dotfiles.
- Separate shared base modules, profile modules, hardware modules, and user-level Home Manager modules.
- Verify profile contents and avoid duplicate packages/services.

### Stage F — Hardware and gaming optimization

- Add AMD, NVIDIA, and supported Intel graphics paths.
- Add CPU vendor/microcode and safe power-management configuration.
- Validate Vulkan, 32-bit graphics, Steam, Proton, controller, audio, Gamescope, GameMode, and MangoHud as appropriate.
- Benchmark and document performance; retain only justified tweaks.

### Stage G — AI agent platform and skill migration

- Build the Skein Agents/AI surface on Linux and the native companion entry point on macOS.
- Port every audited first-party and user-authored skill, including scripts, references, and assets.
- Adapt Omarchy-derived skills to Skein/SkeinOS commands and concepts after license/attribution review.
- Establish `~/.agents/AGENTS.md`, `~/.agents/skills/`, project-level instructions, and per-harness discovery adapters.
- Add provider-neutral install/launch/default/remove/update flows where supported.
- Add optional local-model integrations without preloading model weights or running a model server by default.
- Validate credential storage, permissions, plan/review-first operations, and cross-platform behavior.

### Stage H — Universal ISO and installer

- Build one universal ISO.
- Implement hardware detection and the four-profile selector.
- Generate persistent NixOS configuration from the selected profile and hardware mapping.
- Test live graphics and safe-mode behavior on AMD and NVIDIA hardware.
- Verify the resulting installed systems.

### Stage I — Release hardening

- Document supported hardware and known limitations.
- Provide checksums, upgrade/recovery instructions, and rollback guidance.
- Test installation, first boot, updates, profile changes, and recovery.
- Keep the Mac companion configuration and shared design system in release scope.

---

## 15. Acceptance criteria

### Skein Linux

- Existing useful functionality is inventoried and preserved or migrated with explicit approval.
- Hyprland and Quickshell remain the Linux foundation.
- Search has a documented and predictable interaction model.
- Redundant menus/controls are consolidated without making common actions difficult to discover.
- Focus, keyboard operation, dismissal, action feedback, terminology, and component states are consistent.
- The visual design is governed by a shared design system. Existing visuals are retained where effective; justified redesigns are allowed.
- The interface is minimal, intuitive, accessible, and responsive.
- Skein does not create needless polling, duplicate daemons, or background load.
- Skein remains usable without Nix/NixOS.

### Skein macOS

- Existing macOS tools and workflows have been audited and preserved unless an approved improvement replaces them.
- Shared themes, typography, colors, assets, terminology, and common workflows align with Linux where practical.
- Native macOS behavior is used where appropriate.
- Kitty remains the default terminal.
- macOS is treated as a first-class product target, not a later add-on.
- The same shared agent instructions and first-party skills are available to supported macOS clients, with native credential storage and platform-specific discovery adapters.

### Nix and personal configuration

- The Mac is managed with nix-darwin and Home Manager.
- Linux is managed with NixOS and Home Manager.
- Shared user configuration is reused where supported, with platform-specific overrides.
- The four profile names and semantics are represented in the Nix configuration.
- Skein's runtime theme switching never modifies the Nix store.
- Secrets are not committed or exposed in derivations/store paths.

### AI integration and skills

- Every Linux profile and the macOS companion support the same optional AI foundation.
- The installer exposes an independent AI enablement toggle, default OFF on fresh installations; Skein Settings can change the setting later on both platforms.
- With AI disabled, Skein's AI UI, adapters, skill/instruction deployment, and AI-specific background activity are absent or inactive.
- With AI enabled, the Agents experience and skill/instruction integrations work without forcing any agent harness, provider, account, subscription, or model.
- Disabling AI is reversible and does not delete user data, third-party agent installations, skills, instructions, credentials, or model files.
- Toggling AI from Skein Settings follows the correct declarative apply/rebuild flow on NixOS and nix-darwin when package or module changes are required; no silent imperative system mutation occurs.
- The shared `AGENTS.md` instructions are available to supported clients on both platforms without overwriting existing user instructions.
- Every existing first-party and user-authored skill identified in the audit is migrated or explicitly documented as intentionally retired; none are silently dropped.
- Skills follow the portable `SKILL.md` format and preserve scripts, references, assets, dependencies, and required attribution.
- Supported per-agent path adapters are tested; unsupported clients are documented honestly.
- Credentials never enter Git or the Nix store.
- Agents receive no implicit root privileges; privileged operations, MCP/tool permissions, and system-changing actions require explicit user control.
- No permanent local-model service or high-frequency usage polling runs unless enabled.

### SkeinOS system

- The installed system uses a minimal NixOS base and boots directly into Skein.
- No unrelated desktop environment or duplicate desktop services are installed.
- `Minimal`, `Work/Development`, `Hybrid`, and `Gaming` are composable, validated profiles.
- The `Hybrid` software profile is distinct from hybrid GPU configuration.
- AMD and NVIDIA graphics paths work on the documented supported hardware.
- CPU vendor detection selects supported microcode and conservative hardware-aware defaults.
- No automatic overclocking, undervolting, or unverified performance tuning is applied.
- A repeatable benchmark baseline covers idle resource use, boot, storage/ISO size, gaming frame times, and stability.

### Universal ISO and installer

- One universal ISO is the planned release artifact.
- It boots on documented supported AMD- and NVIDIA-GPU systems, with a documented safe fallback where full live acceleration is unavailable.
- It detects CPU and all relevant GPU devices, including multi-GPU/hybrid arrangements.
- It offers the four profile choices in a clear installer flow.
- Profile selection and hardware selection are independent.
- The selected profile and hardware configuration are written declaratively into the installed system.
- The installer displays a clear summary before destructive disk operations.
- The final installation contains only the drivers and profile packages it needs.
- The ISO and installer are tested in VMs and on representative physical AMD and NVIDIA hardware.
- Support limitations are documented honestly; ambiguous hardware is not silently misconfigured.

---

## 16. Instructions to the coding agent

Act as a senior cross-platform desktop engineer, NixOS architect, and careful maintainer. The owner is learning Nix, so implementation must also teach the underlying concepts.

1. Start by auditing the actual `skein` and `dotfiles` repositories. Do not assume their contents.
2. The first response should be an audit and a prioritized plan, not a broad refactor.
3. Preserve current working Skein functionality and existing macOS tools unless a change is justified and approved.
4. Treat the current Skein visual design as a strong baseline, not a frozen design. Redesign components/layouts where justified by UX and design-system principles; do not redesign arbitrarily.
5. Pay particular attention to search behavior, redundant menus, focus, keyboard navigation, terminology, and consistent feedback.
6. Keep the Linux desktop based on Hyprland and Quickshell/QML.
7. Keep Kitty as the default terminal on both platforms.
8. Keep Skein independent of Nix at runtime.
9. Preserve the existing profile names and actual meanings: Minimal, Work/Development, Hybrid, Gaming. Audit package lists before porting them.
10. Keep hardware detection independent from profile selection.
11. The planned ISO is one universal ISO, not separate AMD and NVIDIA releases. Investigate live graphics constraints and propose a safe fallback if needed.
12. Detect CPU vendor/model/topology and all relevant GPU devices. Generate declarative NixOS configuration; do not make opaque post-install edits.
13. Do not apply aggressive or unmeasured CPU/GPU tuning.
14. Optimize for low resource use and gaming frame-time consistency, not benchmark marketing claims.
15. Keep the MacBook a first-class target from the beginning.
16. Follow `NIX_LEARNING_AND_MIGRATION_ROADMAP.md` for practical Nix learning. Explain relevant Nix concepts when they arise (configuration ownership, package/option changes, evaluation, builds, rebuilds, generations and rollback), but do not require Nix-language mastery or teach QML/Quickshell as a prerequisite for Skein work. Show complete changed files when useful, validate/evaluate before applying, and explain recovery.
17. Never perform destructive disk operations, switch the running system, or replace a working workflow without explicit approval.
18. Work in small, reviewable stages and report changed files, tests, results, risks, and remaining gaps.
19. Treat the AI foundation as a first-class but optional product capability. All four profiles and both platforms must support it, but provide an installer toggle and a reversible Skein Settings toggle; fresh installations default to OFF. Audit and migrate all existing agent integrations, shared instructions, skills, scripts, references, assets, provider setup flows, and relevant UI/CLI behavior.
20. When AI is enabled, use a provider-neutral agent architecture and make shared instructions and portable skills available across Linux and macOS. When disabled, do not expose or activate Skein's AI layer, and do not delete user data or third-party agent installations. Add per-harness adapters only for clients verified to support them.
21. Review Omarchy-derived code/skills for current upstream source, license, and attribution. Adapt Omarchy-specific commands and references to Skein/SkeinOS where appropriate; do not blindly copy or silently omit any skill.
22. Keep AI lightweight and secure: no credentials in the Nix store, no implicit root permissions, no forced provider, no automatic model downloads, and no local inference daemon unless explicitly enabled.

**First task:** audit both repositories and return the inventory, four-profile comparison, UX findings, architecture proposal, AI-agent/provider inventory, complete skill/instruction inventory (including licenses and dependencies), security/performance risks, and staged migration plan. Do not modify files during this initial audit.


---

## 17. AI integration references

Use these as current architectural references, not as instructions to copy Omarchy wholesale:

- Omarchy AI manual (agent installation, shared instructions, agents panel, local models, and skills): https://omarchy.org/manual/ai/
- Omarchy agents panel implementation notes: https://github.com/omacom/omarchy/blob/quattro/shell/plugins/agents/README.md
- Agent Skills open format and `SKILL.md` specification: https://agentskills.io/ and https://agentskills.io/specification

The Agent Skills format standardizes skill folder contents (`SKILL.md` plus optional scripts, references, and assets); it does not prescribe one universal installation path for every agent client. Verify each client's current discovery and configuration conventions before adding adapters.


---

## 18. Required final installation deliverables

The end state of this product program requires two separate installation artifacts. Neither substitutes for the other.

### 18.1 SkeinOS universal ISO

A bootable universal NixOS-based installation ISO for the documented supported Linux hardware matrix. It must detect relevant hardware, offer the four composable software profiles (`Minimal`, `Work/Development`, `Hybrid`, `Gaming`), keep hardware/profile/AI selections independent, generate declarative installed-system configuration, and provide reviewed disk operations plus recovery/rollback guidance.

### 18.2 Runnable macOS bootstrap/setup script

A versioned, tested, user-runnable macOS setup entry point for the existing MacBook. The preferred v1 deliverable is a single shell script with a documented interactive workflow. It must preflight the Mac, bootstrap Nix if required using a verified installation method, obtain or validate the dotfiles Flake, prepare the correct nix-darwin/Home Manager host, evaluate and preview changes, and require explicit approval before live system activation.

The bootstrap script configures macOS; it does not install SkeinOS, replace macOS, or run Linux-only Hyprland/Quickshell services. The Flake/nix-darwin/Home Manager remain the source of truth. The script must be idempotent, review-first, recoverable, secret-safe, and non-destructive to existing user data and independently installed applications. It must be run-tested on the supported Mac architecture(s) and include setup/update/rollback instructions.

### 18.3 Machine roles do not change the deliverable scope

The MacBook is the primary development workstation and the target for the macOS bootstrap. The Linux desktop remains the physical validation target for Linux Skein, SkeinOS hardware, gaming and the universal ISO. Choosing the Mac as the primary workstation does not make macOS the only target or reduce the universal ISO to a future possibility.

Detailed implementation and test requirements are in `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md` and `NIX_LEARNING_AND_MIGRATION_ROADMAP.md`.

---

## 19. Canonical SkeinOS product vision

The product north star for SkeinOS is maintained in `09-SKEINOS-PRODUCT-VISION.md` in the accompanying architecture pack. All agents and contributors must read it before making product/design trade-offs. It describes the intended experience: a lightweight, gaming-capable, NixOS-based Linux distribution built around the independent Skein desktop, with four composable installer profiles, hardware-aware declarative installation, optional provider-neutral AI integration, and a complete/recoverable system experience.

The vision document is a concise explanation of product intent; this specification remains the detailed source of requirements, constraints, security rules, platform boundaries, and acceptance criteria. When a proposed change appears to conflict with a detailed requirement, report the exact conflict and request a decision rather than silently overriding either document.
