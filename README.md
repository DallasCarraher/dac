# dac

A 3D platformer inspired by Rayman 2 and Jak and Daxter, built in Godot 4.

## Getting started

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET).
2. Install [Git LFS](https://git-lfs.com) and run `git lfs install` once.
3. Clone this repo, then open `project.godot` from the Godot project manager.
4. Press Play (F5, or Cmd+B on a Mac). The game starts at the title screen.

## Rebuild the island hero

Run `uv run --python 3.11 --with bpy==4.5.3 python player/ranger_source/build_island_hero.py`
from the repository root. This uses the four saved `*_textured.glb` files in
`concept_art/player/island_hero/curiosity/` and the original ranger rig. It rebuilds
`player/island_hero.glb` with all ten clips without spending Meshy credits. Open the project
in Godot to refresh the imported textures. The face is painted onto the head.

### Generate a replacement part

Run `python3 .agents/meshy.py torso` for an offline preview. Replace `torso` with `head`,
`right_hand`, or `right_foot` to use that part's four PNGs and triangle target. Generate only
the right hand and foot, then mirror them when assembling the character.

For a paid run, set `MESHY_API_KEY` in your environment or Amp secrets. Meshy's MCP sign-in
is separate. Add `--submit` to send the four images to Meshy 7.5 and download a remeshed GLB.
Inspect the shape before running the same command with `--texture --submit` for N1 color.
Check [pricing](https://docs.meshy.ai/api/pricing) first: the printed costs are estimates, not caps.

The script saves task IDs and models under `build/meshy/`, keyed by part and inputs. Rerun the
same command to resume. Keep this folder until you save the models you want: a new checkout
has no receipts and can submit again. If submission was interrupted before saving an ID, check
Meshy's task history. Put the matching ID in `task_id` beside the printed output path or, only
if no task started, remove the empty directory before retrying.

## Controls

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Run | WASD | Left stick |
| Turn the camera | Mouse | Right stick |
| Jump | Space | Bottom face button |
| Glide, once unlocked | Press Space again in the air and hold | Same with the bottom face button |
| Lunging punch | F | Square (left) |
| Spin kick | E | Triangle (top) |
| Throw a sphere, tap repeatedly to chain | Left mouse button | Circle (right) |
| Swing, once unlocked | Throw at a ring, then jump to let go | Same |
| Pause | Escape | Start |

Jump again right after landing for a higher second jump. The third is higher still, but needs a
running start.

## Where it stands

The game plays from start to finish:

- Two levels, each with 18 Whorls, at least one checkpoint and a goal. A sunrise appears over
  the counter when you find all 18. Collected Whorls stay collected through respawns.
- Heartleaf shows Dac's health as three red petals. Enemy contact darkens one, with 1.25 seconds to get clear.
  Losing the last segment, falling into a pit or touching a hazard respawns him at full health.
- Two unlockable abilities. The glide is near the top of level 2 and reaches an island in level 1.
  The ring swing is on that island and opens three more collectibles in each level. Neither is
  needed to finish.
- Patrollers and winged flyers take one hit. Chasers lose their horns on the first hit and fall on
  the second. Punch, spin kick or throw silver spheres. Spheres home in on the nearest unobstructed
  enemy ahead, including targets above Dac. The `ricochet` and `charge` upgrades are available for testing
  through `Progress.unlock_ability()` but don't have level pickups yet. Hold the throw button after
  the first shot and release at full charge for triple damage.
- Saved progress, a pause menu, volume sliders, sounds and music.

Still placeholder: the shapes of the levels, enemies and goals, and all music.
The glide, swing and celebration pose the arms from code.

## What's next

1. A short story that ties the levels and abilities together. To start on it, paste
   [the story prompt](story/story_prompt.md) into a new thread.
2. Art for the levels and enemies.
3. Original music by Dallas.
4. A release on itch.io.

## Credits

Island hero meshes and textures generated with [Meshy](https://www.meshy.ai/) from the
character illustrations, then edited, mirrored, rigged and animated in Blender.

Sound effects by [Kenney](https://kenney.nl), CC0, from his
[Godot starter kits](https://github.com/KenneyNL). The goal fanfare is generated.

Music, both placeholders from OpenGameArt until Dallas makes original tracks. To swap one, replace
`levels/level_music.ogg` or `menu/title_music.ogg` under the same name, and remove its credit here:

- Level: [Bamboo Blitz](https://opengameart.org/content/bamboo-blitz) by Tsorthan Grove, CC0.
- Title screen: [I think I'd stay](https://opengameart.org/content/i-think-id-stay-jungle-chill) by
  Emmntt (emmntt.tilda.ws), listed as CC0, with a notice asking for
  [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) credit. Re-encoded at a lower bitrate.
