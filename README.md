# dotfiles

My personal machine setup: shell, editor, window manager, and the scripts that lay all of it down on a fresh install. It covers the machines I use: a MacBook running Hyprspace as a tiling window manager, a CachyOS desktop running Omarchy (the Hyprland-based "quattro" layer), and a Nobara machine running Hyprland + Quickshell via my [Skein](https://github.com/FernandoJVideira/skein) fork. Everything else assumes you're one of those.

Skein is the name of my fork of [Omadora](https://github.com/elpritchos/omadora) by elpritchos, which is itself based on [Omarchy](https://omarchy.org) by David Heinemeier Hansson. It provides the desktop and the theme engine on Arch and Nobara, and the themes and templates the macOS `theme` command renders, so one theme covers all three machines. It was renamed from Omadora when it grew past one OS; an existing machine is moved over by the installers.

How to use what this installs, day to day, is in [docs/guide.md](docs/guide.md).

If you found this by browsing GitHub: feel free to steal whatever's useful, but don't run it as-is. The package lists, keybindings, and window manager choices are tuned to how I work, not a general-purpose starting point.

## Layout

```
bootstrap.sh         entry point, dispatches by OS (and by distro, on Linux)
common/               dotfiles shared by all machines (zsh, nvim, tmux, git)
macos/                the Mac's own dotfiles (Hyprspace, sketchybar, Hammerspoon, the `theme` command)
flake.nix, nix/       what Nix installs and links on the Mac (nix-darwin, Home Manager)
linux/
  arch/                Arch + Skein (arch branch) install flow, Hyprland config
  nobara/              Nobara + Skein install flow
  common/              what both Linux distros share (Caps Lock as Super)
lib/                  shared bash helpers (symlinking, logging, the Mac's checks)
tests/                tests for the Mac setup
TODO.md               how far the move to Nix and SkeinOS is
```

Every `.config` folder under `common/`, `macos/`, `linux/arch/`, or `linux/nobara/` mirrors `$HOME` exactly. A file at `common/.config/zsh/.zshrc` becomes a symlink at `~/.config/zsh/.zshrc`, pointing back into this repo. Edit the file here, and the change is live immediately, no reinstall step. On the Mac, Home Manager makes these links (`nix/dotfiles.nix`); on Linux the installers do. Zed's `settings.json` is the exception on the Mac, see [Zed](#zed).

## Running it

```bash
./bootstrap.sh
```

On the Mac it checks, previews, and asks before it changes anything (see macOS below). On Linux it checks `/etc/os-release`: Nobara (or anything else `ID_LIKE=fedora`) goes to `linux/nobara/install.sh`, everything else to `linux/arch/install.sh`. Both end by calling `common/install.sh` (see Common below). It also asks which install profile to use (see Linux install profiles below). Every script is idempotent, so rerunning one just reapplies the current state.

## macOS

The Mac is set up from a Nix Flake. [nix-darwin](https://github.com/nix-darwin/nix-darwin) manages the system, and [Home Manager](https://github.com/nix-community/home-manager) manages the packages and dotfiles in the home folder. To apply a change:

```bash
./bootstrap.sh --dry-run    # check this Mac, build, and show what a switch would change; changes nothing live
sudo darwin-rebuild switch --flake .#mac
sudo darwin-rebuild switch --rollback    # the way back
```

To update, run `upd`. It upgrades Homebrew's apps and `draft`, moves the Flake's inputs to their newest commits (`upd nixpkgs-unstable` moves only that one) and ends with the dry run, so you see the changes before you switch. The versions are recorded in `flake.lock`: commit it when the new system works, or run `git checkout flake.lock` to drop the update.

`./bootstrap.sh --check` only checks, without building. Without an option it first asks to install what is missing, Apple's Command Line Tools (git) and Lix (Nix), then shows the same preview and asks before it switches to it. Afterwards it checks the new system, and if the switch fails it offers to go back to the old one. Then it lists what Nix does not set up and is still missing (see [Common](#common)), and asks once before it downloads it; `--check` and `--dry-run` only show that list. It also says what only you can do, such as allowing Hyprspace to control the Mac, which macOS lets no script do. Lix comes in the version pinned in `lib/mac-bootstrap.sh`, and both downloaded files must match the hashes stored there. You can stop it at any point and run it again: what is done is not done twice, and after an interrupted switch it asks whether to finish it or go back. Only one run at a time can change things. Installing a new Mac from nothing is not finished: the script says which steps are missing, and [TODO.md](TODO.md) tracks them.

On a new Mac, which has no git to clone with, download only `bootstrap.sh` and run it: it gets the tools, asks where the repository goes, clones it and continues from there. A repository that is already there is used as it is, never updated.

```bash
curl -fsSLO https://raw.githubusercontent.com/FernandoJVideira/dotfiles/master/bootstrap.sh
bash bootstrap.sh
```

| File | What it declares |
|---|---|
| `nix/hosts/mac.nix` | The Mac's choices: the profile, the AI integration, the agent apps. A new Mac uses them too, without asking |
| `nix/options.nix` | The possible choices and their defaults |
| `nix/home.nix` | Command-line tools, languages, some apps, the Git config |
| `nix/dotfiles.nix` | The links from the home folder into this checkout |
| `nix/homebrew.nix` | Homebrew itself, and the apps it installs |
| `nix/desktop.nix` | sketchybar, the window borders, the fonts |
| `nix/proton-pass.nix` | The Proton Pass SSH agents |

There are four profiles: `minimal`, `work-development`, `hybrid` (work and games) and `gaming`. The AI integration (`skein.ai.enable`) is a separate choice and is off by default. It links the shared `AGENTS.md`, Claude Code's instructions, hooks and skills, and adds this repository's hooks and settings to `~/.claude/settings.json`. Turning it off takes those out again and leaves the rest of that file, your other files and the agent apps alone.

- **A new dotfile** needs `git add` and a switch before its link exists, because Nix only sees files that Git knows about. Editing an existing one needs neither.
- **Your own files are not overwritten.** When one is where a link should go, `darwin-rebuild` stops and names it. `./bootstrap.sh` moves it into the backup, after you approve the switch.
- **macOS's own settings** (menu bar, the Dock and its apps, icon style, Finder, trackpad, windows, keyboard layout and shortcuts) are in `nix/macos-settings.nix`. Every switch sets them again and restarts the Dock, so change them there and not in System Settings. An app in the Dock's list that is not installed is left out until a switch finds it. When nothing else changed, `./bootstrap.sh` does not switch, so run `sudo darwin-rebuild switch --flake .#mac`. Log out and in once after the first switch. Going back to an older system keeps them; `~/.local/state/dotfiles/macos-settings.sh` puts back the ones from before Nix. Light or dark mode is not among them: `theme` controls it.
- **Backups.** The dry run lists the files that will be saved before a switch: the ones in the way and the ones a switch edits. They go to `~/.local/state/dotfiles`, and `go-back.txt` there has the commands to go back. The five newest backups are kept, plus any that holds a file moved out of the way. Only a switch through `./bootstrap.sh` saves them, not `darwin-rebuild`.
- **`~/.ssh/config`** stays yours. A switch only adds the line that makes it read `~/.ssh/config.d`, after saving a copy.
- **Homebrew** keeps the apps that work better from there. A switch refuses to run while something is installed that `nix/homebrew.nix` does not list. It downloads all missing apps before it installs the first one, so on a new Mac it shows nothing new for many minutes. An app that fails is a warning: the rest of the switch goes on, and the next one tries it again.
- **Homebrew itself** comes from [nix-homebrew](https://github.com/zhaofengli/nix-homebrew) on a Mac that has none, in the version that `flake.lock` pins. `brew update` then only updates the list of apps, and `upd` updates Homebrew. One that is already there stays as it is until `skein.takeOverHomebrew = true` in `nix/hosts/mac.nix`; its apps stay then too. A rollback does not undo that: the preview and `go-back.txt` have the commands.
- **The Laravel CLI** is not in nixpkgs, so `nix/laravel-cli.nix` packages Laravel's own release. `upd` does not update it: change the version and hash in that file. Answer no when `laravel new` offers to update itself, because that installs a second copy outside Nix and edits `.zshenv`.
- **Dank Mono** is a paid font, so it is never committed or put in `/nix/store`. A switch copies it from the ignored `fonts/` folder.

### Switching themes

`theme` (in `macos/.local/bin`, on the PATH through `~/.local/bin`) is the macOS stand-in for `skeinctl theme set`. With no arguments it opens a main menu (Theme, Wallpaper, Next wallpaper, Update themes), and each entry opens its own fzf menu. The theme list has a preview pane: the palette in true color, plus the theme's `preview.png` when the terminal is kitty or ghostty (each screenshot is fetched the first time it's shown). The wallpaper menu previews each image of the current theme, and your own images in `~/.config/skein/backgrounds/<theme>/` join a theme's wallpapers. The same choice is a popup on a key: `Alt+Shift+T` (a Hyprspace binding) runs `open -g hammerspoon://theme`, and Hammerspoon (`macos/.hammerspoon`) shows a popup in the style of Spotlight: a round search pill with the results in a rounded panel below it, each theme with a thumbnail of its screenshot (a swatch of its palette when it has none), `⌘1` to `⌘9` to pick one, and fuzzy search (`gbx` finds gruvbox). It is drawn in a borderless web view (`theme_picker.html`) in the current theme's colors, as translucent glass; Hammerspoon's web views can't blur what is behind them, so the glass is a tint and not a real blur. Picking one runs `theme set`. It needs no keyboard permission, because the key is Hyprspace's. The menus also have direct commands: `theme pick`, `theme bg`, `theme bg next` and `theme update`, plus `theme set <name>`, `theme preview <name>` and `theme list`.

`theme` keeps a sparse clone of my Skein fork in `~/.local/share/skein` (the themes, the templates and the two scripts that resolve a palette and render the templates: a few hundred KB, with a theme's wallpapers fetched only when it's first picked) and runs Skein's own scripts from it, so palettes and derived colors are identical to Linux. Those scripts need bash 4+, which comes from Nix; `theme` itself runs on the system bash.

Applying a theme renders the templates into `~/.config/skein/current/theme`, sets the wallpaper, flips macOS between light and dark to match the theme's mode, and reloads the running kitty, ghostty and btop. It also writes the palette straight into every terminal of yours with color escape sequences, so a window that misses the reload signal still updates. Then it runs the hooks in `~/.config/skein/hooks/theme-set.d` (sources in `macos/.config/skein/hooks`), the same mechanism Linux uses:

- starship and Zed re-render.
- Neovim gets an NvChad theme generated from the palette (the `nvchad-sync` hook, shared by every OS). The hook also recompiles NvChad's highlight cache, so even a Neovim started later is themed, and it reloads running ones. The background is transparent, so the terminal's opacity and blur show through.
- sketchybar and the window borders take new colors from `themed/macos-colors.sh.tpl`.
- btop is pointed at the rendered theme.
- macOS's own accent color and folder/icon tint move to the nearest of the eight colors macOS offers (`macos-accent` hook). Finder and the Dock are restarted when the folder color changes, since they don't reliably redraw it themselves, so a copy in progress at that moment is interrupted; `THEME_SKIP=finder` avoids that.

`gruvbox-classic` is the classic Gruvbox Dark this Mac always had, kept as a user theme in `macos/.config/skein/themes`; Skein's own `gruvbox` is the softer gruvbox-material variant. A user theme can borrow another theme's wallpapers with a `backgrounds-from` file that holds its name, as `gruvbox-classic` does.

## Linux install profiles

On Linux, `./bootstrap.sh` asks once, after the token questions, which profile to install:

1. `skein`: the Skein desktop (Hyprland + Quickshell) with dynamic themes.
2. `apps`: only the apps, CLI tools and configs. The existing desktop stays, with a static One Dark theme.

The answer is saved in `~/.local/state/dotfiles/profile` and reused on reruns. `DOTFILES_PROFILE=skein|apps` overrides it. A machine with a Skein checkout (`~/.local/share/skein`) defaults to `skein` without asking, and so does a run with no terminal. An installer run directly never asks.

The `apps` profile skips Skein, the Hyprland and Quickshell packages, the `hypr`, `skein` and fontconfig links, `capslock-mode`, monitor detection, the greeter, the Skein preferences, the GRUB or Limine theme, Nobara's KDE removal and the default-browser setting. Brave still installs. The static theme lives in `linux/apps-theme/one-dark`, is linked to `~/.config/dotfiles/theme`, and the starship, Zed and Herdr sync scripts fall back to it. Neovim uses NvChad's `onedark`, and Spotify keeps its default look.

To switch a machine, set `DOTFILES_PROFILE` (or edit the saved file) and rerun `./bootstrap.sh`. Switching from `apps` to `skein` removes the static theme link. Switching from `skein` to `apps` does not uninstall Skein. The Linux sections below describe the `skein` profile.

## Linux (Arch + Skein)

`linux/arch/install.sh` assumes a minimal Arch install (archinstall, no desktop environment or display manager, NetworkManager) with a user account already created. The desktop itself comes from my [Skein](https://github.com/FernandoJVideira/skein) fork (`arch` branch): Hyprland, the Quickshell shell, the SDDM login screen and their packages. Concretely, it:

1. Installs `gum` (for the prompts below), `zsh` (set as the default shell), `git` and `base-devel`.
2. Asks a few questions interactively via `gum`: whether to set up gaming tools, install Discord, and install OBS.
3. Clones Skein into `~/.local/share/skein` over HTTPS and runs its installer. On a first install that installer ends with a reboot, so run `./bootstrap.sh` again afterwards to finish. On a machine that already has the checkout it only fast-forwards it (use `skeinctl update` to apply updates).
4. Symlinks the Arch-specific dotfiles after Skein is in place, so my configs win over its defaults, then installs the remaining packages: Zed, Element, kitty, the zsh config's tools, and from the AUR Brave Origin, Proton Pass CLI, OpenDeck and Spotify.
5. Enables the Proton Pass SSH agents (the main one and the Deploy-vault one). Its personal access token lives in the login keyring (GNOME Keyring, read with `secret-tool`); a token left in the old `~/.config/proton-pass-cli/pat` is moved into the keyring and the file deleted on the next run. The unit is skipped, not failed, until the keyring holds the token.
6. Runs the shared dotfiles installer, re-applies the current theme with `skeinctl theme set`, and renders the starship prompt and the Zed theme.

The previous Arch flow (CachyOS + Omarchy through omarshell) is preserved at the `arch-omarshell-final` tag. This flow has been tested in a VM only; Plymouth, NVIDIA driver packages and real-hardware features (Bluetooth, fingerprint, FIDO2) are not set up or verified yet. On Arch, monitors are set directly in `~/.config/hypr/monitors.lua`.

## Linux (Nobara + Skein)

`linux/nobara/install.sh` assumes a Nobara (or other Fedora-family) install with a user account already created. The desktop itself comes from my [Skein](https://github.com/FernandoJVideira/skein) fork (`nobara` branch): Hyprland, the Quickshell shell, the login screen and their packages. Concretely, it:

1. Installs `zsh` and sets it as the default shell, same as the Arch flow, plus `git`.
2. Clones Skein into `~/.local/share/skein` over HTTPS and runs its installer. On a machine that already has the checkout it only fast-forwards it (use `skeinctl update` to apply updates).
3. Installs the remaining packages: Hyprland/Quickshell runtime dependencies, Zed, Discord, Spotify, the zsh config's tools, Proton Pass CLI, Brave Origin, and mise itself.
4. Symlinks the Nobara-specific dotfiles after Skein is in place, so my configs win over its defaults, then enables the Proton Pass agents (main and Deploy) and the crash watcher.

### Login screen and dropping KDE

Both Linux installers make sure the login screen is Skein's Quickshell greeter: greetd with a Quickshell greeter styled after Omarchy's login (`libexec/skein-greeter` and `default/greeter` in the fork). On a first install the Skein installer does it; on a machine that already had Skein, the installer here runs `skein-greeter install` when it finds no greeter. It replaces SDDM on Arch, which stays installed but disabled (`skein-greeter rollback` switches back). It follows the active theme, puts the form on the monitor `monitors.lua` pins at 0x0, and unlocks the keyring at login. The new login manager starts at the next boot; on Arch, if it doesn't show up, press Ctrl+Alt+F3 and run `skein-greeter rollback`.

On Nobara the installer then runs `skein-remove-kde schedule`, which queues the removal of KDE Plasma, its apps and the default apps the ISO ships (LibreOffice, Inkscape, Blender, OBS, VLC, Brave and the rest; the gaming tools stay) as a one-shot unit at the next boot, before the login screen. It can't run during the install, because removing Plasma from a running Plasma session ends that session, and the installer with it, in the middle of a dnf transaction. At boot the dnf preview is checked and the removal is refused if it would take a `nobara-*` package, Hyprland, Quickshell, the gaming stack or KWallet. The same run deletes the Plasma config and caches in your home (never KWallet's files) and unused Flatpak runtimes. Follow it with `journalctl -u skein-remove-kde`. To do it by hand from a session greetd started, `skein-remove-kde remove` shows the preview and waits for you to type `REMOVE`, and `skein-remove-kde clean` does the home folder.

Nothing here has run from this repo on a fresh machine yet. The greeter and the removal ran on one Nobara machine; the Arch greeter, the PAM keyring change, and the boot-time removal need a real run.

### Caps Lock as Super

On both Linux machines the Caps Lock key is a second Super key, and it goes back to being Caps Lock while a game has focus. `linux/common/.config/hypr/capslock.lua` sets the xkb option `caps:super` (replacing Skein's `compose:caps`) and, on every focus change, runs `~/.local/bin/capslock-mode`. That script decides whether the focused window is a game and changes the option to match. It recognizes a game by its class (Proton's `steam_app_<id>`, gamescope, `.exe` names) or by a launcher above it in the process tree (Steam's `reaper`, Lutris's `lutris-wrapper`, umu, Heroic), so anything started from Steam, Lutris or Heroic counts without a list of games, while the launchers' own windows don't. `Super+Ctrl+F12` forces real Caps Lock for a game it misses, and again to undo; `capslock-mode status` shows what it sees. The decision logic is tested against a fake process tree; the live switch needs Hyprland, so it has only been tried where that runs.

On Linux, `Super+h/j/k/l` also moves between Herdr panes and Neovim splits, next to `Ctrl+h/j/k/l`, which keep working. `linux/common/.config/hypr/panes.lua` binds those four keys so that a focused terminal (kitty, ghostty, Alacritty or foot) receives Ctrl+h/j/k/l, which `herdr-nvim-nav` already handles, while any other window still gets Hyprland's window focus. Skein's own `bindings.lua` gives the same keys to window focus, so the module runs after it and rebinds them; from a terminal, `Super+arrows` still move between windows. The logic is tested against a stand-in for Hyprland's Lua API; the key forwarding itself needs Hyprland.

## ani-cli and OnlyOffice

ani-cli and mpv, which it plays with, are installed on every OS: upstream's own Homebrew tap and the `mpv` formula on macOS (ani-cli would prefer IINA if it were installed, and falls back to mpv), the AUR and the repos on Arch, and upstream's COPR with mpv from RPM Fusion on Nobara. OnlyOffice comes as the `onlyoffice` cask, `onlyoffice-bin` from the AUR, and the Flathub app on Nobara.

## Cloudflare WARP

WARP is installed on every OS from Cloudflare's own builds: the `cloudflare-warp` cask on macOS, `cloudflare-warp-bin` from the AUR on Arch, and Cloudflare's RPM repo on Nobara (written to `/etc/yum.repos.d/cloudflare-warp.repo` with `gpgcheck` on; it serves Fedora 43 and 44, and `skip_if_unavailable` keeps a newer release from breaking other dnf runs). On Linux the installers also enable `warp-svc`. Registering asks you to accept Cloudflare's terms, so it is left to you: `warp-cli registration new`, then `warp-cli connect`; on macOS, open the WARP app from the menu bar. The macOS installer may ask for your password and for approval of a system extension.

## Common

The Linux installers end at `common/install.sh`, which refuses to run on a Mac: there a switch makes the links, and `lib/mac-setup.sh` does the rest with the same functions, but only the parts that are missing. Every Mac gets the Tmux plugins and a first theme (`gruvbox-classic`), and the App Store page of Reeder, which you get there yourself; one with the development tools also gets `~/.npmrc`, Miniconda, `draft` and Affinity Photo 2 (straight from Affinity, checked against its hash, because Homebrew has disabled its cask; it needs a version 2 licence); one with Herdr its config and plugin; one with the AI integration the Brain, once Proton Pass is logged in, and Claude Code's two language plugins if it has Claude Code and the development tools. The Linux script symlinks the shared configs and, on first run, clones tmux's plugin manager into `~/.config/tmux/plugins/tpm` before installing the tmux plugins. It also installs Miniconda to `~/miniconda3` with Anaconda's own installer (`lib/miniconda.sh`, SHA256-checked, never runs `conda init`). The same prefix on every OS lets its shell setup live once in `common/.config/zsh/.zshenv`: `conda` is on `PATH` everywhere, and the activation hook loads on first use, with `base` not auto-activated. A fresh install still needs Anaconda's Terms of Service accepted before conda can use its default channels; the installer prints the commands rather than accepting for you. Zed's `ssh_connections` (hosts and usernames) never reaches git: `.gitattributes` runs `settings.json` through a clean filter, `lib/git-filters/zed-strip-ssh`, registered per clone by `lib/git-filters.sh` (on the Mac they are not in the checkout at all, see [Zed](#zed)); machine-local zsh aliases go in the untracked `~/.config/zsh/local.zsh`.

On the Mac the dev tools come from Nix (`nix/home.nix`). On Linux they are installed with mise, from one tracked list, `common/.config/mise/conf.d/dotfiles.toml`: Go, Node, pnpm, Java (Temurin 27 and 17), .NET 10, Neovim, `gh`, `just`, `cloudflared`, golang-migrate, Herdr and Claude Code. `lib/mise.sh` runs `mise install` for it after the symlinks go down, so a new tool is one line in that file, and `mise upgrade` moves a machine forward. It lives in `conf.d` so it merges with a machine's own `~/.config/mise/config.toml` instead of replacing it. Package managers keep the GUI apps, the shell utilities the prompt runs on every command, hugo (mise's build lacks the extended SCSS support) and tmux (mise's build lags Homebrew's and Arch's, so only Nobara takes it from mise, through its own `conf.d` file).

Two secrets can't ship with this repo: `~/.npmrc` (the Gitea token for the `@fernandojvideira` npm registry, on every OS) and the Proton Pass token the SSH agent logs in with (it lives in the system keyring: GNOME Keyring on Linux, which unlocks at login through PAM and is read with `secret-tool`, and the login Keychain on macOS, written through `security`'s stdin so it never shows in a process list). On both, the agent's service reads it from there and logs in with it. On the Mac, `./bootstrap.sh` asks for the token after the switch (hidden input, Enter skips), starts the service again and waits until it answers, so the Brain comes in the same run. A token is valid for a year at most: once the login stops working, the next run asks for a new one. On Linux, the first thing `./bootstrap.sh` does is ask for each token that is missing (hidden input, Enter skips one; with no terminal it asks nothing), so the rest of the run is unattended and the SSH agent is logged in by the time the Brain vault is cloned through it. `lib/secrets.sh` then creates `~/.npmrc` if it is missing, with everything except the token, which is a `REPLACE_WITH_...` placeholder, and a token that is already in place is never asked about or touched. On Linux, a token left in the old `~/.config/proton-pass-cli/pat` is moved into the keyring and the file deleted on the next run. At the very end of `./bootstrap.sh` it lists the tokens still missing and says where to get each one. The Linux SSH agent unit skips itself until the keyring holds the token. On every OS the agent starts with `--vault-name SSH`, so it serves only that vault's keys: GitHub takes the first key that authenticates, and a repo-scoped deploy key offered ahead of your account key makes pushes fail.

A second agent serves the Proton Pass `Deploy` vault, which holds the vue-ui-kit repo's deploy key, on its own socket `~/.ssh/proton-deploy-agent.sock` (`pass-cli ssh-agent` loads one vault per process). It is a LaunchAgent on macOS and a systemd user unit on Linux, and `common/.ssh/config.d/vue-ui-kit-deploy.conf` points `Host vue-ui-kit-deploy` at it. `lib/ssh.sh` adds `Include config.d/*.conf` to the top of `~/.ssh/config` (a copy of the old file is kept once as `config.pre-dotfiles`), so that block wins over an older one of the same name in it. A personal access token is granted vaults one by one, so each machine's token needs `pass-cli personal-access-token access grant --personal-access-token-name <name> --vault-name Deploy` (the web login on macOS already has access to every vault). The installer warns when the Deploy agent serves no key.

It also installs the latest release of my `draft` scaffolding CLI from [git.fernandovideira.com](https://git.fernandovideira.com/FernandoJVideira/draft/releases) (`lib/draft.sh`, macOS arm64 and Linux amd64, the only builds published) to `~/.local/bin/draft`. It does so when draft is missing or older than the release, so rerunning `./bootstrap.sh` is how a Linux machine updates. On the Mac the bootstrap only installs a missing one, and `upd` updates it. The releases publish no checksums, so the download is trusted over TLS and has to report the release's version when run; if a release ever ships a `checksums.txt` or `SHA256SUMS` asset it is verified, and a mismatch installs nothing.

### Claude Code skills

Skills in `common/.claude/skills/<name>/SKILL.md` are linked into `~/.claude/skills`, by `common/install.sh` on Linux and by Home Manager on a Mac with the AI integration on; OS-specific ones, like Nobara's, live under `linux/<distro>/.claude/skills`. Claude Code lists a new skill from the next session on. How to call each one, with example prompts, is in [docs/skills.md](docs/skills.md).

`coordinator` is the one for multi-file work, opt-in, and a mode like caveman: `/coordinator` turns it on for the session and `stop coordinator` turns it off. Sessions start plain (`hdev` too, unless `HDEV_COORDINATOR=1`). It's an Opus coordinator that never writes production code. It first discovers whether the project is a monorepo, client-only or separate API/client repos (and where the Go code and the Vue or Nuxt app are), then runs a 5-step workflow (discover, plan, implement, verify, review) with Sonnet workers (`subagent_type: "worker"`, falling back to `general-purpose` if that agent type isn't defined) and Haiku leaf helpers for mechanical work. Every agent works in caveman mode, the coordinator included: sub-agents get a `COMMS:` line in each prompt, so replies are terse and carry only facts. The coordinator's instructions to them, its questions to you and its explanations stay in plain sentences, and code is never compressed. Workers are told to comment code only where extremely necessary.

The coordinator is also your architecture partner and teacher: before anything is built it discusses ideas, weighs options, evaluates your suggestions honestly and explains why. Once work starts it supervises the agents it spawned. Workers message it only when blocked or stuck, or with evidence-backed suggestions (its word is final for them, yours for it). A small watcher script (`references/watch-slices.py`) flags out-of-scope edits and idle workers, and the coordinator can guide, redirect, stop (`TaskStop`) or replace a worker, within hard caps so nothing loops. Its detail lives in `references/`, which is read only when needed. Frontend slices get a `DESIGN:` block with the resolved style brief, so every worker builds to `vanta`.

`vanta` builds Vue and Nuxt screens with my UI kit (`@fernandojvideira/vanta`, shadcn-vue style) and keeps them minimal enough not to look generated. The look is set per prompt with knobs (`style: accent=teal radius=sm density=compact ...`) that map onto the kit's CSS tokens, and a project keeps its own brief as a comment in its main CSS. It adapts Anthropic's `frontend-design` skill (Apache-2.0) and s1gmamale1's [apple-design-skills](https://github.com/s1gmamale1/apple-design-skills) (MIT), and its gesture and spring guidance follows Apple's talk "Designing Fluid Interfaces"; `NOTICE.md` has the commits and what came from each.

`caveman` is installed alongside it: Julius Brussee's [Caveman](https://github.com/JuliusBrussee/caveman), release v4.0.1, vendored unchanged (with its Apache-2.0 and MIT texts and a `NOTICE.md` that says how to update it) so machines without my Claude account's skill sync have it. The same release's `ultracave` and `megacave` come with it, because `/caveman ultra` and `/caveman wenyan` hand over to them. Upstream's plugin, hooks and installer are not vendored, since they edit `~/.claude/settings.json`. `stop caveman` turns it off.

`ponytail`, `ponytail-review` and `ponytail-audit` come from Dietrich Gebert's [Ponytail](https://github.com/DietrichGebert/ponytail) (MIT), vendored unchanged at a pinned commit (`NOTICE.md` in `ponytail/` lists it and how to update). `ponytail` makes the agent write the smallest change that fully solves the task: reuse what the repo has, then the standard library, then installed dependencies, and never cut validation, security or tests. `ponytail-review` reviews a change, reading the code around the diff too, and `ponytail-audit` ranks a whole repo's problems. The coordinator uses all three: it plans with `ponytail`, every worker invokes it before coding, medium and large tasks end with a read-only `ponytail-review` worker, and an audit runs when you ask for one. Upstream's plugin and Node hooks are not vendored: they inject the rules into every session and every subagent and write a cost row per turn, which costs tokens where no code is written.

`grill-me` and `grilling` come from Matt Pocock's [skills](https://github.com/mattpocock/skills) (MIT), vendored unchanged at a pinned commit (`NOTICE.md` in `grilling/` lists it and how to update). `/grill-me` interviews you about a plan in rounds of numbered questions, each with a recommended answer, until nothing is left assumed; it calls `grilling`, which holds the rules.

`humanizer` rewrites AI-sounding prose (Siqi Chen's [Humanizer](https://github.com/blader/humanizer), MIT) from my [fork](https://github.com/FernandoJVideira/humanizer), vendored at a pinned commit (`NOTICE.md` lists it and how to update). The fork adds one pattern, "The same point twice": it counts facts, not words, so a point that comes back reworded (a restated sentence, a preview plus an "In summary", a heading echoed by its first sentence, twin words) is kept once, in its best place. This machine's Claude account also syncs an older upstream `humanizer` under the `anthropic-skills:` prefix; the two don't replace each other.

### Zed

`common/.config/zed/` holds Zed's `settings.json`, `keymap.json` and the extension list (`auto_install_extensions`). A new extension added through Zed's UI has to be added to that list to reach the other machines. Zed installs the listed extensions on first launch, and `zed-extensions-check` compares what is installed on the current machine with the list (missing ones, and ones installed here but not listed), so run it after the first launch on a new machine. [docs/zed.md](docs/zed.md) explains the settings and keys.

On the Mac, `~/.config/zed/settings.json` is a real file, not a link. Zed saves SSH hosts and usernames in it, and Nix copies tracked files to `/nix/store`, which every user can read. A switch creates the file from this repository's version when it is missing and never overwrites it. `zed-settings-save` copies your changes back to the repository without the SSH connections.

The theme is always called "Desktop Theme". `zed-theme-sync` renders `desktop-theme.json.tpl` from the current Skein theme's `colors.toml` at install time and from the `theme-set` hook (`skeinctl theme set` on Linux, the `theme` command on macOS), and Zed re-applies it live. The theme has a translucent, blurred background (75% opaque by default, changed with `ZED_THEME_ALPHA`). The template is a conversion of Zed's own Gruvbox theme (MIT) with the palette swapped in, so it covers the whole UI. Zed's buffer and terminal use Dank Mono, with JetBrainsMono Nerd Font Mono as the fallback. Zed's prompt library (`~/.config/zed/prompts`) is a binary database Zed manages itself, so it isn't tracked.

### Spotify

On the Mac Spicetify comes from Nix (`nix/home.nix`). On Linux `lib/spicetify.sh` installs it: the release tarball goes into `~/.spicetify`, checked against the SHA256 GitHub publishes. Arch's AUR has Spicetify and Fedora and Terra don't, so one installer covers all three.

It themes Spotify from the current OS theme with a colors-only theme, `skein`, which keeps Spotify's own layout and swaps in the palette. Skein's template engine renders `common/.config/skein/themed/spicetify-color.ini.tpl` on every theme change, and the `spicetify-sync` hook runs `spicetify-theme-sync`, which copies the result into the theme and applies it (`backup apply` the first time, a quick `refresh` afterwards). A running Spotify is restarted afterwards so it shows the new colors (playback stops; `THEME_SKIP=spotify` leaves it running), and a closed one stays closed.

It needs Spotify started at least once, and a Spotify update undoes Spicetify's patch: run `spicetify-theme-sync --force` afterwards. On Arch the installer makes `/opt/spotify` writable for it; spotify-launcher (Nobara) installs into the home directory, so nothing is needed there.

### Herdr: Neovim with Claude Code below it

Keys, concepts, and how to restart from scratch: [docs/herdr.md](docs/herdr.md).

[Herdr](https://herdr.dev) is installed through mise on Linux and Nix on the Mac, next to a standalone `claude`. `hdev [dir]` (`common/.local/bin`) opens a project in it: a workspace named after the directory, Neovim in the top pane, and Claude Code started in a pane docked below it (`herdr agent start`, so Herdr tracks it as an agent), with a plain shell split off to its right. Run it again for the same project and it goes back to the agent that is already there instead of making a new one. If the project's workspace already exists (a plain shell you were using, say), the layout is added to it as a `dev` tab and what is there is left alone. Outside Herdr it attaches to the persistent session; inside it just focuses the workspace. `HDEV_AGENT` (any agent kind Herdr knows, or `none`), `HDEV_EDITOR`, `HDEV_RATIO` (how much height the editor keeps, 0.6 by default), `HDEV_TERM` (`right`, `down` or `none` for the shell) and `HDEV_TERM_RATIO` change the layout. Only Herdr's own CLI is used, plus `jq`.

`Ctrl+h/j/k/l` move across Neovim splits and Herdr panes as one set of windows, so you can go from the editor straight down into the Claude pane: Herdr's `herdr-nvim-nav` plugin (installed by `lib/herdr.sh`) and its Neovim half (`lua/plugins/herdr.lua`, set up from `mappings.lua` after NvChad's own `<C-hjkl>` maps). It is third-party code that Herdr runs on every one of those keys, so it is pinned to the commit that was read in full before being adopted (about 200 lines of C that only read a marker file and talk to Herdr's local socket, plus one Lua module); to move to a newer version, read the diff and change the SHA in `lib/herdr.sh` and `lua/plugins/herdr.lua`. Herdr asks for confirmation before installing it when the installer runs in a terminal.

Neovim opens with the file tree showing and the cursor in the editor (not for headless runs, diffs or git's commit editor), and `:q`, `:wq` and `ZZ` in the last window close the tree too, so they quit Neovim; both are in `lua/autocmds.lua`. Telescope's file search (`<leader>ff`, `<leader>fa`) and live grep (`<leader>fw`) skip generated and vendored folders at any depth (`node_modules`, `vendor`, `dist`, `build`, `.next`, `.nuxt`, `.git` and a few more; the list is in `lua/plugins/init.lua`). `<leader>fA` and `<leader>fW` search without it, for when you do want to read inside `node_modules`.

Claude's changes can be reviewed from Neovim, in the same two ways VS Code and Cursor do it. `/ide` in the Claude pane connects it to Neovim through [claudecode.nvim](https://github.com/coder/claudecode.nvim) (MIT, pinned to a reviewed commit in `lua/plugins/claude.lua`; its server listens on `127.0.0.1` only and needs a token), so a proposed edit opens as a diff you accept with `<leader>aa`, reject with `<leader>ad`, or partly deny with `do`. For edits Claude already made in auto mode, open files reload within a second and gitsigns turns each hunk into something to review: `<leader>ha` accepts it (stages it), `<leader>hd` denies it, `<leader>hF` accepts everything. `<leader>as` sends a selection to Claude to ask for a change. All keys are in [docs/claude-review.md](docs/claude-review.md).

Herdr follows every Skein theme, user themes like `gruvbox-classic` included. Its base theme is the `terminal` one, which takes its colors from the host terminal's palette, and `herdr-theme-sync` (`common/.local/bin`) adds the colors that need care: the active row, the buttons, the active tab and the dim labels. The terminal's 16 ANSI colors only guarantee contrast between background and foreground, so these are built from the theme's own palette and each text/background pair is moved until it reaches 4.5:1 (checked against all 25 themes). The `herdr-sync` theme hook (`common/.config/skein/hooks/theme-set.d`, run by `skeinctl` and the macOS `theme` command alike) runs it on every switch, reloads the server and nudges the attached client to redraw.

Because Herdr has no include or theme files, its tracked config is `common/.config/herdr/config.base.toml`; `herdr-theme-sync` writes the real `~/.config/herdr/config.toml` from it (the installer does too, replacing the old symlink). Edit the base file, not the generated one, which Herdr's own settings screen also writes to and the next theme change overwrites. Its keys need the plugin installed, or `Ctrl+h` does nothing in a pane, so the installer installs the plugin before it reloads the config.

### Learning Neovim

`:Tutor nvchad` (`<leader>lt`) is an interactive lesson about this config, in Neovim's own tutorial format: 14 exercises where you edit a line until it matches the target (a check mark appears), covering modes, operators and motions, counts and text objects, search/replace, and a tour of the NvChad keys, including this config's `;` for the command line and `jk` for Escape. `:Tutor` (`<leader>lT`) is the classic vimtutor. `<leader>lg` opens vim-be-good, a practice game for motions, and `<leader>lp` toggles precognition, which shows the motions available from the cursor (off until toggled). `<leader>l` is the "learn" group in which-key, `<leader>ch` is NvChad's cheat sheet and `<leader>wK` lists every mapping. NvChad's starter config disables Neovim's bundled `tutor` plugin, which provides `:Tutor`; it is enabled again in `lua/configs/lazy.lua`.

### tmux

The status line in `tmux.conf` uses plain ANSI color names, so it follows whatever palette the terminal has: the current theme's, live, with no hook or reload (kitty is re-rendered on every theme change on both Linux and macOS).

## A note on safety

Some of what these scripts touch is not easily undone: NVIDIA driver setup, `mkinitcpio` regeneration, macOS system defaults. I've run each install path against my own hardware before trusting it, but "works on my machine" is doing a lot of lifting here. Read a script before you run it, especially on Linux.
