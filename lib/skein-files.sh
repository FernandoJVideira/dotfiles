#!/usr/bin/env bash
# The home folder of the "skein" profile on Arch and Fedora: Skein's own files, plus linux/personal.

source "$(dirname "${BASH_SOURCE[0]}")/log.sh"
source "$(dirname "${BASH_SOURCE[0]}")/symlink.sh"
source "$(dirname "${BASH_SOURCE[0]}")/monitors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/skein-seed.sh"

# Whether the link target $1 (a path inside the checkout) is a file this profile no longer links.
_retired_dotfile() {
  case "$1" in
  common/.config/nvim/lua/plugins/claude.lua) return 1 ;;
  linux/apps/*) return 0 ;;
  common/.zshenv | common/.config/zsh/* | common/.config/tmux/* | common/.config/fastfetch/* | common/.config/nvim/*) return 0 ;;
  common/.config/skein/hooks/theme-set.d/nvchad-sync | common/.config/skein/themed/nvchad-theme.lua.tpl) return 0 ;;
  common/.local/bin/starship-theme-sync) return 0 ;;
  linux/arch/.config/zsh/* | linux/fedora/.config/zsh/*) return 0 ;;
  linux/arch/.config/hypr/monitors.lua | linux/fedora/.config/hypr/monitors.lua) return 0 ;;
  *) return 1 ;;
  esac
}

# The layout and the scale of the monitors.lua this repository used to link ($1), put into Skein's ($2).
_carry_monitors() {
  local old="$1" new="$2" body name key value
  body="$(mktemp)"
  for name in monitors modes workspaces; do
    awk -v name="$name" '
      $0 ~ "^-- END generated: " name { on = 0 }
      on { print }
      $0 ~ "^-- BEGIN generated: " name { on = 1 }' "$old" >"$body"
    [[ ! -s $body ]] || _replace_generated_block "$new" "$name" "$body"
  done
  rm -f "$body"
  for key in gdk monitor; do
    value="$(sed -nE "s/^local (omarchy|skein)_${key}_scale = (.*)/\2/p" "$old")"
    [[ -n $value ]] || continue
    sed "s/^local skein_${key}_scale = .*/local skein_${key}_scale = $value/" "$new" >"$new.new"
    cat "$new.new" >"$new" && rm -f "$new.new"
  done
}

# Links target $2 to source $1, unless something of the owner's is there. A copy of Skein's default is not.
_link_own() {
  local source="$1" target="$2" repo="$3" skein="$4"
  if [[ -L $target ]]; then
    [[ $(readlink "$target") != "$source" ]] || return 0
    if ! is_our_link "$target" "$repo"; then
      log "Leaving $target alone: it links somewhere else"
      return 0
    fi
  elif [[ -e $target ]] && ! cmp -s "$target" "$skein/config/${target#"$HOME"/.config/}"; then
    log "Leaving $target alone: it is your own"
    return 0
  fi
  mkdir -p "${target%/*}"
  log "Linking $target -> $source"
  ln -sfn "$source" "$target"
}

# setup_skein_files <checkout> <distro folder> <skein>
setup_skein_files() {
  local repo="$1" distro="$2" skein="$3"
  local link to rel file nvim_retired=false

  if [[ ! -d $skein/config ]]; then
    log "WARNING: $skein is not a Skein checkout - left the home folder as it is."
    return 1
  fi

  # Links of earlier runs: take them out and put Skein's own file where it has one.
  while IFS= read -r -d '' link; do
    is_our_link "$link" "$repo" || continue
    to="$(readlink "$link")"
    [[ $to == "$repo"/* ]] || continue
    while [[ $to =~ ^(.*)/[^/]+/\.\./(.*)$ ]]; do to="${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"; done
    [[ ! -e $link ]] || _retired_dotfile "${to#"$repo"/}" || continue

    log "Unlinking $link (was -> $to)"
    rm -f "$link"
    rel="${link#"$HOME"/.config/}"
    [[ $rel != "$link" ]] || continue
    case "$rel" in
    nvim/* | skein/hooks/theme-set.d/nvchad-sync | skein/themed/nvchad-theme.lua.tpl) nvim_retired=true ;;
    esac
    if [[ $rel != nvim/* && -f $skein/config/$rel ]]; then
      install -m 644 "$skein/config/$rel" "$link"
      [[ $rel != hypr/monitors.lua || ! -f $to ]] || _carry_monitors "$to" "$link"
    fi
  done < <(find "$HOME/.zshenv" "$HOME"/.config/{zsh,tmux,fastfetch,nvim,kitty,hypr,skein} \
    "$HOME/.config/xdg-terminals.list" "$HOME/.local/bin" -type l -print0 2>/dev/null)

  # Skein's Neovim setup is a copy. init.lua comes last, so that the next run finishes an interrupted one.
  local nvim="$HOME/.config/nvim" nvchad="$skein/default/nvchad"
  if [[ ! -L $nvim ]] && { $nvim_retired || [[ ! -e $nvim/init.lua && ! -e $nvim/init.vim ]]; }; then
    while IFS= read -r -d '' file; do
      rel="${file#"$nvchad"/}"
      [[ -e $nvim/$rel || -L $nvim/$rel ]] && continue
      mkdir -p "$(dirname "$nvim/$rel")"
      install -m 644 "$file" "$nvim/$rel"
    done < <(find "$nvchad" -type f ! -path "$nvchad/init.lua" -print0)
    [[ -e $nvim/init.lua || -e $nvim/init.vim ]] || install -m 644 "$nvchad/init.lua" "$nvim/init.lua"
    # Written from the template this repository had, which Skein's setup cannot load.
    file="$nvim/lua/themes/skein.lua"
    if $nvim_retired && [[ -f $file && ! -L $file ]] && ! grep -q 'skein:nvchad-theme-loader' "$file"; then
      install -m 644 "$nvchad/lua/themes/skein.lua" "$file"
    fi
  fi

  if [[ ! -e $HOME/.zshrc && ! -L $HOME/.zshrc ]]; then
    install -m 644 "$skein/default/zshrc" "$HOME/.zshrc"
  elif ! grep -q 'skein/default/zsh' "$HOME/.zshrc" 2>/dev/null; then
    log "WARNING: ~/.zshrc is your own and does not load Skein's Zsh setup - see $skein/default/zshrc."
  fi

  while IFS= read -r -d '' file; do
    _link_own "$file" "$HOME/${file#"$repo"/linux/personal/}" "$repo" "$skein"
  done < <(list_dotfiles "$repo/linux/personal")
  # Also on the Mac, so it stays in common/.
  file=.config/nvim/lua/plugins/claude.lua
  _link_own "$repo/common/$file" "$HOME/$file" "$repo" "$skein"
  for file in .config/hypr/looknfeel.lua .config/hypr/autostart.lua; do
    [[ ! -f $distro/$file ]] || _link_own "$distro/$file" "$HOME/$file" "$repo" "$skein"
  done
}
