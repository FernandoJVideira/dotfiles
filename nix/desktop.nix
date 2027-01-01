# The bar, the window borders and the fonts. Their looks stay in macos/.config, where the `theme` command
# changes the colors; Nix installs the programs and runs the bar and the borders.
{ lib, pkgs, ... }:
{
  # The bar as a background service: starts at login, starts again if it stops.
  services.sketchybar.enable = true;

  launchd.user.agents.sketchybar.serviceConfig = {
    # Services start with almost no environment; the bar's scripts need UTF-8 for their icons.
    EnvironmentVariables.LANG = "en_US.UTF-8";
    ProcessType = "Interactive"; # do not slow the bar down as background work
  };

  # The window borders, also a background service. nix-darwin has a ready-made one (services.jankyborders), but it
  # fixes the colors at build time, and these follow the theme.
  environment.systemPackages = [ pkgs.jankyborders ]; # the `theme` command recolors them with it

  launchd.user.agents.borders = {
    script = ''
      colors="$HOME/.config/skein/current/theme/macos-colors.sh"
      if [[ -f $colors ]]; then source "$colors"; fi

      # The colors after :- are Gruvbox's, until the first theme is set.
      # Hammerspoon's window (the theme picker) gets no border: it would frame the whole transparent window.
      exec ${lib.getExe pkgs.jankyborders} \
        active_color="''${BORDER_ACTIVE:-0xfffe8019}" \
        inactive_color="''${BORDER_INACTIVE:-0x77ebdbb2}" \
        width=2.0 \
        blacklist=Hammerspoon
    '';
    serviceConfig = {
      RunAtLoad = true; # start at login
      KeepAlive = true; # start again when it stops
      ProcessType = "Interactive";
    };
  };

  # Copied to /Library/Fonts/Nix Fonts.
  fonts.packages = [
    pkgs.nerd-fonts.jetbrains-mono # icons in Kitty, Zed and the bar
    pkgs.nerd-fonts.hack # Zed's terminal
    pkgs.geist-font # text in the bar and the cards
  ];
}
