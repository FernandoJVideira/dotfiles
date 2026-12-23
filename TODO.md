# To do

Progress against the spec in `skein-agent-architecture-pack/`. How to keep this list: `AGENTS.md`.
Spec names: **Roadmap** is `NIX_LEARNING_AND_MIGRATION_ROADMAP.md`, **Product** is
`SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md`, and a number is the document that starts with it.

`[x]` done and checked, `[ ]` open.

## Now: the Mac's dotfiles through Home Manager (Roadmap, Phase 3)

- [x] Git configuration
- [x] Shared command-line tools and development tools
- [x] Kitty, as a package
- [ ] Tmux: written and built; needs a switch and a check in a real session
- [ ] Zsh
- [ ] Neovim
- [ ] Kitty's configuration
- [ ] The remaining config folders, theme assets included; `theme` must still be able to write its colors
- [ ] `AGENTS.md` and the skills, only when `skein.ai.enable` is on; the files stay when it is off (Roadmap, Phase 8)
- [ ] Claude's hooks and settings follow `skein.ai.enable` too
- [ ] Retire the Bash linking on the Mac

## Next: the macOS bootstrap (08, section 3)

- [x] `--check`, `--dry-run` and `--help`, which change nothing (3.3)
- [x] Preflight: chip, macOS, disk space, network, Nix, nix-darwin, Homebrew, the checkout, app conflicts, secrets (3.4)
- [x] `nix flake check` before the build; a summary of packages, services, files and apps (3.5)
- [x] Profile, AI integration and agent apps as separate Nix options, AI off by default (3.5)
- [ ] Ask for those choices on a new Mac, and keep the ones an existing Mac has (3.5)
- [ ] Clone the repository when it is missing (3.2)
- [ ] Install the Command Line Tools and a pinned Lix, checked against a stored hash (3.2)
- [ ] Install and pin Homebrew itself (nix-homebrew), first in a VM
- [ ] Back up what gets replaced and record the running system (3.4, 3.6)
- [ ] Ask, switch, verify, and print the way back (3.5)
- [ ] Continue safely after an interruption (3.6)
- [ ] Finder, Dock and trackpad settings in nix-darwin (Roadmap, Phase 4)
- [ ] Proton Pass login without the token reaching a log or the store (3.6)
- [ ] Remove `macos/Brewfile`, `macos/install.sh` and `macos/macos-defaults.sh`
- [ ] Keep Zed's local SSH connections out of `/nix/store`: a build copies the unfiltered file (3.6)
- [ ] Usage guide, README and docs (3.7)

### Tests (08, section 3.7)

- [ ] A clean Mac without Nix, in a VM
- [x] A Mac that already has Nix and nix-darwin: preflight and dry run
- [x] A checkout with local changes
- [x] `--check` and `--dry-run` leave the system unchanged
- [ ] Declining the switch changes nothing
- [ ] An approved switch, and a rerun after it
- [ ] An interruption, and the recovery from it
- [ ] Backup and rollback
- [ ] AI off and on, on a running system (so far both only evaluate)
- [ ] No credentials in logs, the repository or the store
- [ ] No doubled Homebrew apps, no unasked background process

### Release (08; Roadmap, Phase 11)

- [ ] A version, a checksum, and the supported Macs and macOS versions

## Later

- [ ] The Mac's window manager, bar and theme connected to Skein's shared themes (Roadmap, Phase 4)
- [ ] The AI switch in Skein Settings on the Mac, with a review before it applies (Product, 6.7.2)
- [ ] Skein: one main branch, with an adapter per distribution
- [ ] Skein AI Core: contracts, then D0, D1, D2 and the Claude Code adapter (00, Phases 1 and 3 to 6)
- [ ] NixOS in a VM, started into Skein (Roadmap, Phase 5)
- [ ] The four profiles on Linux (Roadmap, Phase 6)
- [ ] Hardware detection and gaming (Roadmap, Phase 7)
- [ ] The rest of the AI experience and the skill migration (Roadmap, Phase 8)
- [ ] The universal ISO and its installer (08, section 2; Roadmap, Phase 10)
- [ ] Release process for both deliverables (Roadmap, Phase 11)

## Changes from the spec

Differences the owner approved.

| Spec | What we do | Why |
|---|---|---|
| The four profiles already exist in this repository | They are new, defined in `nix/options.nix` | The audit found only `skein` and `apps`, on Linux |
| Back up the Mac before the first Nix changes (Roadmap, 8) | Went ahead without one | The owner's decision. The bootstrap still makes backups |
| Home Manager deploys the config files | Its links point into this checkout, not at copies in the store | Edits work at once, and `theme` can write its files |
| Intel or Apple silicon, detected | Apple silicon only | Lix no longer supports Intel Macs |
| Test AMD and NVIDIA | AMD stays untested and is documented as such | No AMD card to test on |
