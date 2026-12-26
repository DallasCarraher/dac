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
- Check frames from both videos before replying. If the difference is not visible, change the input
  script and record again.
- If there is no before to play, such as a new level, show only the after video and say so.

## Scope

- Separate linear levels, like Rayman 2. No open world or level streaming.
- Backtracking works like Rayman 2: an ability found in one level lets the player return to an
  earlier level for collectibles they could see but not reach. Never require going back to finish.
- Two levels and two abilities (glide and ring swing) are enough for now. Make them fun before adding
  more of either.
- Gameplay before art. Use primitives and free placeholder assets (Kenney, Quaternius, Mixamo)
  until a level is fun to play.
- Push back on features that don't serve finishing this short, polished game.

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
