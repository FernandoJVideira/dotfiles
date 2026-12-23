#!/usr/bin/env bash
# SessionEnd and PreCompact: commit the vault and push it to the server in the background (see brain_push_bg).
# No model, no network wait, no notes written.
set -uo pipefail

source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/brain-lib.sh"
brain_read_input

[[ -n $(brain_field agent_id) ]] && exit 0
brain_commit
brain_push_bg
