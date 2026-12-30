# agent-commands

Project slash commands and skills for Claude Code, stored in `.claude/commands/` and `.claude/skills/`. Each is a prompt that the agent follows when a contributor types `/<name>`. Claude can also start a skill itself when a request matches its description.

## Files

- `.claude/commands/resolve.md`: `/resolve <plan file>`, which resolves the open questions in a plan or draft.
- `.claude/skills/detailed-complete/SKILL.md`: `/detailed-complete <todo>`, which completes one todo step by step with sub-agents.
- `.claude/skills/bulk-todo/SKILL.md`: `/bulk-todo <todos or all>`, which works through several todos with sub-agents.
- `.claude/settings.json`: project permissions (allows `git add` and `git commit`, so rule 8 commits run without prompts).
- `AGENTS.md`: contributor rules. `CLAUDE.md` imports it so Claude Code always loads it.

## How it works

### /resolve

The recommended way to fill out a skeleton plan, such as a new `docs/todo/<feature-name>-<slug>.md`. Write the outline with its open questions marked, then run `/resolve <path>`. The full procedure is in the command file. In short:

1. **Collect:** it gathers open questions from "Open questions" sections, inline markers (`TBD`, `TODO`, `?`, `not decided`) and ambiguities the agent spots itself (labelled "inferred"). It ranks them most consequential first and shows the list.
2. **Ask:** it takes the questions from the top of the list.
   - **Detailed** questions (control flow, architecture, major UI changes, anything other questions depend on) are asked one at a time in chat. Each option gets pros, cons and an example, plus a recommended option with reasoning. The user replies in text or says *defer*.
   - **Quick** questions (names, syntax, config keys) go in the question dialog, up to 4 independent ones at a time, with the recommended option first.
3. **Update:** answers can add follow-up questions, which are inserted by rank. Questions that earlier answers settle are auto-resolved, with a one-line note the user can overrule.
4. **Write:** after each round, it adds each answer as a row in the plan's `## Decisions` table, rewrites the steps it affects, and adds a dated `## Notes` line for each detailed answer. This follows the format used in `docs/todo/`.
5. **Update referencing docs:** it greps the existing docs for mentions of the resolved questions and brings them in line with the answers. A doc that needs more than a wording fix is reported, not edited.
6. **Commit:** it commits the plan and those docs together, prefixed with the plan's feature name (`<feature-name>: resolve open questions in <slug>`). It does not carry out the plan.

### /detailed-complete and /bulk-todo

Both carry out todos from `docs/todo/` ([workflow](../todo/README.md)). The main session only orchestrates: it writes a shared brief in its scratchpad, spawns Opus sub-agents, checks their commits and collects questions.

| | `/detailed-complete` | `/bulk-todo` |
| --- | --- | --- |
| Takes | One todo | Several, or `all` |
| Agents | Planner, implementer and reviewer for each step, one at a time | One implementer at a time, up to about 3 read-only research agents beside it |
| Effort | High | Medium |
| Order | As the todo lists its steps | Dependencies, readiness, then bugs first and oldest first |
| Use it for | A todo where mistakes are costly | Clearing a backlog |

- **One implementer at a time**, because they share the checkout, `mods/` and the one game instance run-pack can start. Read-only agents never build a mod: that replaces its jar in `mods/`.
- **Tests** follow AGENTS.md rule 7. The orchestrator picks a throwaway world first, and asks if there is none. What a headless run can't show ends up in one in-game checklist for the user.
- **Questions:** agents infer what they can from existing docs and patterns (logged as `Inferred:` in the todo) and defer the rest. The user is asked in batches, in `/resolve`'s format.
- **Pushing:** nothing is pushed, except commits of a [submodule mod](submodules.md) the user allowed at the start. Publishing and creating repos are left to the user.

## Config / tunables

None.

## Changes

- __DATE__: Created from the modpack template. Not yet tested in this instance.
- 2026-12-29 (template): added `/detailed-complete` and `/bulk-todo`, and `/resolve` now updates the docs that mention a resolved question. Adapted from the soulrend-rust-edition repo. None of the three has been run in a pack yet.

## Gotchas

- In detailed mode the agent waits for a typed reply instead of opening the question dialog, so that the pros/cons text stays visible.
- If the plan is new, `/resolve` doesn't add its `docs/TODO.md` row. It only says the row is missing.
- The two skills repeat the same environment facts and nearly the same question policy, so that each works alone. Change both together, and check them when rule 7 or [run-pack](run-pack.md) changes.
- Both use many sub-agents, so they cost far more than doing a small todo directly.
