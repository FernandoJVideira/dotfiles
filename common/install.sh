#!/usr/bin/env bash

set -euo pipefail

if [[ "$(uname -s)" == Darwin ]]; then
  echo "This is for Linux. On the Mac a switch links the dotfiles: see ./bootstrap.sh --help." >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/../lib/symlink.sh"
source "$SCRIPT_DIR/../lib/miniconda.sh"
source "$SCRIPT_DIR/../lib/spicetify.sh"
source "$SCRIPT_DIR/../lib/herdr.sh"
source "$SCRIPT_DIR/../lib/draft.sh"
source "$SCRIPT_DIR/../lib/brain.sh"
source "$SCRIPT_DIR/../lib/mise.sh"
source "$SCRIPT_DIR/../lib/secrets.sh"
source "$SCRIPT_DIR/../lib/claude.sh"
source "$SCRIPT_DIR/../lib/ssh.sh"
source "$SCRIPT_DIR/../lib/fonts.sh"
source "$SCRIPT_DIR/../lib/git-filters.sh"
source "$SCRIPT_DIR/../lib/profile.sh"

resolve_profile

# Clean filter that keeps Zed's ssh_connections out of the repo (see .gitattributes).
register_git_filters || log "WARNING: the zed-ssh git filter wasn't registered (see above)."

log "Symlinking shared dotfiles..."
# The skills get one link per folder instead, in both places agents look.
excl=(.agents/skills)
# With Skein, these are Skein's own files (see lib/skein-files.sh).
if ! is_apps_profile; then
  excl+=(.zshenv .config/zsh .config/tmux .config/fastfetch .config/nvim .config/skein/hooks/theme-set.d/nvchad-sync
    .config/skein/themed/nvchad-theme.lua.tpl .local/bin/starship-theme-sync)
fi
symlink_dotfiles "$SCRIPT_DIR" "${excl[@]}"
link_skills "$SCRIPT_DIR/.agents/skills" "$(dirname "$SCRIPT_DIR")"
link_codex_instructions "$SCRIPT_DIR/.agents/AGENTS.md" "$(dirname "$SCRIPT_DIR")"

# Dank Mono (gitignored fonts/, licensed) for the terminals, Zed and, on Linux, the monospace default.
install_fonts

# ~/.npmrc (and the Proton Pass token file on Linux) with a placeholder where the token goes;
# existing files are left as they are. The instructions come at the end.
create_secret_templates

# ~/.ssh/config reads ~/.ssh/config.d (just linked): the vue-ui-kit deploy key's Host block lives there
# and uses the second Proton Pass agent, the one for the Deploy vault. Non-fatal.
ensure_ssh_include || log "WARNING: ~/.ssh/config wasn't updated (see above)."
check_deploy_agent

# Dev tools (Go, Node, Java, .NET, Neovim, Herdr, Claude Code...) from the mise list just linked
# above. Before the Herdr steps below, which need herdr on the PATH. Non-fatal.
install_mise_tools || log "WARNING: the mise dev tools weren't all installed (see above) - rerun ./bootstrap.sh to retry."

# The `brain` command, built with the Go that mise just installed. The hooks below use it. Non-fatal.
install_brain || log "WARNING: the brain command wasn't built (see above) - rerun ./bootstrap.sh to retry."

# Claude Code's memory: the Brain vault, and the hooks that load a project's notes at session start
# and log what git saw at the end (the scripts were just linked into ~/.claude/hooks). Non-fatal.
create_brain_vault
install_claude_hooks || log "WARNING: the Claude hooks weren't added (see above) - rerun ./bootstrap.sh to retry."
install_skill_overrides || log "WARNING: the skill overrides weren't applied (see above)."
install_startup_settings || log "WARNING: the Claude startup settings weren't applied (see above)."
install_lsp_plugins || log "WARNING: the Claude LSP plugins weren't installed (see above) - rerun ./bootstrap.sh to retry."

# Herdr's config.toml is generated from config.base.toml plus the current theme (and replaces the
# old symlink to the repo). The plugin step below reloads it.
log "Generating Herdr's config..."
"$HOME/.local/bin/herdr-theme-sync" --no-reload || log "WARNING: Herdr's config wasn't generated (see above) - rerun ./bootstrap.sh to retry."

if [[ ! -d "$HOME/.config/tmux/plugins/tpm" ]]; then
  log "Installing tmux plugin manager (TPM)..."
  git clone https://github.com/tmux-plugins/tpm "$HOME/.config/tmux/plugins/tpm"
fi

log "Installing tmux plugins..."
"$HOME/.config/tmux/plugins/tpm/scripts/install_plugins.sh"

# Same prefix and installer on every OS, so the config in .zshenv is universal.
# Non-fatal: a flaky download shouldn't fail the rest of the dotfiles.
install_miniconda || log "WARNING: Miniconda wasn't installed (see above) - rerun ./bootstrap.sh to retry."

# Same for Spicetify (Spotify theming): one installer for every OS. Non-fatal too. The
# colors are applied by the theme-set hook (spicetify-sync), once Spotify has been started.
install_spicetify || log "WARNING: Spicetify wasn't installed (see above) - rerun ./bootstrap.sh to retry."

# Herdr's Ctrl+h/j/k/l navigation plugin; after the symlinks above, since config.toml (with its
# bindings) is one of them, and non-fatal like the rest.
install_herdr_plugins || log "WARNING: the Herdr navigation plugin wasn't installed (see above) - rerun ./bootstrap.sh to retry."

# My draft scaffolding CLI, latest release; also non-fatal. Rerunning updates it.
install_draft || log "WARNING: draft wasn't installed (see above) - rerun ./bootstrap.sh to retry."

log "common/install.sh complete."

# bootstrap.sh prints this itself, after the OS installer has finished
[[ -n ${DOTFILES_BOOTSTRAP:-} ]] || print_secret_instructions
