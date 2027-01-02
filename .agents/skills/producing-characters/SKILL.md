---
name: producing-characters
description: "Takes one Dac character or creature (hero variant, friend, villager, NPC, enemy, boss) from concept art through Meshy generation, rigging and animation to a model playing in the Godot game, with Dallas approving the concept, the untextured shape and the finished character. Use when asked to design, mesh, model, rig, animate or add a character, creature, enemy or NPC. Not for levels, props without animation, or UI art."
---

# Producing characters

This is the pipeline that made Dac, the salamander, the Ruin Keeper, the four villagers, the robot enemies and animals, and the sorcerer commander, with the decisions those threads had to learn. Run it in one thread from concept to the game, stopping only at the three approvals below.

## Dallas approves three times

Ask at exactly these points, and fold every credit request into them, so spending never needs a fourth stop:

1. **Concept.** Show a numbered options sheet and let him pick. He overrode the agent's recommendation for the salamander, the Ruin Keeper and the robots, so present options evenly and state a pick in one line at most. Iterate here as long as he asks; no 3D work or credits before he approves a design. End with the credit request for step 3, such as "Approve design 3 and up to 80 credits for the four shapes."
2. **Untextured shape.** Show the `review_model` reel of the Meshy geometry, the triangle counts and any faults you found. Ask for texture, rigging and animation credits together, itemized, such as "Approve up to 54 credits: 40 for four textures, 1 rig check, 5 rig, 6 for two walks, 2 spare."
3. **Finished character in the game.** Show the `review_model --dac` reel (turntable and every clip, Dac beside it for scale) and an in-game clip recorded with `.agents/record_clips` (see AGENTS.md). Ask whether to ship.

Between these points, fix what you can see yourself and keep going. Stop early only if a paid step would exceed the approved credits, or Meshy fails in a way that needs a different route.

## Credits

Meshy charges per task. These are the prices charged over the past week, confirmed from each task's `consumed_credits`; recheck https://docs.meshy.ai/api/pricing when a number disagrees:

- Shape (`multi-image-to-3d`, meshy-7.5, no texture): 20. Texture (`retexture`, meshy-n1): 10. A part or a one-piece body therefore costs 30.
- Rig check (`check_rigging`): 1. Rig (`rig_model`): 5, refunded when it fails. Each animation (`animate_model`, per action ID): 3.
- Past totals: Dac 120 (four parts), each villager 120, Ruin Keeper 150 (five parts), each robot or animal 30 plus rig and walks, sorcerers 121 for three bodies with rigs and clips, the commander's talking head and ten clips about 60.

Record the balance (`get_balance` in the `meshy` MCP module) before and after each batch, and report credits spent against credits approved at the next approval point. Generate one part or one body alone first as a pilot (Dac's torso, the grunt), then run the rest three at a time. Never resubmit a paid task to retry it; `.agents/meshy.py` refuses and tells you to check Meshy's task history.

## Machines

Every step has run on an orb, and that is the default:

- Meshy: `.agents/meshy.py` over the REST API with `MESHY_API_KEY`, which the orb has as an Amp secret, and the `meshy` MCP module (rig, animate, download) through `code_exec`.
- Blender: `uv run --python 3.11 --with bpy==4.5.3 python <script>`. No Blender install is needed; `player/ranger_source/build_island_hero.py` rebuilds Dac byte for byte this way in about 20 seconds.
- Mesh and glTF scripts: `uv run --with trimesh --with numpy --with scipy --with pillow python <script>`.
- Godot 4.8 with `xvfb-run` for every render and video (set up by `.agents/setup`).

Dallas's Mac is where he plays the result after pulling with Git LFS. Do not run generation on it: the local Hunyuan3D route on his Mac mini thrashed swap and he rejected all of its output.

## Choose the route from the body

Decide this before drawing reference views, because it decides what the views show.

- **Floating parts**, Rayman-style, with the head, torso, hands and feet not connected (Dac, villagers, Ruin Keeper): generate each part separately, usually `head`, `torso`, `right_hand`, `right_foot`, plus any held prop (the staff, the fishing rod) as its own part so it can be repositioned. Mirror the left hand and foot in the build script (negate x, flip normals). Each part moves rigidly with one bone.
- **One connected body** that Meshy can rig as a biped or quadruped (robots, scholar, commander, salamander): generate it in one piece, then use Meshy's rig and animation library.
- **Meshy cannot rig it, or code moves it** (the legless hooded sorcerer, the robot animals, the drone): generate one piece and give it a scripted skeleton.
- **A face that must talk on a connected body** (the commander): generate the head again as its own part with the mouth open, at a higher budget, and attach it to the Head bone.

Read `reference/rigging.md` for the rig, clips and faces of the route you chose.

## Triangle budgets

Pass these as `--triangles`. Meshy returns exactly the target. For scale, the scripted ranger had 53,120 triangles and a raw Meshy sculpt about 1,000,000.

- Floating-part player or villager: head 2,000, torso 600, right hand 400, right foot 300 (about 4,000 after mirroring; Dac is 5,160 now that he has separate fist meshes).
- Floating-part featured NPC (Ruin Keeper): head 3,200, poncho 1,200, hand 500, foot 600, staff 1,000 (7,600 assembled).
- Biped enemy: 4,000 large (grunt, brute), 3,000 small (trooper, drone). Robot animal 3,000. Freed animal or shoulder companion 1,500.
- Boss seen up close: body 8,000. Talking head: 10,000.

## Steps

1. **Concept.** Paint options with `painter` in the game's gouache style, using Dac's `concept_art/player/island_hero/curiosity/painted_turnaround.png` as the style reference. Number every option on one sheet. When the character appears next to Dac (a companion, an NPC), also paint it at game scale beside him; the salamander's shoulder test decided its colour. Save under `concept_art/<group>/<name>/`.
2. **Reference views.** Paint the approved design as a Meshy sheet: pure white background, front, left, back and right at one scale in a row, A-pose with arms about 40° out, open hands with spread fingers, no shadows, glow, text, guide lines or projectiles. For floating parts, paint each part on its own sheet with nothing else in it, and paint hidden surfaces (the underside of the head, the sole) closed. Then split each sheet:

   ```bash
   uv run --with pillow --with numpy python .agents/skills/producing-characters/scripts/split_views.py SHEET concept_art/<group>/<name>/meshy_parts/<part>
   ```

   Compare the four views before spending: every accessory must appear in the same place in every view that can see it. Fix mismatches with a `painter` edit.
3. **Shape.** Dry-run, then submit after approval 1:

   ```bash
   python3 .agents/meshy.py <part> --refs concept_art/<group>/<name>/meshy_parts --triangles <n> [--origin bottom]
   python3 .agents/meshy.py <part> --refs ... --triangles <n> --submit
   ```

   Use `--origin bottom` for one-piece characters so the feet sit at the origin; parts keep the default `center`. Meshy takes at most four views: parts use `--views "main left back bottom"` for the hand and `"main top left bottom"` for the foot. The script keeps receipts under `build/meshy/`; keep that folder until the models are copied into `concept_art/`.
4. **Shape review.** Copy each `model.glb` to `concept_art/<group>/<name>/<part>.glb` and run `.agents/skills/producing-characters/scripts/review_model <name>_shape <glbs...>`. It turns every part about its own center, shows untextured surfaces in clay, and prints triangle counts and sizes. Look for extra or merged accessories, holes, raised emblems that should be flat, and a silhouette that differs from the concept. Then ask for approval 2.
5. **Texture.** Rerun the same command with `--texture --submit`. Save the result as `<part>_textured.glb` next to the shape.
6. **Clean up** only what the review showed, in a script (trimesh, or bpy for welding and weights). Cleanup that changes UVs means retexturing the cleaned mesh, as Dac's torso was.
7. **Rig and animate** per `reference/rigging.md`.
8. **Commit the build script.** Put the script that turns the saved Meshy GLBs into the game GLB, without spending credits, in `<feature>/<name>_source/build.py`, with its `uv run` command in the docstring, like `player/ranger_source/`. The robot, sorcerer, Ruin Keeper and salamander scripts lived only in orb scratch folders and are gone, so those models cannot be rebuilt.
9. **Import into Godot.** Write the game GLB to its feature folder (`enemy/`, `sorcerer/`, `levels/` for villagers, `player/`), never under `concept_art/`, which has a `.gdignore`. Run `godot --headless --path . --import` and commit the `.glb`, its `.import` and the extracted `<name>_<material>_albedo.png` files with their `.import` files (all LFS). Bake scale into the vertices in the build script and keep Godot's default import settings.
10. **Check it in the game**, then ask for approval 3. Run `review_model --dac <name> <feature>/<name>.glb`; add `--flip` when the GLB faces -Z like Dac, and record a second reel without `--dac` when the character is much smaller than Dac, like the salamander. Record it in its level with `.agents/record_clips`. Look at frames from both before sending; the reel takes about 10 seconds of orb time per clip.

## Gotchas

Each of these cost a redo:

- **Views that disagree make Meshy invent geometry.** Both salamander side views showed the spyglass on the near side, so Meshy gave him two. Leftover guide lines on the ranger's turnaround became ridges. The robot crab's claws differed between views until a `painter` edit fixed them.
- **A texture request without `texture_model` returns HTTP 400.** Use `meshy-n1`; nothing is charged.
- **Meshy's REST task endpoints returned empty GLB links for rig and animation tasks.** Download them with the MCP `download_model`, which gives signed links.
- **Pick library clips that fit the body.** The shooting clips hold a gun in the right hand while the grunt's blaster is his left arm, and the brute's hammer swing bent him badly (3 credits lost). Measure a walk's ground speed and drive movement from it so feet don't slide.
- **Rigid parts get one bone.** Blending Dac's torso between Hips and Chest bent the shell; binding it to Spine fixed it.
- **Rotate a head about the neck, not the mesh center.** Vela's head orbited her ponytail through three rounds of fixes until it pivoted just above her collar for every clip.
- **Meshy models face +Z; Godot's forward, and Dac, face -Z.** Turn the model node 180° in the character's scene, as `enemy/grunt.tscn` does, or the enemy walks backwards.
- **A mesh and a bone must not share a name.** Godot renames the bone (`HandR` became `HandR_2`, the commander's `Head` mesh clashed with his Head bone), which breaks code that looks bones up by name.
- **Don't animate a bone twice.** Dac's hair was baked in Blender and also moved by `TrailingBone` in Godot; keep one.
- **Faces need blinks and mouth states from the start.** Dallas called the first villagers "lifeless" with eyes and mouths stuck open.
- **Check rotation direction and loops.** The Ruin Keeper's wrists turned the wrong way in nine clips; the salamander's run had a 55° neck jump and clips that didn't loop. Measure the largest rotation between frames and that each loop ends on its first pose.
- **Check proportions against Dac.** Dac's head is 38% of his height. The commander had to be rebuilt at 2.5× Dac with a head at 30% of his height because "his head is pretty small". The grunt was stretched to twice Dac's height. Dac's torso was 4.7 cm off center until a turntable showed it.
