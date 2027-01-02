# Numa and the Ruin Keeper

Use the [teal Ruin Keeper](../sage/ruin_keeper/colors/tidepool_gold_teal.png), the [four shrine carvings](four_elements.png) and the **Portrait** HUD as the visual references. The demos explore how these ideas could play. Their move lists, timings and level goals are examples, not a commitment to build twelve abilities.

## The sage teaches through ordinary chores

![Ruin Keeper in front and three-quarter views](../sage/ruin_keeper/colors/tidepool_gold_teal.png)

The boys’ unofficial babysitter is an inventor who lives in a windswept cliff observatory. Keep the floating hands and feet, sea-blue skin, teal poncho, broad white moustache and oversized stone helmet. Gold spiral channels connect his skin, helmet and staff to the ancient machinery. His markings stay gold even when he demonstrates another element.

In the [kettle scene](../sage/ruin_keeper/observatory_kettle.png), Solar powers the stove and Current adjusts the draft. The sage lifts the kettle and catches Dac’s hand: “I said the fire was out. I didn’t say the stone was cold.” That lesson explains why Ember can leave heat behind.

He knows more about the reef than he admits. Whether the sorcerer knows his future self is open. So is his name: the boys could call him Kettle while the sorcerer calls him Master Ebbet.

For the first 3D study, isolate the head and helmet as one part. Check the moustache silhouette, eye clearance under the helmet and spiral relief from the side before texturing. Keep the hands, footwear, torso and staff out of that study.

## One source, four recognizable shapes

![Pearly Numa feeding Solar, Current, Bloom and Ember](four_elements.png)

Raw Numa is pearly white with flecks of all four colors. A carving gives it a job. Players should recognize that job from the shape even when the light is off. Violet means a fault in any channel. Leave the underlying shape visible.

| Pickup and spring | Mark | Island use | Surge attack study | Haptic cue |
| --- | --- | --- | --- | --- |
| [Solar](surges/solar.png) | Amber-gold spiral | Wake a tide clock | Triple shot | Firm tap and two fading ticks |
| [Current](surges/current.png) | Turquoise wave | Fill a sail | Wind shear | Swell and recede |
| [Bloom](surges/bloom.png) | Green leaf | Restore a garden | Vine strike | Two low pulses |
| [Ember](surges/ember.png) | Vermilion flame | Heat a stone | Fireball | Uneven crackles |

Use the center pickup and right-hand spring on each sheet. The full-body transformations on the left are retired. **Keep Dac’s model unchanged.** Put temporary reactions in the portrait and lasting progress in the tablet.

## Permanent moves survive the end of a Surge

Glide and Ring Swing stay available once learned. A pickup starts a temporary Surge. In the demo, collecting again refills the ring, pausing freezes it and the last three seconds warn the player. When it empties, the glow and expression return to normal. Show a permanent move prompt only where it helps.

The [Ember updraft](ember_lift.png) is a first playtest idea. Show a lit brazier, then a cold one below a visible reward. Dac lights it with Ember and rides the rising air with Glide. Keep the brazier hot after the Surge ends so a missed jump costs a retry, not another pickup. Keep this route optional.

## Try the two studies offline

Open the HTML files directly in a browser after extracting the package. Each contains its own editable CSS, JavaScript, art, synthesized effects and Luckiest Guy font with its Apache 2.0 license. No server or Godot import is needed. Click a control to enable audio. Rumble depends on browser and controller support. Physical DualSense feedback still needs testing.

* [Pause wheel](ui/pause_wheel.html): L1/R1 (Q/E) rotate the six stone sections around upright content. Use the D-pad (arrows), Cross (Enter) and Circle (Escape) to navigate. Triangle (T) replays assembly. Square (R) resets the demo. Try a locked ability and listen for the stone settling into place.
* [Surge HUD](ui/surge_hud.html): L1/R1 (Q/E) choose an element. Square (Space) collects, Circle (F) attacks, Triangle (T) skips to the warning and R2 (C) changes the move cue. L2 (H) compares discarded layouts. Portrait is the default.

The loose WebP sheets are for reuse. Editing them does not update the embedded copies. In [abilities](ui/abilities.webp), each row contains three 192 px tiles. Read rows in table order. [Portraits](ui/moods.webp) use the same order across four columns, with the alternate expression below. [Seals](ui/elements.webp), [pickup marks](ui/marks.webp) and [journal paintings](ui/ink.webp) run left to right. The [six menu badges](ui/badges.webp) follow wheel order across two rows atop the [stone ring](ui/slab.webp).
