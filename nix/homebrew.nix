# Homebrew on the Mac: the program itself, pinned in flake.lock, and what it installs.
# For the apps, Nix only writes the list; Homebrew does the installing.
# The names are plain strings, so a typo shows up when brew runs, not when Nix builds.
{ config, lib, ... }:
let
  inherit (config) skein; # this Mac's choices (options.nix)
  user = config.system.primaryUser;
  configHome = "${config.users.users.${user}.home}/.config";
in
{
  nix-homebrew = {
    enable = true;
    inherit user;
    autoMigrate = skein.takeOverHomebrew;
    # nix/mac.nix already puts brew's folder in the PATH.
    enableBashIntegration = false;
    enableFishIntegration = false;
    enableZshIntegration = false;
  };

  # nix-homebrew stops the switch halfway when it finds a Homebrew it did not install. This skips it instead, so
  # that Homebrew stays as it is. mkBefore and mkAfter put these lines around nix-homebrew's own.
  system.activationScripts.setup-homebrew.text = lib.mkIf (!skein.takeOverHomebrew) (
    lib.mkMerge [
      (lib.mkBefore ''
        if [[ -e /opt/homebrew/Library/Homebrew && ! -L /opt/homebrew/Library/Homebrew ]]; then
          echo "keeping the Homebrew that is already here (skein.takeOverHomebrew is off)" >&2
        else
      '')
      (lib.mkAfter ''
        fi
      '')
    ]
  );

  # A download that fails is not worth a Mac without its dotfiles, which come after the apps. So a failure here is a
  # warning, bootstrap.sh lists the missing apps at the end, and the next switch tries them again. Ctrl-C still stops
  # the switch: it reaches this script as a signal, or as Homebrew's exit code 130.
  # 900 is after the setup of Homebrew itself (500), where a failure does stop the switch, and before the apps (1000).
  system.activationScripts.homebrew.text = lib.mkMerge [
    (lib.mkOrder 900 ''
      # Homebrew does not let an app create ~/.config, which a new Mac does not have. Hyprspace writes in it.
      sudo --user=${lib.escapeShellArg user} mkdir -p ${lib.escapeShellArg configHome}
      trap 'exit 130' INT
      homebrewStatus=0
      {
    '')
    (lib.mkAfter ''
      } || homebrewStatus=$?
      trap - INT
      if (( homebrewStatus == 130 )); then
        exit 130
      elif (( homebrewStatus != 0 )); then
        printf >&2 '\e[1;33mwarning: not every Homebrew app was installed (see above). The switch goes on, and the next one tries again.\e[0m\n'
      fi
    '')
  ];

  homebrew = {
    enable = true;

    # Homebrew keeps its list of trusted sources here. The shells set the same (nix/mac.nix), so that a switch and
    # `brew` in a terminal use one list, not two.
    onActivation.extraEnv.XDG_CONFIG_HOME = configHome;

    # Refuse to switch while something is installed that is not listed here. Removes nothing.
    onActivation.cleanup = "check";

    # Extra package sources, besides Homebrew's own.
    taps = [
      "PeachlifeAB/tap"
    ];

    # Command-line tools (formulae), not apps.
    brews = [
      # Official command-line tool for Gitea
      "gitea-cli"
    ];

    # Apps. First the ones for every profile.
    casks = [
      # Hyprspace is a tiling window manager for macOS, forked from AeroSpace. Homebrew only trusts an app from
      # someone else's source by its full name.
      "peachlifeab/tap/hyprspace"
      # Screen capturing tool
      "cleanshot"
      # Drivers for DisplayLink docks, adapters and monitors
      "displaylink"
      # Web browser
      "google-chrome@dev"
      # Web browser built on WebKit (Search)
      "search-browser"
      # Desktop automation application (the theme picker popup)
      "hammerspoon"
      # VPN client focusing on security
      "protonvpn"
      # Music streaming service
      "spotify"
      # Mesh VPN based on WireGuard
      "tailscale-app"
      # Limits how far the battery charges
      "aldente"
      # File archiver
      "keka"
      # Uninstalls apps with their leftover files
      "pearcleaner"
      # Chat
      "whatsapp"
      # OpenAI's chat app
      "chatgpt"
    ]
    # Affinity Photo 2 is not here, because Homebrew has disabled it: lib/mac-setup.sh installs it.
    ++ lib.optionals skein.development [
      # Free app that makes your Internet safer
      "cloudflare-warp"
      # App to write, plan, collaborate, and get organised
      "notion"
      # Replacement for Docker Desktop
      "orbstack"
      # Open source IDE for exploring and testing APIs
      "bruno"
      # Document editor
      "onlyoffice"
      # Native GUI tool for relational databases
      "tableplus"
      # Management tool for Unity
      "unity-hub"
      # Multiplayer code editor
      "zed"
      # Android SDK command-line tools
      "android-commandlinetools"
      # adb and fastboot
      "android-platform-tools"
      # Flash cards
      "anki"
      # E-book manager
      "calibre"
      # Game engine
      "godot"
    ]
    ++ lib.optionals skein.gaming [
      # Runs Windows software
      "crossover"
      # Voice and text chat
      "discord"
      # Game store
      "steam"
    ]
    ++ lib.optionals (lib.elem "t3-code" skein.ai.clients) [
      # Desktop app for coding agents (Claude Code and others)
      "t3-code"
    ];
  };
}
