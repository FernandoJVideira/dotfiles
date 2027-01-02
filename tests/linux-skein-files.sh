#!/usr/bin/env bash
# What the Arch and Fedora installers leave in the home folder, with Skein and with the apps profile. Runs the
# installers' own linking lines against a copy of this repository, in throwaway homes, each twice. The computer
# with the earlier links is built from the commit before the change.
# Run: tests/linux-skein-files.sh [skein folder]   (without one, a small stand-in for Skein is used)
set -uo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
before_commit=bd31c4f
tmp="$(mktemp -d)"
tmp="$(cd "$tmp" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
checkout="$tmp/checkout"
skein="$tmp/skein"
failed=0

check() { # check LABEL TEST...
  local label="$1"
  shift
  if "$@"; then echo "ok    $label"; else echo "FAIL  $label"; failed=1; fi
}
links_to() { [[ -L $1 && $(readlink "$1") == "$2" ]]; }
own_copy() { [[ -f $1 && ! -L $1 ]] && cmp -s "$1" "$2"; }
holds() { [[ -f $1 ]] && grep -qF -- "$2" "$1"; }
snapshot() {
  (cd "$HOME" && find . -type l | sort | while read -r f; do echo "$f -> $(readlink "$f")"; done
    find . -type f -exec cksum {} + | sort -k3)
}
dangling() { (cd "$HOME" && find . -type l ! -exec test -e {} \; -print); }

# The repository as it is now, or as it was.
new_checkout() {
  rm -rf "$checkout" && mkdir -p "$checkout"
  (cd "$repo" && git ls-files -z common lib linux | while IFS= read -r -d '' f; do
    if [[ -e $f ]]; then printf '%s\0' "$f"; fi
  done | tar --null -T - -cf -) | tar -xf - -C "$checkout"
}
old_checkout() {
  rm -rf "$checkout" && mkdir -p "$checkout"
  git -C "$repo" archive "$before_commit" common lib linux | tar -xf - -C "$checkout"
  # The commit address was changed on purpose since then.
  cp "$repo/linux/common/.gitconfig" "$checkout/linux/common/.gitconfig"
}

if [[ -n ${1:-} ]]; then
  mkdir -p "$skein" && cp -R "$1/config" "$1/default" "$1/libexec" "$1/icon.txt" "$skein/"
else
  mkdir -p "$skein"/{libexec,default/hypr/toggles,default/nvchad/lua/{plugins,themes}} \
    "$skein"/config/{hypr,kitty,tmux,fastfetch}
  for f in hypr/{hyprland,input,looknfeel,autostart,bindings}.lua kitty/kitty.conf tmux/tmux.conf fastfetch/config.jsonc \
    xdg-terminals.list; do
    echo "Skein's $f" >"$skein/config/$f"
  done
  cat >"$skein/config/hypr/monitors.lua" <<'LUA'
local skein_gdk_scale = 1
local skein_monitor_scale = 1
-- BEGIN generated: monitors (skein-monitors-set)
local configured_positions = {}
-- END generated: monitors
-- BEGIN generated: modes (skein-monitors-set)
local configured_modes = {}
-- END generated: modes
-- BEGIN generated: workspaces (skein-monitors-set)
-- END generated: workspaces
LUA
  echo '. ~/.local/share/skein/default/zsh/rc' >"$skein/default/zshrc"
  for f in init.lua lazy-lock.json lua/plugins/init.lua; do echo "Skein's $f" >"$skein/default/nvchad/$f"; done
  echo '-- skein:nvchad-theme-loader' >"$skein/default/nvchad/lua/themes/skein.lua"
  echo 'caps super' >"$skein/default/hypr/toggles/caps-key-super.lua"
  echo "Skein's icon" >"$skein/icon.txt"
fi

# Stand-ins: the font is installed, and Skein's font command only says that it ran.
mkdir -p "$tmp/bin"
printf '#!/bin/sh\necho "DankMono.ttf: Dank Mono"\n' >"$tmp/bin/fc-list"
# shellcheck disable=SC2016
printf '#!/bin/sh\necho "$*" >>"$HOME/font-set.log"\n' >"$skein/libexec/skein-font-set"
chmod +x "$tmp/bin/fc-list" "$skein/libexec/skein-font-set"
export PATH="$tmp/bin:$PATH"

# What Skein's installer leaves on a computer.
skein_home() {
  mkdir -p "$HOME/.config/skein/branding"
  cp -R "$skein/config/." "$HOME/.config/"
  cp "$skein/icon.txt" "$HOME/.config/skein/branding/about.txt"
}

# The installer's own lines: install_new <distro> <apps: true or false>
install_new() {
  local distro="$checkout/linux/$1" lines common
  lines="$(sed -n '/^distro_excl=/,/^# Monitor layout/p' "$distro/install.sh")"
  # shellcheck disable=SC2016
  common="$(sed -n '/^excl=/,/^symlink_dotfiles "\$SCRIPT_DIR"/p' "$checkout/common/install.sh")"
  [[ -n $lines && -n $common ]] || return 1
  SKEIN_DIR="$skein" bash -c '
    set -euo pipefail
    SCRIPT_DIR="$1"
    for lib in symlink log skein-files; do source "$4/lib/$lib.sh"; done
    eval "is_apps_profile() { $5; }"
    eval "$2"
    SCRIPT_DIR="$4/common"
    eval "$3"
    is_apps_profile || { seed_skein_logo "$SKEIN_DIR" "$4/common/.config/fastfetch/ascii.txt"; seed_skein_settings "$SKEIN_DIR"; }
  ' _ "$distro" "$lines" "$common" "$checkout" "$2" >"$tmp/log" 2>&1 || { cat "$tmp/log"; return 1; }
}
install_old() { # install_old <distro> <apps>
  local distro="$checkout/linux/$1" lines
  # shellcheck disable=SC2016
  lines="$(sed -n '/^distro_excl=/,/^symlink_dotfiles "\$SCRIPT_DIR\/..\/common"/p' "$distro/install.sh")"
  [[ -n $lines ]] || return 1
  bash -c '
    set -eo pipefail
    SCRIPT_DIR="$1"
    source "$3/lib/symlink.sh"
    eval "is_apps_profile() { $4; }"
    eval "$2"
    symlink_dotfiles "$3/common" .agents/skills
  ' _ "$distro" "$lines" "$checkout" "$2" >/dev/null 2>&1
}

common_links() { # links into common/ that the skein profile must not have
  (cd "$HOME" && find . -type l | while read -r f; do
    case "$(readlink "$f")" in
    */common/.zshenv | */common/.config/zsh/* | */common/.config/tmux/* | */common/.config/fastfetch/*) echo "$f" ;;
    */common/.config/nvim/*) [[ $f == ./.config/nvim/lua/plugins/claude.lua ]] || echo "$f" ;;
    esac
  done)
}

# skein_profile <distro> <label>: what every computer with Skein and no files of its own ends up with.
skein_profile() {
  local distro="$1" label="$2" personal="$checkout/linux/personal" f name
  for f in .zshenv .zshrc.d/personal.zsh .config/kitty/personal.conf .config/tmux/personal.conf \
    .config/nvim/lua/plugins/herdr.lua; do
    check "$label: $f is the personal one" links_to "$HOME/$f" "$personal/$f"
  done
  check "$label: claude.lua is the shared one" links_to "$HOME/.config/nvim/lua/plugins/claude.lua" \
    "$checkout/common/.config/nvim/lua/plugins/claude.lua"
  for f in hypr/hyprland.lua hypr/input.lua kitty/kitty.conf tmux/tmux.conf fastfetch/config.jsonc; do
    check "$label: $f is Skein's" own_copy "$HOME/.config/$f" "$skein/config/$f"
  done
  for name in looknfeel autostart; do
    if [[ $distro == fedora ]]; then
      check "$label: $name.lua is the personal one" links_to "$HOME/.config/hypr/$name.lua" \
        "$checkout/linux/fedora/.config/hypr/$name.lua"
    else
      check "$label: $name.lua is Skein's" own_copy "$HOME/.config/hypr/$name.lua" "$skein/config/hypr/$name.lua"
    fi
  done
  check "$label: Skein's whole Neovim setup is there" [ -z "$(cd "$skein/default/nvchad" && find . -type f | while read -r f; do
    [[ -f $HOME/.config/nvim/$f && ! -L $HOME/.config/nvim/$f ]] || echo "$f"
  done)" ]
  check "$label: and only the two plugins are links in it" [ "$(find "$HOME/.config/nvim" -type l | wc -l)" -eq 2 ]
  check "$label: ~/.zshrc loads Skein's setup" holds "$HOME/.zshrc" skein/default/zsh
  check "$label: nothing shared is linked" [ -z "$(common_links)" ]
  check "$label: no link is broken" [ -z "$(dangling)" ]
  check "$label: Fastfetch has the picture" own_copy "$HOME/.config/skein/branding/about.txt" "$checkout/common/.config/fastfetch/ascii.txt"
  check "$label: Vim keys are on" [ -f "$HOME/.local/state/skein/toggles/zsh-vi-mode" ]
  check "$label: Caps Lock is Super" own_copy "$HOME/.local/state/skein/toggles/hypr/caps-key-super.lua" \
    "$skein/default/hypr/toggles/caps-key-super.lua"
  check "$label: the font was set once" [ "$(cat "$HOME/font-set.log")" = "Dank Mono" ]
}

twice() { # twice <distro> <apps> <label>
  local before
  check "$3: the installer runs" install_new "$1" "$2"
  before="$(snapshot)"
  check "$3: and runs again" install_new "$1" "$2"
  check "$3: which changes nothing" [ "$(snapshot)" = "$before" ]
}

for distro in arch fedora; do
  export HOME="$tmp/$distro-new"
  new_checkout
  skein_home
  twice "$distro" false "$distro, new computer"
  skein_profile "$distro" "$distro, new computer"

  # A choice made in Settings afterwards stays.
  rm "$HOME/.local/state/skein/toggles/zsh-vi-mode"
  echo mine >"$HOME/.config/skein/branding/about.txt"
  install_new "$distro" false
  check "$distro: Vim keys turned off stay off" [ ! -e "$HOME/.local/state/skein/toggles/zsh-vi-mode" ]
  check "$distro: a picture chosen later stays" holds "$HOME/.config/skein/branding/about.txt" mine

  export HOME="$tmp/$distro-linked"
  old_checkout
  skein_home
  mkdir -p "$HOME/.local/state/zsh" "$HOME/.config/nvim/lua/themes"
  echo 'a command' >"$HOME/.local/state/zsh/history"
  check "$distro: the earlier links are made" install_old "$distro" false
  check "$distro: and are there" [ -L "$HOME/.config/hypr/monitors.lua" ]
  echo 'generated from the earlier template' >"$HOME/.config/nvim/lua/themes/skein.lua"
  new_checkout
  twice "$distro" false "$distro, earlier links"
  skein_profile "$distro" "$distro, earlier links"
  monitors="$HOME/.config/hypr/monitors.lua"
  check "$distro, earlier links: monitors.lua is a real file" [ -f "$monitors" -a ! -L "$monitors" ]
  check "$distro, earlier links: with the layout" holds "$monitors" '["DP-1"] = "0x0"'
  check "$distro, earlier links: and the workspaces" holds "$monitors" 'monitor = "HDMI-A-1"'
  scale="$(sed -n 's/^local omarchy_monitor_scale = //p' "$checkout/linux/$distro/.config/hypr/monitors.lua")"
  check "$distro, earlier links: and the scale" holds "$monitors" "local skein_monitor_scale = $scale"
  check "$distro, earlier links: the history stays" holds "$HOME/.local/state/zsh/history" 'a command'
  check "$distro, earlier links: the theme file of Neovim is Skein's" own_copy "$HOME/.config/nvim/lua/themes/skein.lua" \
    "$skein/default/nvchad/lua/themes/skein.lua"
  check "$distro, earlier links: capslock-mode is gone" [ ! -e "$HOME/.local/bin/capslock-mode" -a ! -L "$HOME/.local/bin/capslock-mode" ]

  export HOME="$tmp/$distro-own"
  new_checkout
  skein_home
  mkdir -p "$HOME/.zshrc.d" "$HOME/.config/nvim" "$HOME/elsewhere"
  own=(.zshrc .zshenv .config/kitty/kitty.conf .config/hypr/looknfeel.lua .config/hypr/input.lua .config/kitty/personal.conf .config/nvim/init.lua
    .config/skein/branding/about.txt)
  for f in "${own[@]}"; do echo mine >"$HOME/$f"; done
  echo mine >"$HOME/elsewhere/tmux.conf"
  ln -sf "$HOME/elsewhere/tmux.conf" "$HOME/.config/tmux/personal.conf"
  twice "$distro" false "$distro, own files"
  for f in "${own[@]}"; do check "$distro, own files: $f is kept" own_copy "$HOME/$f" <(echo mine); done
  check "$distro, own files: a link elsewhere is kept" links_to "$HOME/.config/tmux/personal.conf" "$HOME/elsewhere/tmux.conf"
  check "$distro, own files: their Neovim setup gets no Skein files" [ ! -e "$HOME/.config/nvim/lazy-lock.json" ]

  # From apps to skein.
  export HOME="$tmp/$distro-to-skein"
  mkdir -p "$HOME"
  new_checkout
  install_new "$distro" true
  check "$distro, apps to skein: apps links its kitty.conf" links_to "$HOME/.config/kitty/kitty.conf" \
    "$checkout/linux/$distro/../apps/.config/kitty/kitty.conf"
  twice "$distro" false "$distro, apps to skein"
  check "$distro, apps to skein: kitty.conf is Skein's" own_copy "$HOME/.config/kitty/kitty.conf" "$skein/config/kitty/kitty.conf"

  # From skein to apps, with files of Skein's that were edited.
  export HOME="$tmp/$distro-switch"
  new_checkout
  skein_home
  install_new "$distro" false
  conf="$HOME/.config/tmux/tmux.conf"
  hook="$HOME/.config/skein/hooks/theme-set.d/herdr-sync"
  echo edited >"$conf"
  echo earlier >"$conf.bak"
  mkdir -p "${hook%/*}" && rm -f "$hook" && echo edited >"$hook"
  twice "$distro" true "$distro, skein to apps"
  check "$distro, skein to apps: the edit is kept" own_copy "$conf.bak.1" <(echo edited)
  check "$distro, skein to apps: the earlier backup stays" own_copy "$conf.bak" <(echo earlier)
  check "$distro, skein to apps: the link is in place" links_to "$conf" "$checkout/common/.config/tmux/tmux.conf"
  check "$distro, skein to apps: a hook's backup is one Skein does not run" own_copy "$hook.bak.sample" <(echo edited)

  # The apps profile: the same files as before the change, with the same content.
  # Skill folders are link_skills' work (tests/skill-links.sh), and the earlier lines here stop before it.
  apps_files() { (cd "$HOME" && find . -type l ! -path '*/skills/*' | sort | while read -r f; do echo "$f $(cksum <"$f")"; done); }
  export HOME="$tmp/$distro-apps-before"
  mkdir -p "$HOME"
  old_checkout
  install_old "$distro" true
  expected="$(apps_files)"
  export HOME="$tmp/$distro-apps"
  mkdir -p "$HOME"
  install_old "$distro" true
  new_checkout
  twice "$distro" true "$distro, apps"
  check "$distro, apps: the same files as before" diff <(echo "$expected") <(apps_files)
  check "$distro, apps: no link is broken" [ -z "$(dangling)" ]
done

# Without fc-list the font waits; Vim keys and Caps Lock are not set again.
mkdir -p "$tmp/nofc"
for f in mkdir touch rm install grep; do ln -s "$(command -v "$f")" "$tmp/nofc/$f"; done
seed() { "$BASH" "$repo/lib/skein-seed.sh" seed_skein_settings "$skein" >/dev/null 2>&1; }
export HOME="$tmp/no-fc-list"
mkdir -p "$HOME"
check "without fc-list the seeding succeeds" env PATH="$tmp/nofc" "$BASH" "$repo/lib/skein-seed.sh" seed_skein_settings "$skein"
check "without fc-list: Vim keys are on" [ -f "$HOME/.local/state/skein/toggles/zsh-vi-mode" ]
rm "$HOME/.local/state/skein/toggles/zsh-vi-mode" "$HOME/.local/state/skein/toggles/hypr/caps-key-super.lua"
seed
seed
check "once fc-list is there, the font is set once" [ "$(cat "$HOME/font-set.log")" = "Dank Mono" ]
check "and Vim keys stay off" [ ! -e "$HOME/.local/state/skein/toggles/zsh-vi-mode" ]
check "and Caps Lock stays" [ ! -e "$HOME/.local/state/skein/toggles/hypr/caps-key-super.lua" ]
export HOME="$tmp/no-font"
mkdir -p "$HOME" "$tmp/otherfont"
printf '#!/bin/sh\necho Other\n' >"$tmp/otherfont/fc-list"
chmod +x "$tmp/otherfont/fc-list"
PATH="$tmp/otherfont:$PATH" seed
seed
check "a font that was not installed is not retried" [ ! -e "$HOME/font-set.log" ]

# The monitor layout goes into the real file, and one saved in Settings stays.
export HOME="$tmp/monitors"
mkdir -p "$HOME"
cp "$skein/config/hypr/monitors.lua" "$HOME/monitors.lua"
layout() { bash -c 'source "$1/lib/monitors.sh" && sync_hypr_monitors "$HOME/monitors.lua" "$(printf "DP-9\t1920\t1080\t60\t1\t")"' _ "$repo" >/dev/null; }
layout
check "the detected layout is written" holds "$HOME/monitors.lua" '["DP-9"] = "0x0"'
sed 's/^local configured_positions = {$/-- saved in Settings > Display\
&\
  ["MINE"] = "0x0",/' "$HOME/monitors.lua" >"$HOME/saved" && cp "$HOME/saved" "$HOME/monitors.lua"
layout
check "a layout saved in Settings > Display stays" own_copy "$HOME/monitors.lua" "$HOME/saved"
exit "$failed"
