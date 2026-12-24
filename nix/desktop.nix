# The bar, the window borders and the fonts. Their looks stay in macos/.config, where the `theme` command
# changes the colors; Nix installs the programs and runs the bar.
{ pkgs, ... }:
{
  # The bar as a background service: starts at login, starts again if it stops.
  services.sketchybar.enable = true;

  launchd.user.agents.sketchybar.serviceConfig = {
    # Services start with almost no environment; the bar's scripts need UTF-8 for their icons.
    EnvironmentVariables.LANG = "en_US.UTF-8";
    ProcessType = "Interactive"; # do not slow the bar down as background work
  };

  # Not a service: Hyprspace starts `borders`, because it passes the current theme's colors.
  environment.systemPackages = [ pkgs.jankyborders ];

  # Copied to /Library/Fonts/Nix Fonts.
  fonts.packages = [
    pkgs.nerd-fonts.jetbrains-mono # icons in Kitty, Zed and the bar
    pkgs.nerd-fonts.hack # Zed's terminal
  ];
}
