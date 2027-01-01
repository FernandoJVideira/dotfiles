# SkeinOS profiles

These are the approved defaults for the NixOS port. The table describes the
target for phase 8. The [VM guide](nixos-vm.md) describes the current build.

| Installer choice | Base desktop | Development | Gaming |
|---|---|---|---|
| Minimal | Yes | — | — |
| Work/Development | Yes | Yes | — |
| Hybrid | Yes | Yes | Yes |
| Gaming | Yes | — | Yes |

Hybrid combines the same two modules. Each package, service and user setting
has one owner, even when both modules need it.

## Base desktop

Every profile starts with Minimal.

- NixOS, greetd, Hyprland, Quickshell, Skein, the lock screen, themes and fonts.
- Audio, networking, Bluetooth, screenshots, screen recording, reading text from the screen, clipboard and system
  utilities.
- ffmpeg and ImageMagick, which convert pictures and videos.
- Brave Origin as the default browser, Nautilus for files and mpv for media.
- Kitty, Zsh, Starship, Tmux, Git and Neovim. Keep the shared shell and editor
  settings and CLI tools from [Home Manager](../nix/home-common.nix), including
  fzf, bat, eza, fastfetch, fd, ripgrep, zoxide, btop, GnuPG, cmatrix and
  Tree-sitter. Keep jq for Skein's scripts.

## Development

Work/Development and Hybrid add the following.

- Zed, Go, Node.js LTS, pnpm, TypeScript, Java 17 and 27, .NET 10, Python
  and Miniconda.
- GitHub CLI, Just, ShellCheck, cloudflared, golang-migrate, Air, Mockgen,
  sqlc, gopls and TypeScript Language Server.
- Docker and Compose for local containers.
- Obsidian, OnlyOffice, Element, LocalSend and Proton Pass CLI.

Installing Proton Pass CLI does not configure vaults or start personal SSH
agents. Keep development services out of Minimal and Gaming.

## Gaming

Gaming and Hybrid add Steam, Proton, 32-bit graphics support, controller
integration, Heroic, Lutris, Gamescope, MangoHud, GameMode and Discord.
Use GameMode alone. Phase 9 covers driver selection, real games, controllers
and measured tuning. Keep hardware detection independent of the profile.

## Separate choices

Spotify, Spicetify, ani-cli, Helium, OBS Studio, OpenDeck,
Cloudflare WARP, Hydra Launcher and GOverlay are optional on every profile.
No profile starts their background services by default.

AI starts off. Each profile can enable the same foundation. Agent clients
and local models require separate selection. Switching profiles preserves
the AI choice, user files and preferences. Store the profile in the host
configuration so users can change it or add capabilities without reinstalling.

## How the Linux installers map to these choices

| Source | Existing behavior | SkeinOS decision |
|---|---|---|
| [Profile selector](../lib/profile.sh) and [Mac options](../nix/options.nix) | Linux selects Skein or apps on an existing desktop. The Mac already names four combinations. | Use the four combinations with Skein on every installation. The existing-desktop option remains specific to the Linux scripts. |
| [Arch](../linux/arch/install.sh) and [Fedora](../linux/fedora/install.sh) | Both select Brave Origin for Skein. Both install Zed, office and media apps independently of gaming. Arch prompts for Discord and OBS. Fedora installs Discord and offers Helium through its repositories. | Keep one default browser. Put Zed and productivity apps in Development, Discord in Gaming and the extra media and recording apps behind separate choices. |
| [Common installer](../common/install.sh) and [mise tools](../common/.config/mise/conf.d/dotfiles.toml) | Shell configuration, development runtimes, Miniconda, AI clients and personal integrations share one setup path. | Keep shell tools in the base. Separate development from AI and personal setup. Docker and Compose are approved additions to the audited list. |
| [Arch gaming](../linux/arch/install.sh) and [Fedora gaming](../lib/fedora-gaming.sh) | Both add Steam, Heroic and MangoHud. Arch adds Lutris and Hydra. Fedora adds Gamescope, GOverlay, falcond and sysctl changes, and excludes GameMode. | Keep Lutris and Gamescope. Make Hydra and GOverlay optional. Select GameMode and leave Fedora's tuning out of the defaults. |

## Checks for phase 8

Build and boot all four profiles with AI off and on. Check the installed
commands, desktop defaults and running services against the table. Check
that Hybrid starts shared services once and Gaming works without the
development tools. With AI off, check that its packages, panels and services
are absent. With AI on, start without a client, account or local model.
Switch profiles in both directions and verify that user files, wallpaper,
settings and the independent AI choice survive.

See [Roadmap phase 6](../skein-agent-architecture-pack/NIX_LEARNING_AND_MIGRATION_ROADMAP.md),
[Product §10](../skein-agent-architecture-pack/SKEIN_CROSS_PLATFORM_PRODUCT_SPEC.md)
and [Vision §4](../skein-agent-architecture-pack/09-SKEINOS-PRODUCT-VISION.md).
