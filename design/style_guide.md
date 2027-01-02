# Style guide

## The bar

"The same caliber and quality as something like Jak and Daxter 1 … or Rayman 2. Those are kind of the
bar I'm holding up." **Decided**, 2027-01-02. Gameplay still comes before art: a level gets art only
after its blockout is fun (see [levels/README.md](levels/README.md)).

## Level of detail

| Entry | Status |
| --- | --- |
| Low-poly, smooth-shaded, "more like how Jak or Rayman would look shaded." "More like Rayman in nature … far less mesh." | Decided, 2026-12-25 and 2026-12-27 |
| Models must match the concept art closely: "an accurate 3D representation of the concept art to the tee." No "watered down or budget version." | Decided, 2026-12-25 |
| "We shouldn't have flat colors." | Decided, 2027-01-02, about ancient technology art. *Inferred* to apply generally. |
| Faces are painted onto the head; expressions swap textures. | Built that way; adopted |
| Polygon budgets and texel density | Open. The agent's Meshy guide (artifact f2815875 in thread T-01a2b58e) has proposals. |

## Palette

| Who or what | Colors | Status |
| --- | --- | --- |
| Dac | Blue tunic and browns ("colors of Jak"), copper-orange hair (Rayman's copper), orange neckerchief, gold spiral, cream wraps, fair skin | Decided, 2026-12-25 to 2026-12-29 |
| Raw Numa | Pearly white with flecks of the applied colors | Decided, 2026-12-31 |
| Applied Numa | Amber gold, a blue, a green, and fire | Decided, 2026-12-31. Exact hues adopted from [four_elements.png](../concept_art/numa/four_elements.png). |
| Unstable Numa and the sorcerer's machines | Violet. Violet means the sorcerer or a fault; keep it off anything friendly. | Decided, 2026-12-31 |
| Ancient machinery and Numa markings | Gold, as "a consistent sort of color scheme … brand for the ancient civilization and the Numa stuff." Not too blue: "The tech is too blue." | Decided, 2026-12-31 and 2027-01-02 |
| Automatons | Red glowing eyes, little gold, a violet core | Decided, 2026-12-31 |
| UI symbols | Sun gold `#FFBE29` on deep navy `#102E47`, seafoam `#62D6CF` for motion, shell cream `#FFF3CB` for highlights | Adopted proposal (artifact "Dac's island magic" in T-01a2b58e) |
| Islands, village and levels | | Open |

## Shape language

| Entry | Status |
| --- | --- |
| The gold spiral is the game's design-system mark: on Dac's chest, the Whorl's tail, and Tide curl, the spiral that marks Dac's current target. | Decided, 2026-12-30 |
| Each applied kind of Numa has its own shape, readable without color: spiral (Solar), wave (Current), leaf (Bloom), flame (Ember). | Adopted |
| Islanders have no neck and floating hands and feet. | Decided for Dac and the sage. *Inferred* for other islanders. |
| Round, rugged, natural shores and cliffs. Nothing square where land meets water. | Decided, 2027-01-02 |
| Ancient machines are obscure like Precursor technology. No murals, no likeness of the makers. | Decided, 2027-01-02 |
| Automaton weapons are extensions of their arms. No emblems or flags on enemies. | Decided, 2026-12-31 |
| Expressions are casual, peaceful and playful, never "crazy or sinister." | Decided, 2026-12-28 |

## Chosen reference art

| Subject | Chosen | Rejected or set aside |
| --- | --- | --- |
| Dac | [island_hero/curiosity/](../concept_art/player/island_hero/curiosity/painted_turnaround.png) (the "Curiosity" design); emblem and feet combination [feet_02_wraps_mark_05_spiral.png](../concept_art/player/island_hero/painted/feet_02_wraps_mark_05_spiral.png). Keep [expressions.png](../concept_art/player/island_hero/expressions.png) and `faces/` for reference. | Superseded: the earlier B1 ranger, [b1_final_copper_gradient_hair.png](../concept_art/player/b1_final_copper_gradient_hair.png), and all `concept_art/player/b*`, `a_*` and `c_*` sheets. *Inferred:* Dallas redirected the hero on 2026-12-27 and the game now uses the island hero. Other `painted/` feet and marks are kept options. |
| Dac's render style | [smooth_low_poly_render_soft_hair.png](../concept_art/player/styles/smooth_low_poly_render_soft_hair.png), from style 1, [low_poly_console_render.png](../concept_art/player/styles/low_poly_console_render.png) | Rejected: `cel_anime`, `clay_stop_motion`, `pixel_art_sprites`, `franco_belgian_comic`, `painterly_key_art` |
| Alternate outfit | [b2_deckhand_unlockable_outfit.png](../concept_art/player/b2_deckhand_unlockable_outfit.png), "maybe" an unlockable | |
| Glider | [day_ferry.png](../concept_art/player/island_hero/gliders/day_ferry.png). [night_ferry.png](../concept_art/player/island_hero/gliders/night_ferry.png) is an unlockable cosmetic. | Rejected: the other eight sails in `gliders/` |
| The friend | [salamander_3_blue_one_spyglass_turnaround.png](../concept_art/friend/salamander_3_blue_one_spyglass_turnaround.png), [option3_blue.png](../concept_art/friend/option3_blue.png) for the boy | Rejected: `option3_orange*`, options 1 and 2 in `boy_options.png` and `salamander_options.png`, `salamander_1_turnaround.png`. Outdated: `shoulder_3d_*` show the left shoulder; he rides on the right. |
| The sage | [tidepool_gold_teal.png](../concept_art/sage/ruin_keeper/colors/tidepool_gold_teal.png) | Rejected rounds were not committed |
| Villagers | [miri](../concept_art/villagers/miri_turnaround.png), [pip](../concept_art/villagers/pip_turnaround.png), [bram](../concept_art/villagers/bram_turnaround.png), [vela](../concept_art/villagers/vela_turnaround.png) turnarounds | Adopted. `ferry_steps.png` and `morning_at_the_quay.png` are unreviewed. |
| Numa | [four_elements.png](../concept_art/numa/four_elements.png); the center pickup and right-hand spring on each sheet in `numa/surges/` | Retired: the full-body transformations on the left of each Surge sheet |
| Pause menu and power HUD | [pause_wheel.html](../concept_art/numa/ui/pause_wheel.html); the Portrait layout in [surge_hud.html](../concept_art/numa/ui/surge_hud.html) | Rejected: the Ribbon, Halo, bar and separate-ring HUDs |
| Health | B, Heartleaf, in [health_meters.png](../concept_art/island_magic/health_meters.png) | Kept as concept art only: the other meters, `health_charms.png` |
| Collectibles | 5, Whorl, in [orbit.png](../concept_art/island_magic/orbit.png); 2, Observer, and 5, Gyre, in [ancient_collectibles.png](../concept_art/island_magic/ancient_collectibles.png) | Rejected: Bell (9) and the `driftlings` sheets, `relics.png`, `relic_hud.png`, `island_pairs_09.png` |
| The sorcerer | [10_commander.png](../concept_art/enemies/sorcerer/10_commander.png) | Kept as possible mini-bosses: [07_ruined_scholar.png](../concept_art/enemies/sorcerer/07_ruined_scholar.png), [11_hooded_figure.png](../concept_art/enemies/sorcerer/11_hooded_figure.png). Kept, not chosen: `12_cloaked_traveller.png`. Rejected: designs 1 to 6 and 8 to 9. |
| Automatons | [automatons_v3.png](../concept_art/enemies/automatons_v3.png) and the Meshy sheets in `enemies/meshy/{trooper,grunt,drone,brute}/` | Rejected: `automatons.png` and other sheets with emblems, `city_flags*.png`. *Inferred* from which sheets match Dallas's 2026-12-31 notes. |
| Robot and freed animals | The Meshy sheets in `enemies/meshy/robot_*` and `freed_*` | Rejected: the half-animal, half-armor sheets `wildlife_turned.png` and `wildlife_robots.png` |
| Ancient technology | [tidebell.png](../concept_art/ancient_technology/underwater/tidebell.png) for the Tidebell; the game's gray box follows layout B, "Falling Tide" | Unreviewed: the other sheets in `ancient_technology/` |
