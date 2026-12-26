# dac

A 3D platformer inspired by Rayman 2 and Jak and Daxter, built in Godot 4.

## Getting started

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET).
2. Install [Git LFS](https://git-lfs.com) and run `git lfs install` once.
3. Clone this repo, then open `project.godot` from the Godot project manager.

## Plan

1. Learn the editor with one official Godot 3D tutorial.
2. Character controller: a capsule in a gray room, with run acceleration, variable jump height,
   coyote time, jump buffering, and a third-person camera.
3. One signature move.
4. Graybox one level: platforms, a collectible, a hazard, a checkpoint, a goal.
5. One enemy and one way to deal with it.
6. Art, starting with free placeholders.
7. Unlockable abilities that open up collectibles in earlier levels, so far a glide
   and a ring swing.
8. A short story that ties the levels and abilities together.
9. Menu, sound, an ending, and a release on itch.io.
10. Replace the placeholder music with original tracks by Dallas.

## Credits

Sound effects by [Kenney](https://kenney.nl), CC0, from his
[Godot starter kits](https://github.com/KenneyNL). The goal fanfare is generated.

Music, both placeholders from OpenGameArt until Dallas makes original tracks. To swap one, replace
`levels/level_music.ogg` or `menu/title_music.ogg` under the same name, and remove its credit here:

- Level: [Bamboo Blitz](https://opengameart.org/content/bamboo-blitz) by Tsorthan Grove, CC0.
- Title screen: [I think I'd stay](https://opengameart.org/content/i-think-id-stay-jungle-chill) by
  Emmntt (emmntt.tilda.ws), listed as CC0, with a notice asking for
  [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) credit. Re-encoded at a lower bitrate.
