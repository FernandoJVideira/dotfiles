# What Homebrew installs on the Mac. Nix only writes the list; Homebrew does the installing.
# The names are plain strings, so a typo shows up when brew runs, not when Nix builds.
{
  homebrew = {
    enable = true;

    # Leave packages alone that are installed but not listed here.
    onActivation.cleanup = "none";

    # Extra package sources, besides Homebrew's own.
    taps = [
      "PeachlifeAB/tap"
    ];

    # Apps.
    casks = [
      # Hyprspace is a tiling window manager for macOS, forked from AeroSpace
      "hyprspace"
      # Professional image editing software
      "affinity-photo"
      # Desktop app for coding agents (Claude Code and others)
      "t3-code"
      # Screen capturing tool
      "cleanshot"
      # Free app that makes your Internet safer
      "cloudflare-warp"
      # Drivers for DisplayLink docks, adapters and monitors
      "displaylink"
      # Web browser
      "google-chrome@dev"
      # Desktop automation application (the theme picker popup)
      "hammerspoon"
      # App to write, plan, collaborate, and get organised
      "notion"
      # Replacement for Docker Desktop
      "orbstack"
      # VPN client focusing on security
      "protonvpn"
      # Music streaming service
      "spotify"
      # Open source IDE for exploring and testing APIs
      "bruno"
      # Document editor
      "onlyoffice"
      # Native GUI tool for relational databases
      "tableplus"
      # Mesh VPN based on WireGuard
      "tailscale-app"
      # Management tool for Unity
      "unity-hub"
      # Multiplayer code editor
      "zed"
      # Limits how far the battery charges
      "aldente"
      # Android SDK command-line tools
      "android-commandlinetools"
      # adb and fastboot
      "android-platform-tools"
      # Flash cards
      "anki"
      # E-book manager
      "calibre"
      # Runs Windows software
      "crossover"
      # Voice and text chat
      "discord"
      # Game engine
      "godot"
      # File archiver
      "keka"
      # Uninstalls apps with their leftover files
      "pearcleaner"
      # Game store
      "steam"
      # Chat
      "whatsapp"
      # LaTeX, and the two fonts the LaTeX documents use
      "mactex-no-gui"
      "font-eb-garamond"
      "font-lato"
    ];
  };
}
