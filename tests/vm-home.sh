#!/usr/bin/env bash
# Run as the normal user in a fresh login after activating the VM configuration.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
systemctl is-active --quiet "home-manager-$(id -un).service"

for file in .zshenv .config/zsh/.zshrc .config/nvim/init.lua .config/tmux/tmux.conf .config/fastfetch/config.jsonc; do
  [[ -L "$HOME/$file" && "$HOME/$file" -ef "common/$file" ]] || {
    echo "FAIL  $file does not point into this checkout"
    exit 1
  }
done
echo "ok    terminal files point into the checkout"

[[ "$(git config --get alias.st)" == "status --short" ]]
git st >/dev/null
zsh -c '[[ "$ZDOTDIR" == "$HOME/.config/zsh" && "$EDITOR" == nvim ]]'
nvim --headless --clean +qa
[[ $HOME/.config/fastfetch/ascii.txt -ef $HOME/.local/share/skein/icon.txt ]]
fastfetch --config "$HOME/.config/fastfetch/config.jsonc" >/dev/null
echo "ok    Git alias, Zsh environment, clean Neovim and Fastfetch"

# Use a private server so the check never changes an existing session.
socket="vm-home-$$"
tmux -L "$socket" new-session -d
trap 'tmux -L "$socket" kill-server' EXIT
[[ "$(tmux -L "$socket" show-options -gv prefix)" == C-Space ]]
echo "ok    Tmux loaded the shared prefix"
