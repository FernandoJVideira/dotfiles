# To do

Every step from here to the two final products: a macOS bootstrap script and one universal SkeinOS ISO.
How to keep this list: `AGENTS.md`.

**Next step: the installer (13.4 to 13.7, and Secure Boot, 13.14), with its own plan.** The ISO (phase 13) is the priority.
It starts in a virtual machine today and has no installer. The rest of phase 12, and phase 12c, wait until the ISO works.
13.12 still needs the profile switch tried on a physical machine. The rest of 9.8 waits for a controller, and the open
part of 9.2 for a report from a physical AMD machine. The last check of 9.11 needs the VM. 4.5 and the last checks of
6.5 need the laptop, the only Linux machine here. The rest of 3.4 waits for a Mac without Dank Mono.

## How to use this list

- Phases are in working order. Do one step at a time, and start a phase only when what it **needs** is done.
  Phase 4 can run next to phases 1 to 3. Phase 13 comes right after 12.26, 12.2, 12.4, 12b,
  12.7 and 12.27, before the rest of phase 12, and phase 12c.
- Before a step, read the spec sections named in brackets. After it, check the result against them, tick it here and
  move the "Next step" line.
- The order in the list is the order of work. A step that is added later gets the next free number and is put where
  it belongs, so a number never changes and need not be in order.
- A phase is finished when its **finished when** line is true, not when its last step is.
- Phases 4 onward are outlines. Break a phase into smaller steps when you start it.

`[x]` done and checked · `[ ]` open · **(ask)** changes a running system, disk, boot or other people's view of the
project, or deletes something: explain the effect and the way back, then wait for approval · **(Linux)** needs the
laptop, the only Linux machine here

**Spec names.** The files are in `skein-agent-architecture-pack/`. **Roadmap** is
`NIX_LEARNING_AND_MIGRATION_ROADMAP.md`, **Product** is `SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md`, and a number is the
document that starts with it. "Roadmap P3" is its Phase 3. The phase numbers below are this list's own: the spec's
documents each number them differently.

| Phase | Where | Needs |
|---|---|---|
| 0. Clean start | Brain, dotfiles | |
| 1. The Mac's dotfiles in Home Manager | dotfiles | |
| 2. The macOS bootstrap script | dotfiles | 1 |
| 3. The rest of the Mac companion | dotfiles | 1 |
| 4. One Skein | Skein | |
| 5. The Brain command | Brain, dotfiles | |
| 6. Skein AI Core, direct work | Skein, dotfiles | 4, 5 |
| 7. NixOS in a virtual machine | dotfiles | 1, 4 |
| 8. The four profiles on NixOS | dotfiles | 7 |
| 9. Hardware and gaming | dotfiles | 8 |
| 10. The AI experience | Skein, dotfiles | 3, 6, 7 |
| 11. Delegation between agents | Skein, dotfiles | 6 |
| 12. Skein's interface | Skein | 4, 10, 11 |
| 12b. The Dock and animations | Skein | 12 |
| 12c. Skein on any Mac | Skein, dotfiles | 2, 3, 12 |
| 13. The ISO and its installer | skeinos (new) | 8, 9 except what waits for hardware, 10, 11, and 12.2, 12.4, 12.7, 12.26, 12.27, 12b |
| 14. Release | all | 2, 12c, 13 |

## Rules for every phase

- Three choices stay independent: the profile, the hardware, and AI on or off. AI is off by default. (07, 3.2)
- Turning AI off never deletes skills, instructions, credentials, agent apps or models. (Product, 6.7.1)
- Skein keeps working without Nix, and keeps the Omadora and Omarchy license notices.
- No agent client, MCP server, model or login is set up without consent. No secrets in Git, the Nix store or logs. (00, 10)
- Kitty stays the default terminal. Homebrew keeps the apps it supports better. (Roadmap, P3)
- For Nix work, explain what is learned and why, in small steps. Skein's own code needs no lessons. (07, 4 to 6)
- Report Skein, SkeinOS, the Mac and Nix learning as separate progress. (07, 9)

---

## Phase 0: clean start (06; 02, 4)

- [x] 0.1 Audit the repositories and the agent setup, changing nothing (00, 4)
- [x] 0.2 Reset the Brain: current notes, stable project names, one brief per project (06, 10)
- [x] 0.3 The coordinator is optional, and notes are only written deliberately (03, 7)
- [ ] 0.4 Do the same audit for the agent setup on the laptop, then decide per project **(ask)** **(Linux)** (05, 2 and 7)
- [x] 0.5 Check the reset in a fresh session: what loads at the start, and that going back works (06, 10, Phase 6)

## Phase 1: the Mac's dotfiles in Home Manager (Roadmap, P3)

Pattern for each tool: add its files to `nix/dotfiles.nix`, run the checks in `AGENTS.md`, look at the dry run, then switch
**(ask)** and try the tool. Links point into this checkout, and the files stay as they are.

- [x] 1.1 Nix, nix-darwin and Home Manager on this Mac, as the output `mac`
- [x] 1.2 Git configuration
- [x] 1.3 Shared command-line tools and development tools
- [x] 1.4 Kitty, as a package
- [x] 1.5 Tmux
- [x] 1.6 Zsh
- [x] 1.7 Neovim
- [x] 1.8 Kitty's configuration
- [x] 1.9 Fonts and shared theme assets. Dank Mono is paid, so an activation script copies it from the ignored `fonts/` folder
- [x] 1.10 The remaining folders in `common/.config` and `macos/.config`. The folders of Ghostty and lf are deleted
  - [x] Fastfetch
  - [x] Hyprspace and SketchyBar
  - [x] Spicetify, Herdr and Zed. Herdr and Zed only on a Mac that has the app
- [x] 1.11 `theme` and the other scripts in `.local/bin`, Hammerspoon and `.ssh/config.d`. `macos/Library` was empty and is gone
- [x] 1.12 The shared `AGENTS.md` and the skills, only when `skein.ai.enable` is on. Never overwrite the user's own files (Roadmap, P8; Product, 6.8)
- [x] 1.13 Claude's hooks and settings follow `skein.ai.enable` too
- [x] 1.14 Stop the Bash linking on the Mac. `macos/install.sh` and `macos/Brewfile` are gone, `common/install.sh`
  is for Linux only, and a switch adds the `Include` to `~/.ssh/config`. What else a new Mac needs is 2.31
- [x] 1.15 `upd` updates Homebrew's apps and the Flake, then shows the dry run and leaves the switch to the owner
  (Roadmap, P1; 08, 3.2). Old comments and docs name Nix. In use, and an update with newer Nix versions was
  switched to
- [x] 1.16 **(ask)** Turn the AI integration off and on again on the Mac: links and hooks go and come back, nothing of the user's changes (Roadmap, P8)

**Finished when** a switch sets up every dotfile, nothing on the Mac is linked by Bash, and themes, terminal, editor
and shell work as before.

## Phase 2: the macOS bootstrap script (08, 3)

### The half that changes nothing

- [x] 2.1 `--check`, `--dry-run` and `--help` (3.3)
- [x] 2.2 Preflight: chip, macOS, disk space, network, Nix, nix-darwin, Homebrew, the checkout, app conflicts, secrets (3.4)
- [x] 2.3 `nix flake check` before the build; a summary of packages, services, files and apps (3.5)
- [x] 2.4 Profile, AI integration and agent apps as separate Nix options, AI off by default (3.5)

### The half that installs

- [x] 2.5 Keep Zed's local SSH connections out of `/nix/store`: a build copies the unfiltered file (3.6). Zed's
  `settings.json` is a file of its own on the Mac, and `zed-settings-save` copies it back
- [x] 2.6 Take the profile, AI and agent apps from `nix/hosts/mac.nix`, on a new Mac too, and show them and where to
  change them (3.5)
- [x] 2.7 Install the Command Line Tools when missing (3.2). Apple's real window worked in the virtual Mac
- [x] 2.8 Clone the repository when missing, and never touch local changes (3.2)
- [x] 2.9 Install a pinned Lix, checked against a hash stored here (3.2, 3.6). The real installer worked in the
  virtual Mac
- [x] 2.10 Back up the files that get replaced, and record the running system (3.4, 3.6). The dry run lists them;
  2.11 is the first to use it, and 2.23 tries it for real
- [x] 2.11 Ask, switch, verify, and print the way back. After a failed switch, offer to restore the recorded system
  (3.5). Built and tested with small stand-in systems, and real switches worked on this Mac and
  in the virtual one, where two also failed for real. The real way back worked there in 2.23
- [x] 2.31 After the switch, set up what needs a download or a person, from the functions in `lib/` that Linux uses too:
  the `~/.npmrc` template, Tmux's plugins, Miniconda, Spicetify, `draft` and the first theme; Herdr's
  config and plugin only with Herdr; the Brain and Claude's two LSP plugins only with the AI integration on (3.2).
  It lists what is missing and asks once; Spicetify comes from Nix instead, and `upd` updates `draft`. Built and
  tested with stand-ins; Nix's Spicetify is active on this Mac; the real downloads
  worked in the virtual Mac. So did the Brain. Nix's Spicetify patched Spotify on this Mac, so `~/.spicetify` can go
- [x] 2.12 Continue safely after an interruption, and do nothing twice (3.6). A note marks a switch that is not
  finished, and the next run offers to finish it or go back; a stopped run says what was done and what was not; a
  second run at the same time stops. Built and tested with stand-in switches that are killed halfway, and
  with real interruptions in 2.22
- [x] 2.13 Proton Pass login without the token reaching a log or the store (3.6). The Brain waits for it (2.31). A new
  Mac also does not know the Gitea server's SSH host key yet, and the Brain's check never asks, so handle that too.
  The bootstrap asks for the token after the switch and keeps it in the login Keychain, the agent's service logs in
  with it, and `nix/mac.nix` pins the server's key. Built and tested with a stand-in Keychain and service; the pinned key
  is active on this Mac. A real first login worked in the virtual Mac, and the Brain came in the same run
- [x] 2.32 Keep Affinity Photo 2: the owner has a licence for it and does not want version 3. Homebrew has disabled
  its cask, which would stop the switch on a new Mac. The bootstrap installs it after the switch, from Affinity's
  server and checked against its hash; when that fails, the rest goes on. Done on this Mac

### Tests, first in a disposable virtual Mac (3.7)

- [x] 2.14 A Mac that already has Nix and nix-darwin: preflight and dry run
- [x] 2.15 A checkout with local changes
- [x] 2.16 `--check` and `--dry-run` leave the system unchanged
- [x] 2.17 Set up the virtual Mac (Tart), and write down how to reset it: `docs/mac-vm.md`
- [x] 2.19 Install and pin Homebrew itself (nix-homebrew): a Mac without it gets it in the switch, which nix-darwin
  otherwise refuses. One that is already there is only replaced with `skein.takeOverHomebrew`; 2.33 and 2.34 do that.
  Hyprspace now has its full name, because Homebrew trusts an app from another source only by that. A real switch in
  the virtual Mac installed Homebrew from nothing, and the apps with it
- [x] 2.28 The Mac's own settings in nix-darwin, with the values this Mac has: menu bar, Dock and its apps, icon style, Finder,
  trackpad and windows, keyboard layout and shortcuts. Moved forward, so that the full run in 2.18 tries them too. Light or dark mode
  stays out: `theme` controls it (Roadmap, P4; 08, 3.4 to 3.6). Parts:
  - [x] The settings in `nix/macos-settings.nix`. A switch in the virtual Mac gave it the values of this one, and the
    owner saw them and tried the shortcuts there
  - [x] The dry run shows them, and the old values are saved before the first switch, because a rollback keeps the new ones
  - [x] SketchyBar starts again when it came up before its config was linked, as on every new Mac
  - [x] The Dock's apps in their order, where only the installed ones are added, and the icon style. A switch in the
    virtual Mac set both
  - [x] Search, the browser, comes from Homebrew. Installed in the virtual Mac, and Homebrew took over the copy that was
    installed by hand on this Mac
  - [x] Reeder: the bootstrap opens its App Store page when it is missing. Not through Homebrew, because without a
    login to the App Store the switch would hang, and with it every other App Store app has to be listed too
  - [x] The switch on this Mac **(ask)**
- [x] 2.18 A clean Mac without Nix, from nothing to finished. An untouched copy of the virtual Mac finished without help:
  all Homebrew apps, Affinity Photo 2, links, services, Hyprspace and Hammerspoon started, wallpaper and dark mode, the
  login to Proton Pass and the Brain. A second run found nothing to change. The copy was set to the
  unmerged branch by hand. After the merge, the documented command was run on this Mac: it cloned `master` and went on
  from the clone, and from the existing checkout it found nothing to change. Until the first logout, which
  the script asks for, the open session keeps the old keyboard layout. Kitty cannot open there: it needs hardware
  OpenGL, and a virtual Mac only has the software kind, so Apple's Terminal is used
- [x] 2.20 Declining the switch changes nothing
- [x] 2.21 An approved switch, and a second run after it. In the virtual Mac the second run found nothing to change
- [x] 2.22 An interruption, and the recovery from it. In the virtual Mac real switches were killed, left with Ctrl-C, lost
  their terminal and lost their power. Each time the next run noticed it, and finishing and going back both worked, also
  when going back was itself interrupted. Two faults found and fixed. A background service of the newer system kept
  running after going back, because nix-darwin does not always remove it: `lib/services.sh` does now. And a file of
  the owner's that a backup had once moved aside was moved again by a later switch
- [x] 2.23 Backup and rollback, by really using them. In the virtual Mac `darwin-rebuild --rollback`, the commands in
  `go-back.txt`, those in `restore.txt` and `macos-settings.sh` all did what they say. The old macOS settings were
  still there after a restart, and the next switch set Nix's again
- [x] 2.24 AI off and on, on a running system: 1.16 does this on the Mac, here on the virtual one. The links, hooks and
  language servers went and came back. The profile's apps, the Brain and the owner's own skills, settings and hooks stayed
- [x] 2.25 No credentials in logs, the repository or the store. Checked in the virtual Mac after the real login: no
  Proton Pass token and no private key in the logs, the home folder's settings, the process list or `/nix/store`
- [x] 2.26 No doubled Homebrew apps, no unasked background process. On the untouched copy no app is there twice, and
  Homebrew runs no services. Cloudflare WARP and DisplayLink bring their own background services with the app; the
  owner wants both
- [x] 2.33 A virtual Mac with its own Homebrew and the apps: take it over with `skein.takeOverHomebrew`, check that the
  apps stay, and go back. Done on a used copy that got a normal Homebrew from the official installer, with the same apps
  as this Mac. All of them stayed both ways, and a second run changed nothing. The printed commands to go back needed
  `sudo`; fixed. The pinned Homebrew can be older than the one it replaces
- [x] 2.27 A full run on this Mac **(ask)**. Afterwards the settings, the Dock's apps, the services and the login to Proton
  Pass were as they should be, and a dry run found nothing left to change
- [x] 2.34 Take over the Homebrew on this Mac. It now comes from Nix, all its apps stayed, and a dry run found nothing
  left to change

### Clean up

- [x] 2.29 Remove `macos/macos-defaults.sh`, once 2.28 covers it. Only dark mode is not in Nix: `theme` controls it
- [x] 2.30 Usage guide, README and `docs/`, with recovery steps (3.7)

**Finished when** one documented command sets up a clean Mac, a second run changes nothing, and every test above passed.

## Phase 3: the rest of the Mac companion (Roadmap, P4; Product, 12)

- [x] 3.1 Window manager, bar, borders and Hammerspoon: check what each needs at login, keep the tools as they are. The
  bar and the borders are background services from Nix. Hyprspace and Hammerspoon have their own login items, which
  need a first start (and a permission, for Hyprspace); `bootstrap.sh` takes care of that
- [x] 3.2 Check that `hybrid` installs what the Mac needs. What all four profiles contain is decided in 8.1 (Product, 10)
  - [x] Compared with the Mac: the declared apps are all wanted. Missing were the Go tools of projects without a
    `mise.toml` (now in Nix) and two App Store apps (`bootstrap.sh` names them). The Riot games stay a manual install
  - [x] The switch on this Mac **(ask)**
- [x] 3.3 Credentials in the Keychain or Proton Pass; list what still sits in a file (Product, 6.7.2)
  - [x] The list, and how to move an SSH key, are in `docs/mac.md`
  - [x] `~/.npmrc` stays a file, because npm cannot read the Keychain. `bootstrap.sh` makes it private when it is not
  - [x] The owner logs `tea` in through the browser, which puts its login in the Keychain **(ask)**
  - [x] The owner revokes the tokens of the two old `tea` logins in Gitea
  - [x] The owner moves the last two server keys from files to Proton Pass **(ask)**
- [ ] 3.4 Connect `theme`, the bar and the terminal to Skein's shared themes (Product, 6.6)
  - [x] They already use Skein's palettes, templates and wallpapers. The differences are listed in `docs/mac.md`
  - [ ] Kitty uses JetBrainsMono on a Mac without Dank Mono, not Menlo. `tests/mac-font.sh` covers the
    switch's part, and Kitty resolves the other font with the file it writes. Missing: a switch on a Mac without the font
  - [x] Kitty uses Dank Mono on a Mac that has it. Its file is not marked as monospaced, and Kitty skips such fonts
    on macOS, so a switch marks the installed copy
- [x] 3.5 Choose one small native place for the AI switch and agent list. Look at the tools already here first (Product, 6.7.2). Phase 10 builds it.
  Chosen: a card in Hammerspoon, like the theme picker, opened from the Skein icon's menu in the bar. It runs only while
  open. Turning AI on or off shows the changes in Kitty and asks before the switch. With AI off, only the switch is left

**Finished when** the Mac can be rebuilt from this repository and looks and behaves like Skein.

## Phase 4: one Skein (Product, 5.1 and 7; Roadmap, P5)

Skein had one branch per distribution, `nobara` and `arch`, and NixOS would have been a third. Now `master` serves them all.

- [x] 4.1 List every difference between the two branches: shared, distribution-specific or accidental. The list is `docs/skein-branches.md`
- [x] 4.2 Add checks that run on every push: shell scripts, QML, and that the shell starts (Product, 7.5)
  - [x] The checks, the same on both branches: scripts, data files, QML, and that the shell starts and opens every page of Settings
  - [x] They pass on Fedora and Arch in containers, and fail on deliberate mistakes
  - [x] They run on GitHub on both branches, and a deliberate mistake fails there too
- [x] 4.3 One main branch with a small adapter per distribution for packages, updates and paths (Product, 7.2)
  - [x] Remove the accidental differences, apply the three decisions in `docs/skein-branches.md`, and add what is missing on one side: Chromium's name on Arch, `xrandr`
  - [x] Move everything for Fedora and Nobara into `distro/fedora/`, with nothing behaving differently
  - [x] Add `distro/arch/` with the same functions
  - [x] Join both histories, so `nobara` and `arch` can move forward to the result
  - [x] Checks: both adapters have the same functions, every package name exists, and no package manager is named outside `distro/`
  - [x] Move `master` to the result **(ask)**. `nobara` and `arch` stay where they are until 4.5
- [x] 4.4 Move `theme` and the Linux installers in this repository off the branch name `nobara`. The Arch one still installs Ghostty, whose configuration is gone
  - [x] `theme` uses `master`, and `theme update` moves an older copy there with its wallpapers
  - [x] New Linux installs use `master`. A machine on `nobara` or `arch` stays there until `SKEIN_REF=master` moves it (4.5)
  - [x] Skein never restarts in the middle of these installers, and the Arch one no longer sets up Ghostty or SDDM
- [x] 4.12 Drop Nobara. The targets are Fedora and Arch, with CachyOS as Arch (Product, 7.2)
  - [x] In this repository: its folders are gone and `bootstrap.sh` refuses it
  - [x] In Skein: the exceptions for it in the Fedora adapter, KDE's removal and KWallet go, and the installer refuses it. Its old branch stays until 4.5
  - [x] CachyOS loads the Arch adapter, and its package names exist there. Checked in a container
- [ ] 4.5 Test Fedora and Arch, CachyOS included, from the main branch **(Linux)**, then retire the old branches **(ask)**
  - [ ] A whole install on each. Containers only ran it with stand-ins for the package manager
  - [ ] Plain Fedora now gets Skein's login screen, which it never had: log in through it, with SELinux on
  - [ ] The password prompt appears (its service now starts through the adapter), and fingerprint and security key setup work
  - [ ] An update of an existing install of each, moved from its old branch with `SKEIN_REF=master`
  - [ ] The AI switch on a real desktop: the installer's question, the shortcut, the crash watcher, and an agent started with a crash
- [x] 4.6 Remove what blocks a Nix install: fixed `/usr` paths, `#!/bin/bash`, a writable `~/.local/share/skein`, and updating itself through Git (Product, 7.4)
  - [x] Scripts and services find their programs by name, and shared data through `XDG_DATA_DIRS`. What only NixOS itself can provide is left to 7.4 and 7.5
  - [x] The shell starts from a read-only copy without Git and leaves it unchanged. `~/.local/share/skein` stays the path: on NixOS it links to the package
  - [x] A packaged Skein reads its version from a file and leaves updates to the package
  - [x] The checks pass on Fedora, Arch and CachyOS
- [x] 4.7 Write generated themes and settings outside the installed files (Product, 7.4)
  - [x] Nothing writes into Skein's own folder, and what it copies to yours is writable: themes, defaults, toggles and icons
  - [x] Settings name Skein's programs by the path that stays: Claude's status line and the screen-share picker
  - [x] A check changes themes, edits and resets defaults, and saves settings as a normal user, from a read-only copy
- [x] 4.8 Start agents with their normal permission checks: remove the flags that skip them from `libexec/skein-agent` and the `cx` and `cy` aliases (01, 15). A check keeps them out
- [x] 4.9 One AI switch, off on a new install. Off hides the agents panel, keybindings and helpers, and stops their background work (Product, 6.7.1)
  - [x] The installer asks, and Settings > Agents keeps only the switch when it is off
  - [x] Agents, their settings and logins, and your own skills survive turning it off and on
  - [x] A check turns it off and on, and watches that the shell stops asking for usage
- [x] 4.10 Keep AI on for people who already use it when they update: those with a default agent, or with Claude's limits set up
- [x] 4.11 Repair the `diagnose-crash` skill, which was a link into this repository. It now covers Fedora and Arch

**Finished when** one branch runs on Fedora and Arch, the checks pass, and Skein works fully with AI off.

## Phase 5: the Brain command (02, 5 to 13)

A small command run when needed: no server, no background process, no vector database. (02, 9 and 14)

- [x] 5.1 Settle the commands and their output before writing code: `docs/brain-command.md` (02, 9)
- [x] 5.2 Find the current project by its stable name, from any folder or machine (02, 4.2)
- [x] 5.3 Decide whether notes are needed at all: skip, retrieve, unclear or unavailable (02, 5)
- [x] 5.4 Retrieve only what matters, with source, date and status (02, 6)
- [x] 5.5 Propose a note, show it, and write it only after a yes (02, 7)
- [x] 5.6 Decisions as separate records with an ID and a status (02, 4.4)
- [x] 5.7 Hand work over between sessions, and resume it (02, 4.6)
- [x] 5.8 A check for broken links, duplicates, stale pages and secrets (02, 12 and 15)
- [x] 5.9 Two machines writing at once lose nothing (02, 10)
- [x] 5.10 Move the hooks and skills in this repository to the command (03, 5 and 10). Claude asks before `brain save`, and
  `common/.agents/AGENTS.md` changes from "say what you saved" to asking first (02, 7.1).
  The Linux installers build the command, as Nix does on the Mac (02, 12).
  Checked on the Mac, and in containers with the whole Fedora installer (`apps` profile) and the shared installer on
  Arch. A whole install of each on a real machine is 4.5

**Finished when** 02, section 12 passes on both machines, and work continues normally when the Brain is missing.

## Phase 6: Skein AI Core, direct work (01; 03)

A library with an on-demand command, never a background process. **D0** means one agent works directly.

- [x] 6.1 Answer the architecture questions first: where the code lives, how it reaches the Brain, and how it avoids repeating what agents already do (00, 6)
  - The code: a Go program, `skein-core`, in `core/` of the Skein repository, with the standard library only
  - The Brain: it runs `brain find --json` and reads the answer. Without the command or the vault, the task goes on without notes
  - No repeating: it looks up notes once, only when it starts an agent with a task, and tells the agent so. When
    nothing matched, the agent may search once more with better words. Without a task, the hook and the skill do it as
    today. For interactive work the agent then takes its place, and nothing keeps running. Conversations, resuming, permission questions and subagents stay with the agent
- [x] 6.2 The shared contracts, versioned, with schemas and tests: agent, task, context, result and usage (01, 7)
- [x] 6.3 Describe what each agent can do as yes, no or unknown, never guessed (01, 10)
- [x] 6.4 D0: start one agent directly, with only the notes it needs (01, 8.1 and 11)
  - [x] Pass on short extracts with path and date, never whole notes, and drop those that match one word of a longer task
- [ ] 6.5 Claude Code as the first adapter; plain Claude stays the default (03, 4 to 7)
  - [x] On the Mac, dotfiles takes `skein-core` from Skein through Nix
  - [ ] Skein's installers and updater build `skein-core`. Built, and the build is checked on Fedora in a container.
    Still to check: a build on Arch, and a whole install and update, together with 4.5
- [x] 6.10 `brain find` works for tasks written as whole sentences, tried on real notes (02, 9). A few rare words in common
  are enough now. It still misses tasks worded differently from the note, and a long unrelated task can still get notes
- [x] 6.6 The Core never loosens an agent's permission questions; credentials never reach logs (01, 15)
  - [x] `brain find` and `brain resume` hide credentials in notes, so that none reaches a prompt
- [x] 6.7 Measure usage on the five kinds of task, as the baseline for phase 11 (01, 14; 03, 12). The numbers are in
  Skein's `tests/usage/README.md`: one run each, of Claude alone and through the Core
- [x] 6.8 Move Skein's own agent scripts onto the Core (Product, 7.6)
  - [x] Start an agent with the desktop shortcut. Checked with Codex in the NixOS VM (Product, 7.6)
  - [x] Start an agent from a crash notification and check that it receives the diagnosis prompt (Product, 7.6)
  - [x] Decide what `partial` means to a script: a run whose work is right ends so when one command was refused. It
    exits with 3, and the script looks at the work itself or shows the answer. No Skein script uses `run` yet
  - [x] Keep the task and agent output out of the journal (01, 15). In the NixOS VM the journal showed only the
    temporary file path. The crash prompt and test messages on stdout and stderr were absent. Skein starts agents
    interactively. No script runs an agent in the background yet.
- [x] 6.9 Run the scenarios that apply: 1 to 5, 9, 10 and 12 (00, 8). Skein's `tests/scenarios/run.sh` repeats them with the
  real Claude, except 10, which `tests/mac-profiles.sh`, `tests/claude-settings.sh` and Skein's `tests/check.sh ai` cover.
  The part of 12 about agents that start other agents waits for phase 11
  - [x] `brain find` ignores how a task asks to be done ("now, without asking first"), which matched unrelated notes

**Finished when** Skein starts Claude through the Core, and simple work costs no more than plain Claude. Not shown yet:
of two pairs of the simple edit, the Core cost less in one and more in the other.

## Phase 7: NixOS in a virtual machine (Roadmap, P5)

SkeinOS is for x86_64 and a virtual machine on this Mac is ARM, so the build and tests that count run on the Linux
machine.

- [x] 7.1 The smallest NixOS machine that starts: boot, network, sound, one user
  - [x] Define the x86_64 VirtualBox guest in the flake and check its storage drivers against the installer
  - [x] Boot from the virtual disk with the installer removed and log in with the user's SSH key
  - [x] Check DNS, an HTTPS download and audio playback through the virtual sound card
- [x] 7.2 Rebuild it, break it, and roll it back
  - [x] Switch the VM to a temporary generation without Git and verify the command fails
  - [x] Roll back and check the running system, default generation and Git against the original
- [x] 7.3 Reuse the Home Manager modules from phase 1; move Mac-only parts out of the shared ones
  - [x] Share the Git alias, CLI packages and terminal dotfiles between both hosts (Roadmap, P3 and P5)
  - [x] Test Home Manager in the VM and check that Mac profiles keep their packages and links (Roadmap, P3 and P5)
- [x] 7.4 Package Skein with Nix, using phase 4's NixOS adapter
  - [x] Load the NixOS adapter and stop imperative installs and updates before sudo (Product, 7.2)
  - [x] Build the read-only runtime and test its commands in the VM (Product, 7.2 and 7.4)
  - [x] A new install marks the old migrations as done instead of running them all
  - [x] Pin the published adapter and repeat the VM checks without a local override (Roadmap, P5)
- [x] 7.5 Hyprland and Skein, starting straight into Skein without another desktop **(Linux)**
  - [x] Start the packaged Skein session through greetd and UWSM, then check Hyprland, Quickshell and unlock in the VM (Roadmap, P5; Product, 7.2)
  - [x] NixOS declares what Skein's installer sets up elsewhere: login screen, boot screen, and the lock screen's PAM service in place of `system-auth`
- [x] 7.6 The AI switch as a Nix option: nothing of it installed when off, and working when on without an agent, account or model
  - [x] Build off and on from one option. Check that off omits the Core, agent tools, panel, skills and watcher (Product, 6.7.1 and 7.6)
  - [x] Show the change in Settings and require confirmation before switching generations (Product, 6.7.1)
  - [x] Exercise both states in the VM without a client or credentials, including returning to off without losing user data (Roadmap, P5)
- [x] 7.7 Themes, settings and updates work although Skein's files are read-only
  - [x] Refresh the VM's wallpaper when the background changes (Product, 7.2 and 7.4)
  - [x] Supply gsettings and verify GTK theme changes in the VM (Product, 7.2 and 7.4)
  - [x] Check wallpaper fit, theme changes and persistence across a rebuild, and verify that updates defer to Nix (Product, 7.4; Roadmap, P5)

**Finished when** a minimal Skein desktop is built from the Flake, and a rollback has been done.

## Phase 8: the four profiles on NixOS (Roadmap, P6; Product, 10; 09, 4)

- [x] 8.1 Agree on what each profile contains, starting from the Linux installers in this repository **(ask)**
  - [x] Record the installer differences and approved defaults in [SkeinOS profiles](https://github.com/FernandoJVideira/skeinos/blob/master/docs/skeinos-profiles.md) (Roadmap, P6; Product, 10; 09, 4)
- [x] 8.2 Separate modules: base, desktop, user, development, gaming, hardware
  - [x] Split the VM configuration and keep hardware and AI independent of software selection (Roadmap, P6; Product, 10.5)
  - [x] Check module selection for all four profiles with AI off and on (Roadmap, P6; 09, 4)
- [x] 8.3 Minimal: a complete Skein desktop without the extra apps
  - [x] Supply the approved desktop apps, defaults and Skein utilities without development or gaming bundles (Product, 10.1; 09, 4)
  - [x] Evaluate Minimal with AI off and on (Roadmap, P6; Product, 10.1)
  - [x] Build and boot Minimal in both AI states and run the [VM checks](https://github.com/FernandoJVideira/skeinos/blob/master/docs/nixos-vm.md#minimal-desktop) (Roadmap, P6; Product, 10.1)
- [x] 8.4 Work/Development
  - [x] Add the approved toolchains, applications and local containers to the shared development module (Product, 10.2; 09, 4)
  - [x] Evaluate Work/Development with AI off and on and check isolation from Gaming and Minimal (Roadmap, P6; Product, 10.2)
  - [x] Build and exercise both Work/Development variants in the VM (Roadmap, P6)
- [x] 8.5 Gaming, without the development tools
  - [x] Add Steam, Proton, controller rules, 32-bit support and the approved gaming apps (Product, 10.4; 09, 4)
  - [x] Check that Gaming excludes the development bundle and keeps AI independent (Roadmap, P6; Product, 10.4)
  - [x] Build and boot Gaming with AI off and on and check the installed tools (Roadmap, P6)
- [x] 8.6 Hybrid: both, without listing anything twice
  - [x] Use the updated Skein mark in Settings and Fastfetch on the shared desktop (Product, 10.1; owner request)
  - [x] Compose the existing development and gaming modules in both Hybrid VM outputs (Product, 10.3; 09, 4)
  - [x] Check package and service ownership and boot Hybrid with AI off and on (Roadmap, P6; Product, 10.3)
- [x] 8.7 Change the profile on an installed system without losing files (Product, 10.5)
  - [x] Review profile changes before activation and preserve the other choice when switching AI or profile (Product, 10.5)
  - [x] Check files, preferences and AI across Minimal to Hybrid and back in both AI states (Product, 10.5)
- [x] 8.8 Test all four with AI off and on, and that "off" contains no AI parts
  - [x] Check the installed AI payload, services and controls against the selected state (Product, 10.1 and 10.5; Roadmap, P6)
  - [x] Build and boot every profile with AI off and on and run the matching desktop and software checks (Roadmap, P6; 09, 4)

**Finished when** all eight combinations build and start in a virtual machine.

## Phase 9: hardware and gaming (Roadmap, P7; Product, 9 and 11.3 to 11.5) (Linux)

Two parts. The first is built and tested in the virtual machine, the second needs the physical one. A step of the
first part stays open until its hardware check in the second is done.

In the virtual machine:

- [ ] 9.1 Measure first: start time, idle memory and processor use, services, installed size, frame times (Product, 9.2)
  - [x] Calculate frame times from MangoHud logs and refuse logs that skip frames (Product, 9.2)
  - [x] Run the [measuring script](https://github.com/FernandoJVideira/skeinos/blob/master/docs/skeinos-measuring.md) in the VM and record installed size and services (Product, 9.1 and 9.2)
  - [x] Record a real MangoHud log in the VM with the documented options and read it with the script (Product, 9.2)
  - [ ] Record the baseline on the laptop, without any tuning (Roadmap, P7)
- [ ] 9.2 Processor: detect AMD or Intel, and pick the microcode
  - [ ] Vendor, model, features and core layout detected by nixos-facter, tested on recorded machines (Product, 9.3 and 11.5).
        Missing: a recording from a physical AMD machine; its test report is handwritten
  - [x] A [hardware module](https://github.com/FernandoJVideira/skeinos/blob/master/docs/skeinos-hardware.md) for physical machines that selects the microcode, next to the VM's (Product, 11.5)
  - [x] Check on the physical machine that the microcode loads (Roadmap, P7). Checked with Intel: it loads early at boot
        and raises the revision. AMD microcode is not tested on hardware
- [x] 9.3 NVIDIA: a driver that fits the card and the pinned Nixpkgs
  - [x] Pick the driver branch, and open modules only where supported, from the card and the pinned release (Product, 11.3)
  - [x] Build it for Gaming and Hybrid with 32-bit graphics. Without an NVIDIA card nothing of it is installed (Product, 11.3)
  - [x] Check Wayland and Vulkan on the physical card (Product, 11.3)
- [x] 9.4 AMD and Intel graphics: a supported setup from the pinned Nixpkgs
  - [x] Intel: Mesa and hardware video decoding, evaluated and built (Product, 11.3)
  - [x] AMD: Mesa with RADV, evaluated and built. Documented as untested: there is no card to test on (Product, 11.3)
  - [x] Check Wayland, Vulkan and video decoding on a machine with Intel graphics (Product, 11.3)
- [x] 9.5 More than one graphics card: list them all, and ask when the choice is unclear (Product, 11.4)
  - [x] List and choose, tested on recorded machines (Product, 11.4)
  - [x] Check the list on the physical machine (Product, 11.4). The chosen Intel card draws both screens and
        `nvidia-offload` uses the NVIDIA card. Not tested: that card going to sleep with no external screen

On the physical machine:

- [x] 9.10 Try SkeinOS on a laptop that can be wiped, beside its present NixOS, whose boot entry must still start
      (Roadmap, 8) **(ask)**. SkeinOS starts there, both users can use it, and `skein-ai on` refuses and changes nothing.
      The earlier NixOS still starts from the boot menu and can be used
- [ ] 9.11 Skein's own shell draws the wallpaper on every screen, and Hyprpaper is not used (Product, 7.2 and 7.4).
      On the laptop, both screens show it, the four fits and theme changes work, it returns after a screen is unplugged
      and reconnected, and Hyprpaper is not installed. Missing: the check in the VM
- [x] 9.12 Screens use scale 1 by default (Product, 7.2; owner request). Both screens of the laptop run at scale 1
- [x] 9.13 A 4K screen can have its own, larger scale (Product, 7.2; owner request). At scale 1 its text is far too
      small, and the owner chose 1.5 for it on the laptop. The scale returned after a restart and a new sign-in; it is
      set by a small file in the user's Skein state folder on the laptop. Skein's Settings can save only one scale for
      all screens, and not on SkeinOS, where its Hyprland settings are read-only
- [x] 9.7 Steam with 32-bit graphics, Proton, Gamescope, GameMode, MangoHud. Phase 8 installed them. A 64-bit Windows
      game (Direct3D 11) from Steam ran on the NVIDIA card of the laptop with Proton GE, GameMode and MangoHud, and
      also through Gamescope, with `nvidia-offload` after the `--`. A 32-bit native Linux game (OpenGL) ran there too,
      on the NVIDIA card; until 9.14 that needed `SDL_VIDEODRIVER=x11` in front of `nvidia-offload`
- [ ] 9.8 Controllers, sound, microphone, suspend and resume. Speaker sound works. HDMI sound works: a test tone was
      heard in headphones plugged into the 4K monitor, on the correct sides and without noise. The microphone records
      and plays back. At 100% it was distorted, and 40% is right on this laptop. After a pause, the first second was
      overload noise, because the built-in sound chip had gone to sleep. With that sleep off, the noise was gone. The
      setting (`power_save=0` for `snd_hda_intel`) is in the laptop's own configuration; it and the microphone level
      survived a restart. Suspend and resume without HDMI works, including unlocking. With HDMI, that output stayed
      black after a suspend until the NVIDIA sleep setting was added. The NVIDIA sleep service switches the console,
      which removes and returns every keyboard, and a Qt bug then left Skein's lock screen without one until its
      `Lock.qml` was fixed. A 4K monitor stayed black after some boots; with another cable it shows a picture at
      3840x2160 and 60 Hz with scale 1.5, so the first cable or its connection was most likely the cause. With the
      published versions, both screens return after a suspend with that monitor and the lock screen takes the
      password. With HDMI unplugged during a suspend, the laptop screen unlocks, and the monitor returns with its
      picture, scale and wallpaper when plugged in again. Swapping a 4K HDR monitor for a 1080p one without HDR while
      the desktop ran used to leave the second one black. The cause was the empty HDR setting that aquamarine left on
      the output, which the NVIDIA driver refuses on a monitor without HDR. SkeinOS carries aquamarine's own later fix
      as a patch; with it, the swap works in both directions. A swap while HDR is turned on is not tested. Missing:
      controllers (none at hand)
- [x] 9.9 Tune one thing at a time and keep only what measurably helps. No overclocking or undervolting. Only a frame
      limit was tried. It is [documented](https://github.com/FernandoJVideira/skeinos/blob/master/docs/skeinos-measuring.md#result-with-a-frame-limit) as an option per game,
      and no system tuning was needed or kept
- [x] 9.14 Remove `SDL_VIDEODRIVER` from Skein's session settings, pin that version here, and check on the laptop that
      the same 32-bit game uses the NVIDIA card with only `nvidia-offload` (Product, 7.2; owner request). After a
      restart into the published versions, it did, with GameMode and MangoHud, and no service failed

**Finished when** real games run on the physical machine, and every tuning has a before and an after.

## Phase 10: the AI experience on both systems (Roadmap, P8; Product, 6.7, 6.8 and 7.6)

- [x] 10.1 List every skill with its origin, license and old and new name. None is dropped without a decision **(ask)**.
  Decided: next to Anthropic's own, only this repository's skills stay. `vue-ui-design` is now `vanta`, after
  the kit. `apple-design`, `brand-guide` and `design-taste-frontend` are gone; what `vanta` needed from the
  first is in its `references/gestures.md`. The list is in [docs/skills.md](docs/skills.md#where-the-skills-come-from).
  The Linux machine holds no skills that are in no repository
- [x] 10.2 Move the shared ones to `~/.agents/skills`, next to `~/.agents/AGENTS.md`, keeping scripts and attribution
      (Product, 6.8). They are in `common/.agents/skills`. The shared installer recognises broken links to the old
      location. The move was checked with the shared installer on Fedora and Arch in containers
- [x] 10.3 Links for each agent that looks elsewhere. The user's own skill with the same name wins (Product, 6.8)
  - [x] Claude Code and `~/.agents/skills` on both systems. Checked by a switch on the Mac, and with the shared
        installer on Fedora and Arch in containers
  - [x] Codex: `~/.codex/AGENTS.md` links to the shared instructions. Checked on the Mac and in the same containers,
        with what Codex loads
- [x] 10.4 The Agents page on Linux uses the Core
  - [x] The page takes the list of agents, and whether each is installed, from the Core (Product, 6.7 and 6.7.2;
        Roadmap, Phase 8)
  - [x] With AI off, or with no agent installed, the page stays usable (Product, 6.7 and 6.7.2; Roadmap, Phase 8)
- [x] 10.5 The Mac's own place for it, chosen in 3.5, uses the same Core
  - [x] "Agents" in the Skein icon's menu opens a card with the Core's agents. It runs only while open and needs no new
        permission (Product, 6.7.2; Roadmap, Phase 8)
  - [x] With AI off, or without the Core, the card stays usable and keeps the switch (Product, 6.7 and 6.7.2)
- [x] 10.6 Install, start, choose, update and remove agents. The package manager that installed one also updates it
  - [x] The Core says who installed each agent, and starts, chooses, installs, updates and removes one through that
        owner. It never makes a second copy, and "None" is a choice (Product, 6.7 and 7.6)
  - [x] On the Mac and SkeinOS the agents come from Nix, listed in `ai.clients`. `skein-ai` shows a change and asks, and
        updates them without the rest of the system (Product, 6.7.1 and 7.6; Roadmap, Phase 8)
  - [x] The Mac: switched to it, with Claude Code from `nixpkgs-unstable` (Product, 7.6)
  - [x] The Mac: Codex from Nix instead of its own installer, with its login kept (Product, 7.6). It works in the
        terminal and in T3 Code, and the old copy is gone
  - [x] SkeinOS: one agent installed, chosen, started, updated and removed on a physical machine. A "no" changed
        nothing, and its settings stayed after the removal (Product, 6.7)
  - [x] Buttons for it on the Agents page and the Mac's card, through the same commands (Product, 6.7 and 6.7.2;
        Roadmap, Phase 8)
    - [x] The Agents page: each button tried on a physical machine
    - [x] The Mac's card: each button tried on the Mac
- [x] 10.7 Optional account setup, stored in the Keychain or Secret Service. "Later" is always a choice
  - [x] The Core tells whether Claude Code and Codex are signed in, and starts their own sign-in. Skein never sees a
        password, key or token (01, 4.2 and 15; Product, 6.7)
  - [x] "Not signed in" and a "Sign in" button on the Agents page and the Mac's card. Leaving it alone is "Later", and
        nothing else is blocked (Product, 6.7)
  - [x] Tried on both systems (Roadmap, Phase 8). On the Mac, where both agents were signed in already, the card's
        "Not signed in" row was tried with stand-ins only
- [x] 10.8 The switch in Skein's settings: show the change, ask, then rebuild; show a pending or failed change honestly
  - [x] The Mac: the choice is in `nix/hosts/mac.json`, and `skein-ai` reviews a change through `bootstrap.sh`, asks, and
        puts the old choice back when it was not applied (Product, 6.7.1)
  - [x] The Mac: tried from the card, off and on, with your own files and the agent apps still there (Product, 6.7.1)
  - [x] SkeinOS: the button on a physical machine keeps its window open until the switch has finished (13.12)
  - [x] SkeinOS: Settings comes back on the Agents page when that window is closed (Product, 6.7.1)
- [x] 10.9 A second agent adapter, to prove the Core is not only for Claude (00, Phase 8)
  - [x] Codex: its version, notes with a task, a task without a conversation, and its tokens (01, 7.3, 7.4 and 14)
  - [x] Tried with the real Codex, without a conversation
  - [x] A conversation started on the Mac gets the notes
- [x] 10.10 Local models stay optional; nothing is downloaded or started unasked (Product, 4 and 7.6; Roadmap, Phase 8)
  - [x] A test for both systems: no program for local models in any profile, AI on or off, and no service of one
  - [x] A look at both machines: none is installed or running
  - [x] The docs say that a runtime is yours to install, and how
- [x] 10.11 All 13 exercises in Roadmap P8 pass, on both systems where they apply
  - [x] 1: Claude Code and Codex find the shared skills on the Mac, and Codex finds Skein's two on SkeinOS
  - [x] 2 and 8: a skill or an instructions file of your own with the same name stays, and the switch stops and names it
  - [x] 3: an agent starts from the Agents page and from `skein-core start`, on the laptop
  - [x] 4: no agent, not signed in, no network and no local model each give a clear answer, on the Mac
  - [x] 5, 6 and 7: AI off and on again on the laptop, on from Skein's Settings. Off leaves no page, link, service or
        connection, and your own files, the installed agent and a model file stay as they were
  - [x] 9: the Mac's switch from the card, and its first setup in tests with a throwaway home
  - [x] 10: the login of Claude Code is in the Keychain, and that of Codex in a private file (see 10.7)
  - [x] 11: the Mac's card uses no part of Hammerspoon that needs the Accessibility or Automation permission. Read from
        the code
  - [x] 12: nothing of an agent or a model runs unless you start it
  - [x] 13: the Agents page and the Mac's card both call `skein-core` and `skein-ai`
- [x] 10.12 The coordinator names no fixed models and is not the only one allowed to change code, whatever 11.3 decides (03, 7.2 and 8)
      Done: the skill speaks of roles, one file holds the models and tools for each provider, and the coordinator
      writes no code only while the user has the mode on. A real task run from Codex went from plan to review, and
      what it found is corrected in the skill. Each role can have another provider, for a task or as a standing team
      (owner request). Not tried: stopping a worker, and starting Grok or Gemini, which are not installed here
- [x] 10.13 The personal skills on SkeinOS, which has only Skein's two, and the shared instructions for Codex, which has
      no `~/.codex/AGENTS.md` there (Product, 6.8 and 7.6). Tried on the laptop, which runs the VM's modules
  - [x] Links for the skills, the instructions and the coordinator's worker, with AI on only. `brain` and `sync` are left
        out, because SkeinOS has neither the `brain` command nor the notes vault
  - [x] On the laptop: every link leads into the checkout, and Codex lists the skills. No agent is signed in there, so a
        signed-in Codex used a skill through the same set of links on the Mac. Claude finds the skills and the worker
        through them too
- [x] 10.14 Finish migrating links from `common/.claude/skills` (Product, 6.8)
      The compatibility link is gone. On the Mac and the laptop every skill opens and none leads to the old place, and
      Claude Code and Codex on the Mac find them. The Linux installer repairs old links, except in a folder with files of
      your own. That is checked by its test only, because no machine runs that installer now
- [x] 10.15 Usage and limits come through the Core (Product, 6.7 and 7.6)
  - [x] `skein-core usage` reads the agents' own files. What it cannot read is unknown, not zero. On the Mac its numbers equal
        the old script's for Claude Code and Codex, and the limits those of Codex itself (Product, 6.7)
  - [x] The panel, the Agents page and the control centre use it, and ask at most once a minute (Product, 6.7)
  - [x] Tried on the laptop with a sample Codex log, because no agent is signed in there. OpenCode with real use is not tried
- [x] 10.16 SkeinOS: after a switch that changes Skein or Quickshell, the bar restarts by itself. While the screen is locked it waits
      for the unlock, because the lock screen is part of the bar (Product, 6.7.1; owner request)
- [x] 10.17 A switch does not fail on a full boot partition (owner request; found in 10.11)
  - [x] The boot menu keeps the newest 10 generations, and a machine can set another number
  - [x] After a switch that failed, the AI and profile switches also look at the saved choice, so choosing the old value again works
  - [x] Tried on the laptop, whose boot partition was full

- [x] 10.18 `./bootstrap.sh` on SkeinOS stops before it changes anything and names the right command (owner request)

**Finished when** AI can be turned on and off on both systems and nothing of the user's is lost.

## Phase 11: delegation between agents (01, 8 and 9; 03, 8 and 9)

- [x] 11.1 D1: one agent hands a noisy side job to another and gets a short answer back (01, 8.2)
  - [x] The contracts for delegation, events and sessions, as far as D1 uses them (01, 7.1). Only a task mode and a
    capability were added; the rest is in "Changes from the spec"
  - [x] A child never gets more permissions than its parent (01, 15)
- [x] 11.2 Compare D1 with the baseline from 6.7, counting everything it used. Run the other ways again too: one run of
  each says little, and the script changed after the first round. Two of the three planned rounds were replaced by runs
  that ask for the helper, with the owner's yes. The numbers are in Skein's `tests/usage/README.md`
- [x] 11.3 Decide on D2, several agents with a coordinator: build it only if the numbers say it helps **(ask)** (01, 8.3).
  Decided: not built. `--assist` stays as an opt-in
- 11.4 Not built, see 11.3: D2, budgets, and the coordinator reduced to what the Core does not do (03, 8)
- [x] 11.5 Agents without subagents fall back to D0 and say so (00, 8, scenario 8). Tested with stand-ins for Codex and
  an older Claude, and with the real Claude in `no-helper`
- [x] 11.6 The cleanup of phase 0 as a command: inspect, ask per project, back up, apply, verify, undo (01, 22; 05).
  Tested the whole way with the real Claude on made-up projects in a throwaway home: archive, delete memory, delete
  history, undo, forget. The report was compared by hand with this Mac's own data. On SkeinOS it was tried the same
  way, with a stand-in for `claude purge`, because Claude was not installed there. The first cleanup of a real project is
  the owner's
- [x] 11.7 Run the remaining scenarios: 6 to 8, 11, 13, and the part of 12 about child permissions (00, 8)
  - [x] 6, a noisy investigation, when the task asks for the helper
  - [x] 8, an agent without subagents
  - [x] 12, the part about child permissions
  - 7, parallel investigation: belongs to D2, not built, see 11.3
  - [x] 11, the Nix-managed switch: `skein-ai` shows the change and applies it only after a yes. Tests cover a no, a
    failed build or switch, and an interrupt, on both systems. A real `skein-ai off` answered with no changed nothing on
    the Mac and on the laptop. Real switches after a yes are in 10.8 and 10.11
  - [x] 13, usage of every agent. D1 covers the workers: the Core's usage counts the helper's tokens, checked against the
    transcripts in one run. There is no planner. The Core itself never retries. The real Claude Code and Codex were run
    against a stand-in server that was busy, cut an answer off, or failed. Claude Code counts repeated calls. Codex
    leaves out an answer that was cut off, and the result now says that this may be so. When a Codex task fails, its
    usage is unknown, and the result says that too

**Finished when** 00, section 9 is true, or its D2 parts are recorded below as an approved change.

## Phase 12: Skein's interface (Roadmap, P9; Product, 6)

The owner's goal: the whole system is consistent in looks and in how it works, smooth but minimal, welcoming to people
new to Linux and good for experienced ones. Steps 12.1 to 12.7 are judged against it.

- [x] 12.1 Review the whole desktop and list what is redundant, inconsistent or hard to find (Product, 6.3)
- [x] 12.2 Search: one place, good order, clear results (Product, 6.3). Super + Space works like Spotlight on macOS 27.
      Currency, web results and previews of files are left out: they need the network or were not asked for. The Mac uses
      Apple's Spotlight, which 12.7 compares
  - [x] Settings and Skein's actions as results, the best match on top, an order that learns, and clear states for
        files (6.3) **(Linux)**
  - [x] Calculations and conversions, and "Ask" only with AI on (6.3) **(Linux)**
  - [x] File search without an index, which also works on SkeinOS (6.3) **(Linux)**
- [x] 12.3 Merge menus that overlap (Product, 6.3). The nested Skein menu is replaced. Every entry gets a new home
      first, and direct shortcuts stay. From the review: Update holds unrelated entries; entries that open a terminal
      become Settings pages where that is simple; Settings goes from 16 pages to 15, as the owner approved, with Advanced
      for config files and defaults; Notifications gets its own page; a small Capture panel holds screenshots and
      recording; Help shows only the system it runs on, and includes Zsh
  - [x] Settings: the 15 pages, with the old page names still opening the right one (6.3) **(Linux)**
  - [x] The Capture panel, reminders in the clock panel, and the logo menu with your own entries (6.2 and 6.3). Tried on
        the laptop, which has one webcam: the choice between several was not tried **(Linux)**
  - [x] `skein-menu` only sends each old name to its new place, so every shortcut and `skeinctl menu` still work (6.2)
        **(Linux)**
  - [x] The old menu, its search index and `extensions/menu.sh` are gone, and a migration brings the change to Fedora, Arch
        and CachyOS (6.3) **(Linux)**
  - [x] The bar is never restarted while the screen is locked, on every system (6.2) **(Linux)**
  - [x] Settings, search and the Capture panel hide what cannot work on SkeinOS (6.3) **(Linux)**
  - [x] SkeinOS gets the tools that are missing there: screen recording, text recognition and picture or video conversion.
        Each was tried on the laptop, with sound, microphone and webcam (6.2) **(Linux)**
  - [x] Looked at on the laptop in a dark and a light theme, at the smallest and the largest text size (6.5)
- [x] 12.4 The same focus, keyboard, closing, feedback and wording everywhere (Product, 6.2). From the review:
      visible focus and typing to search in Settings; fewer default shortcuts, with Super + comma for Settings
  - [x] Every control in Settings, the Control Center and the bar's panels from the keyboard, with visible focus
        (6.2) **(Linux)**
  - [x] A setting that fails says so, and each thing has one name everywhere (6.2) **(Linux)**
  - [x] A new computer starts with fewer shortcuts. Existing ones, and the owner's, keep theirs (6.2) **(Linux)**
- [x] 12.5 Shared design tokens, used by Linux and the Mac (Product, 6.5). The tokens (colours, type, spacing,
      corners, borders, motion) come from the owner's two websites, and apply to every surface: the bar and its
      panels, Settings, search and menus, notifications, the lock and login screens, the themes of terminals and
      apps, and the Mac's bar. Before any of this is built, the owner picks a direction from mockups. Picked: "Lines +
      tiles", which is solid surfaces, thin lines and small corners everywhere, with tiles only in the Control Center.
      From the review: about 29 text sizes become 5, 14 corners 2 and 11 speeds 2, and a setting reduces motion.
      After this step: 12.11, 12.18, 12.12, 12.3, 12.2, 12.4
  - [x] The tokens and the Geist font in Skein's shell, its shared controls, and a check against values by hand (6.5)
  - [x] The bar, its panels and the Control Center (6.2 and 6.5) **(Linux)**
  - [x] Settings, with a switch to reduce motion (6.3 and 6.5) **(Linux)**
  - [x] Search, notifications, the dock, the lock screen and the login screen (6.5). Unlocking and logging in
        were tried on the laptop **(Linux)**
  - [x] Windows, their movement, and Geist as the app font (6.5). SkeinOS did not set the app font yet: it becomes the
        system default there, and a font someone picked stays. Seen in Files on the laptop **(Linux)**
  - [x] The Mac's bar, its menus, the theme picker and the Agents card (6.6). Tried, in the look of 12.20 **(Mac)**
  - [x] A switch of the Mac reloads the running bar, so a changed configuration shows at once (6.6). Seen when the
        installed system was activated again **(Mac)**
  - [x] Looked at in a dark and a light theme, at the smallest and the largest text size (6.5)
- [ ] 12.6 Write the design system down
- [x] 12.7 Compare both systems as a whole (Product, 6.6). Themes, the logo, the clock, the workspace line and the
      theme of a new computer already match. Rounded glass, Apple's font, Spotlight, macOS's own notifications and
      settings, and `Ctrl` and `Alt` instead of `Super` stay different on purpose. The rest:
  - [x] The logo menu has the order and names of Linux, with About, Settings, Keyboard shortcuts and Log out (6.6) **(Mac)**
  - [x] The bar's right side has the order of Linux. Volume and the processor stay, as there is no Control Center of
        Skein's there, and stay awake is always shown, as the owner chose (6.6) **(Mac)**
  - [x] A card lists the keyboard shortcuts, read from the window manager's own file (6.3, 6.6) **(Mac)**
- [x] 12.8 The update check on SkeinOS saves its count. A missing list of updates made it write invalid JSON and stop;
      Nix, Cargo and Flatpak were also reported as errors there (Product, 6.2). Now a missing list is empty, a missing
      tool is unavailable, and the check asks GitHub for the newest revision of the flake's inputs. The button shows only
      when it has something to say. Tried on the laptop
- [x] 12.9 A right click on the bar's control centre opens Settings on the Menu Bar page. It ran `qs` through
      `skein-exec`, which only starts Skein's own scripts (Product, 6.2). Changed in Skein to run `qs` directly.
      Tried on the laptop **(Linux)**
- [x] 12.10 The update button installs updates on Fedora, Arch and NixOS, on NixOS after a review (Product, 6.2).
      Tried on the laptop **(Linux)**
- [ ] 12.11 A monochrome theme, dark and light, as the default for new installs, after 12.5 (Product, 6.4 and 6.5).
      From the review: theme previews are drawn from the theme's colours
  - [x] Monochrome Dark and Monochrome Light with their own wallpapers; dark is Skein's default (6.4 and 6.5). Both were
        tried on the laptop
  - [x] The theme switcher draws each theme from its colours, without screenshots (6.5). Tried on the laptop **(Linux)**
  - [x] SkeinOS starts with Monochrome Dark, on its login screen too (6.4) **(Linux)**
  - [ ] A new Mac starts with Monochrome Dark, and its theme picker draws the themes too (6.6). The picker was seen.
        Open until a new Mac was set up: that it starts with this theme was only checked with stand-ins **(Mac)**
- [x] 12.12 One default bar with a system menu and the Control Center, without the preset gallery. Current users keep
      their bar (Product, 6.3 and 6.4). From the review: the right side holds the battery, Wi-Fi, the Control Center
      and the clock **(Linux)**
  - [x] The new default: logo and workspaces on the left, the middle empty. What is in the bar's list shows, and
        nothing else decides it (6.3)
  - [x] The logo opens a short system menu, which asks before it logs out, restarts or shuts down (6.3 and 6.4)
  - [x] The clock opens one panel with the calendar, the weather and the notifications (6.2)
  - [x] No gallery in Settings, and a button that gives any bar the new default (6.3)
  - [x] An update keeps the bar of current users. On SkeinOS, which is not released, a bar nobody arranged becomes the
        new one (6.4)
  - [x] Tried on the laptop in a dark and a light theme, with the keyboard only, at the smallest and largest text size
- [x] 12.13 Zsh is the default shell, and Skein carries its own copy of the configuration in `common/.config/zsh`
      (Product, 8). Today SkeinOS installs Zsh and links this configuration, but Bash is still the login shell, and
      Skein ships only a Bash configuration. Comes right after 12.21, in one plan with 12.22. Changing an existing
      user's login shell needs a separate yes (08, 3.6) **(ask)**
  - [x] Skein has the history, completion, fzf, suggestions, colours, prompt and aliases, with the package commands of
        each distribution. `grep` stays `grep`
  - [x] The plugins no longer come from GitHub at the first start, so they work without a network
  - [x] Vim keys on the command line are off, with one setting to turn them on
  - [x] On SkeinOS a host chooses with `skein.dotfiles.enable` whether it links the Zsh files here. Without it, Skein's
        own are used
  - [x] The files here win over Skein's defaults on the owner's computers, Vim keys included, until 12.27 removes what is
        the same. What is about one person or one machine is only here: the SSH agent, conda, Spicetify,
        OrbStack, Herdr, `hdev` and `switch`
- [x] 12.14 The first button of the bar shows the Skein logo in the theme's colours, on Linux and the Mac (Product,
      6.5). Seen on both
- [x] 12.15 The Mac bar shows which workspace is selected, which have windows and which are empty, in every theme:
      a line under the selected one, a little faded with windows, faint when empty (Product, 6.2 and 6.4)
- [x] 12.16 Bugs from the review, and Settings categories. Tried on the laptop **(Linux)**
  - [x] Log out, Restart and Shut down in the menu ask first, also when found by searching (Product, 6.2)
  - [x] The Wi-Fi network and band show without `iw` (Product, 6.2)
  - [x] Esc closes every panel, also while typing in it (Product, 6.2)
  - [x] No empty power profile row, and SkeinOS runs the power profile service (Product, 6.2)
  - [x] The Settings sidebar has named categories (Product, 6.3)
- [x] 12.17 SkeinOS applies the current theme again when an update changes the theme files. Skein's migrations do not run
      there after the first install, so theme files copied before an update stay old (Product, 6.5). An
      update did it on the laptop, and the chosen theme and wallpaper stayed **(Linux)**
- [x] 12.18 The bar shows soon after it starts. On the laptop it takes 8 to 10 seconds of processor time, in every theme
      (Product, 7.5). The cause: every button of the bar holds a picture for a logo, and without a logo Qt looks
      for an icon without a name in every icon folder, about 100 times in all. Without those searches the bar shows
      after 1 second instead of 10, tried on the laptop from a copy **(Linux)**
  - [x] Only a button with a logo loads the picture, and the About page waits for its logo. The checks find new ones
- [x] 12.19 The Control Center uses rows with switches and thin sliders instead of tiles, as in the owner's picture, so
      it looks like the other panels (Product, 6.2 and 6.5). A click on a name opens its page in Settings; the Dock
      switch is only there. The owner first picked tiles for this one panel (12.5) and changed it. Tried on the
      laptop, sliders and brightness included **(Linux)**
- [x] 12.20 The Mac's menus look like macOS: rounded glass in the theme's colours and Apple's font, as the owner picked
      from a picture. Linux keeps its solid look (Product, 6.5 and 6.6) **(Mac)**
  - [x] The bar's menus and panels, with a highlight under the pointer. Tried with a real pointer
  - [x] The theme picker, like Spotlight, and the Agents card. Tried after a switch
  - [x] A switch restarts Hammerspoon when its files changed. It kept old code with a new page, which showed no themes.
        Seen in a real switch
- [ ] 12.21 One cursor in the style of macOS, Capitaine, instead of the one Hyprland draws itself (Product, 6.2). Skein
      carries the files, so every distribution gets the same one without a download. A cursor theme the user chose
      stays **(Linux)**
  - [x] The desktop, GTK apps and the browser
  - [x] The login screen
  - [x] The resize arrow at the edge of a window, which needs resizing by the edge switched on (with 12.22)
  - [ ] An update brings it to a computer that already has Skein. Tried in a virtual machine with Fedora or
        Arch after 12.26 is published, which also shows that an update keeps the user's shell and settings
- [x] 12.23 Fastfetch shows Skein's logo by default on every computer with Skein, also for an account without its own
      Fastfetch files (Product, 6.2). The Fastfetch files here stay as they are
  - [x] Skein's default uses the short layout of the Fastfetch files here: system, kernel, uptime, packages, processor,
        graphics and memory
  - [x] SkeinOS shows the picture of the dotfiles when `skein.dotfiles.enable` is on, and Skein's logo otherwise
  - [x] A terminal on SkeinOS uses Skein's Kitty settings, so it and Fastfetch follow the current theme. Today nothing
        puts them there
- [x] 12.24 Skein's Starship prompt looks like the one here: the folder and the Git branch in rounded pills, the command
      on its own line, in the colours of the current theme (Product, 6.2). It reuses the template here, which comes
      from a GPL project, so the file keeps that licence. A user's own `starship.toml` wins
- [x] 12.25 Monochrome Light has a soft grey background instead of a near-white one, and its text stays easy to read
      (Product, 6.2)
- [ ] 12.26 Neovim and tmux have good defaults on every distribution, and the files here win on the owner's computers
      (Product, 6.2 and 8). Comes right after 12.13 and 12.22 are published, with its own plan **(ask)** **(Linux)**
  - [x] The NvChad setup here is the default, without its Claude Code and Herdr parts. Skein carries the files and the
        plugin versions, so every computer gets the same
  - [x] Neovim follows the current theme on every distribution, as the setup here does with its own hook
  - [x] A computer that already has Skein keeps its Neovim files, LazyVim included, and they still follow the theme
  - [x] Skein's tmux file gains what only the one here has, such as a description for every key. No plugins
  - [ ] SkeinOS uses Skein's Neovim and tmux files. Since 12.27 the laptop does too, with the owner's additions. Still to
        try on a real account without them
- [ ] 12.28 The timers for updates, weather and the battery, and the crash watcher, start at every login (Product, 6.2).
      They started before the session had named its desktop, so a low battery or an update could stay unannounced.
      Found while trying the live image. Fixed and tested in a virtual machine. Open until it was seen on the laptop
      after a login **(Linux)**
- [ ] 12.27 On Linux this repository keeps only what differs from Skein's defaults (Product, 8). What is the same is only
      in Skein. Comes after 12.13, 12.22 and 12.26 are published, with its own plan **(ask)** **(Linux)**
  - [x] Every Zsh, prompt, tmux, Hyprland, Fastfetch and Kitty setting here is compared with Skein's. The list of what is
        the same, what differs and what is personal is shown to the owner first
  - [x] Linux-only files that are the same are deleted. Files that the Mac uses too stay for the Mac until phase 12c, and
        Linux no longer links them
  - [x] What differs stays as a small addition on top of Skein: the personal parts, the monitor names, Caps Lock as Super,
        Vim keys, the Fastfetch picture and the Neovim setup
  - [x] A computer that already has Skein gets Skein's files where a link from here goes away, because an update of Skein
        does not add them there
  - [x] Skein's Kitty and tmux files load a personal file when there is one, and Kitty gets the padding, cursor, text size
        and zoom keys of the one here, but stays solid (Product, 6.2)
  - [ ] On a change from the apps profile to Skein, Skein's installer writes its files through the old links into this
        checkout before they are removed. Nothing is lost (Git shows it), but the links should go first. To fix with 12.21's
        test on Arch and Fedora
  - [ ] Tried on the laptop **(ask)**. Arch and Fedora were only checked on throwaway homes: no computer here runs them
- [ ] 12.22 The Hyprland settings in `linux/` become Skein's defaults on every distribution (Product, 6.2 and 8)
      **(Linux)**
  - [x] The gaps, the blur, and each monitor at its best resolution and refresh rate with five workspaces
  - [x] `Super+h/j/k/l` also moves between the panes of a terminal, tmux included
  - [x] Settings > Input can make Caps Lock a second Super key, except in games. Without it, Caps Lock is normal
  - [x] The files here win over Skein's defaults on the owner's computers, Caps Lock as Super included, until 12.27
        removes what is the same. Monitor names are only here
  - [x] An update does not change settings that a user already has
  - [ ] Tried with two screens, and Caps Lock in a real game

**Finished when** Product, 15 "Skein Linux" and "Skein macOS" are true.

## Phase 12b: the Dock and animations (Product, 6.2, 6.4 and 6.5)

- [x] 12b.1 The Dock and its page in Settings get a design review: the ready-made docks, the page's length and the dock
      itself. The owner picks from pictures first **(ask, Linux)**
  - [x] The owner picked the page and a short line under open apps from pictures
  - [x] The page shows only its switch while the Dock is off, and what is rarely changed is under "More". Apps are
        ordered by dragging or from a menu that also works with the keyboard (Product, 6.2 and 6.4)
  - [x] A Dock that was set up before keeps its settings (Product, 6.4). Tried on the laptop **(Linux)**
- [x] 12b.2 Light animations across the whole system, as the final stage of the look. They show what changed and never
      run on their own (Product, 6.2 and 6.5). The owner picked the details and approved the plan
  - [x] One setting, "Animation speed": Off, Fast, Normal or Slow, for the shell, the Dock and Hyprland. It replaces
        "Reduce motion", and "Off" is the reduced motion of before (Product, 6.5)
  - [x] A closing panel fades and slides back up, and is never in a screenshot (Product, 6.2)
  - [x] The line under the workspace number glides to the new number (Product, 6.2)
  - [x] A notification that leaves fades, then the others close the gap (Product, 6.2)
  - [x] Frame times and the processor use at rest are no worse than before, measured on the laptop **(Linux)** (Product, 6.5)

## Phase 12c: Skein on any Mac (Product, 13.1, 13.2 and 13.4; 08, 3)

Skein installs on a Mac by itself. This repository then only adds the owner's apps and settings on top, and overrides
Skein's defaults where they differ. The steps are an outline until the plan is approved.

- [ ] 12c.1 Decide what is Skein and what is personal: the apps, the macOS settings, the terminal and the shell **(ask)**
- [ ] 12c.2 The Mac part of Skein moves to the Skein repository: the bar, the window manager's settings, the theme
      picker, the menus, the Agents card and `theme`, with their tests. No user name or path of the owner is left in it
- [ ] 12c.3 Skein offers it as a Nix module, and the Flake here uses that module instead of its own files
- [ ] 12c.4 Skein's own Mac installer sets up a Mac without this repository. The user's choices are in a small Flake of
      their own. It keeps the look, preview, ask and undo of phase 2, and 08, 3.7 is tested again for it
- [ ] 12c.5 `bootstrap.sh` here still sets up the owner's Mac, with Skein's module underneath
- [ ] 12c.7 Skein installs and themes the same terminal tools on the Mac as on Linux: Zsh, the prompt, tmux, Neovim,
      Kitty and Fastfetch. What is the same then leaves this repository for the Mac too, as in 12.27, and only what
      differs or is personal stays
- [ ] 12c.6 The owner's Mac is the same before and after: the files, apps and settings of both builds are compared, and
      then a switch **(ask)**

**Finished when** a clean Mac gets Skein without this repository, and the owner's Mac has lost nothing.

## Phase 13: the ISO and its installer (08, 2; Product, 11; Roadmap, P10; 09, 5)

- [x] 13.1 Create the `skeinos` repository **(ask)** and move the system modules there; personal settings stay here
      (Product, 13). The owner chose to do this first, with its own plan
  - [x] The repository holds the system, its four profiles, the hardware part, the test VMs, their tests and their docs, and
        nothing personal. It is public, under the MIT licence
  - [x] The list of agents and the AI option are in Skein, because the Mac and SkeinOS both use them (Product, 13)
  - [x] `nix/nixos.nix` holds the owner's additions. Importing it replaces `skein.dotfiles.enable`
  - [x] The laptop's own configuration uses the new repository, and its system is the same before and after **(ask)**
        **(Linux)**
- [x] 13.13 The user's name is a choice (Product, 11.2): `skein.user.name`, `dev` unless a system says otherwise. The
      live image is the first system with another name
- [ ] 13.2 Choose the live session's graphics: full drivers or a safe mode, decided by testing (Product, 11.6).
      Chosen: the kernel's open drivers, and a second menu entry without a graphics driver. NVIDIA's own driver is left
      out, because its branches for old and new cards exclude each other. Both entries start in a virtual machine. Open
      until the image has started on a computer with an AMD or NVIDIA card
- [x] 13.3 An ISO that starts in a virtual machine. The owner tried it in a window on the laptop
- [ ] 13.4 The installer: scan, profile, hardware, disk and user, AI switch, review, install (see the open questions)
  - [ ] A script does the work and can be used in a plain terminal, also when the graphics fail (Product, 11.6)
  - [ ] A window in Skein's look on top of that script, for people who are new to Linux (Product, 11.2)
- [ ] 13.5 The disk step shows exactly what is erased, and does nothing before a yes
  - [ ] The choices: erase a disk, or install alongside another system. Both make the partitions by themselves, and show
        them before the yes (Product, 11.2, step 4). Asked for by the owner
  - [ ] Find Windows and other systems on every disk and name them. Their disks are never chosen in advance (not in the
        spec)
  - [ ] The installer can shrink Windows to make room. It first shows the sizes, and refuses when Windows is encrypted
        with BitLocker, hibernated or has disk errors. It says what to do then (not in the spec)
  - [ ] SkeinOS gets its own EFI partition. Installed systems start with Limine, because NixOS cannot sign GRUB for Secure
        Boot. The installer and each update look for Windows on every disk and add it to the start menu (not in the spec)
  - [ ] Tests in a virtual machine with a stand-in for Windows, on the same disk and on another: every file is
        the same afterwards, and only a partition the user chose to shrink is smaller. Then a real Windows **(ask)**
- [ ] 13.14 Secure Boot on the installed system, with its own keys. Microsoft's keys always stay, because Windows and some
      graphics cards need them. The installer explains the firmware's setup mode and never does this silently **(ask)**
      (not in the spec)
- [ ] 13.6 The result is a readable Nix configuration, checked before it is applied
- [ ] 13.7 Clear errors and a manual choice when detection fails
- [ ] 13.8 Tests in a virtual machine: UEFI, encryption, four profiles, AI off and on, no network
- [ ] 13.9 Tests on real machines **(ask)** **(Linux)**: live session, installed system, graphics
- [ ] 13.10 Recovery and rollback on an installed system
- [ ] 9.6 Install it from the ISO on the laptop, on a separate disk or partition **(ask)** **(Linux)**.
      Its present SkeinOS must still start (Roadmap, 8). Check the graphics in the live session first, if 13.2 allows it
- [ ] 13.15 The USB stick also starts while Secure Boot is on. After the first version. Until then it is turned off for the
      installation (not in the spec)
- [ ] 13.11 Install size and image size measured; no unused drivers installed
- [ ] 13.12 Switch the profile and AI from Skein on a physical machine, with a review before it is applied
      (Product, 6.7.1 and 10.5). Moved forward at the owner's request
  - [x] The switches build a copy of a machine's own flake with the choice in `skein.json`, ask, and write it only after
        a yes. Checked with stand-ins (Product, 6.7.1 and 10.5)
  - [x] Turn AI on and off from Settings on a physical machine, and check that a normal rebuild keeps the choice
        (Product, 6.7.1)
  - [x] Keep the review window open while the switch restarts the bar, so its result can be read (Product, 6.7.1)
  - [ ] Change the profile on a physical machine **(ask)** **(Linux)** (Product, 10.5)

**Finished when** Product, 15 "Universal ISO and installer" is true and someone can answer the questions in 09, 10 with yes.

## Phase 14: release (08, 5; Roadmap, P11)

- [ ] 14.1 Checks on every push in all repositories: format, evaluate, build
- [ ] 14.2 A tested routine for updating the Flake's inputs
- [ ] 14.3 Mac script: version, checksum, supported Macs and macOS versions, instructions, update and rollback
- [ ] 14.4 ISO: version, checksum, supported hardware, instructions, update and recovery
- [ ] 14.5 License notices complete in both
- [ ] 14.6 Go through Roadmap, 10 and Product, 15 line by line
- [ ] 14.7 Publish each one separately **(ask)**. One being done says nothing about the other

The Mac script does not have to wait for the ISO: 14.3 can follow phase 2.

---

## Open questions about the spec

Not decided yet. Ask the owner before the step that needs the answer.

| Question | Recommendation | Needed for |
|---|---|---|
| Product 11.2 and Roadmap P10 ask about AI after installing, though the choice belongs in the generated configuration | Ask before the review, so it is shown and installed once | 13.4 |
| Roadmap P5 wants the AI foundation in the first virtual machine, though P8 builds it | Only the switch and what Skein already has in phase 7, the rest in phase 10 | 7.6 |
| The spec wants tests on a physical AMD system, and there is no card | Release with AMD marked untested, or find someone to test it | 14.4 |
| Where does the physical machine's hardware report live? The flake only sees files in Git, this repository is public, and a raw report can hold serial numbers and network addresses | Commit a trimmed report without them | 9.6 |

## Changes from the spec

Differences the owner approved.

| Spec | What we do | Why |
|---|---|---|
| Several phase orders, one per document | The Mac comes before the AI Core, in the order of this list | The documents disagree with each other |
| The four profiles already exist in this repository | They are new, defined in `nix/options.nix` | The audit found only `skein` and `apps`, on Linux |
| Port the existing development tools (Roadmap, P6 and Product, 10.2) | Add Docker and Compose to Work/Development and Hybrid | The Linux installers lack a shared container toolchain. The owner chose Docker for both development profiles. |
| Back up the Mac before the first Nix changes (Roadmap, 8) | Went ahead without one | The owner's decision. The bootstrap still makes backups |
| Home Manager deploys the config files | Its links point into this checkout, not at copies in the store | Edits work at once, and `theme` can write its files |
| The same, for Zed's `settings.json` | A file of its own, created once from the repository's | Zed saves SSH hosts and usernames in it, and a build copies the checkout to the store |
| A new Mac asks about the AI integration, off until turned on (08, 3.5) | No questions: it takes the choices in `nix/hosts/mac.nix`, AI on included | The file is the owner's explicit choice. The default in `nix/options.nix` stays off |
| Intel or Apple silicon, detected | Apple silicon only | Lix no longer supports Intel Macs |
| Keep a backup from before the reset, to go back to (06, 10) | Only the old notes can come back, from the Brain's Git history. Claude's old settings and local memories cannot | The owner's decision not to keep the backup |
| Test AMD and NVIDIA | AMD stays untested and is documented as such | No AMD card to test on |
| Triage and retrieval are two operations, and a skip reads no records (02, 9 and 12) | One command, `brain find`. The agent skips by not calling it; a skip from the command returns no text | One call less for each task, and searching the files takes milliseconds |
| Deleting a project's memory is a supported operation (02, 15.2) | `brain` does it since 11.6, but the deleted notes stay in the vault's Git history. Lines in other notes that name the project are listed before the yes and stay | Rewriting a history that several machines sync is riskier than keeping it, and the command warns about it. Only the owner can tell whether such a line is still useful |
| A decision can cover several projects (02, 4.4) | Every decision belongs to one project. A choice that several share is a page of `knowledge/`, with a date and no status | One less kind of record |
| The audit also finds contradictions, facts the code already tells, repeated documentation, records without a source and stale local paths (02, 15) | `brain check` leaves them out. An agent looks for them when asked to review the notes | They need a reader, and local paths differ on each machine |
| Nine contracts from the start (01, 7.1; 00, 7) | Five in phase 6, and D1 adds only a task mode and a capability. Delegation, events and sessions are not built, and handoffs are the Brain's | Claude Code's own subagents do the hand-over, and nothing would read these records. 00, 7 asks for no speculative fields |
| An agent's description lists subagents, sessions, cancellation, network access and more (01, 7.3) | Four things in phase 6: a task, added context, a run without a conversation, and usage. Phase 11 adds a helper that only reads. Claude Code and Codex are checked. The others are listed as unknown and never run | Nothing asks for the rest yet, and Skein's commands for some agents install them when run |
| A task returns its result and usage (01, 7.4 and 14) | Only for runs without a conversation. In interactive work the agent takes the Core's place, so there is no result and its usage is unknown | Watching it would mean wrapping the agent's terminal and keeping a process running |
| The ISO begins once the hardware paths are validated (Roadmap, P10) | It begins with one physical machine tried, the laptop, which has Intel and NVIDIA. AMD stays untried | It is the only Linux machine here |
| The Core presents supported status data (Product, 6.7) | 10.4 moves only the list of agents into the Core. Usage and limits followed in 10.15 | Approved by the owner: the script works, and the Mac's card does not need usage |
| Logins are stored in the Keychain or Secret Service (Product, 6.7.2) | Each agent keeps its own login where it does by default: Claude Code in the Keychain on the Mac, otherwise in a file only the user can read | Skein must not own credentials (01, 4.2), and 01, 15 allows such a file. Changing where Codex keeps it would sign the owner out |
| Report whether the hardware can run local models, where possible (Product, 7.6) | Not built | Nothing in Skein would use the answer yet |
| D2: several agents with a coordinator (01, 8.3; 00, phase 5; 03, 8) | Not built. The coordinator skill stays the user's opt-in | A helper cost as much or more and took twice as long, with equal results. Parallel work was not measured |
| The audit also reports on agent configuration and offers choices for each finding (05, 4.2 and 6.2) | `skein-core clean` does not. That is left to Claude's own `/doctor prompt-audit` and `/memory` | The owner chose history and Brain records only, and Claude already has those tools |
| Each project can also have its agent integration disabled or be marked merged or renamed (05, 6.1) | Neither choice is offered, and Codex is only listed | Claude's history and the Brain's records are the parts that pile up |
| The present look is the starting point (Product, 6.1 and 6.5) | A monochrome default with a macOS-like menu layout | The owner's choice: three searches and a nested menu that repeats Settings make the desktop hard to learn |
| Linux and the Mac share their visual tokens and typography where practical (Product, 6.6) | They share the themes' colours. The Mac's menus are rounded glass in Apple's font; Linux stays solid, in Geist | The owner wants Skein on the Mac to look like a part of macOS |
| The shared shell environment stays in the dotfiles, outside Skein (Product, 8) | Skein ships its own copy of the Zsh and Hyprland settings as defaults. On Linux this repository keeps only what differs (12.27); the Mac keeps its files until phase 12c | The owner wants every Skein user to start with this setup |
| The macOS bootstrap sets up the Mac from this repository's Flake (08, 3; 04; Roadmap, P4) | Skein gets its own Mac installer and Nix module. This repository only overrides its defaults (phase 12c) | The owner's decision. Skein has to install on any Mac |
| Skein's interface is finished before the ISO (Roadmap, P9 and P10) | The ISO comes after 12.26, 12.2, 12.4, 12b, 12.7 and 12.27. The rest of phase 12, and phase 12c, follow it | The owner's priority is an ISO that installs SkeinOS |
