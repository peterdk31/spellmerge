# Thunderbolt: a bolt from the sky onto its caster (design)

Status: **built** (2026-12-20; docs/CARRIERS.md, "Thunderbolt"). All answers are the owner's, 2026-12-20. The card is named **Thunderbolt** (carrier `thunderbolt`), so it is not mixed up with the Lightning element.

## The idea

A carrier card. When cast, a bolt comes down from the sky onto **the caster's own spot**. It hits
every body in a circle there at once, **the caster included** (the owner, 2026-12-20: "Hurts its
caster"). There is no warning for players. Enemies who cast it have their own wind-up, and that
wind-up is the warning, so it stays fair. To make it strike somewhere else, a player uses another
card: Homing, an `on hit` (or another trigger), Penta, a Totem, Skyfall or Chain (the
owner: "If you want to have it strike elsewhere, you need to use either homing or an on hit effect
(or Penta or orbit etc)").

So the bare card is a risky self-centred nuke, and the cards around it decide where it lands.

## Simulation

- **Carrier** `thunderbolt` (`core/spells/carriers/thunderbolt.gd`, `CarrierThunderbolt`), with rows of its own,
  as Lob and Pulse have. It is no row of the projectile manager.
- **Hit:** at its cast, `CarrierKit.strike_round` over its `radius` at the strike point, once,
  outward. It hits everyone, caster included. Then come its `blast`, its `on expire` and its
  elements touching the floor (as a lob's landing does).
- **Starting numbers** (tuned against Lob and Hammer): `radius` 30, `wind_up` 0.15, `wind_down`
  0.45, `mana_cost` 10, damage about 2.5 bolts, `lifetime` 0.3 (the look's time, and Hold's
  repeat).
- **Traits:** `HIT`, `STEERABLE` (Homing places it, `homes_at_once`) and `REPEATING` (Hold). It is
  not `PROJECTILE`, `RAY`, `OBJECT`, `ARC`, `GUARD`, `STAYS`, `DURATION` or `ATTACHED`. It meets no
  wall: it comes from above.
- **Chain** needs `FLIES | RAY` today. The strike gets a new tag, `SKY` ("it comes down from
  above"), and Chain's need becomes `FLIES | RAY | SKY`. The new tag goes in the tag table in
  docs/CARRIERS.md.
- **Native:** the hit is `strike_round`, which already exists. The look's per-frame rows are a
  `MoteKernel.strike_rows` method mirrored by GDScript, with a compare test (native by default,
  the owner 2026-12-17).

## Every card on it

| Card | On a strike |
| --- | --- |
| **Homing** | Strikes the nearest foe within Homing's own reach. With none in reach, it strikes the caster's spot. |
| **Chain** | Strikes again from the sky on the next foe in `CHAIN_RANGE`, for each jump. No special timing: the next bolt lands the next step (the owner). |
| **+2 / +3, Mirror, spread** | Every extra bolt lands **at once, on the same spot**, stacked (the owner). They are drawn as **one** bolt with more strands and a brighter core, not N overlapping bolts. |
| **Nova** | Its 8 bolts land on a ring around the caster, about one strike-width out (the owner: Nova's exception to "stacked"). |
| **Penta** | Each of the five ring points strikes its own spot. The wizard in the middle is outside all five circles unless Bigger reaches them. |
| **Orbit** | Wasted (the owner, 2026-12-21): Orbit's 3 s `lifetime_base` made the bolt hang on screen after its one hit, and an instant strike has nothing to circle, as with Pulse, Hammer and Lob. |
| **Totem** | The totem strikes its own spot every gap: a lightning-rod post. Its own side's spells pass through it (`LAYER_POST`), so it does not break itself. |
| **Skyfall** | The hole opens up the screen as usual. After its delay, the strike lands on the floor under the hole: a delayed strike away from the caster. |
| **Hold** | A storm while held: it strikes again each time the last bolt is over, on the caster or on the target Homing picks then (the owner). Mana is set aside as Hold always does. |
| **Echo** | Strikes again a moment later at half damage, cast anew from wherever the caster is then. |
| **Bigger** | A wider circle. The bolt, its strands and the impact ring are drawn as big as the circle (the lesson of #1468; a test compares drawn size to hit size). |
| **Blast** | A second burst ring at the strike point, as on every carrier. |
| **Heavy, Jolt, Possess, Barrier, Siphon, Relay, Pull, Charge, Overcharge, Faster Casting, Recoil, Spill, Lumber (damage)** | They work as on any carrier that hits. Heavy shoves outward from the centre. Pull drags the caster to the body it bit (with Homing that is a gap closer). |
| **Reach** | Stretches Homing's reach and Chain's reach. With none of those, it does nothing (wasted alone). |
| **Wasted** (marked in the builder) | Bounce, Return, Ghost, Spiral, Sticky, Linger, Plow, Pierce, Orbit, Point Blank, Faster, Slow, Sniper, Growth, Magnet, Zap, Shield, Deflect, Taunt. |

| Trigger | On a strike |
| --- | --- |
| `on cast`, `on hit`, `on kill`, `on expire`, `on reaction` | Work. `on hit` fires on the caster too when the strike hits them. |
| `on near`, `on hurt`, `on any cast` (they need `DURATION`), `timer`, `on recast`, `on wall`, `on block` | Wasted, with Hold too (the owner). |

## The look (VFX is the critical part)

**The bolt.** A jagged main channel comes from above the top of the picture down to the strike
point, with 2 to 4 forks that branch off and die out short. Its shape comes from the bolt's own id (its row's
birth count), so a replay draws the same bolt. It is regenerated 2 to 3 times during its life for
the classic flicker.

- **Timeline (about 0.3 s):**
  - 0 to 40 ms: the bolt grows downward from the sky to the ground. The Smooth rule says no
    one-frame pop; the hit itself is instant in the simulation.
  - 40 to 100 ms: full brightness, a light-grid flash and a small shake.
  - 100 to 300 ms: 2 re-flickers, then a fade with an afterglow.
- **Ground:** an impact shockwave ring the size of the hit circle (a distortion is allowed: it is
  an effect), spark motes thrown outward, and a scorch decal that fades over about 4 s
  (`decal_pages`).
- **Colour, uninfused:** a near-white core, with a glow in the caster's tint, as beams use.
- **Infusions** (the owner: tinted glow, braided strands). The core stays near white, so it always
  reads as lightning. With one infusion, the glow, forks and impact take its tint. With two or
  three, the channel braids into one strand per element, twisting round each other and meeting at
  the impact. Each element adds its own flourish at the impact:
  - Fire: embers and a hot orange scorch.
  - Frost: ice shards and a frosted ring.
  - Lightning (the element): extra crawling arcs on the ground.
  - Void: a dark core with a bright violet rim, sucking inward for a moment.
  - Oil: a dark splash ring with a light rim (Oil's dark tint gets a light outline so it reads on
    dark floors).
  - Water: spray droplets.
  - Storm: a gust ring that pushes the motes out.
  - Mend: a soft green bloom, no scorch.
- **Stacked bolts** (+2/+3 and the rest): one bolt with more strands, a thicker core and a bigger
  flash. Their brightness is capped so it never whites out the screen.
- **An enemy's wind-up:** a dark cloud shadow gathers over the spot it will strike, with a
  crackling ring on the ground, for the length of the enemy's wind-up.
- **Sound:** a crack at the strike, and a low rumble tail.
- **Accessibility:** the screen flash follows the flash settings (`flash-kinds.md`).

## As built

- **Reach** (the owner, 2026-12-20: "follow the design"): wasted alone, working beside Homing or Chain, through the carrier's rules data (`Carrier.numbers_with_cards`, read by the compiler as a
  need's `or_cards`), so the builder and the card rules check agree.
- The bolt's channel is drawn crisp (two widths, by whole pixels, normal blending), and only its
  impact's flash and the light it throws on the ground are added light (the owner, 2026-12-20:
  "crisp + additive bloom at the impact"); an Oil bolt's dark glow still reads round its core.
- Bigger grows the channel 1:1 with the hit circle; the braid, and full damage and status on the
  caster, stay as built (the owner, 2026-12-20).
- An enemy's warning is the leap's landing ring round its feet, with a cloud's shadow gathering
  inside it as the wind-up runs (`telegraph_ring.gdshader`, `ring_cloud`).

- **Where it lands is `CarrierSky`'s** (`core/spells/carriers/sky.gd`), which the Bell shares (the owner,
  2026-12-24: "like thunderbolt, it always just casts on the caster, unless it is using homing").
- An AI casts a homing one at any foe within Homing's reach (`CastSense`), not only at one beside it.

## Open questions

None. The owner answered all of them on 2026-12-20.
