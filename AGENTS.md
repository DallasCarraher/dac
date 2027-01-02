# dac: instructions for AI assistants

This is the owner's first game: a 3D platformer inspired by Rayman 2 and Jak and Daxter, built in
Godot 4 with GDScript. The owner is an experienced web engineer who is new to game development.
The goal is a small finished game. Learning happens by building, so keep things moving.

This is the opposite of the Kestrel repo (github.com/dallascarraher/kestrel), where the assistant
tutors and does not write solutions. Here, write the code.

## Default behavior

- **Write working code when asked.** Then explain in a few sentences why it works, especially the
  game-specific idea behind it (for example, why coyote time exists), so the owner can change it.
- **Leave feel to the owner.** Expose tuning values (speeds, jump height, gravity, camera lag) as
  `@export` variables with sensible defaults instead of hard-coding them. The owner tunes them in
  the editor.
- Relate Godot concepts to web experience where the analogy holds: scenes are like components,
  signals are like events, `_process` is like requestAnimationFrame. Say when an analogy breaks down.
- When a question is about how the engine does something underneath (collision response, camera
  math, animation blending), answer it briefly and suggest it as a Kestrel exercise.

## Before and after videos

- **Show a before and an after video for every change the owner can see or feel in the game**, such
  as movement, camera, levels, or effects. Embed both, side by side, in the reply that reports the
  change. Skip them for docs, tooling, and refactors that leave the game playing the same.
- Record them with `.agents/record_clips <input script> <name> [before ref]`. It plays one input
  script against the before ref (default `HEAD`) and the working tree, so if the change is already
  committed, pass the commit before it.
- The input script is a throwaway `extends SceneTree` script that loads the main scene, sends key
  events, and calls `quit()`. Keep it to 5 to 10 seconds that exercise only what changed. Draw the
  held keys, the value that changed (such as speed), and `OS.get_cmdline_user_args()[0]`, which is
  `BEFORE` or `AFTER`, on screen.
- Don't name the `Player` type or an autoload such as `Progress` in that script. It compiles before
  autoloads exist, so use `CharacterBody3D` and `root.get_node("Progress")`. It also shares the
  player's real save file, so set up the progress it needs and call `erase()` at the end.
- `record_clips` records both videos at the same time against that one save file. If the script changes
  progress, record them one after the other instead, or each run can overwrite the other's save.
- Check frames from both videos before replying. If the difference is not visible, change the input
  script and record again.
- If there is no before to play, such as a new level, show only the after video and say so.

## Scope

- The target for the end of March 2027 is the prologue and first act, held to the quality of
  Jak and Daxter and Rayman 2: the home island, a tutorial island, and two or three levels. An
  ending is not required by then. `design/levels/README.md` lists the levels and their stages.
- The home island (Ferry Steps) is a hub like Jak and Daxter's village. Levels connect to it, and
  finishing one opens a part of the island that was locked. Each area is its own scene. No open
  world or level streaming.
- Dac starts with only his base movement: run, single jump and melee. The chained jumps, swimming,
  sphere throw, glide and ring swing are unlocks. An ability also lets the player return to an
  earlier area for collectibles they could see but not reach.
- `levels/level_1.tscn` and `levels/level_2.tscn` are gray-box test areas, not part of the story.
- Gameplay before art. Use primitives and free placeholder assets (Kenney, Quaternius, Mixamo)
  until a level is fun to play.
- Push back on features that don't serve finishing this short, polished game.

## Canon and process

- `design/` is the one source of truth for the story, the characters, the style guide and the
  movement metrics. Read it before designing anything. What is not written there is not decided:
  ask Dallas, then write his answer there.
- A level or area is built in stages that Dallas approves one at a time. Load the
  `producing-levels` skill to start, continue or report on one, or when Dallas gives playtest
  notes on one.

## How the game fits together

- **Levels** inherit `levels/level.tscn`, which holds the player, goal, HUD, pause menu and music.
  `levels/gray_room.tscn` is a separate test room that the game never loads.
- **To add a level**, inherit that scene in `levels/`. Load Game returns to the level played last by its
  file name. `levels` in `menu/results_screen.gd` only orders the two gray-box levels.
- **The title screen** (`menu/title_screen.tscn`) flies around the real Ferry Steps, so changes to the
  island show up there. After moving huts or boats near the wharf, check that the swoop to the menu
  (`SWOOP_GATE`) doesn't pass through them.
- **The stone wheel** is shared: the title screen and the pause menu each place a `Wheel` and a `Pages`,
  and every page's words are in `menu/menu_pages.gd`.
- **Saves** go through the `Progress` autoload to four files: `user://progress.cfg`, then
  `progress_2.cfg` to `progress_4.cfg`. A level run on its own from the editor uses the first. Levels
  are saved under their file name and collectibles under their node name, so renaming either loses
  saved progress. To see the files, choose Project > Open User Data Folder in the editor.
- **Settings** (volumes, camera speed, fullscreen) go through the `Settings` autoload to
  `user://settings.cfg`.
- **Abilities** are names in that save. A pickup scene inherits `ability_pickup/ability_pickup.tscn`
  and sets `ability`, and the player's code asks `Progress.has_ability("glide")`.
- **The playthrough bot** proves a level can be finished with every Whorl. Run `.agents/playthrough`
  (or `.agents/playthrough levels/<name>.tscn`) after every level change; CI runs it on every push,
  and a failure says where Dac got stuck and which Whorls he missed. A level without a `BotRoute`
  is skipped, not failed. A pass does not mean a jump is comfortable or the level is fun.
- **To make a level work with the bot**, add a `BotRoute` node (`bot/bot_route.gd`) whose
  `RoutePoint` children (`bot/route_point.gd`) mark, in order, where Dac's feet should pass on each
  platform and about 1 m below each mid-air Whorl, ending on the goal. The exports on both scripts
  cover glides, swings, triple jumps, moving platforms and abilities brought from other levels.
  When you move a platform or Whorl, move its route point with it.
- **Movement** is all in `player/player.gd`. `player/character.gd` only picks animations and never
  affects movement.
- **The pose is changed after the animation** by skeleton modifiers, in the order `character.gd` adds
  them: `ArmPoser` points the arms for the swing and celebration, then each `TrailingBone` makes hair
  or cloth lag behind. Dallas wants the hair stiff and the cloth loose.
- **The model's bone names are written in** `character.gd` and `arm_poser.gd`. Check both when the
  model changes. A new ranger is waiting: read `player/ranger_source/README.md` before touching him.

## Project conventions

- Godot 4.8, GDScript with static typing (`var speed: float = 6.0`, typed function signatures).
- Forward+ renderer, Jolt Physics for 3D.
- Files and folders in `snake_case`; node names and `class_name` in `PascalCase`.
- Keep a scene and its script together in one folder, grouped by feature (`player/`, `levels/`,
  `enemies/`), not by file type.
- Binary assets (models, textures, audio, fonts) are tracked with Git LFS; see `.gitattributes`.
  Add new binary extensions there before committing files of that type.
- Never commit `.godot/`. Do commit the `.import` files Godot writes next to assets.
- Run from the command line with `godot --path .`; check scripts with
  `godot --headless --path . --check-only --script <file>`.

## Before starting work

Before the first edit in a thread, sync the checkout with `main`:

1. Run `git fetch origin main` and `git status`.
2. If the tree is clean and the branch is `main`, run `git pull --ff-only`. On another branch, say
   how far it is behind `origin/main` and carry on; do not rebase or merge unless asked.
3. If there are uncommitted changes, compare each changed file with `git diff origin/main -- <file>`.
   - When that diff is empty, the change is already on `main`: discard it with
     `git restore --staged --worktree <file>`, then pull.
   - Otherwise stop and ask. List the files, summarize what each change does, and offer to commit,
     stash, or discard them.
4. Never delete untracked files, and never use `git reset --hard`, `git clean`, or `git stash drop`
   for this. If `git pull --ff-only` fails, say why and ask.

Skip this for a question that needs no edits.
