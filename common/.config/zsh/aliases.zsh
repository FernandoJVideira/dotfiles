# Better ls
alias ls='eza --icons=always'

# Detailed listing
alias ll='eza -lh --icons --git'

# Detailed listing including hidden files
alias la='eza -lah --icons --git'

# Tree view
alias tree='eza --tree --icons'

# Reuse ls completions for eza (avoids defining a separate completion function)
compdef eza=ls

# Better cat
alias cat='bat'

# =========================================================
# Core utilities
# =========================================================

alias grep='rg --color=auto'
alias diff='diff --color=auto'
alias df='df -h'
alias sz='source ~/.config/zsh/.zshrc'

# switch: applies this checkout. On a Mac, bootstrap.sh shows the dry run and asks before the switch; on Linux it is the installer.
_dotfiles=${${(%):-%x}:A:h:h:h:h} # the checkout, through this file's link
function switch { "$_dotfiles/bootstrap.sh" "$@" }
alias ssh='TERM=xterm-256color ssh'
alias h='hdev'
alias hs='herdr server stop'

# Local IP (Grabs all active local inet addresses, ignoring localhost)
alias ip="ifconfig | grep 'inet ' | grep -v 127.0.0.1 | awk '{print \$2}'"

# Public IP (Silently curls a reliable IP echo service and adds a newline so your prompt doesn't break)
alias myip="curl -s ifconfig.me; echo"

# =========================================================
# Navigation
# =========================================================

alias -- -='cd -'  # -- prevents - being parsed as a flag; cd - jumps to previous directory

lf() { # zsh follow lf navigation
    tmp=$(mktemp)
    command lf -last-dir-path="$tmp" "$@"
    if [ -f "$tmp" ]; then
        dir=$(cat "$tmp")
        rm -f "$tmp"
        [ -d "$dir" ] && [ "$dir" != "$(pwd)" ] && cd "$dir"
    fi
}

alias c='clear'
alias j='z'

# =========================================================
# Editor
# =========================================================

alias vim='nvim'
alias zd='zed .'

# =========================================================
# Git
# =========================================================

alias glog='PAGER="less -F -X" git log'                              # -F quit if one screen, -X no clear on exit
alias gadog='PAGER="less -F -X" git log --all --decorate --oneline --graph'
