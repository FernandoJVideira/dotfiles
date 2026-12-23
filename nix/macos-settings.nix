# macOS's own settings: what System Settings and `defaults write` change. Every switch sets them again, so a change
# made by hand lasts until the next one: change it here instead. Going back to an older system does not restore the
# old values; bootstrap.sh saves those before the first switch. Some only show after logging out and in.
#
# Light or dark mode and the accent color are not here, because the `theme` command controls them.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  user = lib.escapeShellArg config.system.primaryUser;
  asUser = ''launchctl asuser "$(id -u -- ${user})" sudo --user=${user} --'';

  layout = {
    InputSourceKind = "Keyboard Layout";
    "KeyboardLayout ID" = 10;
    "KeyboardLayout Name" = "Portuguese";
  };
  inputMethod = id: {
    InputSourceKind = "Non Keyboard Input Method";
    "Bundle ID" = id;
  };

  # macOS's shortcuts that are off, by macOS's own number for them, each with the keys it had.
  shortcutsOff = {
    # screenshots, which CleanShot takes instead
    "28" = "51 20 1179648"; # Cmd-Shift-3
    "29" = "51 20 1441792"; # Ctrl-Cmd-Shift-3
    "30" = "52 21 1179648"; # Cmd-Shift-4
    "31" = "52 21 1441792"; # Ctrl-Cmd-Shift-4
    "184" = "53 23 1179648"; # Cmd-Shift-5
    # the previous and the next keyboard layout
    "60" = "32 49 262144"; # Ctrl-Space
    "61" = "32 49 786432"; # Ctrl-Option-Space
    "164" = "65535 65535 0"; # dictation
  };
  turnOff =
    id: keys:
    "${asUser} defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add ${id} ${
      lib.escapeShellArg (
        lib.generators.toPlist { escape = true; } {
          enabled = false;
          value = {
            type = "standard";
            parameters = map lib.toInt (lib.splitString " " keys);
          };
        }
      )
    }";
in
{
  system.defaults = {
    NSGlobalDomain = {
      _HIHideMenuBar = true; # SketchyBar is in its place
      AppleShowAllExtensions = true;
      NSAutomaticWindowAnimationsEnabled = false;
      "com.apple.swipescrolldirection" = false; # not "natural" scrolling
    };

    dock = {
      autohide = true;
      autohide-time-modifier = 0.0; # no animation
      tilesize = 36;
      show-recents = false;
      launchanim = false;
      expose-group-apps = true; # Mission Control groups windows by app, which Hyprspace needs
    };

    finder = {
      FXPreferredViewStyle = "Nlsv"; # list
      NewWindowTarget = "Home";
      ShowPathbar = true;
      ShowStatusBar = true;
      ShowHardDrivesOnDesktop = false;
      ShowExternalHardDrivesOnDesktop = false;
      ShowRemovableMediaOnDesktop = false;
    };

    # no .DS_Store files on network and USB drives
    desktopservices = {
      DSDontWriteNetworkStores = true;
      DSDontWriteUSBStores = true;
    };

    trackpad.Clicking = true; # tap to click
    spaces.spans-displays = true; # one space over all screens

    WindowManager = {
      StandardHideDesktopIcons = true;
      HideDesktop = true;
      EnableTiledWindowMargins = false;
      StandardHideWidgets = false;
      StageManagerHideWidgets = false;
    };

    # Settings that nix-darwin has no option for. Each one replaces the whole key.
    CustomUserPreferences = {
      "com.apple.controlcenter".AutoHideMenuBarOption = 0; # hide the menu bar: always
      "com.apple.finder".ShowPreviewPane = true;
      "com.apple.HIToolbox" = {
        AppleCurrentKeyboardLayoutInputSourceID = "com.apple.keylayout.Portuguese";
        AppleEnabledInputSources = [
          layout
          (inputMethod "com.apple.CharacterPaletteIM") # emoji and symbols
          (inputMethod "com.apple.PressAndHold") # accents, by holding a key
        ];
        AppleSelectedInputSources = [
          layout
          (inputMethod "com.apple.PressAndHold")
        ];
      };
    };
  };

  # All shortcuts are in one key, so these are added to it one by one and the others stay as they are.
  system.activationScripts.userDefaults.text = lib.mkAfter ''
    ${lib.concatStringsSep "\n" (lib.mapAttrsToList turnOff shortcutsOff)}
    ${asUser} /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u || true
  '';

  # A new Mac starts SketchyBar before Home Manager has linked its config, and it then stays empty.
  home-manager.users.${config.system.primaryUser} =
    { lib, ... }:
    {
      home.activation.sketchybarConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        if items="$(${lib.getExe pkgs.sketchybar} --query bar 2>/dev/null | ${lib.getExe pkgs.jq} '.items | length')" \
          && [[ $items == 0 ]]; then
          run /bin/launchctl kickstart -k "gui/$(id -u)/org.nixos.sketchybar" || warnEcho "SketchyBar did not start again."
        fi
      '';
    };
}
