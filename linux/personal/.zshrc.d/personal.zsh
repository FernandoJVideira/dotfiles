# The owner's additions to Skein's Zsh setup, which sources this after its own files.
(( $+commands[rg] )) && alias grep='rg --color=auto'
alias c='clear'
(( $+commands[ifconfig] )) && alias ip="ifconfig | grep 'inet ' | grep -v 127.0.0.1 | awk '{print \$2}'"
(( $+commands[hdev] )) && alias h='hdev'
(( $+commands[herdr] )) && alias hs='herdr server stop'

# Arch and Fedora, where this file is a link into the checkout. NixOS has its own way to update.
_dotfiles=${${(%):-%x}:A:h:h:h:h}
if [[ -x $_dotfiles/bootstrap.sh && ! -e /etc/NIXOS ]]; then
  function switch { "$_dotfiles/bootstrap.sh" "$@" }
else
  unset _dotfiles
fi

if (( $+commands[zeditor] )); then
  alias zed='zeditor'
  alias zd='zed .'
fi

# This machine's own, kept out of the repository.
[[ -f ~/.config/zsh/local.zsh ]] && source ~/.config/zsh/local.zsh
