# Tutorial island (working name)

Stage: brief, waiting on Dallas
Branch: `level/tutorial_island`
Scene: `levels/tutorial_island.tscn`

## Pitch

The Ruin Keeper rows Dac to a small rock near the village and sends him to the top on his own.
On the way Dac learns to run, jump, punch, spin and uppercut. Near the top he earns the multi-jump,
and at the top he earns swimming. He dives off the summit into the sea and swims home to the boat,
through water that stopped him when he arrived. It should feel calm and sunny, like a first morning
of playing, and take about five minutes. The closest level in another game is Geyser Rock in Jak and Daxter.

## Where it sits in the story

- Second area of the prologue, after the opening in the village ([story.md](../story.md#the-shape-of-the-game)).
  The Ruin Keeper prompts the trip, and a boat takes Dac there ([world.md](../world.md#places)).
- The friend is still a boy, with no salamander on Dac's shoulder ([characters.md](../characters.md#his-best-friend)).
- No sorcerer and no machines: they arrive at the start of act one. *Inferred* from story.md.
- When Dac leaves he has the multi-jump and swimming, and the village's deeper water is open to him.
- **Not yet in canon, proposed here:** the sage rows Dac over, stays at the landing and says a few
  lines of dialogue there. The friend stays in the village. The island is an old maker ruin with
  dark lanterns that Dac relights on his way up.

## What the player has and learns

- **On arrival:** run, single jump, landing roll, punch, spin kick and uppercut. No chained jumps,
  sphere, swimming, glide or ring swing.
- **Taught here:** the base moves, then two unlocks, as Dallas decided. Each lesson is a place where
  only that move works. The player is never told what to press.
  - *Punch:* the first lantern checkpoint sits on the only path. Walking past leaves it dark
    ([gameplay.md](../gameplay.md#structure)), and the next dark lantern blocks a narrow ledge.
  - *Spin:* a ring of small breakable pods around one platform. A spin breaks them all at once and
    releases Whorls. A punch breaks only one at a time.
  - *Uppercut:* a ledge just too high for the jump, with Whorls on top. See the open question about
    the 20 cm margin.
  - *Multi-jump:* the pickup sits at the foot of a cliff whose steps are about 2.5 m, then 4 m.
    Those steps were out of reach a moment before. A long, flat run-up leads to the 4 m step.
  - *Swimming:* at the landing, deep water turns Dac back and Whorls float out of reach over it.
    After the unlock at the summit, the only way down is a jump into the sea.
- **Found here:** the multi-jump and swimming.

## Beats

1. **Landing** (30 s). Dac steps off the boat onto a beach. A line of Whorls leads inland to teach
   running and collecting. Shallow water lets him wade, deeper water turns him back, and the Whorls
   over it stay out of reach.
2. **Stepping stones** (45 s). Single jumps over gaps of 3 to 5 m and up steps of 1.5 to 2 m. The
   first lantern checkpoint waits at the end.
3. **The lantern ledge** (45 s). He punches a dark lantern to open the way, and finds the pod ring
   for the spin.
4. **The high ledge** (30 s). An uppercut up to a ledge the jump can't reach. A second checkpoint is on top.
5. **Multi-jump shrine** (60 s). He takes the unlock and climbs the cliff with chained jumps. Gaps
   widen to 6.5 m.
6. **Summit and swimming** (30 s). At the top he takes the swim unlock and sees the boat far below.
7. **The dive and the swim home** (60 s). He dives into the cove and swims along the coast, with
   one short dive under a rock arch. He collects the Whorls he couldn't reach in beat 1 and climbs
   onto the boat. The boat is the goal.

## Collectibles and secrets

- **40 Whorls** (proposed). About 30 are on the way, and about 8 are over the water at the landing
  or on the far side of the multi-jump cliff. Both sets are reachable later in the same visit.
- **1 Observer**, hidden in a cave under the summit that he reaches while swimming.
- **2 Whorls on a sea stack that need the glide**, as the first example of returning with a later
  ability. Optional.

## Enemies and hazards

- No enemies (proposed): see the story section. The lanterns and pods are the targets.
- Deep water before the swim unlock (new behavior, see the open questions).
- Falls from the cliff send Dac to the last lit lantern (existing respawn).
- The reef fish past the island's edge after the unlock (exists in the village, where it is tied to
  the village's coordinates).

## New things to build

- Two ability pickups (multi-jump and swim) that inherit `ability_pickup.tscn`, and a breakable pod.
- The island's boat, which returns Dac to the village. It stands in for the goal and the results
  screen (see the open questions).

Art, sound and dialogue, costed at stage 3: island rocks and the beach, lantern reuse, the sage's
rowboat (`reef_raft.glb` may do), the Ruin Keeper model (a Meshy model exists in
`concept_art/sage/ruin_keeper/`, not rigged), two pickup models, and three to five lines for the sage.

## Changes outside this level

Other areas depend on these too, so each gets its own branch and a pull request into `main` that
you approve, instead of living on `level/tutorial_island`.

1. **Ability gates**: chained jumps, swimming and the sphere become unlocks in `player/player.gd`,
   checked with `Progress.has_ability()` like the glide. In the same change, the bot routes for
   `level_1` and `level_2` get `multi_jump` in `abilities`, and `level_2` also gets `sphere`, because
   the ring swing throws it.
2. **The village's opening**: Dac starts in a lagoon he can swim in. Before the swim unlock it needs
   shallow water or the deep-water behavior below.
3. **Reusable water and deep water before the unlock**: an area that sets the water level, with the
   reef fish placed per area. Today both are hand-wired into `ferry_steps.gd`. In deep water before
   the unlock, Dac splashes, flails briefly and lands back on the last dry ground, with no lost petals
   (proposed).
4. **The boat at the village wharf** that loads this island.
5. **Playthrough bot**: swimming and diving, then a punch or uppercut at a chosen route point and
   hitting targets that block the path. Until the bot can do these, beats 3, 4 and 7 stay unproven,
   and the gate page names them. I'd extend the bot before the blockout gate, since it is the
   main cost of that stage.

## Out of scope

Enemies and combat against them, the sphere, the glide, any Numa power, the friend, a cutscene
beyond the boat's arrival, a seamless crossing without a loading break, and tutorial text.

## Open questions for Dallas

1. **The island's name.** Minnow Key, Tadpole Rock, Keeper's Key or The Stepping Stone (from
   [open_questions.md](../open_questions.md)).
2. **Deep water before swimming** (open question 3). *My proposal:* he is set back on dry land with
   no damage. The fish stays reserved for swimming out of bounds.
3. **No enemies here?** *My proposal:* yes, since the machines arrive later. If you want a fight to
   teach the punch, it could be wild animals that aren't machines, which is new canon.
4. **The uppercut gate.** The uppercut rises 2.4 m and the jump reaches a 2.2 m ledge, so the gate
   is 20 cm. If that's too fine once I measure it, the uppercut is taught on high targets instead.
5. **Wordless button icons.** Is a button glyph over the uppercut ledge allowed, or is it tutorial
   text? The uppercut is a combo, so it is the hardest move to discover with nothing on screen.
6. **The end of the island.** Should climbing onto the boat show the results screen as today, or go
   straight back to the village (open question 5)?
7. **What the unlocks are in the story.** They could be maker relics at shrines, or the sage's
   teaching. *My proposal:* relics, and the sage reacts when Dac returns.

## Gate log

Newest first: date, gate, decision, then the numbered notes.
