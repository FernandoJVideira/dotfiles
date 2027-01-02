#!/usr/bin/env bash
set -euo pipefail
# Evaluates SkeinOS's test system with nix/nixos.nix added, AI off and on. Nothing is built.
# Run: tests/nixos-module.sh <skeinos folder> [skein folder]
usage="usage: tests/nixos-module.sh <skeinos folder> [skein folder]"
skeinos="$(cd "${1:?$usage}" && pwd)"
override=()
[[ -z ${2:-} ]] || override=(--override-input skein "path:$(cd "$2" && pwd)")
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# fetchGit gives the module as a flake input would: only the files Git knows, from the store.
# shellcheck disable=SC2016
nix --extra-experimental-features 'nix-command flakes' eval --impure --no-write-lock-file \
  ${override[@]+"${override[@]}"} --json "$skeinos#nixosConfigurations.vm" --apply '
  vm:
  let
    dotfiles = builtins.fetchGit "'"$repo"'";
    check = user: ai:
      let
        cfg = (vm.extendModules {
          modules = [ "${dotfiles}/nix/nixos.nix" { skein.ai.enable = ai; skein.user.name = user; } ];
        }).config;
        home = cfg.home-manager.users.${user};
        files = home.home.file;
        has = name: builtins.hasAttr name files;
        # Whether the home file holds what the file of the repository does.
        same = name: path: builtins.readFile files.${name}.source == builtins.readFile "${dotfiles}/${path}";
        contains = needle: text: builtins.length (builtins.split needle text) > 1;
        personal = [
          ".zshenv" ".zshrc.d/personal.zsh" ".config/kitty/personal.conf" ".config/tmux/personal.conf"
          ".config/nvim/lua/plugins/herdr.lua"
        ];
        skills = [
          "caveman" "coordinator" "grill-me" "grilling" "humanizer" "megacave" "ponytail" "ponytail-audit"
          "ponytail-review" "teacher" "ultracave" "vanta"
        ];
        instructions = {
          ".agents/AGENTS.md" = "common/.agents/AGENTS.md";
          ".codex/AGENTS.md" = "common/.agents/AGENTS.md";
          ".claude/CLAUDE.md" = "common/.claude/CLAUDE.md";
          ".claude/agents/worker.md" = "common/.claude/agents/worker.md";
        };
        links = builtins.concatMap (dir: map (s: "${dir}/${s}") skills) [ ".agents/skills" ".claude/skills" ];
        bindings = home.xdg.configFile.hypr.source.buildCommand;
        env = files.".zshenv".source;
      in
      assert builtins.attrNames cfg.home-manager.users == [ user ];
      assert builtins.all (name: has name && same name "linux/personal/${name}") personal;
      assert same ".config/nvim/lua/plugins/claude.lua" "common/.config/nvim/lua/plugins/claude.lua";
      assert builtins.all (needle: contains needle bindings) [
        "default[.]hypr[.]bindings[.]extra" "Google Maps" "ChatGPT" "Grok" "YouTube"
      ];
      # Skein reads ~/.zshrc, which a ZDOTDIR anywhere would hide.
      assert !(contains "ZDOTDIR" (builtins.readFile env));
      assert !(has ".config/zsh/.zshenv") && !(has ".config/zsh/.zshrc");
      assert !(home.home.sessionVariables ? ZDOTDIR) && !(cfg.environment.variables ? ZDOTDIR);
      assert contains "skein" (toString files.".zshrc".source);
      assert builtins.all (name: if ai then has name && same name instructions.${name} else !(has name))
        (builtins.attrNames instructions);
      assert builtins.all (name: has name == ai) links;
      assert !(has ".agents/skills/brain") && !(has ".claude/skills/sync");
      assert home.home.activation.dotfilesLogo.before == [ "skeinAboutLogo" ];
      # Activation has a small PATH, so what seeding and Skein'"'"'s font command call comes with it.
      assert builtins.all (p: contains (builtins.unsafeDiscardStringContext "${vm.pkgs.lib.getBin vm.pkgs.${p}}/bin")
        home.home.activation.dotfilesSkeinSettings.data)
        [ "bash" "coreutils" "fontconfig" "gnugrep" "gnused" "libnotify" "procps" ];
      assert builtins.elem "skeinKittyConfig" home.home.activation.dotfilesSkeinSettings.after;
      assert builtins.isString cfg.system.build.toplevel.drvPath;
      true;
  in
  check "dev" false && check "dev" true && check "ana" true
' >/dev/null
echo "ok    SkeinOS with this repository's module, AI off and on, and another account name"
