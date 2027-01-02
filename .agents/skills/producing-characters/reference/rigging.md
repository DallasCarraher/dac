# Rigging, clips and faces by route

Read the section for the route chosen in SKILL.md, then "Checks before approval 3". Every route ends in one build script, committed as `<feature>/<name>_source/build.py`, that reads the Meshy GLBs saved under `concept_art/` and writes the game GLB.

## Floating parts: the player

Dac is built by `player/ranger_source/build_island_hero.py`, which reuses the ranger's skeleton and clips. Copy that script for a new playable character; don't write a new rig.

- `rig.build_armature(name)` from `rig.py` makes the bones that `player/character.gd` and `player/arm_poser.gd` look up by name (`Hips`, `Spine`, `Chest`, `Head`, `Hair`, `HandR`, finger and toe bones). Check both files whenever a bone changes, as AGENTS.md says.
- Weight by part: head to Head (and Hair), torso to Spine alone, foot to Foot and Toe, hand to Hand, thumb and finger bones by vertex position.
- Fit each Meshy part (about 2 units tall) into metres with a per-part scale and offset in the script.
- The clips (Idle, Walk, Run, JumpStart, JumpRise, Tuck, Fall, Land, Throw and Glide) come from `animations.py`, baked at 60 fps and exported with `export_animation_mode='ACTIONS'`. Adapt poses to a new body through the `adjust_pose` hook, as `hero_pose` does (hands turned so they are not edge-on, feet spread, crouch depth), instead of editing the shared clips.
- Materials: scale textures to 1024 for head and torso and 512 for hands and feet, roughness 0.9, clear custom split normals, smooth shading.
- The face is painted into the head texture by Meshy. Expressions swap whole face textures at runtime (`player/face_*.png`); there are no face bones.

## Floating parts: NPCs

The villagers (`levels/miri.glb`, `bram.glb`, `pip.glb`, `vela.glb`) and the Ruin Keeper use no Blender and no Meshy rig.

- One joint per part (head, torso, each hand and foot, each prop), every vertex fully weighted to its part's joint. Miri has 10 bones with her rod, float and line tip; Bram has 8.
- Key the clips in the build script from smooth curves (scipy `PchipInterpolator`) and write them straight into the glTF, as accessors, skins and animations, with json and struct (or pygltflib). Name loops `<Task>_loop`, such as `Fishing_loop` and `Mend_loop`, 8 to 9 seconds long.
- Put each head's pivot just above the collar, never at the center of the head mesh, and use it in every clip, not only the talking one.
- Faces: each villager ships painted face textures beside the GLB (`levels/bram_eyes.png`, `bram_rest.png`) that a face shader switches between (`levels/ferry_village.gd`), so the eyes blink and the mouth closes. The Ruin Keeper uses morph targets on the head (Speak, Perk, BrowLift, CloseEyes) and added eyelid and mouth meshes.
- Shrink textures to 1024 for the head and 512 for the rest.

## One connected body: Meshy rig and library clips

Used for the grunt, brute, trooper, scholar, commander and salamander. Call the `meshy` MCP module through `code_exec`, passing the texture task's ID (from `build/meshy/.../texture/task_id`) and a unique `request_id` for each call:

1. `check_rigging` (1 credit). It reports biped, quadruped or unsupported.
2. `rig_model` with `animation_type` `biped` or `quadruped`, `height_meters`, and `include_fingers: true` when the hands gesture (5 credits, refunded on failure). The rig comes with walking and running clips; fetch them with `download_model(animation: "walking")`.
3. `list_animations` with `search` and `rig_type` to find action IDs, then `animate_model` with those IDs (3 credits each). IDs that shipped: 119 Slow Orc Walk (the limp), 112 Frankenstein Walk (grunt), 11 Idle 1, 55 Stage Walk, 136 Mage Spell Cast 7, 313 talk, 314 address, 315 lecture, 317 shrug, 51 rage, 365 rise, 178 hit, 127 slam, 221 slash, 389 bombard (commander), 243 Idle 3, 599 Idle 15, 129 Mage Spell Cast (scholar).
4. Download every result with `download_model`, then save it under `concept_art/<group>/<name>/` (`rigged.glb`, `walk_orc.glb` and so on).

The build script merges the clip GLBs onto one skeleton and names the clips for the game (the grunt's Walk, Stand, Limp and LimpStand, with the two Stand poses cut from single frames). It also shrinks textures to 1024, renames the mesh node to avoid bone names, and adds an emissive glow texture for eyes and Numa on robots. This needs numpy and json, not Blender. Aim, recoil and flinches are added in Godot with a `SkeletonModifier3D` (`enemy/blaster_arm.gd`), not as clips.

When the rig fails with `animate_rig_skeleton_unrecognized`, as the salamander's did twice because his legs were short, rig a temporary copy with longer, spread legs, then move its weights and clips back onto the real mesh in the build script. A custom clip can be added beside Meshy's, like his `HoldOn` for riding Dac's shoulder (`player/salamander.glb`).

## Scripted skeleton

- **Animals that code moves** (robot and freed crab, boar, bird, tortoise): a few bones chosen for what moves (the crab has Root plus a claw, an eye and two legs on each side), each vertex fully on one bone picked by position. `enemy/animal_model.gd` and its subclasses pose the bones at runtime; the GLB has no clips.
- **Bodies Meshy rejects** (the legless hooded sorcerer, `unsupported_body_type`): hand-placed bones, weights painted from height, depth and texture colour, two-bone IK for the arms, and clips keyed in the script. Drop stretched triangles between separate cloth pieces after skinning.
- **Machines** (the drone): no skeleton; code moves separate nodes such as the propeller and arms.

## A talking head on a connected body

Only the commander has one, in `sorcerer/commander.glb`, driven by `sorcerer/commander_face.gd`.

- Paint a head-only sheet with the mouth open ("ah"), upper teeth showing, and empty eye sockets, then generate it at 10,000 triangles (30 credits).
- Scale and place it in the body's space, skin it to the Head bone with a blend into Neck at the base, delete the old head's triangles, and hide the seam under the collar. Add eyeballs as a separate emissive mesh. Name the mesh `Face`, not `Head`.
- Close the mouth in the base shape, then build morph targets: JawOpen, Round, SmileL, SmileR, Frown, Snarl, BlinkL, BlinkR, Squint, Wide, BrowUpL, BrowUpR, BrowAngry, BrowSad, with names in `extras.targetNames`. Limit mouth shapes to the lips: a Round that pulled the whole cheek looked "weirdly inverted" while he spoke.

## Checks before approval 3

Run these yourself and fix failures before showing Dallas:

- The `review_model --dac` stats: triangles near budget, height against Dac's 1.82 m, texture sizes, every expected clip present.
- Each loop ends on its first pose, and no bone turns more than a few degrees between frames at 30 fps (the salamander's run went from 7.8° to 1.5° after smoothing).
- Feet don't slide: set movement speed from the walk's measured ground speed, or drive it from the planted foot as `enemy/grunt.gd` does.
- Anything attached to another character stays attached through that character's clips (the salamander's mount drift on Dac stayed around 1e-7 m with a `BoneAttachment3D` on Spine).
- Hands, props and hair don't pass through the body or face in any clip.
