#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# The skills SkeinOS should link, as a Nix list: every folder but the two that need the Brain.
shared=
for dir in common/.agents/skills/*/; do
  case $(basename "$dir") in brain | sync) ;; *) shared+="\"$(basename "$dir")\" " ;; esac
done

nix eval --json .#nixosConfigurations --apply '
  systems:
  let
    shared = [ '"$shared"' ];
    check = output: profile: development: gaming: ai:
      let
        name = output + (if ai then "-ai" else "");
        cfg = (builtins.getAttr name systems).config;
        names = map (p: p.pname or p.name) cfg.environment.systemPackages;
        steam = cfg.programs.steam;
        home = map (p: p.pname or "") cfg.home-manager.users.dev.home.packages;
        defaults = cfg.xdg.mime.defaultApplications;
        count = name: builtins.length (builtins.filter (n: n == name) names);
        agentPackages = [
          "antigravity-cli" "claude-code" "codex" "github-copilot-cli" "crush" "cursor-cli" "grok-build"
          "muse-code" "omp" "opencode" "pi-coding-agent"
        ];
        all = ((builtins.getAttr name systems).extendModules {
          modules = [ { skein.ai.clients = [
            "pi" "agy" "claude-code" "codex" "copilot" "crush" "cursor-agent" "grok" "muse" "omp" "opencode" "pi"
          ]; } ];
        }).config;
        files = cfg.home-manager.users.dev.home.file;
        inSkills = skills: builtins.concatMap (s: [ (".agents/skills/" + s) (".claude/skills/" + s) ]) skills;
        allHome = map (p: p.pname or "") all.home-manager.users.dev.home.packages;
        # local model runtimes: package names, which their modules also use as unit names
        runtimes = [ "ollama" "llama-cpp" "lmstudio" "vllm" "local-ai" "koboldcpp" ];
        units = c: builtins.attrNames c.systemd.services ++ builtins.attrNames c.systemd.user.services
          ++ builtins.attrNames c.home-manager.users.dev.systemd.user.services;
      in
      assert builtins.all (name: !(builtins.elem name (names ++ home ++ allHome ++ units cfg ++ units all))) runtimes;
      assert cfg.environment.etc."skein/clients".text == "";
      assert builtins.all (name: !(builtins.elem name (names ++ home))) agentPackages;
      assert builtins.all (name: builtins.elem name allHome) agentPackages;
      assert all.environment.etc."skein/clients".text ==
        "agy\nclaude-code\ncodex\ncopilot\ncrush\ncursor-agent\ngrok\nmuse\nomp\nopencode\npi\n";
      # drvPath makes Nix evaluate the whole system, the packages of every agent included
      assert builtins.isString all.system.build.toplevel.drvPath;
      assert cfg.skein.profile == profile;
      assert cfg.environment.etc."skein/selection".text ==
        profile + (if ai then " on\n" else " off\n");
      assert cfg.skein.development.enable == development;
      assert cfg.skein.gaming.enable == gaming;
      assert cfg.skein.ai.enable == ai;
      assert !ai || builtins.all (f: builtins.hasAttr f files) ([
        ".agents/AGENTS.md" ".codex/AGENTS.md" ".claude/CLAUDE.md" ".claude/agents/worker.md"
      ] ++ inSkills ([ "skein" "coordinator" "teacher" "ponytail" ] ++ shared));
      assert !ai || !(builtins.any (f: builtins.hasAttr f files) (inSkills [ "brain" "sync" ]));
      assert ai || builtins.all (f: builtins.match "[.](agents|claude|codex|pi|gemini)/.*" f == null)
        (builtins.attrNames files);
      assert cfg.skein.virtualBox && cfg.programs.hyprland.enable;
      assert cfg.programs.zsh.enable && !cfg.programs.zsh.enableGlobalCompInit && cfg.programs.zsh.promptInit == "";
      assert cfg.users.defaultUserShell.pname == "zsh" && cfg.users.users.dev.shell.pname == "zsh";
      assert cfg.networking.networkmanager.enable && !(cfg.systemd.services ? dhcpcd);
      assert cfg.hardware.bluetooth.enable && cfg.services.pipewire.enable;
      assert cfg.services.greetd.enable && cfg.services.gvfs.enable;
      assert cfg.services.power-profiles-daemon.enable;
      assert cfg.security.wrappers ? gsr-kms-server;
      assert builtins.any (p: (p.pname or "") == "geist-font") cfg.fonts.packages;
      assert cfg.boot.loader.systemd-boot.configurationLimit == 10;
      assert builtins.all (name: builtins.elem name names) [
        "skein" "skein-cursors" "quickshell" "brave-origin" "nautilus" "mpv-with-scripts"
        "wl-clipboard" "brightnessctl" "grim" "slurp" "satty" "hyprpicker" "bluetui" "xdg-utils" "util-linux" "gum"
        "gpu-screen-recorder" "ffmpeg" "imagemagick" "file" "v4l-utils" "tesseract"
      ];
      assert builtins.all (name: builtins.elem name home) [
        "zsh" "starship" "tmux" "neovim" "ripgrep" "fzf" "tree-sitter"
      ];
      assert builtins.all (mime: builtins.getAttr mime defaults == "brave-origin.desktop")
        [ "text/html" "application/xhtml+xml" "x-scheme-handler/http" "x-scheme-handler/https" ];
      assert defaults."inode/directory" == "org.gnome.Nautilus.desktop";
      assert defaults."audio/*" == "mpv.desktop" && defaults."video/*" == "mpv.desktop";
      assert profile != "minimal" || (
        !cfg.programs.steam.enable && !cfg.virtualisation.docker.enable
        && builtins.all (name: !(builtins.elem name (names ++ home))) [
          "zed-editor" "go" "nodejs" "steam" "lutris" "discord" "obs-studio" "spotify"
        ]
      );
      assert cfg.virtualisation.docker.rootless.enable == development;
      assert cfg.virtualisation.docker.rootless.setSocketVariable == development;
      assert !cfg.virtualisation.docker.enable;
      assert (cfg.systemd.user.services ? docker) == development;
      assert builtins.all (name: count name == (if development then 1 else 0)) [
        "zed-editor" "go" "nodejs" "pnpm" "typescript" "temurin-bin"
        "dotnet-sdk-wrapped" "conda-shell" "gh" "just" "ShellCheck" "cloudflared"
        "go-migrate" "air" "mockgen" "sqlc" "gopls" "typescript-language-server"
        "docker" "obsidian" "onlyoffice-desktopeditors" "element-desktop" "localsend"
        "proton-pass-cli"
      ];
      assert count "python3" == (if development || ai then 1 else 0);
      assert !development || (
        cfg.environment.variables ? JAVA17_HOME
        && cfg.environment.variables ? JAVA_HOME
      );
      assert steam.enable == gaming;
      assert cfg.programs.gamemode.enable == gaming;
      assert cfg.programs.gamescope.enable == gaming;
      assert cfg.hardware.steam-hardware.enable == gaming;
      assert !steam.remotePlay.openFirewall && !steam.dedicatedServer.openFirewall
        && !steam.localNetworkGameTransfers.openFirewall;
      assert !gaming || (
        cfg.hardware.graphics.enable32Bit && cfg.services.pipewire.alsa.support32Bit
        && builtins.elem "uinput" cfg.boot.kernelModules
        && builtins.elem "gamemode" cfg.users.users.dev.extraGroups
        && (map (p: p.pname) steam.extraCompatPackages) == [ "proton-ge-bin" ]
      );
      assert builtins.all (name: count name == (if gaming then 1 else 0)) [
        "steam" "steam-run" "heroic" "lutris" "gamescope" "gamemode" "mangohud" "discord"
      ];
      assert builtins.all (name: !(builtins.elem name (names ++ home))) [
        "falcond" "goverlay"
      ];
      name;
  in
  builtins.concatMap (ai: [
    (check "vm" "minimal" false false ai)
    (check "vm-work" "work-development" true false ai)
    (check "vm-gaming" "gaming" false true ai)
    (check "vm-hybrid" "hybrid" true true ai)
  ]) [ false true ]
'
echo "ok    every profile, AI on and off: no agent by default, every agent when asked, skills and instructions only with AI, and no local model runtime"

# Whose Zsh and Fastfetch files the account gets
nix eval --json .#nixosConfigurations.vm --apply '
  vm:
  let
    off = vm.config.home-manager.users.dev;
    on = (vm.extendModules { modules = [ { skein.dotfiles.enable = true; } ]; }).config.home-manager.users.dev;
    mine = [ ".zshenv" ".config/zsh/.zshrc" ".config/fastfetch/ascii.txt" ];
    shared = [ ".config/tmux/tmux.conf" ".config/nvim/init.lua" ];
    fastfetch = user: toString user.home.file.".config/fastfetch/config.jsonc".source;
    skeins = user: builtins.match ".*/share/skein/config/fastfetch/config.jsonc" (fastfetch user) != null;
    has = user: name: builtins.hasAttr name user.home.file;
  in
  assert !vm.config.skein.dotfiles.enable;
  assert builtins.match ".*/share/skein/default/zshrc" (toString off.home.file.".zshrc".source) != null;
  assert !(builtins.any (has off) mine);
  assert builtins.all (has on) mine && !(has on ".zshrc");
  assert builtins.all (name: has off name && has on name) shared;
  assert skeins off && !(skeins on);
  assert off.home.activation ? skeinAboutLogo;
  true
' >/dev/null
echo "ok    Skein's Zsh and Fastfetch files by default, this repository's with skein.dotfiles.enable"

# What is copied once into the account, run on a throwaway home with stand-ins for the sources
copies=$(mktemp -d)
trap 'rm -rf "$copies"' EXIT
echo skein >"$copies/source"
for copy in skeinAboutLogo:.config/skein/branding/about.txt skeinKittyConfig:.config/kitty/kitty.conf; do
  name=${copy%%:*} file=${copy#*:}
  nix eval --raw ".#nixosConfigurations.vm.config.home-manager.users.dev.home.activation.$name.data" |
    sed -E "s#/nix/store/[^ ]+/share/skein/[^ ]+#$copies/source#" >"$copies/$name"
  activate() {
    # shellcheck disable=SC2016 # expanded by the inner bash
    HOME="$copies/$name.home" bash -euc 'run() { "$@"; }
      install() { mkdir -p "${3%/*}" && cp "$2" "$3" && chmod "${1#-Dm}" "$3"; }
      source "$1"' bash "$copies/$name"
  }
  activate
  target=$copies/$name.home/$file
  [[ -f $target && ! -L $target && -w $target && $(<"$target") == skein ]] || { echo "FAIL  $file is not copied"; exit 1; }
  echo mine >"$target"
  activate
  [[ $(<"$target") == mine ]] || { echo "FAIL  your $file is replaced"; exit 1; }
  rm "$target"
  ln -s "$copies/nowhere" "$target"
  activate
  [[ -L $target && ! -e $copies/nowhere ]] || { echo "FAIL  your link at $file is replaced or followed"; exit 1; }
done
echo "ok    Kitty's configuration and the logo are copied once, and yours is left alone"

# Only unfree agents may be allowed, and every one of them; Herdr and T3 Code are the Mac's.
allowed=$(nix eval --json --file nix/agents.nix unfree)
# shellcheck disable=SC2016 # the ${} belongs to Nix
nix eval --json .#nixosConfigurations.vm.pkgs.skeinAgents --apply \
  'agents: builtins.filter (n: agents.${n}.meta.unfree) (builtins.attrNames (builtins.removeAttrs agents [ "herdr" ]))' |
  jq -e --argjson allowed "$allowed" --argjson table "$(nix eval --json --file nix/agents.nix table)" \
    '[.[] | $table[.]] | sort == ($allowed | sort)' >/dev/null
for client in herdr t3-code; do
  if nix eval --json .#nixosConfigurations.vm --apply \
    "vm: (vm.extendModules { modules = [ { skein.ai.clients = [ \"$client\" ]; } ]; }).config.environment.etc.\"skein/clients\".text" \
    >/dev/null 2>&1; then
    echo "FAIL  SkeinOS accepts $client"
    exit 1
  fi
done
echo "ok    only the unfree agents are allowed, and SkeinOS refuses the Mac's apps"
