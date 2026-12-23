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

    # Command-line tools.
    brews = [
      # Command-line interface for Proton Pass
      "proton-pass-cli"
    ];

    # Apps and fonts.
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
      # Matrix collaboration client
      "element"
      "font-jetbrains-mono-nerd-font"
      # Zed's terminal font
      "font-hack-nerd-font"
      # Terminal emulator that uses platform-native UI and GPU acceleration
      "ghostty"
      # Default terminal - fast, GPU-accelerated, kept in sync with the Nobara/Arch style
      "kitty"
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
      # the Brain vault (docs/brain.md): Claude's project memory, synced through git
      "obsidian"
      # Native GUI tool for relational databases
      "tableplus"
      # Mesh VPN based on WireGuard
      "tailscale-app"
      # Management tool for Unity
      "unity-hub"
      # Multiplayer code editor
      "zed"
    ];
  };
}
