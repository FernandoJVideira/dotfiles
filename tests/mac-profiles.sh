#!/usr/bin/env bash
# Tests for the choices in nix/options.nix: every profile with the AI integration off and on. Evaluates them,
# and builds only the small glass add-on; nothing is installed. Run it on a Mac that has Nix: tests/mac-profiles.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
failed=0

# names PROFILE AI CLIENTS: every package, formula, app, linked file and launchd job (as launchd:NAME)
# of that choice, one per line
names() {
  nix --extra-experimental-features 'nix-command flakes' eval --no-write-lock-file --raw .#darwinConfigurations.mac --apply "
    mac: let
      c = (mac.extendModules { modules = [ ({ lib, ... }: {
        skein = lib.mkForce { profile = \"$1\"; ai.enable = $2; ai.clients = [ $3 ]; };
      }) ]; }).config;
      user = c.home-manager.users.\${c.system.primaryUser};
    in
    # drvPath makes Nix evaluate the whole system, not only these lists
    builtins.seq c.system.build.toplevel.drvPath (builtins.concatStringsSep \"\n\" (
      map (p: p.pname or p.name) (user.home.packages ++ c.environment.systemPackages)
      ++ map (x: x.name) (c.homebrew.brews ++ c.homebrew.casks)
      ++ builtins.attrNames user.home.file
      ++ map (n: \"launchd:\" + n) (builtins.concatMap builtins.attrNames
        [ c.launchd.daemons c.launchd.agents c.launchd.user.agents user.launchd.agents ])))" 2>/dev/null
}

# check LABEL LIST has|lacks NAME...
check() {
  local label="$1" list="$2" want="$3" name found
  shift 3
  [[ -n $list ]] || { echo "FAIL  $label: does not evaluate"; failed=1; return; }
  for name in "$@"; do
    found=lacks
    printf '%s\n' "$list" | grep -Fxq -- "$name" && found=has
    [[ $found == "$want" ]] || { echo "FAIL  $label: $found $name"; failed=1; return; }
  done
  echo "ok    $label $want $*"
}

# local model runtimes, as Nix packages, formulas, casks and launchd jobs: never there by default
runtimes=(ollama ollama-app llama-cpp llama.cpp lmstudio lm-studio vllm local-ai localai koboldcpp
  launchd:ollama launchd:llama-cpp launchd:local-ai)

for ai in false true; do
  list="$(names minimal $ai "")"
  check "minimal, AI $ai" "$list" has kitty neovim peachlifeab/tap/hyprspace spicetify-cli
  check "minimal, AI $ai" "$list" lacks go orbstack steam claude-code herdr t3-code gopls "${runtimes[@]}"
  list="$(names work-development $ai "")"
  check "work-development, AI $ai" "$list" has kitty go orbstack
  check "work-development, AI $ai" "$list" lacks steam claude-code herdr t3-code "${runtimes[@]}"
  list="$(names gaming $ai "")"
  check "gaming, AI $ai" "$list" has kitty steam
  check "gaming, AI $ai" "$list" lacks go orbstack claude-code herdr t3-code gopls "${runtimes[@]}"
  list="$(names hybrid $ai "")"
  check "hybrid, AI $ai" "$list" has kitty go orbstack steam
  check "hybrid, AI $ai" "$list" lacks claude-code herdr t3-code "${runtimes[@]}"
done
for ai in false true; do
  check "the AI switch and its card, AI $ai" "$(names minimal $ai "")" has .local/bin/skein-ai \
    .hammerspoon/agents_card.lua .hammerspoon/agents_card.html .hammerspoon/glass.so
done
# shellcheck disable=SC2016 # the \${...} inside is Nix's
drv="$(nix --extra-experimental-features 'nix-command flakes' eval --no-write-lock-file --raw .#darwinConfigurations.mac --apply '
  mac: let c = mac.config; in builtins.head (builtins.attrNames (builtins.getContext
    "${c.home-manager.users.${c.system.primaryUser}.home.file.".hammerspoon/glass.so".source}"))' 2>/dev/null)"
out="$(nix --extra-experimental-features 'nix-command flakes' build --no-link --print-out-paths "$drv^out" 2>/dev/null)"
if /usr/bin/nm -gU "$out/glass.so" 2>/dev/null | grep -q ' _luaopen_glass$'; then
  echo "ok    the glass add-on builds and exports luaopen_glass"
else
  echo "FAIL  the glass add-on does not build, or lacks luaopen_glass"; failed=1
fi
agent_files=(.agents/AGENTS.md .codex/AGENTS.md .claude/CLAUDE.md .claude/agents/worker.md .claude/hooks/brain-start.sh .codex/hooks/brain-start.sh .claude/skills/teacher/SKILL.md .claude/skills/brain/SKILL.md .agents/skills/brain)
list="$(names hybrid false "")"
check "hybrid, AI off" "$list" lacks brain skein-core gopls "${agent_files[@]}"
check "hybrid, AI off" "$list" has .zshenv .config/zed/keymap.json .local/bin/zed-settings-save
check "hybrid, AI off" "$list" lacks .config/zed/settings.json
list="$(names hybrid true "")"
check "hybrid, AI on" "$list" has brain skein-core gopls "${agent_files[@]}"
check "hybrid, AI on" "$list" lacks .claude/skills/teacher/evals/vue-vfor-syntax/prompt.md
check "minimal, AI on" "$(names minimal true "")" has brain skein-core "${agent_files[@]}"
check "agent apps stay with AI off" "$(names minimal false '"claude-code" "herdr" "t3-code"')" has claude-code herdr t3-code
every='"agy" "claude-code" "codex" "copilot" "crush" "cursor-agent" "grok" "muse" "omp" "opencode" "pi" "herdr" "t3-code"'
packages=(antigravity-cli claude-code codex github-copilot-cli crush cursor-cli grok-build muse-code omp opencode pi-coding-agent herdr t3-code)
for ai in false true; do
  list="$(names minimal $ai "$every")"
  check "every agent app, AI $ai" "$list" has "${packages[@]}"
  check "every agent app, AI $ai" "$list" lacks "${runtimes[@]}"
done
[[ -z "$(names minimal false '"nonsense"')" ]] && echo "ok    an unknown agent app is refused" || { echo "FAIL  an unknown agent app evaluates"; failed=1; }

# /etc/skein/clients of the Mac as configured, and of an unsorted list with a name twice
clients() {
  nix --extra-experimental-features 'nix-command flakes' eval --no-write-lock-file --raw .#darwinConfigurations.mac --apply "
    mac: (mac.extendModules { modules = [ $1 ]; }).config.environment.etc.\"skein/clients\".text" 2>/dev/null
}
if [[ $(clients '') == "$(jq -r '.ai.clients | unique[]' nix/hosts/mac.json)" &&
  $(clients '({ lib, ... }: { skein.ai.clients = lib.mkForce [ "pi" "herdr" "pi" "codex" ]; })') == $'codex\nherdr\npi' ]]; then
  echo "ok    /etc/skein/clients is sorted, without duplicates"
else
  echo "FAIL  /etc/skein/clients"; failed=1
fi

# Homebrew itself: a Mac's own one is only replaced when that is asked for
for takeover in false true; do
  text="$(nix --extra-experimental-features 'nix-command flakes' eval --no-write-lock-file --raw .#darwinConfigurations.mac --apply "
    mac: (mac.extendModules { modules = [ ({ lib, ... }: { skein.takeOverHomebrew = lib.mkForce $takeover; }) ]; }).config.system.activationScripts.setup-homebrew.text" 2>/dev/null)"
  found=false
  [[ $text != *"keeping the Homebrew"* ]] || found=true
  if [[ $text == *setup-homebrew* && $found != "$takeover" ]]; then
    echo "ok    takeOverHomebrew = $takeover"
  else
    echo "FAIL  takeOverHomebrew = $takeover"; failed=1
  fi
done

[[ -z "$(names nonsense false "")" ]] && echo "ok    an unknown profile is refused" || { echo "FAIL  an unknown profile evaluates"; failed=1; }
exit "$failed"
