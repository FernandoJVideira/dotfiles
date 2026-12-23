# Attribution

**Ponytail** by Dietrich Gebert, <https://github.com/DietrichGebert/ponytail>, MIT licence (`LICENSE`,
Copyright (c) 2026 DietrichGebert).

This is an **unchanged** copy of three of its skills, taken at a pinned commit:

- Commit `96608e078b2d5ea607c5c3b8b5a54d1c1fba6846` (plugin version 5.3.3).
- `skills/ponytail/SKILL.md` (blob `d64edd32`), `skills/ponytail-review/SKILL.md` (blob `a50e3ac6`) and
  `skills/ponytail-audit/SKILL.md` (blob `ff9a9548`), each in its own folder here with the `LICENSE`.
- Not vendored: the plugin, its Node hooks (rules injected into every session and every subagent, a
  mode tracker, the "band" that writes a cost row per turn to `~/.config/ponytail/band/`), and the
  `ponytail-debt`, `ponytail-gain` and `ponytail-help` skills. Without the hooks, `/ponytail lite|full|ultra`
  and "stop ponytail" work from the skill's own text, for the session that loaded it.

The coordinator uses all three: workers invoke `ponytail` before they write code, a read-only worker runs
`ponytail-review` on medium and large changes, and `ponytail-audit` runs when the user asks for an audit.

## Updating

Clone the repo at the new commit, read the three `SKILL.md` files and the diff since the commit above
(the coordinator depends on their names and on their output: numbered findings grouped Must fix, Should fix,
Nice to have), copy them and `LICENSE` over these, compare each file's `git hash-object` with the new
commit's blob, and update the commit and blobs above.
