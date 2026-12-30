# The system supplies Skein. Its per-user state belongs to Home Manager.
{ skein }:
{ config, pkgs, lib, ... }:
let
  virtualBox = config.skein.virtualBox;
  ai = config.skein.ai.enable;
  keyboard = config.services.xserver.xkb;
  # Skein's Hyprland settings and the login screen use "us" unless told otherwise.
  customKeyboard = keyboard.layout != "us" || keyboard.variant != "";
  runtime = (pkgs.callPackage "${skein}/distro/nixos/package.nix" {
    src = skein;
    version = skein.shortRev or "local";
  }).overrideAttrs {
    postInstall = ''
      (
        cd "$out/share/skein"
        chmod -R u+w config default libexec lib distro/nixos
        # Skein uses this Chromium-compatible browser for web apps.
        substituteInPlace distro/nixos/adapter.sh \
          --replace-fail 'DISTRO_CHROMIUM=chromium' 'DISTRO_CHROMIUM=brave-origin'
        ${lib.optionalString virtualBox ''
          # The VM shell owns the background, including themes without an image.
          substituteInPlace lib/theme.sh --replace-fail \
            'hyprctl hyprpaper wallpaper ,"$SKEIN_CURRENT_BACKGROUND_LINK","$(theme_background_fit)"' \
            'qs -c skein ipc call vmWallpaper refresh "$(theme_background_fit)"'
          substituteInPlace libexec/skein-theme-bg-next \
            --replace-fail 'systemctl --user restart hyprpaper.service' 'qs -c skein ipc call vmWallpaper clear' \
            --replace-fail 'failed to restart hyprpaper' 'failed to clear wallpaper'
        ''}
        install -m755 ${../vm-ai/skein-ai} libexec/skein-ai
        ln libexec/skein-ai libexec/skein-profile
        cp ${../vm-ai/AiSwitch.qml} config/quickshell/skein/AiSwitch.qml
        ${pkgs.python3}/bin/python ${../vm-ai/prepare.py} ${if ai then "on" else "off"}
      )
    '';
  };
  root = "${runtime}/share/skein";
  colors = builtins.fromTOML (builtins.readFile "${skein}/themes/tokyo-night/colors.toml");
  # Render once, then seed a writable copy only on first login setup.
  initialTheme = pkgs.runCommand "skein-initial-theme" { nativeBuildInputs = [ pkgs.jq ]; } ''
    export HOME="$TMPDIR"
    export SKEIN_CONFIG_HOME="$TMPDIR/skein"
    mkdir -p "$SKEIN_CONFIG_HOME/current"
    cd "$SKEIN_CONFIG_HOME/current"
    cp -R --no-preserve=mode ${root}/themes/tokyo-night next-theme
    ${root}/libexec/skein-theme-set-templates
    mv next-theme theme
    ln -s theme/backgrounds/0-winding-road.webp background
    echo tokyo-night > theme.name
    mv "$SKEIN_CONFIG_HOME/current" "$out"
  '';
  logo = lib.concatStringsSep "\n" (lib.filter
    (line: lib.hasInfix "█" line)
    (lib.splitString "\n" (builtins.readFile "${skein}/logo.txt")));
  greeter = pkgs.runCommand "skein-greeter" { } ''
    mkdir -p "$out"
    cp ${root}/default/greeter/shell.qml "$out/"
    cat > "$out/Theme.qml" <<'QML'
    import QtQuick
    QtObject {
      readonly property string user: "dev"
      readonly property var users: []
      readonly property string primary: ""
      readonly property string logo: ${builtins.toJSON logo}
      readonly property color background: "${colors.background}"
      readonly property color foreground: "${colors.foreground}"
      readonly property color accent: "${colors.accent}"
      readonly property color red: "${colors.red}"
    }
    QML
  '';
  splash = pkgs.runCommand "skein-plymouth" { } ''
    dir="$out/share/plymouth/themes/sliced"
    mkdir -p "$dir"
    cp ${root}/default/plymouth/* "$dir/"
    substituteInPlace "$dir/sliced.plymouth" --replace-fail /usr/share "$out/share"
  '';
in
{
  boot.plymouth = {
    enable = true;
    theme = "sliced";
    themePackages = [ splash ];
  };
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };
  services.greetd = {
    enable = true;
    settings.default_session.command =
      let
        cageEnv = lib.optional virtualBox "WLR_RENDERER=pixman QT_QUICK_BACKEND=software"
          ++ lib.optional customKeyboard "XKB_DEFAULT_LAYOUT=${lib.escapeShellArg keyboard.layout}"
          ++ lib.optional (keyboard.variant != "") "XKB_DEFAULT_VARIANT=${lib.escapeShellArg keyboard.variant}";
        renderer = lib.optionalString (cageEnv != [ ]) "env ${toString cageEnv} ";
      in
      "${renderer}${pkgs.cage}/bin/cage -s -- env QT_WAYLAND_DISABLE_WINDOWDECORATION=1 ${pkgs.quickshell}/bin/qs -p ${greeter}";
  };
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;
  security.pam.services.skein-lock = { };
  services.upower.enable = true;
  services.gvfs.enable = true;
  # GTK's GPU renderer loses the Wayland connection on VMSVGA.
  environment.sessionVariables.GSK_RENDERER = lib.mkIf virtualBox "cairo";
  programs.dconf.enable = true;

  # System defaults leave each user's own mimeapps.list in control.
  xdg.mime.defaultApplications = {
    "text/html" = "brave-origin.desktop";
    "application/xhtml+xml" = "brave-origin.desktop";
    "x-scheme-handler/http" = "brave-origin.desktop";
    "x-scheme-handler/https" = "brave-origin.desktop";
    "inode/directory" = "org.gnome.Nautilus.desktop";
    "audio/*" = "mpv.desktop";
    "video/*" = "mpv.desktop";
  };

  fonts.packages = with pkgs; [ adwaita-fonts nerd-fonts.jetbrains-mono nerd-fonts.symbols-only ];
  environment.systemPackages = with pkgs; [
    runtime quickshell hypridle hyprsunset adwaita-icon-theme
    # Skein sets GTK preferences from both the shell and the command line.
    adw-gtk3 yaru-theme
    # Yaru no longer ships the gray variants named by White and Vantablack.
    (runCommand "skein-yaru-fallbacks" { } ''
      mkdir -p "$out/share/icons"
      ln -s ${yaru-theme}/share/icons/Yaru "$out/share/icons/Yaru-grey"
      ln -s ${yaru-theme}/share/icons/Yaru-dark "$out/share/icons/Yaru-gray"
    '')
    (runCommand "skein-gsettings" { nativeBuildInputs = [ makeWrapper ]; } ''
      makeWrapper ${glib.bin}/bin/gsettings "$out/bin/gsettings" \
        --prefix XDG_DATA_DIRS : "${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}"
    '')
    # The NixOS adapter starts this by name, but nixpkgs installs it in libexec.
    (runCommand "skein-polkit-agent" { } ''
      mkdir -p "$out/bin"
      ln -s ${hyprpolkitagent}/libexec/hyprpolkitagent "$out/bin/hyprpolkitagent"
    '')
    # The rebuild review opens in Kitty. VirtualBox rejects its Wayland
    # buffers with hardware rendering, just as it does for the greeter.
    (if !virtualBox then kitty else symlinkJoin {
      name = "kitty-vm";
      paths = [ kitty ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/kitty" --set LIBGL_ALWAYS_SOFTWARE 1
      '';
    })
    fcitx5 xdg-terminal-exec wl-clipboard libnotify playerctl
    brave-origin nautilus
    # VMSVGA rejects the DMA buffers used by mpv's default video output.
    (if virtualBox then mpv.override {
      extraMakeWrapperArgs = [ "--add-flags" "--vo=wlshm" ];
    } else mpv)
    grim slurp hyprpicker satty
    bluetui
    jq socat procps
  ] ++ lib.optionals ai [
    (import ../skein-core.nix { inherit pkgs skein; })
  ] ++ lib.optional (ai || config.skein.development.enable) pkgs.python3;
  systemd.packages = with pkgs; [ hypridle hyprsunset ];
  home-manager.users.dev = { lib, ... }: {
    imports = [ (import ../vm-ai/home.nix { inherit ai root; }) ];
    home.file.".local/share/skein".source = root;
    # Keep the shared Fastfetch layout and use the installed Skein artwork.
    home.file.".config/fastfetch/ascii.txt".source = lib.mkForce "${root}/icon.txt";
    xdg.configFile = {
      # VMSVGA reports 1280x800 as preferred even on a widescreen host.
      "hypr".source = if !virtualBox && !customKeyboard then "${root}/config/hypr" else
        pkgs.runCommand (if virtualBox then "skein-vm-hypr" else "skein-hypr") { } (''
          cp -R ${root}/config/hypr "$out"
          chmod u+w "$out"
        '' + lib.optionalString virtualBox ''
          substituteInPlace "$out/monitors.lua" \
            --replace-fail 'mode = "preferred"' 'mode = "1920x1080@60"' \
            --replace-fail 'local skein_gdk_scale = 2' 'local skein_gdk_scale = 1' \
            --replace-fail 'local skein_monitor_scale = "auto"' 'local skein_monitor_scale = 1'
        '' + lib.optionalString customKeyboard (''
          substituteInPlace "$out/input.lua" \
            --replace-fail ${lib.escapeShellArg ''-- kb_layout = "us,dk,eu",''} ${lib.escapeShellArg "kb_layout = ${builtins.toJSON keyboard.layout},"}
        '' + lib.optionalString (keyboard.variant != "") ''
          substituteInPlace "$out/input.lua" \
            --replace-fail ${lib.escapeShellArg ''-- kb_variant = "intl",''} ${lib.escapeShellArg "kb_variant = ${builtins.toJSON keyboard.variant},"}
        ''));
      "uwsm/default".source = "${root}/config/uwsm/default";
      "uwsm/env".text = builtins.readFile "${skein}/config/uwsm/env" + ''
        # Hyprland starts the first-run and clipboard helpers by name.
        export PATH="$PATH:$SKEIN_PATH/libexec"
      '';
      "xdg-terminals.list".source = "${root}/config/xdg-terminals.list";
      # Skein starts fcitx5 itself.
      "autostart/org.fcitx.Fcitx5.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Hidden=true
      '';
      "systemd/user/skein-bar.service.d/virtualbox.conf" = lib.mkIf virtualBox {
        text = ''
          [Service]
          Environment=QT_QUICK_BACKEND=software
          Environment=QT_PLUGIN_PATH=${pkgs.qt6.qtimageformats}/lib/qt-6/plugins
        '';
      };
      "systemd/user" = {
        source = if !virtualBox then "${root}/config/systemd/user" else pkgs.runCommand "skein-vm-units" { } ''
          cp -R ${root}/config/systemd/user "$out"
          chmod u+w "$out"
          sed -i '/^Wants=hyprpaper.service$/d' "$out/skein-session.target"
        '';
        recursive = true;
      };
      "systemd/user/graphical-session.target.wants/skein-session.target".source =
        "${root}/config/systemd/user/skein-session.target";
      "quickshell/skein".source = pkgs.runCommand "skein-shell" { } ''
        cp -R ${root}/config/quickshell/skein "$out"
        # Hyprpaper requires DMA buffers too. Draw the VM wallpaper in
        # the existing Quickshell process using the same user-selected file.
        chmod u+w "$out" "$out/pam"
        ${lib.optionalString virtualBox ''
          substituteInPlace "$out/shell.qml" --replace-fail '  Picker {}' '  VmWallpaper {}
            Picker {}'
          cp ${../VmWallpaper.qml} "$out/VmWallpaper.qml"
        ''}
        rm "$out/pam/skein-lock"
        ln -s /etc/pam.d/skein-lock "$out/pam/skein-lock"
      '';
    };
    home.activation.skeinSetup = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${root}/distro/nixos/init-migrations.sh
      if [[ ! -e "$HOME/.config/skein/current" ]]; then
        run mkdir -p "$HOME/.config/skein"
        run cp -R --no-preserve=mode ${initialTheme} "$HOME/.config/skein/current"
      fi
    '';
  };
}
