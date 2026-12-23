#!/usr/bin/env bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/log.sh"

# The files of $1 that belong in the home folder, separated by NUL.
# Extra args: paths relative to $1 whose files are skipped.
list_dotfiles(){

    local dir="$1"
    shift
    local ex
    local -a excludes=()
    for ex in "$@"; do
        ex="${ex%/}"
        excludes+=(-not -path "$dir/$ex" -not -path "$dir/$ex/*")
    done

    find "$dir" -type f -not -name "install.sh" -not -name "macos-defaults.sh" -not -name "configure-monitors.sh" -not -name ".DS_Store" ${excludes[@]+"${excludes[@]}"} -print0
}

symlink_dotfiles(){

    local dir="$1"
    local file

    while IFS= read -r -d '' file; do
        local relative_path="${file#"$dir"/}"
        local target="$HOME/$relative_path"

        mkdir -p "$(dirname "$target")"

        log "Linking $target -> $file"

        ln -sf "$file" "$target"
    done < <(list_dotfiles "$@")
}

unlink_dotfiles(){

    local dir="$1"
    local file

    while IFS= read -r -d '' file; do
        local relative_path="${file#"$dir"/}"
        local target="$HOME/$relative_path"

        if [[ -L "$target" ]]; then
            log "Unlinking $target (was -> $file)"
            rm -f "$target"
        fi
    done < <(list_dotfiles "$@")
}
