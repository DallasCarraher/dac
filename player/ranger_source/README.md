# Player models

The game uses `player/island_hero.glb`. See [how to rebuild the island hero](../../README.md#rebuild-the-island-hero).
`build_island_hero.py` fits the pieces and adapts the poses. Both characters use `rig.py` and `animations.py`.

`build_ranger.py` builds the original `player/ranger.glb`. The notes and patch below are for a
separate ranger experiment against the old character scene. Do not apply that patch to the island hero.

## Archived ranger experiment

Dallas made a new ranger in Meshy, closer to
`concept_art/player/styles/smooth_low_poly_render_soft_hair.png`. The model, its textures and its
build scripts are only in the workspace of the
[character design thread](https://ampcode.com/threads/T-01a2ac21-1542-7666-b1c5-8f90205fa03f).
The scripts in this folder do not build it.

Two decisions by Dallas come first:

1. Which license the model has in Meshy, CC BY 4.0 or Private. This repo is public, and CC BY 4.0
   requires a credit in the main README.
2. Whether the model is ready to go in.

## Putting it in the game

`new_ranger.patch` holds the code the new model needs. **Don't apply it without the model**: it uses
bones that the current ranger does not have. It was made against commit `e8c2ea7`, and does this:

- Uses the right hand bone `HandR`, which is called `HandR_2` in the current model.
- Moves six tufts of hair, `Hair1` to `Hair6`, on their own instead of the whole `Hair` bone.
- Keeps fists at full size in the poses made from code. The new animations shrink an open hand to 80%.

Steps:

1. Replace `player/ranger.glb` and its textures with the new ones, including the `.import` files.
2. Undo any other change to `HandR_2` in `player/character.gd`, then run
   `git apply player/ranger_source/new_ranger.patch` from the top of the repo.
3. Play both levels and check the run, throw, ring swing, glide and celebration.
4. Replace the build scripts here with the new ones, and delete the patch and these notes about it.

With the patch and the new model together, the hair swung up to 24 degrees without tearing and the
ring swing worked. His raised arm brushes through the bigger hair while he swings. Raising
`hair_looseness` on the `Character` node from 0.3 to 0.5 would make the hair livelier, but nobody has
checked that for tearing.
