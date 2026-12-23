#!/usr/bin/env bash
# Tests for the read-only half of the Mac setup (lib/mac-bootstrap.sh): the situations a healthy Mac never
# shows. Works on a throwaway home and clone; run it on a Mac that has Nix: tests/mac-bootstrap.sh
# shellcheck disable=SC2030,SC2031 # the settings changed inside $(...) are meant to stay there
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
failed=0

# expect NAME TEXT OUTPUT / reject NAME TEXT OUTPUT
expect() { if [[ $3 == *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: no \"$2\" in:"; echo "$3"; failed=1; fi; }
reject() { if [[ $3 != *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: found \"$2\" in:"; echo "$3"; failed=1; fi; }

git clone -q "$ROOT" "$TMP/repo"
cp "$ROOT/lib/mac-bootstrap.sh" "$ROOT/lib/symlink.sh" "$TMP/repo/lib/"
cp -R "$ROOT/nix/" "$TMP/repo/nix/"
cp "$ROOT/flake.nix" "$ROOT/flake.lock" "$TMP/repo/"
# shellcheck disable=SC1091 # the same file as below
expect "another checkout path is refused" "change skein.checkout" "$(set +eu; source "$TMP/repo/lib/mac-bootstrap.sh"; set +e; git -C "$TMP/repo" add -A; mac_find_nix && mac_check_host)"
sed -i '' "s|checkout = .*|checkout = \"$TMP/repo\";|" "$TMP/repo/nix/hosts/mac.nix"
git -C "$TMP/repo" add -A
git -C "$TMP/repo" -c user.name=t -c user.email=t -c commit.gpgsign=false commit -qam test 2>/dev/null
mkdir "$TMP/home"
# shellcheck source=lib/mac-bootstrap.sh
source "$TMP/repo/lib/mac-bootstrap.sh"
set +e # the library turns it on; a failed check here must not end the run
HOME="$TMP/home"

# --- the checkout
expect "clean checkout" "no local changes" "$(mac_check_repo)"
# a file that differs only before its clean filter is not a change
git -C "$TMP/repo" config filter.zed-ssh.clean "sed '/^LOCAL/d'"
echo "LOCAL host" >>"$TMP/repo/common/.config/zed/settings.json"
expect "filtered local data is not a change" "no local changes" "$(mac_check_repo)"
echo "# edited" >>"$TMP/repo/README.md"
echo "{ }" >"$TMP/repo/nix/extra.nix"
fake_token="ghp_$(printf 'a%.0s' {1..36})"
echo "$fake_token" >>"$TMP/repo/docs/guide.md"
out="$(mac_check_repo)"
expect "local change is reported" "README.md" "$out"
expect "untracked .nix file is reported" "nix/extra.nix" "$out"
expect "secret is found" "docs/guide.md" "$out"
reject "secret is not printed" "$fake_token" "$out"

# --- files that linking would replace
out="$(mac_replaced_files)"
expect "empty home: nothing replaced" "" "$out"
[[ -z $out ]] || { echo "FAIL  empty home lists files"; failed=1; }
mkdir -p "$HOME/.claude/hooks" "$HOME/.config/mise/conf.d"
echo mine >"$HOME/.claude/hooks/brain-lib.sh"
echo mine >"$HOME/.config/mise/conf.d/dotfiles.toml"
cp "$TMP/repo/common/.claude/hooks/brain-end.sh" "$HOME/.claude/hooks/brain-end.sh"
# Home Manager links all of these now, so the exclude list is emptied to see the check itself work
out="$(MAC_EXCLUDES=(".config/mise"); mac_replaced_files)"
expect "own file is listed" "$HOME/.claude/hooks/brain-lib.sh" "$out"
reject "identical file is not listed" "brain-end.sh" "$out"
reject "the mise list is left out" "mise" "$out"
mkdir -p "$HOME/.config/tmux" "$HOME/.config/zsh" "$HOME/.config/nvim" "$HOME/.config/kitty" "$HOME/.config/skein/themed" "$HOME/.config/fastfetch" \
  "$HOME/.config/hyprspace" "$HOME/.config/sketchybar" "$HOME/.config/spicetify/Themes/skein" \
  "$HOME/.config/herdr" "$HOME/.config/zed" "$HOME/.local/bin" "$HOME/.hammerspoon" "$HOME/.ssh/config.d" \
  "$HOME/.agents" "$HOME/.claude/skills/teacher"
echo mine >"$HOME/.agents/AGENTS.md"
echo mine >"$HOME/.claude/CLAUDE.md"
echo mine >"$HOME/.claude/skills/teacher/SKILL.md"
echo mine >"$HOME/.local/bin/theme"
echo mine >"$HOME/.local/bin/hdev"
echo mine >"$HOME/.hammerspoon/init.lua"
echo mine >"$HOME/.ssh/config.d/gitea.conf"
echo mine >"$HOME/.config/kitty/kitty.conf"
echo mine >"$HOME/.config/fastfetch/config.jsonc"
echo mine >"$HOME/.config/hyprspace/config.toml"
echo mine >"$HOME/.config/sketchybar/sketchybarrc"
echo mine >"$HOME/.config/spicetify/Themes/skein/user.css"
echo mine >"$HOME/.config/herdr/config.base.toml"
echo mine >"$HOME/.config/zed/settings.json"
echo mine >"$HOME/.config/skein/themed/macos-colors.sh.tpl"
echo mine >"$HOME/.config/nvim/init.lua"
echo mine | tee "$HOME/.config/tmux/tmux.conf" "$HOME/.config/zsh/.zshrc" >"$HOME/.config/zsh/aliases.macos.zsh"
out="$(mac_replaced_files)"
reject "Home Manager's links are left out: Tmux" "tmux" "$out"
reject "Home Manager's links are left out: Zsh" "zsh" "$out"
reject "Home Manager's links are left out: Neovim" "nvim" "$out"
reject "Home Manager's links are left out: Kitty" "kitty" "$out"
reject "Home Manager's links are left out: Fastfetch" "fastfetch" "$out"
reject "Home Manager's links are left out: Hyprspace" "hyprspace" "$out"
reject "Home Manager's links are left out: SketchyBar" "sketchybar" "$out"
reject "Home Manager's links are left out: Spicetify" "spicetify" "$out"
reject "Home Manager's links are left out: Herdr" "herdr" "$out"
reject "Home Manager's links are left out: Zed" ".config/zed" "$out"
reject "Home Manager's links are left out: scripts" ".local/bin" "$out"
reject "Home Manager's links are left out: Hammerspoon" "hammerspoon" "$out"
reject "Home Manager's links are left out: SSH hosts" "config.d" "$out"
reject "Home Manager's links are left out: AGENTS.md" ".agents" "$out"
reject "Home Manager's links are left out: CLAUDE.md" "CLAUDE.md" "$out"
reject "Home Manager's links are left out: hooks" "brain-" "$out"
reject "Home Manager's links are left out: skills" "skills" "$out"
reject "Home Manager's links are left out: the theme" "macos-colors.sh.tpl" "$out"

# --- plan without Nix
expect "plan without Nix installs it" "Install Lix" "$(mac_show_plan)"
expect "the plan says what happens to Claude's settings" "Claude's hooks and settings" "$(mac_show_plan)"
out="$(mac_find_nix() { return 1; }; mac_check_host)"
expect "host waits for Nix" "once Nix is installed" "$out"

# --- against a real build
mac_find_nix || { echo "no Nix here: the build tests were skipped"; exit "$failed"; }
rm "$TMP/repo/nix/extra.nix"
git -C "$TMP/repo" checkout -q .
expect "wrong user is refused" "but you are someone" "$(id() { echo someone; }; mac_check_host)"
expect "the choices are shown" "AI integration:" "$(mac_check_host)"
expect "unknown host is refused" "no Mac called nope" "$(mac_host=nope; mac_check_host)"
mac_check_host >/dev/null
mkdir -p "$HOME/.config/git"
echo "[user]" >"$HOME/.config/git/config"
# set -e by hand: bash drops it inside $(...), and bootstrap.sh runs with it
out="$(set -e; MAC_RUNNING="$TMP/none"; MAC_BREW="$TMP/none"; mac_preview 2>&1)"
expect "new Mac: packages" "+ ripgrep-" "$out"
expect "new Mac: size of the install" "total size" "$out"
expect "new Mac: services" "+ org.nixos.nix-daemon (system)" "$out"
expect "new Mac: apps" "hyprspace" "$out"
expect "new Mac: way back" "nix-installer uninstall" "$out"
expect "own Tmux config is in the way" "$HOME/.config/tmux/tmux.conf" "$out"
expect "own Zsh config is in the way" "$HOME/.config/zsh/.zshrc" "$out"
expect "own Neovim config is in the way" "$HOME/.config/nvim/init.lua" "$out"
expect "own Kitty config is in the way" "$HOME/.config/kitty/kitty.conf" "$out"
expect "own Fastfetch config is in the way" "$HOME/.config/fastfetch/config.jsonc" "$out"
expect "own Hyprspace config is in the way" "$HOME/.config/hyprspace/config.toml" "$out"
expect "own SketchyBar config is in the way" "$HOME/.config/sketchybar/sketchybarrc" "$out"
expect "own Spicetify theme is in the way" "$HOME/.config/spicetify/Themes/skein/user.css" "$out"
expect "own Herdr config is in the way" "$HOME/.config/herdr/config.base.toml" "$out"
expect "own Zed settings are in the way" "$HOME/.config/zed/settings.json" "$out"
expect "own theme command is in the way" "$HOME/.local/bin/theme" "$out"
expect "own script is in the way" "$HOME/.local/bin/hdev" "$out"
expect "own Hammerspoon config is in the way" "$HOME/.hammerspoon/init.lua" "$out"
expect "own SSH host is in the way" "$HOME/.ssh/config.d/gitea.conf" "$out"
expect "own AGENTS.md is in the way" "$HOME/.agents/AGENTS.md" "$out"
expect "own CLAUDE.md is in the way" "$HOME/.claude/CLAUDE.md" "$out"
expect "own hook with the same name is in the way" "$HOME/.claude/hooks/brain-lib.sh" "$out"
expect "own skill with the same name is in the way" "$HOME/.claude/skills/teacher/SKILL.md" "$out"
expect "own theme template is in the way" "$HOME/.config/skein/themed/macos-colors.sh.tpl" "$out"
expect "flake check runs" "nix flake check" "$out"
expect "file in Home Manager's way" "$HOME/.config/git/config" "$out"

# shellcheck disable=SC2016
printf '#!/bin/sh\n[ "$1" = list ] && exit 0\necho "Would uninstall casks: cowsay"; exit 1\n' >"$TMP/brew"
chmod +x "$TMP/brew"
out="$(set -e; MAC_BREW="$TMP/brew"; mac_preview 2>&1; mac_summary)" || true # a blocker makes it fail
if grep -q 'cleanup = "check"' "$TMP/repo/nix/homebrew.nix"; then
  expect "undeclared Homebrew package blocks" "cowsay" "$out"
  expect "a blocker reaches the summary" "to fix first" "$out"
else
  echo "skip  the committed nix/homebrew.nix does not use cleanup = \"check\" yet"
fi

# --- an app that is already there without Homebrew
mkdir -p "$TMP/apps/Zed.app"
if [[ -x $MAC_BREW ]]; then
  out="$(MAC_APPS="$TMP/apps"; mac_app_conflicts $'zed\nspotify')"
  expect "manually installed app is noticed" "Zed.app" "$out"
  reject "absent app is not" "Spotify" "$out"
fi

ln -s "$(readlink "$MAC_RUNNING")" "$TMP/running"
ln -s /nix/store "$TMP/profile"
expect "unfinished switch is noticed" "did not finish" "$(MAC_RUNNING="$TMP/running"; MAC_PROFILE="$TMP/profile"; mac_check_tools)"

exit "$failed"
