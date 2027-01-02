# The owner's environment. Skein's Zsh files set the editor, the pager and GPG_TTY.
[[ -d $HOME/go/bin ]] && export PATH="$PATH:$HOME/go/bin"
[[ -d $HOME/.spicetify ]] && export PATH="$PATH:$HOME/.spicetify"

# The hook that makes `conda activate` work runs Python, so it is loaded on first use, and without activating base.
if [[ -d $HOME/miniconda3/condabin ]]; then
  export CONDA_ROOT="$HOME/miniconda3"
  export PATH="$CONDA_ROOT/condabin:$PATH"
  conda() {
    unfunction conda
    eval "$(CONDA_AUTO_ACTIVATE=false "$CONDA_ROOT/bin/conda" shell.zsh hook)"
    conda "$@"
  }
fi

if [[ -x $HOME/.local/bin/pass-cli ]] || (( $+commands[pass-cli] )); then
  export SSH_AUTH_SOCK="$HOME/.ssh/proton-pass-agent.sock"
fi
