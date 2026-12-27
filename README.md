# dac

A 3D platformer inspired by Rayman 2 and Jak and Daxter, built in Godot 4.

## Getting started

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET).
2. Install [Git LFS](https://git-lfs.com) and run `git lfs install` once.
3. Clone this repo, then open `project.godot` from the Godot project manager.
4. Press Play (F5, or Cmd+B on a Mac). The game starts at the title screen.

## Controls

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Run | WASD | Left stick |
| Turn the camera | Mouse | Right stick |
| Jump | Space | Bottom face button |
| Glide, once unlocked | Press Space again in the air and hold | Same with the bottom face button |
| Throw the energy ball | Left mouse button | Left face button |
| Swing, once unlocked | Throw at a ring, then jump to let go | Same |
| Pause | Escape | Start |

Jump again right after landing for a higher second jump. The third is higher still, but needs a
running start.

## Where it stands

Paused in December 2026 while Dallas designs the characters. The game plays from start to finish:

- Two levels, each with 18 collectibles, at least one checkpoint and a goal, between a title screen and a
  results screen.
- Two unlockable abilities. The glide is near the top of level 2 and reaches an island in level 1.
  The ring swing is on that island and opens three more collectibles in each level. Neither is
  needed to finish.
- Two enemies, one that patrols and one that chases, and an energy ball to deal with them.
- Saved progress, a pause menu, volume sliders, sounds and music.

Still placeholder: the shapes of the levels, enemies, collectibles and goals, and all music. The
glide uses the falling animation, and the swing and celebration pose the arms from code.

## What's next

1. Put the new ranger model in the game. See
   [the notes on it](player/ranger_source/README.md).
2. A short story that ties the levels and abilities together. To start on it, paste
   [the story prompt](story/story_prompt.md) into a new thread.
3. Art for the levels, enemies and collectibles.
4. Original music by Dallas.
5. A release on itch.io.

## Credits

Sound effects by [Kenney](https://kenney.nl), CC0, from his
[Godot starter kits](https://github.com/KenneyNL). The goal fanfare is generated.

Music, both placeholders from OpenGameArt until Dallas makes original tracks. To swap one, replace
`levels/level_music.ogg` or `menu/title_music.ogg` under the same name, and remove its credit here:

- Level: [Bamboo Blitz](https://opengameart.org/content/bamboo-blitz) by Tsorthan Grove, CC0.
- Title screen: [I think I'd stay](https://opengameart.org/content/i-think-id-stay-jungle-chill) by
  Emmntt (emmntt.tilda.ws), listed as CC0, with a notice asking for
  [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) credit. Re-encoded at a lower bitrate.
