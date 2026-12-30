# Attribution

**Skills** by Matt Pocock, <https://github.com/mattpocock/skills>, MIT licence (`LICENSE`,
Copyright (c) 2026 Matt Pocock).

This is an **unchanged** copy of two of its skills, taken at a pinned commit:

- Commit `9169c92c5e536f285f006f878095963b4afc675e`, installed with
  `npx skills@latest add mattpocock/skills --skill=grill-me --skill=grilling`.
- `skills/productivity/grill-me/SKILL.md` (blob `3947ff9c`), in `../grill-me/`, and
  `skills/productivity/grilling/SKILL.md` (blob `692b3210`), here with the `LICENSE`.
- Not vendored: the `agents/openai.yaml` the installer adds (Codex metadata, not used by Claude Code).
- `grill-me` is the user-invoked entry point (`/grill-me`, model invocation off) and only calls `grilling`,
  which holds the interview rules.

## Updating

Rerun the install command in a scratch git repo with `-a claude-code --copy -y`, read both `SKILL.md`
files and the diff, copy them and `LICENSE` over these, compare each file's `git hash-object` with the
blobs above, and update the commit and blobs.
