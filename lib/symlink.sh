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

    find "$dir" -type f -not -name "install.sh" -not -name "configure-monitors.sh" -not -name ".DS_Store" ${excludes[@]+"${excludes[@]}"} -print0
}

# Moves the file $1 to a free name beside it. The name ends in .bak, so that nothing loads it by its extension;
# Skein runs every file of a hooks folder except *.sample.
_keep_file(){

    local target="$1" suffix="" n=1 backup
    [[ $target != */hooks/*.d/* ]] || suffix=.sample
    backup="$target.bak$suffix"
    while [[ -e $backup || -L $backup ]]; do
        backup="$target.bak.$((n++))$suffix"
    done
    log "Keeping your $target as $backup"
    mv "$target" "$backup"
}

symlink_dotfiles(){

    local dir="$1"
    local file

    while IFS= read -r -d '' file; do
        local relative_path="${file#"$dir"/}"
        local target="$HOME/$relative_path"

        mkdir -p "$(dirname "$target")"

        if [[ -f $target && ! -L $target ]] && ! cmp -s "$target" "$file"; then
            _keep_file "$target"
        fi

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

# Whether the link $1 is one of ours: it points into the checkout $2, or it is broken and points at the shared
# files of a checkout that has since moved. A link that works and points elsewhere is the user's.
is_our_link(){

    local to
    to="$(readlink "$1")"
    [[ $to == "$2"/* ]] || [[ ! -e "$1" && ( $to == */common/.claude/skills/* || $to == */common/.agents/* || $to == */linux/*/.claude/skills/* ) ]]
}

# Whether everything in folder $1, apart from folders, is a link of ours (see is_our_link).
only_links_into(){

    local entry entries

    entries="$(find "$1" ! -type d)" || return 1
    [[ -n $entries ]] || return 0
    while IFS= read -r entry; do
        [[ -L "$entry" ]] && is_our_link "$entry" "$2" || return 1
    done <<<"$entries"
}

# One link per skill folder of $1, in ~/.agents/skills and ~/.claude/skills. $2 is the checkout: a link of ours,
# or a folder that only holds such links, is replaced (see is_our_link). Anything else is the user's and is left alone.
link_skills(){

    local source="$1" checkout="$2"
    local dir skill target

    for dir in "$HOME/.agents/skills" "$HOME/.claude/skills"; do
        # Writing through a linked folder would put links wherever it points.
        if [[ -L "$dir" ]]; then
            log "Leaving $dir alone: it is a link, so no skills were added to it"
            continue
        fi
        mkdir -p "$dir"

        for skill in "$source"/*/; do
            skill="${skill%/}"
            target="$dir/${skill##*/}"

            if [[ -L "$target" ]]; then
                [[ "$(readlink "$target")" != "$skill" ]] || continue
                if ! is_our_link "$target" "$checkout"; then
                    log "Leaving $target alone: it links somewhere else"
                    continue
                fi
                rm "$target"
            elif [[ -d "$target" ]] && only_links_into "$target" "$checkout"; then
                find "$target" -type l -delete
                find "$target" -depth -type d -empty -delete
            elif [[ -e "$target" ]]; then
                log "Leaving $target alone: it holds files of your own"
                continue
            fi

            log "Linking $target -> $skill"
            ln -s "$skill" "$target"
        done
    done
}

# ~/.codex/AGENTS.md -> $1, only on a machine with Codex and without an AGENTS.md of the user's own.
link_codex_instructions(){

    local source="$1" checkout="$2"
    local target="$HOME/.codex/AGENTS.md"

    [[ -d "$HOME/.codex" ]] || return 0
    if [[ -L "$target" ]]; then
        [[ "$(readlink "$target")" != "$source" ]] || return 0
        if ! is_our_link "$target" "$checkout"; then
            log "Leaving $target alone: it links somewhere else"
            return 0
        fi
    elif [[ -e "$target" ]]; then
        log "Leaving $target alone: it is your own, so Codex does not get the shared instructions"
        return 0
    fi

    log "Linking $target -> $source"
    ln -sfn "$source" "$target"
}
