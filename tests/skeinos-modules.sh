#!/usr/bin/env bash
set -euo pipefail
# Arguments go to Nix: tests/skeinos-modules.sh [--override-input skein path:...]
cd "$(dirname "$0")/.."

# The skills SkeinOS should link, as a Nix list: every folder but the two that need the Brain.
shared=
for dir in common/.agents/skills/*/; do
  case $(basename "$dir") in brain | sync) ;; *) shared+="\"$(basename "$dir")\" " ;; esac
done

nix eval "$@" --json .#nixosConfigurations --apply '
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
        "gpu-screen-recorder" "ffmpeg" "imagemagick" "file" "v4l-utils" "tesseract" "fd" "libqalculate"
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

# Whose Zsh, Fastfetch, tmux and Neovim files the account gets
nix eval "$@" --json .#nixosConfigurations.vm --apply '
  vm:
  let
    off = vm.config.home-manager.users.dev;
    on = (vm.extendModules { modules = [ { skein.dotfiles.enable = true; } ]; }).config.home-manager.users.dev;
    mine = [ ".zshenv" ".config/zsh/.zshrc" ".config/fastfetch/ascii.txt" ".config/nvim/init.lua" ];
    tmux = user: toString user.home.file.".config/tmux/tmux.conf".source;
    skeinsTmux = user: builtins.match ".*/share/skein/config/tmux/tmux.conf" (tmux user) != null;
    fastfetch = user: toString user.home.file.".config/fastfetch/config.jsonc".source;
    skeins = user: builtins.match ".*/share/skein/config/fastfetch/config.jsonc" (fastfetch user) != null;
    has = user: name: builtins.hasAttr name user.home.file;
  in
  assert !vm.config.skein.dotfiles.enable;
  assert builtins.match ".*/share/skein/default/zshrc" (toString off.home.file.".zshrc".source) != null;
  assert !(builtins.any (has off) mine);
  assert builtins.all (has on) mine && !(has on ".zshrc");
  assert skeinsTmux off && !(skeinsTmux on);
  assert skeins off && !(skeins on);
  assert off.home.activation ? skeinAboutLogo && off.home.activation ? skeinNvimConfig;
  true
' >/dev/null
echo "ok    Skein's Zsh, Fastfetch and tmux files by default, this repository's and its Neovim setup with skein.dotfiles.enable"

# What is copied once into the account, run on a throwaway home with stand-ins for the sources
copies=$(mktemp -d)
trap 'rm -rf "$copies"' EXIT
echo skein >"$copies/source"
for copy in skeinAboutLogo:.config/skein/branding/about.txt skeinKittyConfig:.config/kitty/kitty.conf; do
  name=${copy%%:*} file=${copy#*:}
  nix eval "$@" --raw ".#nixosConfigurations.vm.config.home-manager.users.dev.home.activation.$name.data" |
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

# Skein's Neovim setup, from a source as read-only as the store
mkdir -p "$copies/nvchad/lua/themes"
for file in .stylua.toml init.lua lazy-lock.json lua/themes/skein.lua; do
  echo skein >"$copies/nvchad/$file"
  chmod a-w "$copies/nvchad/$file"
done
nix eval "$@" --raw .#nixosConfigurations.vm.config.home-manager.users.dev.home.activation.skeinNvimConfig.data |
  sed -E "s#/nix/store/[^ ]+/share/skein/default/nvchad#$copies/nvchad#" >"$copies/skeinNvimConfig"
new_nvim() { # <name>
  home=$copies/$1
  nvim=$home/.config/nvim
  mkdir -p "$nvim"
}
plain='run() { "$@"; }'
activate_nvim() { # [<stand-in for run>]
  # shellcheck disable=SC2016 # expanded by the inner bash
  HOME="$home" bash -euc 'eval "$2"
    install() { mkdir -p "${3%/*}" && cp "$2" "$3" && chmod "${1#-Dm}" "$3"; }
    source "$1"' bash "$copies/skeinNvimConfig" "${1:-$plain}"
}
holds() { (cd "$nvim" && find . ! -type d | sed 's#^./##' | LC_ALL=C sort | tr '\n' ' '); }
all=".stylua.toml init.lua lazy-lock.json lua/themes/skein.lua "

new_nvim new
rmdir "$nvim"
activate_nvim
[[ $(holds) == "$all" ]] || { echo "FAIL  a new home lacks Neovim files: $(holds)"; exit 1; }
for file in $all; do
  [[ ! -L $nvim/$file && -w $nvim/$file ]] || { echo "FAIL  $file is not a writable copy"; exit 1; }
done

for own in init.lua init.vim; do
  new_nvim "own-$own"
  echo mine >"$nvim/$own"
  activate_nvim
  [[ $(holds) == "$own " && $(<"$nvim/$own") == mine ]] || { echo "FAIL  your $own is touched"; exit 1; }
done
new_nvim linked-init
ln -s "$copies/nowhere" "$nvim/init.lua"
activate_nvim
[[ $(holds) == "init.lua " && ! -e $copies/nowhere ]] || { echo "FAIL  your link at init.lua is followed"; exit 1; }
new_nvim linked-folder
mkdir "$home/elsewhere"
rmdir "$nvim"
ln -s "$home/elsewhere" "$nvim"
activate_nvim
[[ -z $(ls -A "$home/elsewhere") ]] || { echo "FAIL  files are added to your linked Neovim folder"; exit 1; }

new_nvim leftover
echo mine >"$nvim/lazy-lock.json"
activate_nvim
[[ $(holds) == "$all" && $(<"$nvim/lazy-lock.json") == mine ]] || { echo "FAIL  a leftover file is overwritten"; exit 1; }

new_nvim dry
activate_nvim 'run() { :; }'
[[ -z $(holds) ]] || { echo "FAIL  a dry run writes: $(holds)"; exit 1; }

new_nvim interrupted
if activate_nvim 'run() { [[ $* != *lazy-lock.json* ]] && "$@"; }'; then
  echo "FAIL  a failed copy is not reported"
  exit 1
fi
[[ ! -e $nvim/init.lua ]] || { echo "FAIL  an interrupted copy counts as complete"; exit 1; }
activate_nvim
[[ $(holds) == "$all" ]] || { echo "FAIL  an interrupted copy is not finished"; exit 1; }
echo "ok    Skein's Neovim setup is copied once, writable, and yours is left alone"

# Skein's Hyprland files as the build leaves them, from stand-ins: the shortcuts that come with skein.dotfiles.enable
mkdir "$copies/hypr"
echo skein >"$copies/hypr/bindings.lua"
for enable in false true; do
  nix eval "$@" --raw .#nixosConfigurations.vm --apply \
    "vm: (vm.extendModules { modules = [ { skein.dotfiles.enable = $enable; } ]; }).config.home-manager.users.dev.xdg.configFile.hypr.source.buildCommand" |
    sed -E "s#/nix/store/[^ ]+/share/skein/config/hypr#$copies/hypr#g" >"$copies/hyprBuild"
  # shellcheck disable=SC2016 # expanded by the inner bash
  (cd "$copies" && out=$copies/hypr-$enable bash -euc 'substituteInPlace() { :; }; source "$1"' bash "$copies/hyprBuild")
done
[[ $(<"$copies/hypr-false/bindings.lua") == skein ]] || { echo "FAIL  bindings.lua is changed without skein.dotfiles.enable"; exit 1; }
[[ $(head -n 1 "$copies/hypr-true/bindings.lua") == 'require("default.hypr.bindings.extra")' &&
  $(sed -n 2p "$copies/hypr-true/bindings.lua") == skein &&
  $(grep -c '^o\.bind("SUPER + SHIFT + .*webapp = ' "$copies/hypr-true/bindings.lua") == 4 ]] ||
  { echo "FAIL  skein.dotfiles.enable does not bring the extra shortcuts"; exit 1; }
echo "ok    the extra and web app shortcuts come with skein.dotfiles.enable only"

# Only unfree agents may be allowed, and every one of them; Herdr and T3 Code are the Mac's.
allowed=$(nix eval "$@" --json --file nix/agents.nix unfree)
# shellcheck disable=SC2016 # the ${} belongs to Nix
nix eval "$@" --json .#nixosConfigurations.vm.pkgs.skeinAgents --apply \
  'agents: builtins.filter (n: agents.${n}.meta.unfree) (builtins.attrNames (builtins.removeAttrs agents [ "herdr" ]))' |
  jq -e --argjson allowed "$allowed" --argjson table "$(nix eval "$@" --json --file nix/agents.nix table)" \
    '[.[] | $table[.]] | sort == ($allowed | sort)' >/dev/null
for client in herdr t3-code; do
  if nix eval "$@" --json .#nixosConfigurations.vm --apply \
    "vm: (vm.extendModules { modules = [ { skein.ai.clients = [ \"$client\" ]; } ]; }).config.environment.etc.\"skein/clients\".text" \
    >/dev/null 2>&1; then
    echo "FAIL  SkeinOS accepts $client"
    exit 1
  fi
done
echo "ok    only the unfree agents are allowed, and SkeinOS refuses the Mac's apps"
