# Learn Nix and Build SkeinOS — Learning and Migration Roadmap

**Purpose:** A practical learning path for moving the existing dotfiles, Linux desktop, and MacBook into one Nix-managed ecosystem, then building a lightweight NixOS-based system called SkeinOS.

**Learning principle:** Learn Nix by migrating real pieces of the existing setup. Make small, reversible changes and understand them before applying them to a daily-use machine.

---

## 1. The end goal

Build one cohesive ecosystem across the Linux desktop and the MacBook.

### Linux: SkeinOS

- NixOS as the operating-system foundation.
- Skein as the desktop experience, using Hyprland and Quickshell.
- A minimal and intuitive desktop with low idle resource use.
- Gaming support and hardware configuration selected according to detected hardware.
- One universal installation ISO.
- Four installation starting profiles: `Minimal`, `Work/Development`, `Hybrid`, and `Gaming`.
- Automatic CPU/GPU detection, with safe and documented hardware-specific configuration.
- A first-class but optional AI/Agents foundation supported by every profile, controlled by an installer toggle and a reversible Skein Settings toggle on Linux and macOS. Fresh installations default to OFF; users can enable it when they want the agent-centric experience.

### macOS: Skein companion

- macOS remains macOS.
- nix-darwin manages system-level configuration.
- Home Manager manages the shared user environment.
- Existing macOS window-management, status-bar, automation, and other tools are preserved after auditing the real setup.
- The same Skein visual identity, theme definitions, typography, terminal, shell, editor, and common workflows are used where practical.
- The same four profile concepts are represented where useful, but package mappings are macOS-specific. Linux-only drivers and gaming services must not leak into macOS configuration.
- The same shared agent instructions and portable first-party skills are deployed on macOS; use macOS-supported agent clients and path adapters.

### Shared experience

- Kitty is the default terminal on both systems.
- Shared shell conventions, Git, Neovim, Tmux, CLI utilities, fonts, and themes.
- Consistent Skein design language, terminology, and common interaction patterns.
- Platform-native implementation where the operating systems differ.
- A consistent AI workflow across both machines: shared instructions, skills, agent selection, setup, and compatible CLI workflows.
- **Two final installation deliverables:** a bootable SkeinOS universal ISO for supported Linux hardware, and a versioned, runnable macOS bootstrap/setup script for the existing MacBook. The Mac is the primary development workstation and bootstrap target; it does not replace the Linux ISO target.

### Important product distinction

- **Skein** owns the cross-platform desktop experience and design system.
- **SkeinOS** owns the NixOS-based Linux system, profiles, hardware configuration, installer, and ISO.
- **The dotfiles repository** owns the personal Nix Flake, host configurations, and shared Home Manager modules.
- **nix-darwin** manages macOS system configuration; **NixOS** manages the Linux OS; **Home Manager** manages user-level configuration on both.

Skein must remain usable without Nix. Nix packages and deploys Skein; it does not replace Skein's runtime.

---

## 2. Non-negotiable design and engineering principles

### 2.1 Lightweight and performant

SkeinOS should be minimal underneath and complete where it matters.

- Start with a minimal NixOS base.
- Install only the services and packages required by the selected profile and hardware.
- Do not add a second desktop environment.
- Avoid duplicate bars, launchers, notification systems, portals, audio services, settings tools, and background daemons.
- Keep the Minimal profile genuinely lean while retaining essential hardware support, security, audio, networking, and accessibility.
- Treat gaming performance as a measurable engineering objective, not a list of copied tweaks.
- Benchmark boot time, idle CPU/RAM, service/process count, system/ISO size, game FPS and frame-time consistency, and stability.
- Prefer stable, supported NixOS defaults unless an alternative proves better on representative hardware.
- Do not automatically overclock, undervolt, alter voltage/power limits, or force aggressive CPU governor settings.

### 2.5 AI is a first-class, opt-in capability

- The AI/Agents foundation is supported by all four profiles (`Minimal`, `Work/Development`, `Hybrid`, and `Gaming`), but it is not mandatory.
- The installer must expose an independent `Enable Skein AI integration` toggle. Fresh installations default to OFF; the user can explicitly enable it.
- Skein Settings on Linux and macOS must provide the same reversible enable/disable control after installation.
- AI selection is independent of software profile and hardware detection. Choosing Work/Development, Hybrid, or Gaming does not imply consent to enable AI.
- When enabled, the feature provides the Agents/AI entry point, shared instructions, first-party skills, skill discovery, and supported agent-management integration.
- When disabled, Skein's AI UI, integration adapters, AI-specific package deployment, skill/instruction links, and background activity are absent or inactive. Do not uninstall third-party agent clients or delete user-owned data, instructions, skills, credentials, or model files.
- Keep the system provider-neutral: the user chooses the agent harness, model/provider, subscription/API route, or local runtime. Do not force one vendor or account.
- Keep heavy agent clients, desktop AI apps, local inference engines, model weights, and always-on gateways optional and installable on demand. Enabling the foundation must not automatically authenticate, contact a provider, download models, or start inference.
- Preserve the complete skill library and its provenance during migration. It is deployed/activated for the user when the AI foundation is enabled; disabling the foundation must not delete it.

### 2.6 AI security and trust

- Never put API keys, OAuth credentials, provider tokens, or local endpoint secrets in Git or the Nix store. Use supported OS credential stores/keychains or private user-owned files.
- Agent processes run as the normal user. No implicit root access.
- Privileged system changes, file/network access, MCP servers, and tool integrations must be explicit, visible, and revocable.
- Encourage plan/review-first workflows for system customization and provide clear recovery/rollback instructions.
- Keep usage/status reporting local by default and use supported local records or documented APIs only. Never fabricate quotas, usage, or balances.
- Do not run a local model server or frequent polling process unless the user enables it.

### 2.2 Minimal and intuitive experience

- Common tasks should be simple and discoverable.
- Advanced configuration should be available through progressive disclosure, not dominate the default experience.
- Every default application, service, widget, animation, and background process must have a clear purpose.
- Preserve Skein's existing visual direction where it works, but allow redesigns that improve usability, accessibility, consistency, or clarity.
- Aim for macOS-level product coherence, not a macOS visual clone.

### 2.3 Preserve the existing setup

- Audit both repositories before migrating.
- Preserve current tools and workflows unless there is a clear reason to change them.
- Kitty remains the default terminal; do not replace it with Ghostty.
- Do not replace Skein's Quickshell/Hyprland implementation with unrelated tools.
- Do not assume particular macOS tools are present until the repository is inspected.
- Do not move all personal configuration into Skein; general user configuration belongs in dotfiles/Home Manager.
- Migrate the complete AI setup: agent integrations, shared/global and project instructions, every existing skill and its scripts/references/assets, provider setup, and applicable CLI/UI workflows.
- Use `~/.agents/AGENTS.md` and `~/.agents/skills/` as the Skein-managed shared convention where compatible, with adapters to verified per-agent discovery paths. Do not overwrite existing user files.
- Review Omarchy-derived material for license and attribution, then adapt Omarchy-specific commands/workflows to Skein/SkeinOS.

### 2.4 One universal ISO

The planned release model is one universal SkeinOS ISO, not separate AMD and NVIDIA images.

- Detect CPU vendor/model/topology and all relevant GPU devices.
- Offer the four software profiles during installation.
- Keep hardware configuration independent of profile selection.
- Generate declarative installed-system configuration from both selections.
- Include enough live graphics support for reliable installation, or provide a tested safe-graphics fallback.
- Do not install every GPU driver into the final system; install the correct driver path for detected hardware.
- Document hybrid/multi-GPU limitations rather than guessing.
- Make the optional Skein AI layer available for every profile; add an explicit installer toggle (fresh-install default OFF) and a reversible toggle in Skein Settings. Agent/provider setup remains separately optional and must not require network authentication to install.

---

## 3. The four profiles to migrate

The existing dotfiles use four profiles. Preserve their names and semantics; the first task is to inspect the actual current package lists and scripts.

| Profile | Intended starting point | What it should not become |
|---|---|---|
| `Minimal` | Lean, usable Skein desktop with essential system and desktop components | An unusable empty OS, or a full developer/gaming bundle |
| `Work/Development` | Minimal base plus the existing development tools, runtimes, editors, and work utilities | A huge, arbitrary developer bundle |
| `Hybrid` | Work/Development plus Gaming feature sets, deduplicated | A separate OS or a synonym for hybrid graphics |
| `Gaming` | Minimal base plus gaming stack, compatibility support, and gaming-specific configuration | A full development toolchain unless explicitly selected or already part of the audited profile |

**Optional AI foundation:** all four profiles support the same Skein AI foundation, but it is controlled by one independent user preference rather than being installed unconditionally. The installer toggle defaults to OFF on a fresh installation; Skein Settings can enable or disable it later on Linux and macOS. When enabled, the foundation provides the Agents/AI entry point, shared instructions, first-party skill discovery, and supported agent-management plumbing. When disabled, these integrations are inactive and AI-specific packages/links are not deployed. Profile choice does not imply consent. Third-party clients and user data are never deleted when the feature is disabled. Individual agent clients and local inference runtimes are always separately selected.

Profiles are software starting points. Hardware detection is separate:
- `Hybrid` means development plus gaming software.
- `hybrid graphics` means multiple GPUs, such as an integrated GPU plus a discrete GPU.

The installer chooses one software profile, then combines it with the detected CPU/GPU configuration. Users should be able to add capabilities later through declarative configuration. Safe profile switching can be added after the initial release; it must not delete user data.

For macOS, retain the same profile names where useful, but map each profile to macOS-compatible packages and services. Do not pretend Linux-only gaming drivers or system services exist on macOS.

---

## 4. Learning approach

### 4.1 Product boundary: what the owner learns versus what the agent owns

This roadmap supports two different products and must not blur their responsibilities:

- **Skein** is the desktop software product. The agent owns routine design and engineering, including Quickshell/QML, UX, visual design, themes, panels, interactions, shared code and tests. The owner sets product direction but does not need to learn QML/Quickshell to make progress. Do not turn Skein implementation into a tutorial unless the owner asks.
- **SkeinOS** is the NixOS distribution built around Skein. The agent engineers the OS, NixOS modules, hardware configuration, profiles, installer, ISO and recovery. The owner learns the practical Nix knowledge needed to operate and maintain the system.
- **Dotfiles** is the personal Nix configuration workspace: Flake, hosts, Home Manager, nix-darwin and shared user configuration. This is where much of the practical learning happens.

The learning target is *Nix system-management literacy*, not Nix language mastery. Focus on being able to locate the right configuration, identify whether a setting belongs to NixOS/Home Manager/nix-darwin, change a package or option, understand a diff, evaluate/build, apply an approved change, inspect generations and roll back. Teach the concepts needed for the current task; avoid long theoretical detours and unrelated exercises. The agent may write complex configuration, but should explain the operational effect and how the owner can make common changes independently later.

Do not require the owner to learn QML, Quickshell, frontend implementation, or internal Skein architecture as a prerequisite to using or directing Skein.

### 4.2 Approval and autonomy boundary

The agent may independently implement Skein features and make routine UX/design decisions within the approved product requirements. For Nix work, it may edit candidate configuration, format, evaluate and build in branches/VMs/disposable environments. It must explain and obtain explicit approval before applying a rebuild to the owner's active daily-use host, changing boot/storage/encryption/network access, repartitioning, performing destructive operations, or making privileged system changes.

### 4.3 Keep the four SkeinOS profiles distinct from hardware and AI

The installer manages four software profiles:

- `Minimal`: usable, lightweight Skein desktop and essential system utilities; no full development or gaming bundle.
- `Work/Development`: Minimal plus the existing audited development tools, runtimes, editors, language toolchains, containers and work utilities.
- `Hybrid`: Work/Development plus Gaming, with duplicated packages/services deduplicated.
- `Gaming`: Minimal plus Steam, compatibility/32-bit graphics where needed, controllers and validated gaming tools such as Gamescope, GameMode and MangoHud where appropriate; no full development bundle by default.

These are composable starting configurations. CPU/GPU detection is a separate dimension. The optional Skein AI foundation is a third independent dimension, available for all four profiles but OFF by default on fresh installs. Selecting a profile never opts the user into AI.


Use a practical, task-led cycle:

1. Start with a real system-management task (for example, adding a package, changing a setting, or understanding which host/module owns a configuration).
2. Explain only the Nix concepts needed to understand that task.
3. Make the smallest reasonable configuration change and inspect the diff.
4. Evaluate/build before applying anything to a live machine.
5. Explain how to verify the result and recover/roll back.
6. Record a short practical recipe the owner can reuse.

Check understanding with a brief question only when it would help; do not turn routine work into quizzes or formal lessons. The owner should be able to repeat common operations independently over time, but the agent may implement complex configuration.

Do not begin with an ISO, a custom kernel, a graphical installer, or a full replacement configuration. First make the shared user environment reproducible, then build a test NixOS desktop, then add hardware/profile logic, and only then build the installer.

### Machine roles for this project

- **MacBook — primary development workstation:** Most day-to-day work happens here. Run Claude Code as the primary project environment; audit and reconcile the primary Claude memory/configuration here; maintain the main working copies of `skein`, `dotfiles`, and Agent Brain where available; develop shared Skein code and Skein AI Core; and learn Nix through Home Manager and nix-darwin.
- **Linux desktop — secondary workstation and physical validation target:** Keep it as a working Linux machine while developing SkeinOS. Use it to validate the real Hyprland/Quickshell experience, Linux-only integrations, CPU/GPU drivers, gaming behavior, NixOS hardware configuration and installation/recovery. Audit its local Claude state separately rather than assuming it matches the Mac.
- **NixOS VM/test host — safe system-development environment:** Use a VM for NixOS module, profile and system-learning work. The VM host/architecture must be selected after checking the Mac's CPU architecture and the intended SkeinOS target. A VM on the Mac can teach NixOS fundamentals, but it does not replace physical x86_64 GPU/gaming validation on the Linux desktop if the architectures or hardware differ.

The primary workstation and target platform are different concepts: the Mac is where the owner primarily develops; Linux is still the primary real-hardware target for SkeinOS and the Linux Skein experience. Neither role changes the requirement to support macOS and Linux as first-class Skein platforms.

---

## 5. Learning and migration phases

## Phase 0 — Audit and safety net

The MacBook is the owner's primary development workstation because most day-to-day work happens there. Start the overall project, initial Claude/Agent Brain audit, primary memory reconciliation and repository coordination on the MacBook. Audit the Linux desktop separately for its own machine-local Claude configuration, Linux-native Skein runtime, and physical hardware/test requirements. Do not assume Claude memories, sessions, hooks, settings or project registrations are synchronized between machines. The Nix migration begins on the MacBook with practical Nix fundamentals, a Flake, Home Manager and nix-darwin; then build NixOS/Skein in a suitable VM/test host. Use the Linux desktop later for physical GPU/CPU, gaming, Quickshell/Hyprland and SkeinOS validation. Do not replace the daily-use Linux installation early.

**Learn:** What is currently configured, which files are source vs generated output, and where each responsibility belongs.

Tasks:
- Back up both existing systems and the current dotfiles/Skein repositories.
- Keep the current Linux installation bootable and recoverable.
- Record current package lists, services, shell setup, terminal configuration, themes, hotkeys, scripts, and bootstrap commands.
- Inspect the whole `dotfiles` repository, especially the implementation of the four profiles.
- Inspect the whole `skein` repository, including Linux and macOS components.
- Audit the complete AI/agent integration inherited from or inspired by Omarchy: panel/launcher entry points, agent install/launch/default/update/remove flows, provider/model setup, usage/status display, local-model integrations, CLI commands, and cross-device behavior if present.
- Inventory every skill, global instruction file, project instruction file, agent-specific config, script, reference, asset, and dependency. Include hidden directories and skills not currently exposed in the UI.
- Record each skill's source, license/attribution, target clients, purpose, and whether it should become a Skein, SkeinOS, or personal skill.
- Identify the currently supported AI agent harnesses and their actual package/install/discovery mechanisms on Linux and macOS. Do not assume every client is supported by every platform.
- Identify credential storage, model endpoint secrets, MCP/tool permissions, and any background services without exposing secret values.
- Create a matrix of shared, Linux-only, and macOS-only configuration.
- Identify the MacBook model/architecture and Linux desktop CPU/GPU before writing hardware-specific modules.
- Check for secrets or credentials before moving configuration into Git or the Nix store.

**Deliverable:** an inventory with component, current location, platform, profile membership, dependencies, owner (Skein/dotfiles/OS/installer), and migration status; plus a complete AI client/provider/instruction/skill matrix with license and migration status.

**Do not:** uninstall current tools, overwrite working setup, or start with a clean install.

## Phase 1 — Practical Nix language literacy

**Goal:** Learn only enough of the Nix language to read, understand and safely make common changes to real configuration. The owner is not expected to become a Nix language specialist.

**Learn in context:**
- Basic values and types: strings, booleans, paths, lists and attribute sets.
- How to read `let` / `in`, functions and function arguments when they appear in the Flake/modules.
- Attribute selection, imports, `inherit`, and simple list operations as needed.
- The difference between evaluation, building and applying/switching.
- The difference between Nix language, Nix CLI, Nixpkgs, Flakes, NixOS modules, Home Manager and nix-darwin.

**Practical exercises tied to the real configuration:**
1. Find where a package is declared and identify which host/profile receives it.
2. Change one harmless package or option in a scratch branch and inspect the diff.
3. Evaluate the configuration and explain what evaluation proves and does not prove.
4. Build a derivation without applying it to the running system.
5. Locate the host and module imports that contributed to a resulting setting.

Use standalone language exercises only when they help explain a real expression in the configuration. Do not make arbitrary exercises a gate before progressing.

**Deliverable:** the owner can read the basic syntax used by the current Flake and make a small, reviewed configuration change with guidance.

## Phase 2 — Nix CLI, Nixpkgs, and Flakes

**Learn:**
- Package search and option search.
- `nix search`, `nix eval`, `nix build`, `nix run`, and `nix develop`.
- Derivations conceptually: declared inputs produce build outputs.
- Flake inputs, outputs, and `flake.lock`.
- Reproducibility and pinning.
- Updating one input deliberately rather than blindly updating everything.
- Platform and architecture differences in Nixpkgs.

**Exercises:**
1. Create a small Flake with a development shell containing Git, a formatter, and one language toolchain.
2. Build or run one package through the Flake.
3. Pin an input and explain what the lock file records.
4. Run `nix flake check` and fix an intentionally invalid output.

**Deliverable:** a minimal Flake in the existing dotfiles repository. It does not need to configure either machine yet.

## Phase 3 — Home Manager on macOS first

**Why:** This is the lowest-risk way to learn user-level Nix configuration while making the Mac a first-class target before the Linux ISO project starts.

**Learn:**
- Home Manager modules and options.
- `programs.*` options versus `home.packages`.
- Managing configuration files and using `xdg.configFile` where appropriate.
- Shared modules and platform-specific overrides.
- Home Manager integration with nix-darwin.
- What belongs in Nix versus what should remain in Homebrew.

**Migration order:**
1. Git configuration (without secrets or private credentials in the store).
2. Zsh or the actual current shell, aliases, and environment conventions.
3. Shared CLI utilities.
4. Tmux.
5. Neovim configuration.
6. Kitty package and configuration.
7. Fonts and shared theme assets.
8. Other command-line development tools.
9. Shared global agent instructions (`AGENTS.md`) and the canonical user skill directory.
10. Agent-client configuration adapters and selected CLI harnesses, only after confirming current package support and avoiding duplicate installs.

**AI migration rule:** migrate instructions and skill assets as configuration/data; do not place provider secrets in Nix. Use Home Manager to deploy portable skill content and per-client links only where verified. Preserve existing client-specific instructions by backing them up and offering a safe merge instead of overwriting them.

**Kitty requirement:** Kitty remains the default terminal on macOS and Linux. Preserve its existing configuration, keybindings, fonts, and theme behavior. Do not replace it with Ghostty.

**Homebrew:** Keep Homebrew for appropriate native GUI applications or utilities when it is the better-supported distribution route. Avoid managing the same application through both Nix and Homebrew simultaneously.

**Deliverable:** the MacBook uses Home Manager for the first shared user tools, global agent instructions, and portable skills while its current desktop and workflows remain intact.

## Phase 4 — nix-darwin and the macOS Skein companion

**Learn:**
- nix-darwin system modules and options.
- macOS defaults and services.
- Homebrew integration.
- LaunchAgents versus LaunchDaemons.
- Permissions and macOS privacy prompts.
- Differences between user-space configuration and system configuration.

Tasks:
- Add the MacBook as a named nix-darwin Flake output.
- Migrate safe, useful macOS defaults incrementally.
- Preserve existing window manager, status bar, automation tools, and scripts after auditing them.
- Connect macOS Skein integrations to the shared theme system.
- Align Kitty, shell, editor, Git, fonts, themes, and common workflows.
- Represent the four profile concepts where useful, with macOS-specific package mappings.
- Provide the macOS-native Skein Agents/AI entry point or integration already supported by the audited Skein implementation.
- Deploy the same `AGENTS.md` instructions and portable Skein skills to compatible macOS agent clients.
- Use macOS credential storage where supported; never copy Linux paths or Linux-only services into macOS modules.

Do not try to make macOS run Hyprland or Linux Quickshell. Do not replace existing macOS tools just because another utility is popular or easier to package.

**Deliverable:** the Mac's system and user configuration are reproducible, with a coherent Skein identity.

### Required Mac installation artifact

The Mac track must also produce a single, documented, versioned bootstrap script (preferred v1) that the owner can run on macOS to set up or update the Nix-managed Skein environment. It must preflight the machine, detect existing Nix/nix-darwin/Home Manager state, prepare the dotfiles Flake, validate the target host, show a preview/diff and request explicit approval before applying `darwin-rebuild switch`. It must be idempotent, safe to rerun, preserve existing user data/configuration, and provide backup/rollback instructions. The script is an entry point; the Flake remains the source of truth. See `08-FINAL-DELIVERABLES-ISO-AND-MACOS-BOOTSTRAP-SPEC.md`.

## Phase 5 — NixOS fundamentals in a virtual machine

**Learn:**
- NixOS module structure and option definitions.
- `imports`, module arguments, and module composition.
- `environment.systemPackages`, `services`, `programs`, and user configuration.
- Bootloader, networking, audio, graphics, firmware, and user accounts.
- NixOS generations and rollback.
- `hardware-configuration.nix` and what it does/does not configure.

Tasks:
- Build the smallest useful NixOS VM.
- Configure boot, networking, audio, and essential system services.
- Add Hyprland and the current Skein Linux implementation.
- Boot directly into Skein without an unrelated desktop environment.
- Test rebuild and rollback in the VM.
- Package/deploy the lightweight Skein AI foundation: Agents/AI surface, shared instruction path, first-party skills, and a verified initial agent-client integration.
- Verify the AI integration can be present without an agent binary, provider account, network login, or local model runtime.

Do not start with the ISO or gaming optimizations. First prove that the base NixOS + Skein desktop is stable and understandable.

**Deliverable:** a working, minimal Skein desktop VM built from a Flake.

## Phase 6 — Model and migrate the four profiles

**Learn:** reusable modules, option design, conditional imports, and profile composition.

Tasks:
- Port the existing `Minimal`, `Work/Development`, `Hybrid`, and `Gaming` definitions from the dotfiles.
- Record the actual package and configuration differences before changing them.
- Separate common system base, desktop, user environment, development tools, gaming tools, and hardware-specific configuration.
- Avoid duplicate package/service definitions when Hybrid combines Development and Gaming.
- Ensure Minimal remains a usable Skein desktop without the other application bundles.
- Ensure Gaming does not automatically include the full development toolchain.
- Ensure all four profiles support the same AI foundation in both enabled and disabled states.
- Verify the installer and Skein Settings toggles; fresh-install default is OFF. When enabled, deploy the first-party skill library and profile-aware recommendations. When disabled, deactivate the AI layer without deleting the library or user data.
- Keep agent clients and local model runtimes selectable/on-demand, unless the audited current setup explicitly defines a small mandatory baseline and the owner approves it.
- Represent profile selection and AI enablement as separate declarative settings that can be inspected in the installed host configuration (for example, a boolean feature option such as `skein.features.ai.enable`; settle the final namespace during implementation).
- Add tests/evaluation checks for every profile in both AI-disabled and AI-enabled states, verifying that disabled builds omit AI-specific packages/adapters/services and enabled builds include only the selected AI foundation components.

Do not invent a new package selection for the profiles. Preserve existing intent and identify any unclear items for the owner to decide.

**Deliverable:** all four profiles evaluate and build in a VM or test configuration.

## Phase 7 — Hardware detection, CPU configuration, and gaming support

**Learn:** NixOS hardware modules, graphics configuration, CPU microcode, kernel modules, 32-bit graphics, and driver compatibility.

### GPU paths

**AMD:** supported AMDGPU kernel driver, firmware, Mesa, RADV/Vulkan, and 32-bit graphics for gaming compatibility where required.

**NVIDIA:** driver branch appropriate to the GPU generation and pinned Nixpkgs release; choose open kernel modules only when supported, otherwise use the supported module/legacy path; configure the supported Wayland/modesetting and Vulkan path.

**Intel:** identify integrated/discrete Intel graphics and document supported graphics paths where applicable. Do not misclassify an Intel iGPU paired with another GPU as an unsupported machine automatically.

### CPU paths

- Detect AMD/Intel CPU vendor, model, features, and topology where available.
- Select supported microcode configuration.
- Respect hybrid-core topology.
- Start with normal supported kernel and power-management behavior.
- Consider additional CPU/power tuning only after benchmarking.
- Never automatically overclock, undervolt, or manipulate firmware voltage/power limits.

### Gaming stack

Validate the actual intended set of:
- Steam and 32-bit graphics support;
- Proton and optional Proton-GE installation workflow;
- Gamescope;
- GameMode;
- MangoHud;
- controllers and input devices;
- audio and microphone behavior;
- Vulkan and hardware acceleration.

Install these according to Gaming/Hybrid profile semantics. Keep optional launchers, overlays, recording, and monitoring tools optional unless the existing profile says otherwise.

### Measurement

Record a baseline before changing performance settings:
- boot time;
- idle CPU/RAM after startup settles;
- active services/processes;
- installed closure size;
- game FPS and frame-time consistency;
- stutter, suspend/resume, audio, and stability.

Test one meaningful change at a time. Keep a change only when it has repeatable benefit and no unacceptable reliability cost.

**Deliverable:** a stable NixOS Skein desktop with validated hardware paths and the Gaming/Hybrid profiles.

## Phase 8 — AI agent experience, shared instructions, and skill migration

This phase defines a first-class optional product capability. The AI foundation must be supported on Linux and macOS and available under all four profiles, but the user must be able to leave it disabled at installation or turn it off later.

**Learn:** portable Agent Skills, per-agent configuration/discovery conventions, Nix packaging of CLI tools and data assets, Home Manager deployment/symlinks, credential boundaries, and safe desktop-to-agent handoff patterns.

**Architecture requirement:** create one platform-neutral Skein AI Core and keep the Linux Quickshell UI and macOS-native UI as separate presentation/OS adapters. Do not duplicate agent discovery, skill metadata, or common workflows between the two desktop implementations. Do not turn the core into an always-running daemon without a demonstrated need.

Tasks:
- Audit and preserve the current Skein AI experience before changing it. Compare current behavior with the Omarchy-inspired baseline, but do not assume every upstream feature is present or copy implementation blindly.
- Build/refine a Skein Agents/AI surface in the Linux Quickshell desktop and an equivalent native macOS entry point; both must be gated by the same user preference.
- Define Skein AI Core as a shared library and/or on-demand CLI with common configuration schemas, agent/skill metadata, adapter contracts, and reusable operations. Keep platform UI and OS-specific operations behind adapters.
- On macOS, audit the actual menu-bar, launcher, settings, and automation tools before choosing the AI entry point. Prefer one small native integration that fits the existing environment; do not add several overlapping surfaces.
- On macOS, use nix-darwin and Home Manager to deploy the optional UI, shared skill/instruction adapters, and selected packages. Do not run Quickshell or Linux desktop services.
- Use macOS Keychain or another supported native credential store for provider/client secrets. Never store credentials in the Flake, Nix store, logs, or generated text configuration.
- Request Accessibility, Automation, Full Disk Access, or other sensitive macOS permissions only for a specific feature that needs them, with a clear explanation at the point of use.
- Keep macOS agents on-demand. Do not create a LaunchAgent, polling loop, model server, or other persistent AI process unless the user separately enables a clearly explained feature that requires it.
- Make the same AI master toggle available during first-time Skein macOS setup and later in Skein Settings. Fresh Skein-managed Mac configurations default to OFF.
- For a Nix-managed Mac, keep the AI option declarative. When Settings changes it, stage the desired value, present a diff/summary, and require explicit approval before applying `darwin-rebuild switch` or the configured equivalent. Show pending/apply-failed state accurately; never silently rebuild.
- If Skein AI is disabled on macOS, deactivate Skein UI and managed adapters without deleting canonical skills, user instructions, Keychain entries, provider preferences, agent applications, or model data.
- Support an audited, provider-neutral set of agent harnesses. Separate harnesses, model providers, subscriptions/accounts, and local inference runtimes in the UI and configuration.
- Provide install/launch/default selection/update/removal/setup flows where supported. Allow users to skip setup and choose a provider later; never force a particular company, model, subscription, or default agent. Where an agent binary is managed by Nix or Homebrew, make that package manager the update source of truth and avoid duplicate vendor-managed copies.
- Establish shared `~/.agents/AGENTS.md` instructions and `~/.agents/skills/` as the Skein-managed portable convention where compatible. Deploy/activate these for Skein only when the AI foundation is enabled, and preserve them when it is disabled.
- Migrate every existing first-party and user-authored skill, including the complete Omarchy-derived skill set, preserving each `SKILL.md`, scripts, references, assets, dependencies, and license/attribution. Do not silently drop skills.
- Document renamed skills (for example, Omarchy-specific names adapted to Skein names), their old-to-new mapping, and any compatibility aliases.
- Do not automatically execute bundled skill scripts during installation/discovery; preserve their executable intent and run them only through an explicit task and permission path.
- Adapt Omarchy-derived skills to Skein/SkeinOS naming, commands, and workflows after auditing upstream source and license. Keep upstream attribution and notices where required.
- Add safe adapters/symlinks for verified agent clients with different instruction or skill discovery paths. Do not overwrite existing user instructions or same-name user skills; back up and document precedence.
- Create or preserve useful Skein/SkeinOS skills for desktop customization, theme creation, component/app/plugin/game development where applicable, diagnosis, contribution, NixOS/hardware support, and gaming troubleshooting. Only create a skill when it has a concrete workflow and validate it with real clients.
- Keep local models (for example via Ollama or LM Studio) optional. Do not download weights or start inference services during installation, even when the AI foundation is enabled.
- Keep credentials out of Git and the Nix store. Use Keychain/Secret Service or private user-owned storage where available. Do not grant agents implicit root permissions.
- Keep AI status/usage local by default and consume supported local records or documented APIs only.

**Exercises:**
1. Create or inspect one portable skill with a valid `SKILL.md` and verify discovery in two supported agent clients.
2. Deploy a shared `AGENTS.md` through Home Manager without overwriting an existing client-specific file.
3. Launch one agent from the Skein panel and from the CLI, confirming both paths share configuration.
4. Test no-agent, unauthenticated, offline, and local-model-not-installed states.
5. Test the AI foundation disabled state: no Agents UI, no AI adapters/links/services, and no unexpected network activity.
6. Enable the AI foundation from Skein Settings and verify the feature is restored through the correct declarative apply/rebuild path.
7. Disable it again and verify user skills, instructions, credentials, agent installations, and model files remain untouched.
8. Test that a user-created same-name skill/instruction is preserved according to the documented precedence rule.
9. On macOS, test the AI foundation OFF and ON through first-time setup and Skein Settings; verify the Nix-managed change requires a reviewed, user-approved apply step.
10. On macOS, verify supported agent clients discover the shared skills/instructions through their documented adapters and that credentials remain in Keychain or the selected native credential store.
11. Verify the macOS AI foundation works without broad Accessibility/Automation permissions, and that sensitive permissions are requested only by features that need them.
12. Verify no LaunchAgent, polling process, or local model runtime is started unless separately selected by the user.
13. Verify Linux Quickshell and the macOS-native UI call the same Skein AI Core operations and present equivalent concepts without requiring identical widgets.

**Deliverable:** the optional AI foundation works on NixOS and macOS; installer and Settings toggles are reversible and profile-independent; every audited existing skill is migrated or explicitly retired with owner approval; disabling AI does not delete user data or third-party agent installations.

## Phase 9 — Refine Skein UX and shared design integration

This work can run incrementally alongside Phases 3–8, but should be based on the actual repository audit.

Tasks:
- Review current search behavior and result presentation.
- Identify and consolidate redundant or overlapping menus.
- Standardize focus, keyboard behavior, dismissal, feedback, terminology, and component states.
- Retain current visual elements that work; redesign components or layouts when the design-system/UX rationale is clear.
- Establish shared theme tokens/schema and platform adapters.
- Ensure runtime-generated themes/configuration are written outside the Nix store.
- Compare the Linux and macOS experiences as a whole, not only isolated widgets.

**Deliverable:** a cohesive Skein experience on both platforms, with targeted UX improvements and a documented design system.

## Phase 10 — One universal ISO and installer

Only begin once the NixOS desktop, profile modules, and hardware paths are validated.

**Target:** one universal SkeinOS ISO with automatic hardware detection and a four-profile selector.

Installer flow:
1. Boot and scan hardware.
2. Select `Minimal`, `Work/Development`, `Hybrid`, or `Gaming`.
3. Review detected CPU/GPU and selected driver/configuration.
4. Configure disk, encryption, user, hostname, locale, and other essentials.
5. Review the complete plan, including destructive disk actions.
6. Install the system with selected profile and hardware modules in declarative configuration.
7. Show the independent `Enable Skein AI integration` toggle, default OFF on a fresh installation. Explain what it enables and that it can be changed later in Skein Settings. If enabled, offer optional agent harness/provider setup or defer it; do not require network authentication, download models, or install every agent client. If disabled, do not deploy/activate Skein's AI UI, adapters, skills/instruction links, or AI-specific background components.
8. First boot into Skein and verify graphics; verify that the Agents/AI surface appears only when the AI foundation was enabled.

Hardware selection and software profile selection are independent. For example, an Intel CPU + AMD GPU + Gaming profile and an AMD CPU + NVIDIA GPU + Work/Development profile should both be valid if the hardware is supported.

### Universal live environment

The one ISO must boot on the documented supported AMD and NVIDIA systems. Evaluate whether the live session should include both vendor driver paths or use a reliable safe-graphics fallback for difficult hardware. A fallback is acceptable if it is clearly identified and the installed system receives the correct driver configuration.

The ISO's live driver requirements must not cause every driver to be installed in the final system. Measure image size and runtime impact. Keep the live environment lean; do not include the full installed game/development application bundles unless they are needed for installation or recovery.

### Testing

- Build and verify the ISO from the Flake.
- Test UEFI boot and installer flow in VMs.
- Test AMD and NVIDIA live boot on representative physical systems.
- Test GPU/CPU detection and configuration generation.
- Test all four profile choices.
- Test hybrid/multi-GPU behavior or clearly mark unsupported cases.
- Verify the installed system, not just the live session.
- Test recovery and rollback.

**Deliverable:** one universal ISO, one installer workflow, four profile choices, and documented hardware support.

## Phase 11 — Release hardening and maintenance

- Document supported CPU/GPU generations and known limitations.
- Add repeatable hardware and profile test matrices.
- Provide checksums, installation instructions, update guidance, and recovery steps.
- Automate formatting, evaluation, and build checks.
- Document how to update Flake inputs safely.
- Keep the Mac's nix-darwin configuration in the same maintenance workflow.
- Establish a process for testing NixOS/Nixpkgs updates before promoting them.
- Avoid claiming universal hardware support without evidence.

**Deliverable:** a maintainable release process rather than a one-off personal ISO.

The release process must publish and validate both final artifacts: the SkeinOS universal ISO and the runnable macOS bootstrap script. Include versioning, integrity metadata/checksums, supported-platform information, setup instructions and recovery/rollback guidance for each. The two artifacts have separate acceptance tests; neither implies completion of the other.

---

## 6. Suggested dotfiles/Nix repository structure

Use the existing repository as the starting point. This is a conceptual structure; do not force a large directory reshuffle before understanding the current layout.

```text
 dotfiles/
 ├── flake.nix
 ├── flake.lock
 ├── hosts/
 │   ├── desktop/
 │   │   ├── default.nix
 │   │   └── hardware-configuration.nix
 │   └── macbook/
 │       └── default.nix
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
 │       │   ├── agents/       # AGENTS.md, user skills, client adapters
 │       │   ├── shell/
 │       │   ├── kitty/
 │       │   ├── git/
 │       │   ├── neovim/
 │       │   └── tmux/
 │       ├── linux/
 │       └── macos/
 └── installer/                  # experimental until the system is validated

 skein/                           # separate repository/input
 └── ...
```

A future standalone `skeinos` repository may own the ISO and installer once those outputs become a real distribution release process. The initial prototype can live in dotfiles to avoid premature repository complexity.

---

## 7. Where does a setting belong?

Use this ownership test before adding configuration:

| Setting or feature | Correct layer |
|---|---|
| Kernel, boot, firmware, drivers, networking, audio services | NixOS |
| CPU microcode and supported power/driver settings | NixOS hardware modules |
| Steam, Proton support, Gamescope, GameMode, 32-bit graphics | NixOS Gaming/Hybrid profile |
| Development toolchains and language environments | Home Manager and/or NixOS profile, depending on scope |
| Kitty, shell, Git, Neovim, Tmux | Home Manager |
| Shared `AGENTS.md`, personal skills, agent-client configuration | Home Manager |
| First-party Skein skills and Agents/AI desktop surface | Skein |
| SkeinOS-specific NixOS/hardware/gaming skills | SkeinOS |
| Agent/provider credentials | OS keychain/credential store or private user-owned files; never Nix store |
| Agent model/provider runtime | User-selected agent client/provider; optional local runtime |
| Shared Skein theme schema and design tokens | Skein |
| Quickshell panels, launcher, OSD, notifications | Skein Linux implementation |
| macOS window/status-bar integrations | Skein macOS implementation and/or macOS-specific Home Manager modules, based on ownership |
| macOS system defaults and services | nix-darwin |
| Installer UI, hardware scan, profile picker | Future SkeinOS installer layer |
| Profile choice for a particular host | Host/Flake configuration |
| Runtime active theme/wallpaper selection | Skein writable user state, not the Nix store |

### Initial migration mapping

| Existing item | Likely destination | Notes |
|---|---|---|
| Shared Zsh config and aliases | Home Manager | Preserve existing behavior; split platform-specific paths carefully |
| Kitty configuration | Home Manager | Default terminal on both systems |
| Neovim/NvChad configuration | Home Manager or managed source tree | Preserve current setup before refactoring |
| Tmux | Home Manager | Share common config, add platform overrides only when needed |
| Git configuration | Home Manager | Never put signing keys/tokens in ordinary store outputs |
| Common CLI tools | Home Manager | Avoid duplicate Nix/Homebrew management on macOS |
| Hyprland | NixOS + Skein Linux integration | Do not put hardware/system settings in Skein core |
| Quickshell/QML | Skein Linux package/integration | Keep runtime independent from Nix |
| Skein themes | Skein shared core | Nix deploys assets; Skein writes active state to writable paths |
| macOS automation/window tools | Preserve audited current tools | nix-darwin/Home Manager can deploy their config where appropriate |
| Existing four profiles | NixOS/Home Manager profile modules | Audit exact current contents before porting |
| GPU drivers | NixOS hardware modules | Selected independently from software profile |
| CPU microcode/power defaults | NixOS hardware modules | Conservative and hardware-aware |

---

## 8. Safe operating workflow

### General rules

- Use Git branches or small commits for each migration stage.
- Keep the current Linux installation and boot entry until the NixOS system is proven.
- Back up the Mac before applying system-default changes.
- Evaluate/build before switching the live system.
- Use a VM for early NixOS development and installer experiments.
- Never run destructive disk commands without an explicit review of target devices and partitions.
- Keep secrets out of Git and the Nix store; use an appropriate secrets-management approach when needed.
- Record the last known-good commit and recovery path for each machine.
- Do not switch a daily-use machine to a new configuration without a tested rollback route.

### Typical validation steps

Examples to learn and adapt to the actual Flake outputs:

```bash
# Validate Flake metadata and configured checks
nix flake check

# Evaluate an individual output before building it
nix eval .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath

# Build a NixOS configuration without switching the running system
nix build .#nixosConfigurations.<host>.config.system.build.toplevel

# Build an image only after the desktop/profile configuration is validated
nix build .#nixosConfigurations.<iso-host>.config.system.build.isoImage
```

Exact output names and image build interfaces depend on the chosen Flake structure and NixOS release. Confirm them from the current configuration and manuals rather than copying placeholders literally.

### Recovery

- Understand NixOS generations and boot-menu rollback before installing on physical hardware.
- Keep a known-good generation and installation medium.
- On macOS, preserve a backup and document how to revert nix-darwin/Home Manager changes.
- Keep user data separate from profile-managed packages; profile changes must not delete personal files.

---

## 9. Learning resources

Use official documentation as the source of truth and verify current option names/package availability when implementing:

- Nix language tutorial: https://nix.dev/tutorials/nix-language.html
- Nix learning material: https://nix.dev/
- Flakes concepts: https://nix.dev/concepts/flakes.html
- NixOS manual: https://nixos.org/manual/nixos/stable/
- Home Manager manual: https://nix-community.github.io/home-manager/
- nix-darwin: https://github.com/nix-darwin/nix-darwin
- NixOS Wiki: https://wiki.nixos.org/
- AMD GPU guidance: https://wiki.nixos.org/wiki/AMD_GPU
- NVIDIA GPU guidance: https://wiki.nixos.org/wiki/NVIDIA
- Graphics configuration: https://wiki.nixos.org/wiki/Graphics
- Nixpkgs package search: https://search.nixos.org/packages
- NixOS options search: https://search.nixos.org/options
- Home Manager options search: https://home-manager-options.extranix.com/
- Omarchy AI manual (agent setup, shared instructions, Agents panel, local models, and skills): https://omarchy.org/manual/ai/
- Omarchy agents panel implementation notes: https://github.com/omacom/omarchy/blob/quattro/shell/plugins/agents/README.md
- Agent Skills open format: https://agentskills.io/
- Agent Skills specification: https://agentskills.io/specification

Documentation and supported hardware change. Check the current pinned NixOS/Nixpkgs documentation before selecting an NVIDIA branch, kernel module mode, graphics option, or image-building interface.

---

## 10. Definition of done

### MacBook

- nix-darwin and Home Manager manage the Mac's system/user configuration.
- Existing macOS tools and workflows are preserved or deliberately improved with documented rationale.
- Kitty remains the default terminal.
- Shared shell, Git, Neovim, Tmux, fonts, themes, and common CLI conventions work.
- The four profile concepts have appropriate macOS mappings where useful.
- Skein's macOS experience shares the same design language as Linux without pretending the platforms are identical.

### Skein

- Existing Linux behavior has been audited and useful functionality preserved.
- Search and menus have a predictable, coherent UX.
- Design changes are allowed when they improve usability/accessibility/consistency; the existing design is a starting point, not a pixel lock.
- Hyprland and Quickshell remain the Linux implementation.
- Existing macOS tools are used after audit.
- Shared themes work on both platforms and runtime state is written outside the Nix store.
- Skein remains usable without Nix.

### Nix configuration

- The Mac uses nix-darwin + Home Manager.
- Linux uses NixOS + Home Manager.
- Shared configuration and platform-specific modules are clearly separated.
- The four profile definitions preserve the current dotfiles semantics.
- Kitty is configured consistently across platforms.
- Builds are reproducible and recoverable.

### SkeinOS system

- NixOS boots directly into Skein.
- The base is deliberately minimal and has no duplicate desktop stack.
- All four profiles build and produce the intended package/service sets.
- Gaming is functional on documented AMD/NVIDIA hardware.
- CPU detection selects supported microcode and conservative defaults.
- Performance claims are supported by measurements.
- Hybrid graphics and multi-GPU behavior are tested or explicitly marked unsupported.

### AI experience and skills

- Every profile and both platforms support the same optional Agents/AI foundation.
- The installer has an independent AI toggle, default OFF on fresh installations, and Skein Settings can change it later on Linux and macOS.
- With AI disabled, the Skein Agents UI, skill/instruction deployment links, adapters, and AI-specific background activity are inactive; no user data or third-party agent installation is deleted.
- With AI enabled, the user can choose among supported agent harnesses and model/provider options; no vendor, account, subscription, or model is forced.
- Shared `AGENTS.md` instructions and portable skills are available to supported clients on both platforms.
- Every existing first-party and user-authored skill discovered in the audit, including all Omarchy-derived skills, is migrated or explicitly retired with owner approval; scripts, references, assets, dependencies, and attribution are preserved.
- Skill renames and compatibility aliases are documented, and discovery/install never auto-executes bundled scripts.
- Agent clients with non-standard discovery paths have verified adapters; unsupported clients are documented.
- Existing user instructions and custom skills are not overwritten.
- Credentials are never committed or placed in the Nix store.
- No agent receives implicit root privileges; optional MCP/tool access is explicit and revocable.
- No local model downloads or always-running inference service occur unless enabled by the user.

### macOS bootstrap deliverable

- A versioned, runnable macOS bootstrap/setup script is published and tested on the declared supported Mac architecture(s).
- It can preflight a Mac, detect/reuse an existing Nix installation, prepare the dotfiles Flake, validate nix-darwin/Home Manager outputs and preview changes.
- It requires explicit approval before applying live nix-darwin changes.
- It is idempotent, recoverable, secret-safe and preserves existing user configuration.
- It has complete usage, update and rollback instructions.

### Universal ISO and installer

- One universal ISO is produced for the initial supported architecture.
- Hardware detection identifies CPU vendor/model/topology and all relevant GPU devices.
- The installer lets users select Minimal, Work/Development, Hybrid, or Gaming.
- Hardware selection and software profile selection are independent.
- The generated installed configuration is declarative and inspectable.
- AMD and NVIDIA live boot are tested; a clearly labelled safe-graphics fallback exists if required.
- The final installed system contains only the correct hardware driver stack and selected profile packages.
- Installation, first boot, updates, recovery, and rollback are documented.

---

## 11. Reusable Claude Code mentor prompt

Use this when working with Claude Code in the dotfiles or Skein repository.

```text
Act as the autonomous Skein/SkeinOS engineer and my practical Nix/NixOS guide. Exercise high implementation autonomy on Skein product work; teach me only the practical Nix knowledge needed to understand and maintain my systems. Do not turn Quickshell/QML or routine Skein implementation into lessons.

My goal is one coherent ecosystem:
- SkeinOS: a lightweight, gaming-capable NixOS-based Linux system using Skein (Hyprland + Quickshell).
- One universal SkeinOS ISO that detects hardware and offers four installation profiles: Minimal, Work/Development, Hybrid, Gaming.
- Automatic GPU detection/configuration for supported AMD and NVIDIA graphics, including hybrid/multi-GPU cases where validated.
- Automatic CPU vendor/model/topology detection for supported microcode and conservative hardware-aware defaults.
- A MacBook configured with nix-darwin and Home Manager.
- Shared user configuration and Skein design language across Linux and macOS.
- A first-class but optional AI/Agents foundation, available across all profiles and both platforms through an installer toggle and reversible Settings toggle (fresh-install default OFF).
- Complete migration of agent instructions and every existing first-party/user-authored skill, including scripts, references, assets, dependencies, and required attribution; preserve this data when the feature is disabled.

Important requirements:
1. Teach me Nix as we work. Explain the concepts behind each change and why it belongs in that layer.
2. Do not dump a giant prebuilt configuration I cannot explain. Make small, reviewable changes.
3. Audit the actual repositories before assuming file paths, profile contents, tools, or features.
4. Preserve my existing dotfiles profile names and semantics: Minimal, Work/Development, Hybrid, Gaming. Inspect the current definitions before porting package lists.
5. Keep macOS a first-class target from the beginning. Use nix-darwin and Home Manager; preserve the existing macOS desktop tools after auditing them.
6. Kitty is my default terminal on Linux and macOS. Do not replace it with Ghostty.
7. Skein must remain independent of Nix at runtime. Nix packages/deploys Skein; it does not own Skein's runtime behavior.
8. Preserve the existing Skein Linux implementation based on Hyprland and Quickshell. Do not replace it with Waybar/Rofi or another desktop stack.
9. Skein's current appearance is already close to the target and is a strong starting point, but it is not frozen. Redesign components/layouts when justified by usability, accessibility, consistency, or clarity. Do not make arbitrary visual changes.
10. Prioritize a cohesive, minimal, intuitive experience: predictable search, no redundant menus, consistent focus/keyboard behavior, clear feedback, sensible defaults, and progressive disclosure. Aim for macOS-level product coherence, not a macOS clone.
11. Keep the system lightweight and responsive. Start from a minimal NixOS base and add only what the selected profile and hardware need.
12. Measure idle CPU/RAM, boot time, background services, installed/ISO size, game FPS/frame times, and stability. Do not apply unmeasured gaming tweaks.
13. Do not automatically overclock, undervolt, or manipulate voltage/power limits. Use supported microcode and conservative hardware-aware defaults.
14. The release target is ONE universal ISO, not separate AMD and NVIDIA ISOs. Detect hardware and generate the correct installed configuration. If universal live graphics are problematic, investigate a tested safe-graphics mode before proposing separate images.
15. Keep software profile selection independent from hardware detection. Hybrid software means Development + Gaming; hybrid graphics means multiple GPUs.
16. Do not install every GPU driver in the final system. The live image may need broader support, but the installed system should receive the correct driver path.
17. Verify current NixOS option names, package availability, NVIDIA driver/module compatibility, and build interfaces against the pinned release.
18. Never put secrets into Git or ordinary Nix store outputs.
19. Do not switch a running machine, perform destructive disk operations, or replace a working workflow without explicit approval.
20. AI is a first-class optional capability. All profiles and both platforms must support it, but expose a reversible installer and Skein Settings toggle, default OFF on fresh installations. When enabled, provide the Skein Agents/AI surface, shared instructions, first-party skills, and supported agent-management plumbing; when disabled, deactivate these integrations without deleting user data or third-party agent installations.
20a. Implement a platform-neutral Skein AI Core used by both Linux Quickshell and a native macOS presentation adapter. On macOS, use nix-darwin/Home Manager, native credential storage (prefer Keychain), on-demand agent launches, and explicit review/approval before any `darwin-rebuild switch` caused by the AI toggle. Do not run Quickshell, require broad macOS permissions for basic AI functionality, or create persistent LaunchAgents by default.
21. Preserve the Omarchy-inspired agent-centric experience, but audit current Skein and Omarchy-derived implementation before porting it. Do not blindly copy upstream code or skills; review license/attribution and adapt commands and concepts to Skein/SkeinOS.
22. Use portable Agent Skills (`SKILL.md` plus optional scripts/references/assets) and a shared `~/.agents/AGENTS.md` / `~/.agents/skills/` convention where compatible. Provide per-client adapters only after verifying each client's current discovery path.
23. Migrate every existing skill and instruction file. Do not silently omit skills or overwrite existing user/client-specific instructions. Document precedence and back up conflicting files.
24. Keep the architecture provider-neutral. Do not force a vendor, model, subscription, API account, or default agent. Heavy agent clients and local model runtimes remain user-selected to preserve the lightweight base.
25. Never put API keys, OAuth tokens, or provider credentials in Git or the Nix store. Agents must not receive implicit root privileges; MCP/tool permissions and privileged actions require explicit user control.
26. Do not download model weights or run a local inference server during installation unless the user explicitly opts in.

For every task:
- inspect the relevant repository and current state;
- state the goal and Nix concepts I will learn;
- propose the smallest reasonable change;
- show complete files being added/modified;
- explain important expressions and module boundaries;
- run evaluation/build checks before applying;
- explain how to test and roll back;
- summarize changes, remaining issues, and the next learning step.

Start with a read-only audit of my dotfiles and Skein repositories. Report the exact four-profile package/configuration matrix, the Linux/macOS feature inventory, UX findings, hardware/ISO risks, AI agent/provider inventory, a complete skill/instruction inventory with licensing/dependencies/migration status, and a staged migration plan. Do not modify files during the initial audit.
```

---

## 12. First practical milestone

The first milestone is not an ISO. It is a small, understandable, reproducible shared environment. The agent should own Skein product implementation; the owner should gain practical Nix operating skills while the configuration is migrated.

1. Audit `dotfiles` and `skein`, especially the four existing profiles and macOS tools.
2. Back up both machines and create a clean Git branch.
3. Create a minimal Flake in the existing dotfiles repository.
4. Learn and validate basic Nix expressions and Flake inputs/outputs.
5. Set up Home Manager on the MacBook.
6. Migrate Git, shell, Kitty, Neovim, and Tmux one at a time.
7. Add nix-darwin while preserving the existing macOS desktop workflow.
8. Connect the Mac Skein integration to shared themes and design tokens.
9. Inventory and migrate shared agent instructions and portable skills; verify at least one supported agent on macOS without exposing credentials to Nix.
10. Build a minimal NixOS VM and boot it into Skein.
11. Port and test the four profiles in the VM, verifying each supports both AI-enabled and AI-disabled configurations independently of the profile.
12. Integrate and validate the Skein Agents/AI surface, agent-client management, and skill discovery on Linux.
13. Add hardware detection, gaming configuration, and performance measurement.
14. Build, run-test and document the macOS bootstrap script so the Mac setup is reproducible from a supported macOS installation.
15. Only after the NixOS base, Skein, profiles and hardware paths work, build the single universal ISO and profile-selection installer.
16. Release both artifacts with separate checksums/integrity metadata, setup documentation and recovery instructions.

This order makes the Mac a real part of the architecture from the beginning, protects the current working setup, and avoids building an installer before the system and profiles have been validated.
