#!/usr/bin/env bash
# Run as the normal user in a fresh login after activating the VM configuration.
set -euo pipefail
cd "$HOME/Projects/dotfiles"
systemctl is-active --quiet "home-manager-$(id -un).service"

[[ $(getent passwd "$(id -un)" | cut -d: -f7) == */zsh ]] || {
  echo "FAIL  Zsh is not the login shell"
  exit 1
}
echo "ok    Zsh is the login shell"

# skein.dotfiles.enable is off unless the host turns it on
skeinZsh=
if [[ $HOME/.zshrc -ef $HOME/.local/share/skein/default/zshrc ]]; then
  skeinZsh=1
  # Skein's prompt is the current theme's
  [[ ! -e $HOME/.zshenv && ! -e $HOME/.config/starship.toml && -f $HOME/.config/skein/current/theme/starship.toml ]]
  [[ $HOME/.config/fastfetch/config.jsonc -ef $HOME/.local/share/skein/config/fastfetch/config.jsonc ]]
  [[ -f $HOME/.config/skein/branding/about.txt && ! -e $HOME/.config/fastfetch/ascii.txt ]]
  [[ $HOME/.config/tmux/tmux.conf -ef $HOME/.local/share/skein/config/tmux/tmux.conf ]]
  [[ -f $HOME/.config/nvim/init.lua && ! -L $HOME/.config/nvim/init.lua && -w $HOME/.config/nvim/init.lua ]]
  echo "ok    terminal files are Skein's, and Neovim's are a writable copy"
else
  for file in .zshenv .config/zsh/.zshrc .config/fastfetch/config.jsonc .config/fastfetch/ascii.txt \
    .config/nvim/init.lua .config/tmux/tmux.conf; do
    [[ -L "$HOME/$file" && "$HOME/$file" -ef "common/$file" ]] || {
      echo "FAIL  $file does not point into this checkout"
      exit 1
    }
  done
  echo "ok    terminal files point into the checkout"
fi

[[ "$(git config --get alias.st)" == "status --short" ]]
git st >/dev/null
if [[ -n $skeinZsh ]]; then
  # shellcheck disable=SC2016 # Zsh expands these
  zsh -i -c '[[ $SKEIN_PATH == "$HOME/.local/share/skein" && $HISTSIZE == 100000 ]]' </dev/null >/dev/null 2>&1
else
  zsh -c '[[ "$ZDOTDIR" == "$HOME/.config/zsh" && "$EDITOR" == nvim ]]'
fi
nvim --headless --clean +qa
fastfetch --config "$HOME/.config/fastfetch/config.jsonc" >/dev/null
echo "ok    Git alias, Zsh environment, clean Neovim and Fastfetch"

# Use a private server so the check never changes an existing session.
socket="vm-home-$$"
tmux -L "$socket" new-session -d
trap 'tmux -L "$socket" kill-server' EXIT
[[ "$(tmux -L "$socket" show-options -gv prefix)" == C-Space ]]
echo "ok    Tmux loaded the C-Space prefix"
