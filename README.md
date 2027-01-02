# dotfiles

My personal machine setup: shell, editor, window manager, and the scripts that lay all of it down on a fresh install. It covers the machines I use: a MacBook running Hyprspace as a tiling window manager, and Linux machines on Fedora or Arch running Hyprland + Quickshell via my [Skein](https://github.com/FernandoJVideira/skein) fork. CachyOS takes the Arch path, but that has not been tested. Everything else assumes you're one of those.

Skein is the name of my fork of [Omadora](https://github.com/elpritchos/omadora) by elpritchos, which is itself based on [Omarchy](https://omarchy.org) by David Heinemeier Hansson. It provides the desktop and the theme engine on Fedora and Arch, and the themes and templates the macOS `theme` command renders, so one theme covers every machine. It was renamed from Omadora when it grew past one OS; an existing machine is moved over by the installers.

Two guides explain how to use it:

- **[docs/mac.md](docs/mac.md):** setting up a Mac, changing and updating it, and going back when something fails.
- **[docs/guide.md](docs/guide.md):** using what this installs, day to day.

If you found this by browsing GitHub: feel free to steal whatever's useful, but don't run it as-is. The package lists, keybindings, and window manager choices are tuned to how I work, not a general-purpose starting point.

## Layout

```
bootstrap.sh         entry point, dispatches by OS (and by distro, on Linux)
common/               dotfiles shared by all machines (zsh, nvim, tmux, git)
macos/                the Mac's own dotfiles (Hyprspace, sketchybar, Hammerspoon, the `theme` command)
flake.nix, nix/       what Nix installs and links on the Mac (nix-darwin, Home Manager), and my additions to SkeinOS
linux/
  arch/                Arch + Skein install flow
  fedora/              Fedora + Skein install flow
  common/              what both Linux distros share (Git, the SSH agent, the font)
  personal/            my additions to Skein's defaults, for Arch, Fedora and SkeinOS
  apps/                what only the apps profile links, which has no Skein
brain/                the `brain` command, in Go: searches the notes vault, saves approved notes, resumes work and checks the notes (docs/brain-command.md)
lib/                  shared bash helpers (symlinking, logging, the Mac's checks)
tests/                tests for the Mac and the Linux setup
docs/                 the guides
TODO.md               how far the move to Nix and SkeinOS is
```

SkeinOS itself, the NixOS system, is in [its own repository](https://github.com/FernandoJVideira/skeinos).

Every `.config` folder under `common/`, `macos/` or a folder of `linux/` mirrors `$HOME` exactly. A file at `common/.config/zsh/.zshrc` becomes a symlink at `~/.config/zsh/.zshrc`, pointing back into this repo. Edit the file here, and the change is live immediately, no reinstall step. On Linux with Skein, the shell, tmux, Neovim, Fastfetch and Kitty files are Skein's own, and this repository only adds to them (see [What is mine on Linux](#what-is-mine-on-linux)). On the Mac, Home Manager makes these links (`nix/dotfiles.nix`); on Linux the installers do. Zed's `settings.json` is the exception on the Mac, see [Zed](#zed).

## Running it

```bash
./bootstrap.sh
```

On the Mac it checks, previews, and asks before it changes anything (see macOS below). On Linux it checks `/etc/os-release`: Fedora (or anything `ID_LIKE=fedora`) goes to `linux/fedora/install.sh`, Nobara is refused, SkeinOS is sent to its own commands (see [SkeinOS on a machine](https://github.com/FernandoJVideira/skeinos/blob/master/docs/skeinos-hardware.md)) with nothing changed, and everything else goes to `linux/arch/install.sh`. Both end by calling `common/install.sh` (see Common below). It also asks which install profile to use (see Linux install profiles below). Every script is idempotent, so rerunning one just reapplies the current state.

## macOS

The Mac is set up from a Nix Flake. [nix-darwin](https://github.com/nix-darwin/nix-darwin) manages the system, [Home Manager](https://github.com/nix-community/home-manager) manages the packages and dotfiles in the home folder, and Homebrew installs the apps that work better from there.

```bash
./bootstrap.sh              # check, preview, ask, then switch (`switch` in a new shell runs the same)
./bootstrap.sh --dry-run    # the same preview, but it changes nothing
```

**[docs/mac.md](docs/mac.md) is the guide:** what a Mac needs, setting up a new one, what changes, updating, and going back when something fails. It needs Apple silicon and macOS 27. [TODO.md](TODO.md) tracks what is left.

| File | What it declares |
|---|---|
| `nix/hosts/mac.json` | The Mac's profile, AI integration and agent apps, which `skein-ai` writes. A new Mac uses them too, without asking |
| `nix/hosts/mac.nix` | The Mac's other choices, such as whether Nix replaces an existing Homebrew |
| `nix/options.nix` | The possible choices and their defaults |
| `nix/mac.nix` | The system: Nix itself, the user, the shell, the Gitea server's key |
| `nix/macos-settings.nix` | macOS's own settings, and the Dock's apps |
| `nix/home.nix` | Command-line tools, languages, some apps, the Git config |
| `nix/dotfiles.nix` | The links from the home folder into this checkout |
| `nix/homebrew.nix` | Homebrew itself, through [nix-homebrew](https://github.com/zhaofengli/nix-homebrew), and the apps and command-line tools it installs |
| `nix/desktop.nix` | sketchybar and the window borders, both as background services, and the fonts (JetBrains Mono for icons, Hack for Zed's terminal, Geist) |
| `nix/proton-pass.nix` | The Proton Pass SSH agents |
| `nix/nixos.nix` | My additions to SkeinOS. A SkeinOS flake with this repository as an input imports the file; see [Your own files and shortcuts](https://github.com/FernandoJVideira/skeinos/blob/master/docs/skeinos-hardware.md#your-own-files-and-shortcuts) |

[SkeinOS](https://github.com/FernandoJVideira/skeinos) runs in the test VM and on a physical laptop with Intel graphics and an NVIDIA card. AMD is untested on hardware, and there is no installer or ISO yet. Skein's AI and profile switches also work on a machine whose configuration has a [`skein.json`](https://github.com/FernandoJVideira/skeinos/blob/master/docs/skeinos-hardware.md#a-physical-host).

There are four profiles: `minimal`, `work-development`, `hybrid` (work and games) and `gaming`. The AI integration (`skein.ai.enable`) is a separate choice and is off by default. It links the shared `AGENTS.md`, for Codex too, Claude Code's instructions and hooks, and the skills, and adds this repository's hooks and settings to `~/.claude/settings.json`. It also installs two commands: `brain`, for the notes, and [`skein-core`](https://github.com/FernandoJVideira/skein/tree/master/core), built from the Skein repository, which starts Claude Code with the notes that match a task. Plain `claude` works as before.

On the Mac, the Skein icon's menu has the same order and names as the one on Linux: the computer, Skein, and the session. **Keyboard shortcuts** opens a card (`hammerspoon://shortcuts`) with Hyprspace's keys and what they do. It reads them from `macos/.config/hyprspace/config.toml`, where the comment at the end of a key's line is its description; a key without one is not listed.

The menu's **Agents…** entry opens a card (`hammerspoon://agents`) that shows whether AI is on and, when it is, the agents that `skein-core` finds. Each agent has buttons: **Default** chooses it (or none), and **Start**, **Update** and **Remove** run `skein-core` in Kitty; one that is not installed has **Install**. The button at the top runs `skein-ai on` or `skein-ai off` in Kitty. The command writes `nix/hosts/mac.json` and runs `./bootstrap.sh`, which shows the changes and asks before it switches; when the new choice does not reach the system, the file gets its old choice again. `skein-ai status` prints the running and the chosen state as JSON.

On the Mac and SkeinOS, coding agents come from nixpkgs-unstable. `skein-core install|update|remove <agent>` and `skein-core default` manage them, and `skein-core login <agent>` starts an agent's own sign-in; underneath, `skein-ai install|remove <agent>` and `skein-ai update` change the configuration, show the changes and ask before they switch. `skein-core clean` reports what agents left of every project and changes nothing; `skein-core clean <project>` asks what to clean up for one, and backs it up first (see [its README](https://github.com/FernandoJVideira/skein/tree/master/core#cleaning-up-projects)). With AI off there is no `skein-core`, so use `skein-ai` directly (on SkeinOS, `skein-exec skein-ai`). On SkeinOS the update button in the bar moves every input of the machine's flake, shows the changes and asks before it switches. See [docs/mac.md](docs/mac.md#agents) and [SkeinOS on a machine](https://github.com/FernandoJVideira/skeinos/blob/master/docs/skeinos-hardware.md#a-physical-host).

### Switching themes

`theme` (in `macos/.local/bin`, on the PATH through `~/.local/bin`) is the macOS stand-in for `skeinctl theme set`. With no arguments it opens a main menu (Theme, Wallpaper, Next wallpaper, Update themes), and each entry opens its own fzf menu. The theme list has a preview pane with the palette in true color. The wallpaper menu previews each image of the current theme, and your own images in `~/.config/skein/backgrounds/<theme>/` join a theme's wallpapers. The same choice is a popup on a key: `Alt+Shift+T` (a Hyprspace binding) runs `open -g hammerspoon://theme`, and Hammerspoon (`macos/.hammerspoon`) shows a popup in the style of Spotlight: a search field with the results in a panel below it, each theme with a small desktop drawn in its colors, `⌘1` to `⌘9` to pick one, and fuzzy search (`gbx` finds gruvbox). It is drawn in a borderless web view (`theme_picker.html`) with the look of macOS: rounded glass in the current theme's colors and Apple's own font. The Agents card and the bar's menus and panels have the same glass, and the rows you can click there are highlighted under the pointer. The bar itself stays solid, and the Linux desktop keeps its solid look. The glass behind the cards comes from a small add-on (`macos/hammerspoon-glass`), which a switch builds; without it the cards have a nearly solid tint. A switch also restarts Hammerspoon when its files changed. Picking a theme runs `theme set`. It needs no keyboard permission, because the key is Hyprspace's. The menus also have direct commands: `theme pick`, `theme bg`, `theme bg next` and `theme update`, plus `theme set <name>`, `theme preview <name>` and `theme list`.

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

The `apps` profile skips Skein, the Hyprland and Quickshell packages, the `hypr`, `skein` and fontconfig links, monitor detection, the greeter, the Skein preferences, the GRUB or Limine theme and the default-browser setting. Brave still installs. The static theme lives in `linux/apps-theme/one-dark`, is linked to `~/.config/dotfiles/theme`, and the starship, Zed and Herdr sync scripts fall back to it. Neovim uses NvChad's `onedark`, and Spotify keeps its default look.

It links the shell, tmux, Neovim, Fastfetch and Kitty files of `common/` and `linux/apps/`, because there is no Skein to bring its own.

To switch a machine, set `DOTFILES_PROFILE` (or edit the saved file) and rerun `./bootstrap.sh`. Switching from `apps` to `skein` removes the static theme link. Switching from `skein` to `apps` does not uninstall Skein, and a file there that differs from the one here is kept next to it as `<name>.bak`. The Linux sections below describe the `skein` profile.

## Linux (Arch + Skein)

`linux/arch/install.sh` assumes a minimal Arch install (archinstall, no desktop environment or display manager, NetworkManager) with a user account already created. The desktop itself comes from my [Skein](https://github.com/FernandoJVideira/skein) fork: Hyprland, the Quickshell shell, the login screen and their packages. Concretely, it:

1. Installs `gum` (for the prompts below), `zsh` (set as the default shell), `git` and `base-devel`.
2. Asks a few questions interactively via `gum`: whether to set up gaming tools, install Discord, and install OBS.
3. Clones Skein into `~/.local/share/skein` over HTTPS and runs its installer, with its AI integration on (Settings > Agents changes it). On a machine that already has the checkout it only fast-forwards it (use `skeinctl update` to apply updates).
4. Adds [my files](#what-is-mine-on-linux) to Skein's, then installs the remaining packages: Zed, Element, kitty, the zsh config's tools, and from the AUR Brave Origin, Proton Pass CLI, OpenDeck and Spotify.
5. Enables the Proton Pass SSH agents (the main one and the Deploy-vault one). Its personal access token lives in the login keyring (GNOME Keyring, read with `secret-tool`); a token left in the old `~/.config/proton-pass-cli/pat` is moved into the keyring and the file deleted on the next run. The unit is skipped, not failed, until the keyring holds the token.
6. Runs the shared dotfiles installer, re-applies the current theme with `skeinctl theme set`, and renders the Zed theme.

The previous Arch flow (CachyOS + Omarchy through omarshell) is preserved at the `arch-omarshell-final` tag. This flow has been tested in a VM only; Plymouth, NVIDIA driver packages and real-hardware features (Bluetooth, fingerprint, FIDO2) are not set up or verified yet. On Arch, monitors are set directly in `~/.config/hypr/monitors.lua`.

## Linux (Fedora + Skein)

`linux/fedora/install.sh` assumes a minimal Fedora 44 install (core only, no desktop environment) with a user account already created. The desktop itself comes from my [Skein](https://github.com/FernandoJVideira/skein) fork: Hyprland, the Quickshell shell, the login screen and their packages. Concretely, it:

1. Installs `zsh` and sets it as the default shell, same as the Arch flow, plus `git`, and enables RPM Fusion and the other repositories.
2. Clones Skein into `~/.local/share/skein` over HTTPS and runs its installer, with its AI integration on (Settings > Agents changes it). On a machine that already has the checkout it only fast-forwards it (use `skeinctl update` to apply updates).
3. Adds [my files](#what-is-mine-on-linux) to Skein's, and the Fedora-only ones: the crash watcher, rounded window corners and what starts with the session. `linux/fedora/system/` is left out: its files are for `/etc` and `/usr`.
4. Installs the remaining packages: Zed, Discord, Spotify, the zsh config's tools, Proton Pass CLI, Brave Origin, and mise itself, with `libatomic`, which Node needs, and `gcc`, which builds Herdr's navigation plugin. It asks about the gaming tools and the NVIDIA driver.
5. Enables the Proton Pass agents (main and Deploy) and the crash watcher.
6. Sets up the Easy Anti-Cheat boot entry and its Secure Boot keys, which asks for a password to confirm at the next boot.

### Login screen

Both Linux installers make sure the login screen is Skein's Quickshell greeter: greetd with a Quickshell greeter that matches the lock screen (`libexec/skein-greeter` and `default/greeter` in the fork). On a first install the Skein installer does it; on a machine that already had Skein, the installer here runs `skein-greeter install` when it finds no greeter. An older Arch install keeps SDDM, disabled (`skein-greeter rollback` switches back). It follows the active theme, puts the form on the monitor `monitors.lua` pins at 0x0, and unlocks the keyring at login. The new login manager starts at the next boot; if it doesn't show up, press Ctrl+Alt+F3 and log in there.

The greeter has not been tested on a fresh Fedora or Arch machine yet, and neither has the PAM keyring change.

### What is mine on Linux

Skein brings the shell, the prompt, tmux, Neovim, Fastfetch, Kitty and Hyprland settings that used to be here, so on Linux this repository only holds what differs or is personal:

| What | Where |
|---|---|
| `grep` as `rg`, a few aliases, `switch`, the SSH agent, conda, Go and Spicetify | `linux/personal/.zshrc.d/personal.zsh`, `linux/personal/.zshenv` |
| See-through Kitty, and the tmux plugins | `personal.conf` in `linux/personal/.config/kitty` and `.config/tmux`, which Skein's files load |
| The Claude and Herdr plugins of Neovim | `claude.lua` in `common/`, `herdr.lua` in `linux/personal/` |
| Fastfetch's picture, Vim keys, Caps Lock as Super, Dank Mono | set once through Skein's own settings (`lib/skein-seed.sh`), so a later choice in Settings stays |
| The monitor layout | Skein's `~/.config/hypr/monitors.lua`, filled in by `lib/monitors.sh` |

A machine that still has the old links gets Skein's file in the place of each one. Only links into this repository are removed. A file of your own stays as it is, and the installer says so. `lib/skein-files.sh` does this, and SkeinOS gets the same files through `nix/nixos.nix`.

With Caps Lock as Super, the key is Caps Lock again while a game has focus, and `Super+Ctrl+F12` forces that for a game it misses. `Super+h/j/k/l` moves between the panes of a terminal and between windows everywhere else. Both are part of Skein.

## ani-cli and OnlyOffice

ani-cli and mpv, which it plays with, are installed on every OS: upstream's own Homebrew tap and the `mpv` formula on macOS (ani-cli would prefer IINA if it were installed, and falls back to mpv), the AUR and the repos on Arch, and upstream's COPR with mpv from RPM Fusion on Fedora. OnlyOffice comes as the `onlyoffice` cask, `onlyoffice-bin` from the AUR, and the Flathub app on Fedora.

## Cloudflare WARP

WARP is installed on every OS from Cloudflare's own builds: the `cloudflare-warp` cask on macOS, `cloudflare-warp-bin` from the AUR on Arch, and Cloudflare's RPM repo on Fedora (written to `/etc/yum.repos.d/cloudflare-warp.repo` with `gpgcheck` on; it serves Fedora 43 and 44, and `skip_if_unavailable` keeps a newer release from breaking other dnf runs). On Linux the installers also enable `warp-svc`. Registering asks you to accept Cloudflare's terms, so it is left to you: `warp-cli registration new`, then `warp-cli connect`; on macOS, open the WARP app from the menu bar. The macOS installer may ask for your password and for approval of a system extension.

## Common

The Linux installers end at `common/install.sh`, which refuses to run on a Mac: there a switch makes the links, and `lib/mac-setup.sh` does the rest with the same functions, but only the parts that are missing. Every Mac gets the Tmux plugins and a first theme (`monochrome-dark`), and the App Store page of Reeder, uBlock Origin Lite and Proton Pass for Safari, which you get there yourself; one with the development tools also gets `~/.npmrc`, Miniconda, `draft` and Affinity Photo 2 (straight from Affinity, checked against its hash, because Homebrew has disabled its cask; it needs a version 2 licence); one with Herdr its config and plugin; one with the AI integration the Brain, once Proton Pass is logged in, and Claude Code's two language plugins if it has Claude Code and the development tools. The Linux script symlinks the shared configs and, on first run, clones tmux's plugin manager into `~/.config/tmux/plugins/tpm` before installing the tmux plugins. It also installs Miniconda to `~/miniconda3` with Anaconda's own installer (`lib/miniconda.sh`, SHA256-checked, never runs `conda init`). The same prefix on every OS lets its shell setup live once in `common/.config/zsh/.zshenv`: `conda` is on `PATH` everywhere, and the activation hook loads on first use, with `base` not auto-activated. A fresh install still needs Anaconda's Terms of Service accepted before conda can use its default channels; the installer prints the commands rather than accepting for you. Zed's `ssh_connections` (hosts and usernames) never reaches git: `.gitattributes` runs `settings.json` through a clean filter, `lib/git-filters/zed-strip-ssh`, registered per clone by `lib/git-filters.sh` (on the Mac they are not in the checkout at all, see [Zed](#zed)); machine-local zsh aliases go in the untracked `~/.config/zsh/local.zsh`.

On the Mac the dev tools come from Nix (`nix/home.nix`). On Linux they are installed with mise, from one tracked list, `common/.config/mise/conf.d/dotfiles.toml`: Go, Node, pnpm, Java (Temurin 27 and 17), .NET 10, Neovim, `gh`, `just`, `cloudflared`, golang-migrate, Herdr and Claude Code. `lib/mise.sh` runs `mise install` for it after the symlinks go down, so a new tool is one line in that file, and `mise upgrade` moves a machine forward. It lives in `conf.d` so it merges with a machine's own `~/.config/mise/config.toml` instead of replacing it. Package managers keep the GUI apps, the shell utilities the prompt runs on every command, hugo (mise's build lacks the extended SCSS support) and tmux (mise's build lags Homebrew's and Arch's, so only Fedora takes it from mise, through its own `conf.d` file).

Two secrets can't ship with this repo: `~/.npmrc` (the Gitea token for the `@fernandojvideira` npm registry, on every OS) and the Proton Pass token the SSH agent logs in with (it lives in the system keyring: GNOME Keyring on Linux, which unlocks at login through PAM and is read with `secret-tool`, and the login Keychain on macOS, written through `security`'s stdin so it never shows in a process list). On both, the agent's service reads it from there and logs in with it. On the Mac, `./bootstrap.sh` asks for the token after the switch (hidden input, Enter skips), starts the service again and waits until it answers, so the Brain comes in the same run. A token is valid for a year at most: once the login stops working, the next run asks for a new one. On Linux, the first thing `./bootstrap.sh` does is ask for each token that is missing (hidden input, Enter skips one; with no terminal it asks nothing), so the rest of the run is unattended and the SSH agent is logged in by the time the Brain vault is cloned through it. `lib/secrets.sh` then creates `~/.npmrc` if it is missing, with everything except the token, which is a `REPLACE_WITH_...` placeholder, makes the file private if other users could read it (on the Mac `./bootstrap.sh` offers that), and a token that is already in place is never asked about or touched. On Linux, a token left in the old `~/.config/proton-pass-cli/pat` is moved into the keyring and the file deleted on the next run. At the very end of `./bootstrap.sh` it lists the tokens still missing and says where to get each one. The Linux SSH agent unit skips itself until the keyring holds the token. On every OS the agent starts with `--vault-name SSH`, so it serves only that vault's keys: GitHub takes the first key that authenticates, and a repo-scoped deploy key offered ahead of your account key makes pushes fail.

A second agent serves the Proton Pass `Deploy` vault, which holds the vue-ui-kit repo's deploy key, on its own socket `~/.ssh/proton-deploy-agent.sock` (`pass-cli ssh-agent` loads one vault per process). It is a LaunchAgent on macOS and a systemd user unit on Linux, and `common/.ssh/config.d/vue-ui-kit-deploy.conf` points `Host vue-ui-kit-deploy` at it. `lib/ssh.sh` adds `Include config.d/*.conf` to the top of `~/.ssh/config` (a copy of the old file is kept once as `config.pre-dotfiles`), so that block wins over an older one of the same name in it. A personal access token is granted vaults one by one, so each machine's token needs `pass-cli personal-access-token access grant --personal-access-token-name <name> --vault-name Deploy` (the web login on macOS already has access to every vault). The installer warns when the Deploy agent serves no key.

It also installs the latest release of my `draft` scaffolding CLI from [git.fernandovideira.com](https://git.fernandovideira.com/FernandoJVideira/draft/releases) (`lib/draft.sh`, macOS arm64 and Linux amd64, the only builds published) to `~/.local/bin/draft`. It does so when draft is missing or older than the release, so rerunning `./bootstrap.sh` is how a Linux machine updates. On the Mac the bootstrap only installs a missing one, and `upd` updates it. The releases publish no checksums, so the download is trusted over TLS and has to report the release's version when run; if a release ever ships a `checksums.txt` or `SHA256SUMS` asset it is verified, and a mismatch installs nothing.

### Claude Code skills

Shared skills live in `common/.agents/skills/<name>/SKILL.md` and are linked into both `~/.claude/skills` and `~/.agents/skills`, where Codex and other agents look, by `common/install.sh` on Linux and by Home Manager on a Mac or SkeinOS with the AI integration on. SkeinOS leaves out `brain` and `sync`, which need the `brain` command and the notes vault. A skill of your own with the same name wins: the installer leaves it and says so, and a switch stops and names the file. OS-specific ones, like Fedora's, live under `linux/<distro>/.claude/skills`. Claude Code lists a new skill from the next session on. How to call each one, with example prompts, is in [docs/skills.md](docs/skills.md).

`coordinator` is the one for multi-file work, opt-in, and a mode like caveman: `/coordinator` turns it on for the session and `stop coordinator` turns it off. Sessions start plain (`hdev` too, unless `HDEV_COORDINATOR=1`). It's a coordinator that never writes production code, and it works with Claude, OpenAI or another provider: the coordinator runs on the provider's most powerful model at medium effort, workers on its latest mid-size model and helpers on its latest small one (`references/providers.md` holds the model families and tool names). Each role can also have a provider of its own, for one task or as a [standing team](docs/skills.md#coordinator-multi-file-work). It first discovers whether the project is a monorepo, client-only, separate API/client repos (and where the Go code and the Vue or Nuxt app are) or something else, such as shell scripts or Nix, then runs a 5-step workflow (discover, plan, implement, verify, review) with workers that implement and leaf helpers for mechanical work. Every agent works in caveman mode, the coordinator included: sub-agents get a `COMMS:` line in each prompt, so replies are terse and carry only facts. The coordinator's instructions to them, its questions to you and its explanations stay in plain sentences, and code is never compressed. Workers are told to comment code only where extremely necessary.

The coordinator is also your architecture partner and teacher: before anything is built it discusses ideas, weighs options, evaluates your suggestions honestly and explains why. Once work starts it supervises the agents it spawned. Workers message it only when blocked or stuck, or with evidence-backed suggestions, and one that cannot send messages stops and reports instead (its word is final for them, yours for it). A small watcher script (`references/watch-slices.py`) flags out-of-scope edits and idle workers, and the coordinator can guide, redirect, stop or replace a worker, within hard caps so nothing loops. Its detail lives in `references/`, which is read only when needed. Frontend slices get a `DESIGN:` block with the resolved style brief, so every worker builds to `vanta`.

`brain` looks up, resumes, saves and checks notes in the Brain through the `brain` command ([docs/brain.md](docs/brain.md)). Claude picks it by itself when past decisions could matter, and saves nothing without your yes.

`vanta` builds Vue and Nuxt screens with my UI kit (`@fernandojvideira/vanta`, shadcn-vue style) and keeps them minimal enough not to look generated. The look is set per prompt with knobs (`style: accent=teal radius=sm density=compact ...`) that map onto the kit's CSS tokens, and a project keeps its own brief as a comment in its main CSS. It adapts Anthropic's `frontend-design` skill (Apache-2.0) and s1gmamale1's [apple-design-skills](https://github.com/s1gmamale1/apple-design-skills) (MIT), and its gesture and spring guidance follows Apple's talk "Designing Fluid Interfaces"; `NOTICE.md` has the commits and what came from each.

`caveman` is installed alongside it: Julius Brussee's [Caveman](https://github.com/JuliusBrussee/caveman), release v4.0.1, vendored with one changed rule (with its Apache-2.0 and MIT texts and a `NOTICE.md` that says how to update it) so machines without my Claude account's skill sync have it. The same release's `ultracave` and `megacave` come with it, because `/caveman ultra` and `/caveman wenyan` hand over to them. Upstream's plugin, hooks and installer are not vendored, since they edit `~/.claude/settings.json`. `stop caveman` turns it off.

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

It needs Spotify started at least once, and a Spotify update undoes Spicetify's patch: run `spicetify-theme-sync --force` afterwards. On Arch the installer makes `/opt/spotify` writable for it; spotify-launcher (Fedora) installs into the home directory, so nothing is needed there.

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

`Ctrl+h/j/k/l` move between tmux panes, and so do `Super+h/j/k/l` on Linux. Neovim, `view` and `fzf` get the keys instead while they run. In a shell, `Ctrl+l` after the tmux prefix clears the screen.

`Alt+Enter` splits the pane downwards and `Alt+Shift+Enter` to the right. Kitty sends tmux the same code for both on its own, so its settings give the second one its own code.

On Linux with Skein, the Neovim and tmux files are Skein's own, which started as a copy of the ones here. The Mac and the `apps` profile use the files here.

## A note on safety

Some of what these scripts touch is not easily undone: NVIDIA driver setup, `mkinitcpio` regeneration, macOS system defaults. I've run each install path against my own hardware before trusting it, but "works on my machine" is doing a lot of lifting here. Read a script before you run it, especially on Linux.
