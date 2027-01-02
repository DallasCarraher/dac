# Movement metrics

Size platforms, gaps and ledges from these numbers. They were measured on 2027-01-02 by driving the
real player scene in Godot 4.8 (headless, 60 physics frames a second) on box platforms, at commit
`22fefce`. The tuning values live in `player/player.gd` as `@export` variables, and Dallas tunes them,
so **re-measure after any change to that file** and update this page.

"Gap" means the open distance between two platform edges. Dac runs at full speed and jumps as late as
he can, using coyote time. Every gap up to the number listed succeeded; the next 25 cm step failed.

## Body

| Measure | Value |
| --- | --- |
| Collision capsule | 0.8 m wide, 1.8 m tall. Doorways and tunnels need at least 2 m of headroom. |
| Run speed | 7.2 m/s, reached in about 0.12 s |
| Run speed while locked on to an enemy | 5 m/s |
| Coyote time, jump buffer | 0.1 s each |

## Jumps

Pressing jump again within 0.2 s of landing chains the next, higher jump. The third needs a run of at
least 4 m/s; standing still, the chain goes 1, 2, 1. After the third the chain starts over.

| | Jump 1 | Jump 2 (chained) | Jump 3 (chained, running) |
| --- | --- | --- | --- |
| Height, button held | 2.1 m | 2.87 m | 4.14 m |
| Highest ledge he can land on | 2.2 m | 2.95 m | 4.25 m |
| Airtime on flat ground | 0.70 s | 0.80 s | 0.97 s |
| Distance on flat ground at run speed | 5.2 m | 5.9 m | 7.1 m |
| Longest gap, same height | **6.0 m** | **6.75 m** | **8.0 m** |
| Longest gap, landing 2 m lower | 7.0 m | 7.75 m | 8.75 m |

A tap of the jump button gives 0.73 m. The third jump is hard to set up at a chosen spot, so don't make
an 8 m gap mandatory without a long, flat run-up for the chain. *Inferred:* for a required jump, stay
about 1 m under these limits so a player who mistimes slightly still makes it.

## Glide (unlock)

Press jump again in the air and hold it. He sinks at a steady 2 m/s while keeping run speed, 7.2 m/s,
so he travels **3.6 m forward for every metre he drops**.

| Start | Distance past the edge when he is back at the starting height | 2 m lower | 5 m lower | 10 m lower |
| --- | --- | --- | --- | --- |
| Jump 1, glide opened at the top | 10.5 m | 17.7 m | 28.5 m | 46.5 m |
| Jump 3, glide opened at the top | 18.8 m | 26.0 m | 36.8 m | 54.8 m |

## Ring swing (unlock)

| Measure | Value |
| --- | --- |
| Ring catch range | Within 9 m of his hands (1.2 m above his feet) and within 50° of where he faces. Throw to catch. |
| Rope length | He hangs 3.5 m below the ring. |
| Top swing speed | 10 m/s. Holding forward builds the swing. |
| Letting go | Jump adds 5 m/s upward. He keeps the extra speed and falls more gently (25 m/s² instead of 36) until he lands. |
| Best landing distance past the ring, at the height he jumped from | 9.9 m for a ring 3 m up and 3 m out from the edge, 10.9 m for 5 m up and 4 m out, 11.4 m for 6 m up and 6 m out |

The landing distances took well-timed releases after up to three seconds of swinging. Plan for less.

## Water

| Measure | Value |
| --- | --- |
| Swim speed | 4.6 m/s, or 7.6 m/s holding the attack button |
| Dive | Down to 3.25 m below the floating position, at 3.6 m/s |
| Jump out of the water | Feet reach 0.85 m above the surface |

Whether swimming is an unlock is in [gameplay.md](gameplay.md).

## Attacks that move him

| Measure | Value |
| --- | --- |
| Lunging punch | Carries him 2.25 m forward, reaches 1.55 m |
| Spin kick | 1.85 m radius. The first spin in a jump slows his fall for 0.24 s. |
| Uppercut (jump at the end of a punch) | Rises 2.4 m |
| Sphere throw | 5.5 m range, 20 m/s. With the ricochet upgrade, 26 m and two bounces. |
| Lock-on | Enemies within 14 m; lets go past 18 m |
