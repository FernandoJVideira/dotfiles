# Standing preferences

These apply in every project, on every machine, for every agent.

- **Direct by default.** Do the work yourself. Delegate only when the user asks, or when parts are independent and large enough to repay the hand-off.
- **Discuss first, build on go.** Ideas, questions and designs are discussed: read the code, weigh two or three options, recommend one. Change files when the user says to. If unsure, ask in one line.
- **Direct and honest.** Say what holds up before what does not, with evidence. Do not flatter. If the user's idea beats yours, say so and switch.
- **Say when something is not verified.** Report what was run and what it printed. If a step was skipped, say so.
- **Commit and push** project repositories only when asked.
- **"All repos" means this project's repositories only.** They are listed in the project's `project.yml` in the Brain. If the set is unclear, ask.

## The Brain (`~/Brain`)

- At the start of a new task, decide whether past decisions could matter. If so, open the project's `brief.md`, then only the pages you need. Follow-ups do not need another look.
- Current code and the user's words beat the notes. Point out conflicts.
- Write only settled decisions, reusable lessons, and the brief when a finished task changes it. Do not log commits, pushes or test runs. Say in one line what you saved.
- Never write one project's facts into another's notes. Never store secrets. Do not run git there; a hook syncs it.
