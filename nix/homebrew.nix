# What Homebrew installs on the Mac. Nix only writes the list; Homebrew does the installing.
# The names are plain strings, so a typo shows up when brew runs, not when Nix builds.
{ config, lib, ... }:
let
  inherit (config) skein; # this Mac's choices (options.nix)
in
{
  homebrew = {
    enable = true;

    # Refuse to switch while something is installed that is not listed here. Removes nothing.
    onActivation.cleanup = "check";

    # Extra package sources, besides Homebrew's own.
    taps = [
      "PeachlifeAB/tap"
    ];

    # Apps. First the ones for every profile.
    casks = [
      # Hyprspace is a tiling window manager for macOS, forked from AeroSpace
      "hyprspace"
      # Screen capturing tool
      "cleanshot"
      # Drivers for DisplayLink docks, adapters and monitors
      "displaylink"
      # Web browser
      "google-chrome@dev"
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
