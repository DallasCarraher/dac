# dac

A 3D platformer inspired by Rayman 2 and Jak and Daxter, built in Godot 4.

## Getting started

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET).
2. Install [Git LFS](https://git-lfs.com) and run `git lfs install` once.
3. Clone this repo, then open `project.godot` from the Godot project manager.
4. Press Play (F5, or Cmd+B on a Mac). The game starts at the title screen.

## TestFlight from a Mac

Use `uv`, Xcode in `/Applications`, Godot 4.8 stable (on PATH, in `~/Applications`, or set
`GODOT` to its executable), and the matching iOS export template. Run `.agents/testflight --setup`
in Terminal once. Review Apple's license and enter the path to your App Store Connect team
API key (`AuthKey_XXXXXXXXXX.p8`, with provisioning access) and its issuer ID. The command
copies the key to `~/.appstoreconnect/private_keys` and saves the IDs in `~/.appstoreconnect/dac.json`.
Keep the original outside Git. Alternatively set `ASC_KEY_PATH`, `ASC_KEY_ID` and `ASC_ISSUER_ID`.

Run `.agents/testflight` for an unsigned archive check, or `.agents/testflight --preflight`
to check Apple access. Neither uploads. To release the current working tree, including
uncommitted game assets, run `.agents/testflight --upload --notes "Try the new beach route."`
with the actual test instructions. Update from `origin/main` first if the command reports a stale checkout.
Xcode signs at export. The command waits for processing, sets What to Test and verifies Dac Internal access.
If interrupted after upload starts, check App Store Connect and use `--resume NUMBER --notes "…"`
for an existing build instead of uploading again. This does not submit to App Review.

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
| Uppercut | Punch, then jump as the punch ends | Square, then the bottom face button |
| Spin kick | E | Triangle (top) |
| Throw a sphere, tap repeatedly to chain | Left mouse button | Circle (right) |
| Lock on and sidestep | Hold the right mouse button or Shift | Hold the left trigger |
| Switch to another enemy while locked on | | Flick the right stick left or right |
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
- The sorcerer's grunt, twice Dac's height, guards the first gap in level 1. He stops 4.5 m from Dac and fires
  violet discs that cost one petal. Three hits leave him limping and five destroy him.
- The brute, as tall as the grunt but far wider, guards the goal in level 1. He takes eight hits and fires a cannon
  on each arm, one after the other. Up close, or after every second volley, he slams the floor and sends out a ring
  of Numa. Jump as it reaches Dac.
- A robot tortoise guards the ledge after the grunt in level 1. He pulls into his shell, spins up and ricochets around.
  Hits clang off the shell and only knock it away. Jump over it until it runs down and he comes out dizzy. Three hits
  free the real tortoise, who lands on his back and needs a bump to get up.
- The drone hovers over the start of the hazard run in level 1, too high to punch from the floor. He swings around
  Dac, stops to aim, then lobs a glob at the floor under him. A marker shows
  where it will land. Two hits make him sputter and sink within punching range, and the third
  destroys him.
- Two troopers, about Dac's height, guard the summit of level 2. One marches in, pulls a fist back and punches
  while the other hangs back and shoots. Two hits leave a trooper limping and the third destroys him.
- A robot crab guards the first ledge in level 2: a local crab the machines locked in an iron shell. It weaves sideways,
  rears up with its claws spread, then dashes. Two hits break the shell and free the real crab, who stays to wave
  at Dac.
- A robot boar guards the next ledge. He lowers his head, paws the floor, then charges in a straight line to the edge
  and stands there dizzy. Lure him into one of the two walls and he stays dizzy more than twice as long. Three hits free the real boar, who has to sneeze the iron snout off his nose.
- A robot bird circles over the far end of level 2's summit. It rears up with a screech, swoops down through where Dac
  stood, then sinks within reach, worn out. Two hits free the real bird, who forgets to flap.
- The commander, two and a half times Dac's height, is a boss fight in its own scene, `sorcerer/commander_demo.tscn`. Nothing hurts him until
  Dac walks into a spring of raw white Numa, which opens somewhere in the arena every few seconds. For 14 seconds Dac's hair glows
  white, his punches, spins and spheres do three times the damage, and a ring around his portrait runs down. The commander still dodges what he sees
  coming, so hit him right after his own attacks, while he catches his breath. Tune the pace on his `Commander` and `Fight` nodes, and the
  power on `NumaSurge` in `player/numa_surge.tscn`.
- Hitting an enemy shows its small red health bar, with a notch for each hit it can take.
- After a sphere hurts an enemy, more spheres glance off with a violet flicker for a moment: 0.8 seconds on most robots,
  1.5 on troopers, 2.5 on robot animals and 3.5 on the bird. Punches, kicks and charged spheres always count. Tune it
  with `sphere_guard` on each enemy.
- Patrollers and winged flyers take one hit. Chasers lose their horns on the first hit and fall on
  the second, but no level uses them any more. Punch, spin kick or throw silver spheres. Spheres home in on the nearest unobstructed
  enemy ahead, including targets above Dac. The `ricochet` and `charge` upgrades are available for testing
  through `Progress.unlock_ability()` but don't have level pickups yet. Hold the throw button after
  the first shot and release at full charge for triple damage.
- The title screen flies around Ferry Steps through a day and a night, then swoops down to Dac for the main menu:
  New Game, Load Game and Options. Tune the flight, the swoop and the length of a day on the `TitleScreen` node.
- Four save files, a pause menu, settings for volume and camera speed, sounds and music.

Still placeholder: the shapes of the levels, goals and every enemy except the
grunt, brute, drone, trooper and the four robot animals, and all music.
The glide, swing and celebration pose the arms from code.

## What's next

The target for the end of March 2027 is the prologue and first act. [The level board](design/levels/README.md)
lists the levels and the stage each has reached.

1. Write the canon (story, style guide and movement metrics) into `design/`.
2. The tutorial island: a boat ride from the village, teaching Dac's base movement. To work on a
   level, ask an Amp thread to start or continue it; the `producing-levels` skill takes it through
   a brief, a gray-box blockout, art and polish, with Dallas approving each stage.
3. The forbidden area, then the return to a changed village.
4. Original music by Dallas.
5. A release on itch.io.

## Credits

Island hero meshes and textures generated with [Meshy](https://www.meshy.ai/) from the
character illustrations, then edited, mirrored, rigged and animated in Blender.
The grunt's, brute's and trooper's meshes, textures, rigs and walks are also from Meshy. A script stretched the grunt to make him tall.
The drone's mesh and texture are from Meshy too, and code moves his propeller and arms.
The crabs', boars', birds' and tortoises' meshes and textures are from Meshy. A script gave them simple skeletons, which code moves.
The three sorcerer designs in `sorcerer/` have meshes and textures from Meshy, as well as the scholar's and commander's rigs. A script made
the hooded figure's skeleton and motions. Open `sorcerer/sorcerer_review.tscn` and press F6 to compare them next to Dac. No level uses them yet.
The commander is the one in development. Open `sorcerer/commander_demo.tscn` and press F6 for his first scene and the boss fight.
His talking head, gestures, run and dodges are from Meshy as well. A script gave the face its expressions and the body proportions closer to
Dac's. He has no voice yet: his mouth follows the letters of the subtitles.

Sound effects by [Kenney](https://kenney.nl), CC0, from his
[Godot starter kits](https://github.com/KenneyNL). The goal fanfare is generated.

Music, both placeholders from OpenGameArt until Dallas makes original tracks. To swap one, replace
`levels/level_music.ogg` or `menu/title_music.ogg` under the same name, and remove its credit here:

- Level: [Bamboo Blitz](https://opengameart.org/content/bamboo-blitz) by Tsorthan Grove, CC0.
- Title screen: [I think I'd stay](https://opengameart.org/content/i-think-id-stay-jungle-chill) by
  Emmntt (emmntt.tilda.ws), listed as CC0, with a notice asking for
  [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) credit. Re-encoded at a lower bitrate.
