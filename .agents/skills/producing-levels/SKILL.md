---
name: producing-levels
description: Takes one dac level, area or story chapter from a one-page brief to finished, through fixed stages that Dallas approves one at a time, with one orchestrator thread splitting the work across child threads. Use when asked to start, continue or report on a level or area as a whole, such as "kick off the tutorial island" or "where is the forbidden area at?", and when Dallas gives playtest notes on one. Not for a single fix or tweak to a level.
---

# Producing a level

A level moves through five stages. Dallas decides at the gate that ends each stage, and agents do everything between gates. The thread that loads this skill is the level's orchestrator: it writes the brief, starts and merges the child threads, and is the only thread Dallas has to talk to about this level.

The state is in the repo, so any thread can pick a level up:

- `design/levels/<level>.md` is the brief. Its `Stage` line and gate log say where the level is.
- `design/levels/README.md` is the board, one row per level.
- `design/` is the canon. Anything not written there is not decided, so ask Dallas instead of inventing it, and write his answer into `design/` in the same change.

Read the brief and the board first and continue from the recorded stage. Update both whenever the stage changes.

## The stages

1. **Brief.** Copy `brief_template.md` from this skill to `design/levels/<level>.md` and fill it in from the canon and what Dallas has said. Keep it to one page. It names at most one new mechanic for the player to learn; push back when a level wants more. Gate: Dallas approves the brief.
2. **Blockout.** Build the whole level from gray primitives and existing placeholder enemies: every section, collectible, checkpoint and the goal, playable from start to finish. Size jumps and gaps from the movement metrics in `design/`. No models, textures, music or dialogue yet, because a level that changes shape throws them away. The playthrough bot (see `AGENTS.md`) must pass. Gate: Dallas plays it and says it is fun. Expect several rounds here. This stage is where the level gets designed.
3. **Art.** Starts only after the blockout gate. First list every asset the level needs in the brief and mark each as reused or new; reuse what the game has before making anything. Art must not change where Dac can stand or how far he jumps: keep the approved collision, and the bot must still pass. Gate: Dallas approves the look from a fly-through video, then plays it.
4. **Polish.** Sound, music cues, effects, camera, the story beat and its dialogue, the save and unlock wiring, and the menu entry. Gate: Dallas plays the level from the title screen to its end.
5. **Done.** With Dallas's approval, merge to `main`, update `README.md` and the board.

A level that already exists without a brief starts at stage 1 anyway: write the brief from what is built, and let Dallas say which stage it has really reached.

## At a gate

Publish one review page (an artifact) and ask for one decision. It holds the decision you need, a clip of the level or of each change since the last round, the bot's result, what you think is weakest, and the exact command to play it, such as `git switch level/tutorial_island && godot --path . levels/tutorial_island.tscn`. Then record his decision in the brief's gate log with the date.

Passing the bot and the checks is not approval. Only Dallas moves a level past a gate.

## Playtest notes

Dallas often dictates notes, and they ramble. Before building, restate them in the gate log as a numbered list of changes and mark each one:

- **feel**: a tuning value. Expose it as an `@export` with your best default and tell him where it is. He tunes it.
- **layout**: the level's shape changes. Rerun the bot.
- **bug**: something behaves differently from the brief.
- **canon**: it changes the story or a design. Update `design/` too.

Ask about a note only when two readings would lead to different builds. Fix all of them, then return to the gate with a before and after clip per note.

## Splitting the work

Write the brief and do the merging yourself. Start child threads only for parts that live in different files.

- **One thread per scene file.** Two agents editing one `.tscn` produce a conflict nobody can read. Before running threads in parallel, split the level into sub-scenes that a root scene instances (sections, set pieces, enemies), and give each thread its own. If the level can't be split that way, build it in one thread.
- **One branch per level**, `level/<level>`. Push it before starting children. Each child branches from it and opens a pull request into it. Nothing reaches `main` before a gate says so.
- **Orb threads** take what runs on Linux without Dallas: blockout sections, enemies, set pieces, HUD, dialogue, bot runs and clips. An orb starts from what is pushed and sees nothing local.
- **Characters and creatures** each get their own orb thread that loads the `producing-characters` skill. Meshy and Blender run on orbs.
- **Dallas's Mac** is for what he has to play or hear.
- **A child's prompt** names the brief, the files it owns, the files other threads own, the branch, the check that proves its part (the bot and a clip), and this thread's ID to report to.

Put every child's clips on the gate's review page, so Dallas reviews the level once instead of once per thread.
