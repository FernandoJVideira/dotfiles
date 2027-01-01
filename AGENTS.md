# Working in this repository

This repository is being moved to Nix and is where the Skein setup for the Mac and SkeinOS are built. What to build
is written down in `skein-agent-architecture-pack/` (the spec). `TODO.md` tracks how far it is.

## Follow the spec

For work the spec covers (Nix, the Mac bootstrap, profiles, the AI setting, SkeinOS, Skein's integration here):

1. **Before you start**, read the matching items in `TODO.md` and the spec sections they name. Read those sections
   themselves, not a summary of them, and not the whole folder.
2. **Before you propose or change anything**, compare it with those sections. Say where it differs.
3. **If the spec is unclear, contradicts itself or no longer fits**, tell the owner and recommend an answer. Do not
   quietly pick one. The order of authority is in `04-ARCHITECTURE-SUMMARY.md`.
4. **Before you say it is finished**, compare the result with the spec's requirements and tests again.

Small unrelated edits (an alias, a keybinding, a typo) do not need this.

## Keep TODO.md true

- Work on its "Next step", one step at a time, unless the owner asks for something else. Move that line when the step
  is done.
- Steps marked **(ask)** need the owner's yes first.
- Add the steps of a new piece of work before starting it, each with the spec section it comes from.
- Tick an item only when it is done **and checked**. If part of it was not tested, leave it open and say what is missing.
- When the owner approves something that differs from the spec, add a row to **Changes from the spec** with the reason.
  Do not edit the spec to match the code.
- Update it in the same commit as the work.
- This is a list of work, not a log: no commit hashes, dates of test runs or session notes.

## Rules that are easy to miss

- This repository is public: no hosts, logins, secrets or personal details, in `TODO.md` either.
- Never run `darwin-rebuild switch`, or change disks, boot, encryption or network access, without explicit approval.
  Explain the effect and the way back first.
- Never commit local content of `common/.config/zed/settings.json`. On the Mac, Zed's own settings are in
  `~/.config/zed/settings.json`; `zed-settings-save` copies them here without the SSH connections.
- Nix only sees files Git knows about: `git add -N` a new one before building.

## Checks

```bash
shellcheck bootstrap.sh lib/*.sh tests/*.sh   # one old warning in lib/secrets.sh; add no new ones
tests/mac-first-run.sh      # getting the Command Line Tools and the repository, with stand-ins
tests/linux-bootstrap.sh    # which installer Linux gets, and that SkeinOS gets none, with stand-ins
tests/mac-bootstrap.sh      # the Mac setup, on a throwaway home
tests/mac-ai-switch.sh      # what skein-ai leaves in mac.json, with a stand-in bootstrap.sh
tests/mac-agents-card.sh    # which messages the Agents card accepts and what they run, with stand-ins
tests/mac-shortcuts-card.sh # which keys the shortcuts card lists, and that the bar's menu and its rows match
tests/claude-settings.sh    # what a switch does to Claude's settings.json
tests/skill-links.sh        # what the Linux installer links for agents, and what of yours it leaves
tests/mac-hammerspoon-restart.sh  # when a switch restarts Hammerspoon, with stand-ins
tests/mac-font.sh           # which font a switch gives Kitty, with and without Dank Mono
tests/brain-hooks.sh        # what the Brain hooks find and say
tests/brain-sync.sh         # two machines writing notes at once, on throwaway vaults (about a minute)
tests/mac-profiles.sh       # every profile, AI on and off (takes a minute or two)
tests/skeinos-measure-frames.sh  # frame-time numbers from made-up MangoHud logs
tests/skeinos-modules.sh    # what each profile of the VM holds, AI on and off
tests/skeinos-bar-restart.sh  # when a switch restarts the bar, with stand-ins
tests/skeinos-theme-refresh.sh  # what a switch does to the current theme, on throwaway homes
tests/skeinos-hardware.sh   # microcode and drivers from AMD, Intel and VM hardware reports
./bootstrap.sh --dry-run    # what a switch would change
```
