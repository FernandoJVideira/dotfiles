# Final Installation Deliverables — SkeinOS Universal ISO & macOS Bootstrap

**Status:** Required product/release scope. This document makes the two final installation outputs explicit and complementary.

## 1. Purpose

The project must finish with two usable installation deliverables:

1. **SkeinOS Universal ISO** — a bootable NixOS-based Linux distribution installer built around Skein.
2. **Skein macOS Bootstrap** — a versioned, runnable macOS setup script (or a small native installer only if the repository audit demonstrates a compelling reason) that prepares and configures the owner's existing Mac using the Nix Flake, nix-darwin, Home Manager and the native Skein macOS integration.

These are two different targets and two separate release artifacts. The MacBook being the primary development workstation does not replace, postpone or weaken the universal ISO requirement. Likewise, producing the ISO does not satisfy the macOS setup deliverable.

## 2. Final deliverable A — SkeinOS Universal ISO

The ISO installs SkeinOS on supported Linux hardware. It must:

- boot on the documented supported CPU/GPU combinations;
- detect CPU vendor/model/topology and all relevant GPUs, including supported multi-GPU arrangements;
- offer the four software profiles: `Minimal`, `Work/Development`, `Hybrid`, and `Gaming`;
- keep profile choice independent from hardware detection;
- offer the independent Skein AI integration toggle, OFF by default on a fresh install;
- generate an inspectable, declarative installed NixOS configuration;
- preview destructive disk operations and require explicit confirmation;
- install only the selected profile and required hardware support into the target system;
- provide documented first boot, update, recovery and rollback paths.

The profile semantics are defined in the parent Skein product specification and document 07. The profiles are composable starting configurations, not four unrelated operating systems or permanent restrictions. `Hybrid` means Development + Gaming; it does not mean hybrid graphics.

## 3. Final deliverable B — runnable macOS bootstrap

### 3.1 Purpose and user experience

Deliver one obvious, documented entry point that the owner can run on a supported Mac to prepare and apply the Skein-managed macOS environment.

The preferred v1 form is a portable shell script, for example `scripts/macos/bootstrap.sh` or a repository-root `install-macos.sh`. The final path must be chosen after auditing the existing repository layout. Do not create multiple competing entry points.

The bootstrap must configure the existing macOS installation. It must not attempt to convert macOS into NixOS, install the Linux ISO, or apply Linux-only services, drivers, Quickshell or Hyprland.

The intended experience is:

- obtain the versioned bootstrap from the repository or release package;
- run one clearly documented command;
- receive a preflight report and proposed setup plan;
- approve the required steps;
- let the script bootstrap Nix if it is absent, prepare the selected dotfiles checkout/Flake, validate the target host, and stage the nix-darwin/Home Manager configuration;
- review the changes before any live system activation;
- explicitly approve the nix-darwin apply step;
- receive a completion report and recovery instructions.

Do not recommend `curl | sh` as the normal installation path. If a hosted one-line convenience command is later provided, it must download a versioned artifact, verify its integrity, show what will run, and preserve the same review/approval gates.

### 3.2 Responsibilities

The bootstrap script is an entry point and safety/orchestration wrapper, not a second configuration-management system. Nix Flakes, nix-darwin and Home Manager remain the source of truth for declarative configuration.

The script may:

- detect macOS version, CPU architecture (Apple silicon or Intel), user, available disk space, network availability and relevant developer tools;
- detect whether Nix, its daemon and nix-darwin are already installed/configured;
- detect existing Homebrew and existing managed configuration without assuming a particular setup;
- ask for or validate the dotfiles checkout path and target Flake host;
- clone the dotfiles repository when absent, or inspect an existing checkout without overwriting local changes;
- choose the appropriate supported Nix installer only after verifying current official guidance and the repository's deployment decision;
- install Nix only when absent and only after explaining the installer, privilege requirements and changes;
- validate Flake metadata, inputs, host outputs and required options;
- run safe checks/evaluations/builds and show a readable summary/diff;
- request approval before `darwin-rebuild switch` or any other operation that changes the active system;
- verify the resulting Home Manager/nix-darwin state;
- print next steps, useful management commands and rollback instructions.

It must not duplicate package declarations, system configuration or profile logic already owned by the Flake.

### 3.3 Supported invocation model

Provide one primary interactive command with at least these documented behaviors:

- default invocation: preflight, explain the plan, guide setup and request approvals at protected steps;
- `--check`: read-only environment and configuration preflight;
- `--dry-run`: evaluate and show the proposed changes without applying them;
- `--help`: show prerequisites, supported platforms and commands.

An optional explicit apply/update mode may be added if it remains review-first. An `--apply` flag must not silently bypass a confirmation for privileged or live-system changes. Non-interactive automation is not a reason to weaken safety.

The exact CLI can be refined during implementation, but there must be one clear entry point and consistent behavior.

### 3.4 Preflight requirements

Before changing the Mac, the script must:

- identify the Mac architecture and macOS version and check the documented support matrix;
- identify an existing Nix installation and whether the daemon is healthy;
- identify existing nix-darwin/Home Manager configuration and avoid duplicate installation;
- inspect the intended dotfiles repository for local modifications before updating or checking out files;
- identify the target host/Flake output and fail clearly if it is ambiguous;
- check required tools, available storage and network needs;
- detect conflicts with existing Homebrew-managed or manually installed applications where relevant;
- verify that no credentials or private secrets are being copied into Git, Flake inputs, derivations, logs or the Nix store;
- create or propose a backup before replacing or adopting existing configuration.

Do not assume Apple silicon or Intel; detect the architecture and document which are actually supported and tested. Do not claim support for an architecture merely because Nix evaluates on it.

### 3.5 Nix and macOS configuration flow

The script must use the audited, documented Flake structure. It should not hardcode a speculative `darwinConfigurations` output name or an assumed checkout path.

The setup flow should:

1. Ensure the chosen Nix installation method is installed and healthy, if Nix is absent.
2. Obtain or validate the selected dotfiles checkout.
3. Select/confirm the host configuration.
4. Preserve or ask about any existing macOS profile selection. Where the four profile concepts are represented on macOS, use macOS-specific package mappings and never import Linux-only drivers/services. Do not force identical package sets across platforms.
5. Keep the Skein AI integration toggle independent of the macOS profile. On a fresh Skein-managed configuration it defaults OFF unless the owner explicitly enables it. Enabling this foundation does not automatically install every agent client, authenticate a provider, download local models or start a daemon.
6. Run Flake checks and evaluate/build the intended nix-darwin/Home Manager target before activation.
7. Present an understandable summary of packages, services, managed files, permission changes and other notable effects.
8. Create/confirm backup and rollback information.
9. Obtain explicit owner approval before activating the configuration with `darwin-rebuild switch` or an equivalent privileged/system-changing command.
10. Verify the applied state and explain how to make common future changes.

If the existing Mac configuration is already managed, the script must detect and reuse it rather than reinstalling or duplicating the environment.

### 3.6 Safety, idempotency and recovery

The script must be:

- **Idempotent:** rerunning it detects completed steps and does not duplicate installations, links, packages or configuration blocks.
- **Non-destructive by default:** it never deletes existing user files or removes third-party agent applications, credentials, models or personal data.
- **Review-first:** it shows meaningful changes and requires confirmation before privileged actions and live system activation.
- **Recoverable:** it records the previous known-good configuration/generation and gives a tested rollback path.
- **Interrupt-safe:** if interrupted, it reports completed and incomplete steps and can be safely rerun.
- **Secret-safe:** it never prints or stores credential values and never puts secrets in the Nix store.
- **Transparent:** logs contain actions and outcomes but no secrets; the user can see what the script does.

Do not silently remove Homebrew packages, overwrite user-managed configuration, change login shells, modify privacy permissions, enable persistent LaunchAgents, or create background services. Each such change must be justified and separately approved where applicable.

### 3.7 Testing and acceptance

The macOS bootstrap is not complete merely because the Flake builds. Verify the actual runnable entry point.

Required tests:

- clean supported macOS environment with no Nix installed;
- Mac with Nix already installed;
- Mac with an existing dotfiles checkout and local modifications;
- Mac already managed by nix-darwin/Home Manager;
- supported Apple silicon and/or Intel configurations as declared in the support matrix;
- preflight and dry-run modes make no system changes;
- declined activation leaves the live configuration unchanged;
- successful reviewed activation applies the intended configuration;
- rerunning after success is idempotent;
- interruption and recovery behavior;
- backup and rollback procedure;
- AI foundation OFF and ON, independently from any macOS profile mapping;
- no credentials in logs, repository content, derivations or Nix store paths;
- no unintended Homebrew duplication, persistent daemon or background polling.

Provide a usage guide with prerequisites, exact command, supported macOS versions/architectures, what will change, how to update, how to rerun, how to rollback and known limitations.

## 4. Relationship between the two deliverables

| Concern | SkeinOS Universal ISO | macOS Bootstrap |
|---|---|---|
| Target | Supported Linux hardware | Existing macOS installation |
| System layer | NixOS | macOS + nix-darwin |
| User configuration | Home Manager | Home Manager |
| Desktop | Skein Linux (Hyprland + Quickshell) | Native Skein macOS companion/integrations |
| Profiles | Four installer profiles with their defined Linux semantics | Reuse profile concepts only where useful, with macOS-specific mappings |
| Hardware | Detect CPU/GPU and configure Linux drivers | Detect Mac architecture and supported host target |
| AI | Independent installer toggle, OFF by default | Independent setup/configuration toggle, OFF by default for a fresh Skein-managed setup |
| Output | Bootable ISO image | Versioned runnable bootstrap script and usage documentation |

Both deliverables consume the shared Skein/dotfiles architecture where appropriate, but they have independent build and validation workflows.

## 5. Release packaging

A release is incomplete until both deliverables are available and documented.

The release package should contain, at minimum:

- versioned SkeinOS universal ISO;
- versioned macOS bootstrap script;
- checksums or equivalent integrity metadata;
- installation/setup instructions for each platform;
- supported hardware/macOS version matrix and known limitations;
- upgrade and rollback/recovery instructions.

The exact release hosting and signing approach should be selected during implementation. Do not claim a signed artifact unless signing and verification are actually implemented.

## 6. Required project sequencing

The two deliverables are built along different tracks:

- **Mac track:** audit on the MacBook → practical Nix fundamentals → Home Manager → nix-darwin → native Skein macOS integration → implement and test the bootstrap script → publish the versioned macOS setup artifact.
- **Linux/SkeinOS track:** build and understand NixOS in a VM/test host → deploy Skein Linux → migrate/test four profiles → validate hardware and gaming on physical Linux machines → build/test the universal ISO.
- **Shared track:** Skein AI Core, Agent Brain, portable skills and cross-platform contracts are developed as shared capabilities and validated through both platform adapters.

The MacBook is the primary development workstation because that is where the owner does most work. This does not make macOS the only release target, and it does not turn the Linux desktop into the primary day-to-day development machine. The Linux desktop remains the important physical validation target for the SkeinOS ISO.

## 7. Definition of completion

The final project must provide both:

1. A bootable, tested SkeinOS universal ISO that offers the four composable installer profiles and independent hardware/AI choices.
2. A tested, versioned macOS bootstrap script (or explicitly approved equivalent) that the owner can run on the Mac to establish/update the Nix-managed Skein environment through nix-darwin and Home Manager.

The owner must be able to follow the Mac setup instructions, understand the practical Nix operations being performed, review changes before activation and recover from a failed update.

Neither output may be marked complete based only on documentation or an unevaluated/unexecuted script. Both must be built/run and validated on their intended targets.
