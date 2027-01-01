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
        install -m755 ${../vm-ai/skein-ai} libexec/skein-ai
        ln libexec/skein-ai libexec/skein-profile
        ln -f libexec/skein-ai libexec/skein-update-nixos
        cp ${../vm-ai/AiSwitch.qml} config/quickshell/skein/AiSwitch.qml
        ${pkgs.python3}/bin/python ${../vm-ai/prepare.py} ${if ai then "on" else "off"}
      )
    '';
  };
  root = "${runtime}/share/skein";
  defaultTheme = "monochrome-dark";
  colors = builtins.fromTOML (builtins.readFile "${skein}/themes/${defaultTheme}/colors.toml");
  # Render once, then seed a writable copy only on first login setup.
  initialTheme = pkgs.runCommand "skein-initial-theme" { nativeBuildInputs = [ pkgs.jq ]; } ''
    export HOME="$TMPDIR"
    export SKEIN_CONFIG_HOME="$TMPDIR/skein"
    mkdir -p "$SKEIN_CONFIG_HOME/current"
    cd "$SKEIN_CONFIG_HOME/current"
    cp -R --no-preserve=mode ${root}/themes/${defaultTheme} next-theme
    ${root}/libexec/skein-theme-set-templates
    mv next-theme theme
    ln -s theme/backgrounds/1-threads.webp background
    echo ${defaultTheme} > theme.name
    mv "$SKEIN_CONFIG_HOME/current" "$out"
  '';
  logo = lib.concatStringsSep "\n" (lib.filter
    (line: lib.hasInfix "█" line)
    (lib.splitString "\n" (builtins.readFile "${skein}/logo.txt")));
  greeter = pkgs.runCommand "skein-greeter" { } ''
    mkdir -p "$out"
    cp ${root}/default/greeter/shell.qml "$out/"
    if [[ -d ${root}/default/fonts ]]; then cp -r ${root}/default/fonts "$out/"; fi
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
  cursors = pkgs.runCommand "skein-cursors" { } ''
    mkdir -p "$out/share/icons"
    if [[ -d ${root}/default/cursors ]]; then cp -r ${root}/default/cursors/. "$out/share/icons/"; fi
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
    # aquamarine 0.16.0 leaves an empty HDR setting on the output, and NVIDIA then shows nothing on a
    # monitor without HDR. Drop this once Nixpkgs has a later release; the patch then fails to apply.
    package = pkgs.hyprland.override {
      aquamarine = pkgs.aquamarine.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          (pkgs.fetchpatch {
            url = "https://github.com/hyprwm/aquamarine/commit/801f25ffc581ef6796e9b0721264d50ebfdb23b1.patch";
            hash = "sha256-ydROmqR17L7w+Y8vtuARid5coJPASYTT7hQ/eUjZ88o=";
          })
        ];
      });
    };
  };
  services.greetd = {
    enable = true;
    settings.default_session.command =
      let
        cageEnv = [ "XCURSOR_THEME=capitaine-cursors" "XCURSOR_SIZE=24" "XCURSOR_PATH=${cursors}/share/icons" ]
          ++ lib.optional virtualBox "WLR_RENDERER=pixman QT_QUICK_BACKEND=software"
          ++ lib.optional customKeyboard "XKB_DEFAULT_LAYOUT=${lib.escapeShellArg keyboard.layout}"
          ++ lib.optional (keyboard.variant != "") "XKB_DEFAULT_VARIANT=${lib.escapeShellArg keyboard.variant}";
      in
      "env ${toString cageEnv} ${pkgs.cage}/bin/cage -s -- env QT_WAYLAND_DISABLE_WINDOWDECORATION=1 ${pkgs.quickshell}/bin/qs -p ${greeter}";
  };
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;
  security.pam.services.skein-lock = { };
  # The module lets the recorder's helper read the screen without a password.
  programs.gpu-screen-recorder.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;
  services.gvfs.enable = true;
  # GTK's GPU renderer loses the Wayland connection on VMSVGA.
  environment.sessionVariables.GSK_RENDERER = lib.mkIf virtualBox "cairo";
  programs.dconf.enable = true;
  # Defaults, not locks: a font or cursor someone picked stays.
  programs.dconf.profiles.user.databases = [{
    settings."org/gnome/desktop/interface" = {
      font-name = "Geist 11";
      document-font-name = "Geist 12";
      monospace-font-name = "JetBrainsMono Nerd Font 10.5";
      cursor-theme = "capitaine-cursors";
    };
  }];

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

  fonts.packages = with pkgs; [ adwaita-fonts nerd-fonts.jetbrains-mono nerd-fonts.symbols-only geist-font ];
  environment.systemPackages = with pkgs; [
    runtime quickshell hypridle hyprsunset adwaita-icon-theme cursors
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
    fcitx5 xdg-terminal-exec wl-clipboard libnotify playerctl brightnessctl
    brave-origin nautilus
    # VMSVGA rejects the DMA buffers used by mpv's default video output.
    (if virtualBox then mpv.override {
      extraMakeWrapperArgs = [ "--add-flags" "--vo=wlshm" ];
    } else mpv)
    grim slurp hyprpicker satty
    ffmpeg imagemagick file v4l-utils
    # Only English, Skein's default for reading text: every language is 1.1 GB.
    (tesseract.override { enableLanguages = [ "eng" ]; })
    bluetui
    jq socat procps
    # Search finds files and does sums with these.
    fd libqalculate
    # Skein's confirm needs it.
    gum
  ] ++ lib.optionals ai [
    (pkgs.callPackage "${skein}/core/package.nix" { })
  ] ++ lib.optional (ai || config.skein.development.enable) pkgs.python3;
  systemd.packages = with pkgs; [ hypridle hyprsunset ];
  home-manager.users.dev = { lib, ... }: {
    imports = [ (import ../vm-ai/home.nix { inherit ai root; }) ];
    home.file.".local/share/skein".source = root;
    home.file.".zshrc" = lib.mkIf (!config.skein.dotfiles.enable) { source = "${root}/default/zshrc"; };
    home.file.".config/fastfetch/config.jsonc" = lib.mkIf (!config.skein.dotfiles.enable) {
      source = "${root}/config/fastfetch/config.jsonc";
    };
    home.file.".config/tmux/tmux.conf" = lib.mkIf (!config.skein.dotfiles.enable) {
      source = "${root}/config/tmux/tmux.conf";
    };
    # Fastfetch's logo, which Settings lets you change: a copy, made once, as the other installers do.
    # After Home Manager's links, so a file that a module links there wins. The same for Kitty below.
    home.activation.skeinAboutLogo = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      logo="$HOME/.config/skein/branding/about.txt"
      [[ -e $logo || -L $logo ]] || run install -Dm644 ${root}/icon.txt "$logo"
    '';
    # Kitty takes the theme's colors from this file, and Skein's font and size settings edit it.
    home.activation.skeinKittyConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      kitty="$HOME/.config/kitty/kitty.conf"
      [[ -e $kitty || -L $kitty ]] || run install -Dm644 ${root}/config/kitty/kitty.conf "$kitty"
    '';
    # Skein's Neovim setup is a copy too: lazy.nvim writes its lock file there. init.lua comes last, so the
    # next switch finishes an interrupted copy.
    home.activation.skeinNvimConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      nvim="$HOME/.config/nvim"
      if [[ ! -L $nvim && ! -e $nvim/init.lua && ! -L $nvim/init.lua && ! -e $nvim/init.vim && ! -L $nvim/init.vim ]]; then
        nvchad=${root}/default/nvchad
        files=$(cd "$nvchad" && find . -type f ! -path ./init.lua)
        while IFS= read -r file; do
          file=''${file#./}
          [[ -e $nvim/$file || -L $nvim/$file ]] || run install -Dm644 "$nvchad/$file" "$nvim/$file"
        done <<<"$files"
        run install -Dm644 "$nvchad/init.lua" "$nvim/init.lua"
      fi
    '';
    xdg.configFile = {
      # VMSVGA reports 1280x800 as preferred even on a widescreen host.
      "hypr".source = if !virtualBox && !customKeyboard && !config.skein.dotfiles.enable then "${root}/config/hypr" else
        pkgs.runCommand (if virtualBox then "skein-vm-hypr" else "skein-hypr") { } (''
          cp -R ${root}/config/hypr "$out"
          chmod u+w "$out"
        '' + lib.optionalString virtualBox ''
          substituteInPlace "$out/monitors.lua" \
            --replace-fail 'mode = "preferred"' 'mode = "1920x1080@60"'
        '' + lib.optionalString customKeyboard (''
          substituteInPlace "$out/input.lua" \
            --replace-fail ${lib.escapeShellArg ''-- kb_layout = "us,dk,eu",''} ${lib.escapeShellArg "kb_layout = ${builtins.toJSON keyboard.layout},"}
        '' + lib.optionalString (keyboard.variant != "") ''
          substituteInPlace "$out/input.lua" \
            --replace-fail ${lib.escapeShellArg ''-- kb_variant = "intl",''} ${lib.escapeShellArg "kb_variant = ${builtins.toJSON keyboard.variant},"}
        '') + lib.optionalString config.skein.dotfiles.enable ''
          # The shortcuts Skein leaves out for new computers, which this repository's owner uses.
          chmod u+w "$out/bindings.lua"
          { echo 'require("default.hypr.bindings.extra")'; cat ${root}/config/hypr/bindings.lua; cat <<'LUA'

          o.bind("SUPER + SHIFT + M", "Google Maps", { webapp = "https://maps.google.com/", focus = true })
          o.bind("SUPER + SHIFT + A", "ChatGPT", { webapp = "https://chatgpt.com" })
          o.bind("SUPER + SHIFT + ALT + A", "Grok", { webapp = "https://grok.com" })
          o.bind("SUPER + SHIFT + Y", "YouTube", { webapp = "https://youtube.com/" })
          LUA
          } > bindings.lua
          cp bindings.lua "$out/bindings.lua"
        '');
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
      # Most wallpapers are WebP, which Qt reads only with this plugin.
      "systemd/user/skein-bar.service.d/skeinos.conf".text = ''
        # A switch restarts the bar when this file changes: ${root} ${pkgs.quickshell}
        [Unit]
        # Home Manager must not restart the bar itself, because the lock screen is part of it.
        X-SwitchMethod=keep-old
        [Service]
        Environment=QT_PLUGIN_PATH=${pkgs.qt6.qtimageformats}/lib/qt-6/plugins
      '' + lib.optionalString virtualBox ''
        Environment=QT_QUICK_BACKEND=software
      '';
      "systemd/user" = {
        source = "${root}/config/systemd/user";
        recursive = true;
      };
      "systemd/user/graphical-session.target.wants/skein-session.target".source =
        "${root}/config/systemd/user/skein-session.target";
      "quickshell/skein".source = pkgs.runCommand "skein-shell" { } ''
        cp -R ${root}/config/quickshell/skein "$out"
        chmod u+w "$out/pam"
        rm "$out/pam/skein-lock"
        ln -s /etc/pam.d/skein-lock "$out/pam/skein-lock"
      '';
    };
    home.activation.skeinSetup = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${root}/distro/nixos/init-migrations.sh
      # The current theme is a copy, so a new Skein renders it again.
      themeSource="$HOME/.local/state/skein/theme-source"
      record=
      if [[ ! -e "$HOME/.config/skein/current" ]]; then
        run mkdir -p "$HOME/.config/skein"
        run cp -R --no-preserve=mode ${initialTheme} "$HOME/.config/skein/current"
        record=1
      elif [[ $(cat "$themeSource" 2>/dev/null || true) != ${root} ]]; then
        if themeName=$(head -n 1 "$HOME/.config/skein/current/theme.name") &&
           run env PATH="${lib.makeBinPath (with pkgs; [ bash coreutils findutils gawk gnugrep gnused util-linux ])}:$PATH" \
             SKEIN_ROOT=${root} SKEIN_THEME_FILES_ONLY=1 ${root}/libexec/skein-theme-set "$themeName"; then
          record=1
        else
          warnEcho "Skein could not refresh the current theme's files. Pick a theme again to get new ones."
        fi
      fi
      if [[ -n $record ]]; then
        run mkdir -p "$HOME/.local/state/skein"
        run cp --no-preserve=mode ${pkgs.writeText "skein-theme-source" root} "$themeSource"
      fi
    '';
  };
}
