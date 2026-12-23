alias ofd='open -a Finder .'

# upd: newer versions of everything, without switching to them yet. The dry run at the end shows what would
# change and prints the command that applies it.
#   upd                    Homebrew's apps and every input of the Flake
#   upd nixpkgs-unstable   Homebrew's apps and only that input
_dotfiles=${${(%):-%x}:A:h:h:h:h} # the checkout: this file, through its links, without macos/.config/zsh
function upd {
  brew update && brew upgrade \
    && nix flake update --flake "$_dotfiles" "$@" \
    && "$_dotfiles/bootstrap.sh" --dry-run
}
