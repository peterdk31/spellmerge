# Carriers

A carrier is what a carrier card fires: an atom (the Atom and Bolt cards), a rune, a beam, a dash, a portal and so on. The carrier
is the important part of a cast. **Each carrier decides for itself what it does with every other
card on it, both in what the card does and in how it looks**, and it has to decide every one:
there is no default.

The code is in `core/spells/carriers/`: one script per carrier (`atom.gd`, `beam.gd`,
`dash.gd`...) on the base `Carrier` (`carrier.gd`). A carrier is known by its name: a carrier card
says `carrier = &"beam"`, and `Carriers.of(&"beam")` (`carriers.gd`) finds it. Carriers are never
numbered, so adding or removing one never touches another card's file.

## Which cards do nothing on a carrier: worked out, not written

A carrier says what kind of thing it is, in `traits()`: its tags (`CarrierTraits`, declared once;
the owner's rework of 2026-11-30, docs/DECISIONS.md), and nothing about other cards. A tag is there
only because a card, or the AI's summary of a cast (`CastSense`), asks about it:

| Tag | What it is | Carriers |
| --- | --- | --- |
| `PROJECTILE` | A shot flying out on its own, along a path through the world. | bolt/atom, swap, polymorph, black hole, rocket |
| `RAY` | A line that is there at once. | beam |
| `OBJECT` | A thing in the world, apart from its caster, that other cards ride on. | bolt/atom, swap, polymorph, rune, pool, wall, field, portal, black hole, rocket, bell |
| `DURATION` | It lasts a while, not over at once. | all but hammer, javelin, whip (nor its waves), teleport, spray, thunderbolt (a lob too: its time in the air) |
| `WAVE` | A ring that goes out all round the point it is cast at, as a shot does. It has no aim: the AI reads it as an area round its caster. `on near` is armed on it at once: round its caster, it is over before they could step away. | pulse |
| `HIT` | It hits things itself. | all but field, portal (a lob: its burst where it lands; a bell: its ring once it is struck) |
| `STEERABLE` | Homing can steer it (turn it, bend it, place it on a target, or creep it toward one). | bolt/atom, swap, polymorph, rune, pool, wall, beam, dash, teleport, leap, portal, black hole, lob, saw, wisps, rocket, thunderbolt, bell |
| `GUARD` | It can stop or turn other shots. | all but field, spray, portal, leap, burrow, black hole, wisps, lob, saw, thunderbolt, bell |
| `MOVEMENT` | It moves its caster. | dash, teleport, leap, burrow |
| `TRAVEL` | It moves its caster along a way over the ground, over time. | dash |
| `ATTACHED` | It stays with the body that casts it, so it never hits that body (`CarrierKit.spared`); anything else spares it only until it has left it (it hits its caster when it bounces or bends back into them). A copy cast by a point has no body to spare: a Penta's ring of swings or hammers, aimed in, hits the wizard in the middle, as a Penta's beams do (the owner, 2026-11-30). | swing, flurry, hammer, javelin, whip (and its waves), flail, smash, claws, chakram, spray, dash, teleport, leap |
| `REPEATING` | Held, it is cast anew each time it is over. | swing, flurry, a whip's waves, flail, smash, claws, chakram, spray, pulse, lob, thunderbolt |
| `GRANTS` | It grants its cards to the shots it lets go (docs/milestones/field.md); its own shot wears none of them but Growth (`SpellLaunches`). | field |
| `MINION` | It makes a body of its own that stays and acts for its caster. | none of the carrier cards: the Totem's (`Totem`, which the runtime makes beside them) |
| `GATE` | It opens a way through the world that shots and bodies take. | portal |
| `AIRBORNE` | What it moves is in the air while it lasts: nothing hurts or meets its caster, and its caster casts nothing until it lands. | leap |
| `UNDER` | Its caster goes under the ground while it lasts, steered by whoever drives it: nothing reaches it there, it casts nothing, and it strikes where it comes up. | burrow |
| `WELL` | It pulls foes in toward it and bends and eats the shots near it. Read only by the AI's summary (`CastSense.pulls`). | black hole |
| `ARC` | It is thrown in an arc and lands: over everything while it flies, it meets nothing on the ground until it comes down, so bounce hops it on again where it lands and return throws it back to its caster. | lob |
| `STAYS` | It leaves a thing of its own in the world, apart from its caster, that stays a while: Taunt draws the other teams to it. | rune, pool, wall, field, portal, black hole, bell (and the Totem's) |
| `FLIES` | What it hits with flies through the world on its own and can turn to fly at another body: Chain flies it on to the next foe (the owner, 2026-12-18: "Chain should always chain the current projectile"). Not a black hole (a well that stays), nor what strikes from the hand (a javelin's lunge, a spray's jet). | bolt/atom, swap, rocket, saw, wisps, chakram, lob |
| `SKY` | It comes down from above onto a spot: it meets no wall and flies nowhere, but Chain strikes again from the sky on the next foe (docs/milestones/thunderbolt.md; the owner, 2026-12-20). It has no aim: it comes down on its caster, or where a card says (`CarrierSky`). | thunderbolt, bell |
| `SHUTS` | It shuts a place in where it fell, and neither moves nor grows once it stands: orbit and growth do nothing on it. | bell |
| `SWAYS` | It is held out from the hand and can weave from side to side: Spiral shapes it, as it does what flies. | a whip's waves (what a whip becomes with Spiral, `Carrier.with_cards`) |

Two other things a carrier says are not tags, because no card's need names them:

- **The number fields it uses**, in `numbers()` (`CarrierNumbers`: `SPEED`, `SHOTS`, `SPREAD`,
  `PIERCE`, `REACH`, `SWARMS`): where a number card's number counts (`StaffCompiler._numbers_count`); one of
  its carrier cards may use fewer (`numbers_of`: a Scythe's whole turn has no aim to spread). What a
  reach card stretches is the carrier's too (`stretch_reach`: a flight's life, else its `ray_length`;
  a lob both, a saw its life).
  `SWARMS` says its shots come as whole swarms of its card's `shots`: a card that adds shots (+2, +3)
  adds that many swarms (`CompiledSpell.swarm_shots`, a swarm's count; the wisps).
- **What only the engine asks**, each a method that answers false unless the carrier says
  otherwise: `shield_on_touch` (its shield stops only the shots that touch it), `payload_outward`
  (a payload leaves outward from the shot's caster: a rune, a pool), `homes_at_once` (a beam, a
  teleport, a leap), `holds_staff` (a beam, a dash, a leap; one that circles leaves the staff free, `StaffPoses.strike_of`), `strikes_point` (a hammer, a javelin),
  `blocks_shots` (a wall, a bell, for the AI), `keeps_low` (a saw disc, wisps: what stops feet stops them, for the AI's line of fire), `changes_infusions` (a beam: burning, it can take on other elements, `change_tag`) and `poses_itself` (a swing, a hammer, a javelin, a whip, a flail, claws and a chakram start their own staff
  animation); and `own_blast`, the blast it carries of its own (0 but a rocket's burst).

Each kind of card says, next to its own definition and once for every carrier, what it needs from a
carrier (`ModifierBase.RULES` "needs" for modifier behaviours, `TriggerBase.NEEDS` for triggers; the flags
are `CarrierTraits`), as a support card names what it supports:

```gdscript
B.RETURN: {"any": PROJECTILE | WAVE | GRANTS},
B.BOUNCE: {"any": PROJECTILE | RAY | GRANTS | ARC},
B.REEL:   {"any": HIT},
B.CURL:   {"any": PROJECTILE | RAY | GRANTS},
B.SECOND_LOOK: {"any": PROJECTILE | GRANTS},
B.BROADSIDE: {"not": ATTACHED | WELL, "fanned": true},
B.CHAIN:  {"any": FLIES | RAY | SKY},
B.HOLD:   {"any": DURATION | REPEATING, "not": MOVEMENT, "or_cards": [B.TOTEM]},
B.HEAVY:  {"any": HIT, "or_cards": [B.BLAST]},
B.SECOND_CHANCE: {"any": HIT, "or_cards": [B.BLAST]},
B.SNIP: {"any": HIT, "or_cards": [B.BLAST]},
B.OUTBREAK: {"any": HIT, "or_cards": [B.BLAST], "infused": true},
B.PLOW:   {"any": PROJECTILE | TRAVEL},
B.SPILL:  {"not": MINION | GATE | GRANTS, "infused": true},
B.TAUNT:  {"any": STAYS, "or_cards": [B.TOTEM]},
E.HURT:   {"any": DURATION, "not": AIRBORNE | UNDER},
E.RECAST: {"any": DURATION, "not": UNDER},
E.NEAR:   {"any": DURATION, "not": UNDER},
E.ANY_CAST: {"any": DURATION, "not": AIRBORNE | UNDER},
E.BLOCK:  {"any": GUARD, "cards": [B.SHIELD, B.DEFLECT]},
E.WALL:   {"any": PROJECTILE | RAY | TRAVEL, "not_cards": [B.GHOST]},
```

A need may also name cards: `"or_cards"` stand in for the traits (what a blast strikes is the
carrier's hit, rules R4 F2), `"cards"` must be on the carrier, `"infused"` asks for an infusion on it, and
`"not_cards"` stop it where they work. A modifier's need may say `"infused": true`: it does something only with
an infusion that counts on the carrier (Spill: an element is what touches the floor; docs/milestones/oil-spill.md).
The compiler has no case per behaviour or trigger.

From those two the compiler works out, every time a staff is built, whether a card does anything
on a carrier: yes or no (Return needs a `PROJECTILE`, a `WAVE`, an `ARC` or one that `GRANTS`; a portal is none, so Return does nothing on a
portal). A card that does nothing is marked in the builder; no text explains it (owner, 2026-10-30:
the visuals are enough). A card not in `NEEDS` works on every carrier
(numbers, blast, echo, recoil). On a carrier that hits nothing, a blast carries an infusion and
heavy (`takes_infusion`, and heavy's `"or_cards"` in `ModifierBase.RULES` "needs"). A carrier that
hits nothing but passes an infusion on (a portal: what comes out of it takes its element and
status) says so in `takes_infusion`, and which infusions count in `takes_element` (mend, which has
no status, does nothing on a portal).

`tests/core/test_card_rules.gd` plays every card on every carrier in a small world and fails where
the answer is wrong (a card that does nothing but is not said to, or the other way round), so a
wrong yes/no answer is caught by CI; you don't need to run it to know what to write.

**Asking about one card.** `Spells.card_works(card_id, carrier)` (`StaffCompiler.card_works`)
answers yes or no to "does this card do anything on this carrier on its own?" before the card is
placed, with the same rules as a compile; for the builder, a reward screen or a bot.
`tests/core/test_carriers.gd` checks it against a real compile for every card on every carrier.

**A relic's grafts follow the same answer** (run loop RL7a, `CardGraft`): a relic that adds a card to
every carrier it fits (Splitting Seed's `on expire` on every projectile, Echoing Bell's `echo` on every
payload's carrier) is compiled as if the card stood in the staff, so it does what the card does on that
carrier and is simply not there where the card would be wasted. `test_card_rules.gd` plays every graft
of every relic on every carrier (`test_every_graft_works_or_is_wasted_on_every_carrier`), so a new
relic or carrier is checked the day it lands; a graft's tags (`CardGraft.on_traits`) are named as the
carriers' are here.

**Required fields**, in `required_fields()`: what a carrier card of this carrier must set above 0 (a
beam's `ray_length`), or at all when it is a resource (a polymorph's `turns_into`; its `turned_seconds` is how long); the spell validator checks them.

## Chain: the thing that hit flies on

The owner, 2026-12-18: "Chain should always chain the current projectile." A Chain card makes what hit
fly on to the next foe itself, at its own speed and with its own look, `behaviour_strength` jumps in all
(2; card levels), each to the nearest other foe within `SpellLimits.CHAIN_RANGE` of the hit, never the
one just hit nor the one before it, at the card's `damage_mult` (0.8), every hit card and `on hit`
riding each hit. It flies to where that foe stood: it may miss (the foe moved, a wall in the way), and
then it carries on as it would with no chain (expires, returns, bounces as its other cards say). How
each carrier does it is its own, all through `CarrierKit.chain_target` (the next foe) and a strike that
passes no chain (which would jump with a ray instead):

- **A shot of the projectile manager** (bolt/atom, swap, polymorph, rocket): it pierces a body for each jump and
  hits alone (`SpellLaunches._register_shots`); each hit turns it to the next foe
  (`SpellHits._fly_on`, `ProjectileManager.fly_on`, with life enough to get there); with none in reach
  the pierce its jumps gave it goes (`drop_pierce`), so a shot with none of its own is spent there. One
  stuck (Sticky), circling (Orbit) or on its way home (Return) does not turn.
- **A saw disc** lets go of its wall and rolls at the next foe; **a wisp** flies to it and mills round
  it; **a lob** is thrown on from where it landed; **a chakram's ring** flies on and comes back after
  its last jump (each section above).
- **A beam** keeps its jump: the beam bends on to the next foe as another ray (`SpellHits._jump`,
  `SpellFires._cast_jumps`), and so do its zaps' hits. A flying shot's zap jumps nowhere: the shot
  turns itself.
- **A thunderbolt** (`SKY`) strikes again from the sky on the next foe, the next step, when its
  strike caught one (`CarrierThunderbolt._chain_on`; the owner, 2026-12-20: no special timing).
- **A bell** (`SKY`) that lands on a foe drops another on the next (`CarrierBell._chain_on`).
- **Everything else** (swing, slam, claws, whip, flail, scythe, javelin, spray, pulse, pool, field,
  rune, wall, black hole, portal, dash, teleport, leap, burrow): nothing of it flies, so Chain does nothing and
  the builder lists it as wasted (`ModifierBase.RULES`: it needs `FLIES`, `RAY` or `SKY`). Nor does a blast's
  hit chain (`SpellStrikes._blast`), nor anything a strike all round hits (`_strike_round`).

## Totem and Taunt: a carrier cast by a post, and what stays behind drawing foes

**Totem** (`content/spells/modifiers/totem/`, `ModifierBase.Behaviour.TOTEM`, all of it in
`core/spells/totem.gd`; the owner, 2026-12-17: "make the decoy carrier into a modifier instead, called
totem"; the Decoy carrier card is gone, and a save's `decoy` reads as `totem`, `SaveMeta.RENAMED`) works
on every carrier. `totem, X` does not cast X from the wizard: it plants a totem a step
ahead (`SpellLimits.TOTEM_AHEAD`), a body of the caster's (`ai`'s Entities: a carved post holding a
copy of its staff), and the totem casts X with every other card of the spell from where it stands, at
the nearest foe (its controller aims it, a `AimController`), every `Totem.gap` seconds (X's wind-up
and wind-down: the staff's pace for it, so Faster Casting speeds it; `SpellLimits.TOTEM_LEAST_GAP` at
least) for `SpellLimits.TOTEM_SECONDS` (4 s), then crumbles. Its card costs mana of its own
(`ModifierBase.mana_add`); its recasts are free.

- It is no carrier a card names: the runtime makes it beside the carriers under its kind (`Totem.KIND`,
  `Spells._init`), a `CarrierEntity`, so it counts as a live shot of its tag while it stands, is ended
  with the room and its build, and its entity's end comes back to it. Its rhythm is a row of the live
  carriers (`SpellLasting.TOTEM_ROW`) on its body; each cast is `SpellLaunches._fire_spell` cast by the
  body, so X's own cards play there as anywhere: a nova of eight round the totem, a mirror, an echo
  after each of its casts, a Penta ring round it, `on cast`.
- A carrier that moves its caster moves the totem (a dash, a leap, a teleport, a swap: its body casts
  it, and its Mover takes the move); one that plays its staff's animation (a swing, a scythe, a hammer, a
  javelin, a whip, a flail) is played on its staff copy by a stand-in drawn as the staff alone
  (`Carrier.stood_in`, Feel's `stand_ins.gd`).
- Each shot a card adds (+2, +3) is one more totem (`CompiledSpell.totems`), fanned
  `SpellLimits.TOTEM_FAN` apart; each totem's X keeps its own card's shots. With Hold the totem is held (the
  owner, 2026-12-17: "Yes, stays until pressed"): it stands until its staff is pressed again (a
  hold's switch-off ends it) or it breaks, on every carrier (`ModifierBase.RULES` "or_cards"); what it
  casts is never held (`SpellGenerations._holds_totem`). Homing steers
  X and creeps the totem toward its target, as a homing rune creeps.
- The other teams may target it but pick a wizard first (`Actor.RANK_SHUNNED`; gameplay/ai/README.md,
  "Targets"); it breaks after `SpellLimits.TOTEM_HITS` (3) of their hits whatever their damage, and
  its own side's spells pass through it (`ProjectileManager.LAYER_POST`). It draws no one by itself.

**Taunt** (`content/spells/modifiers/taunt/`, `ModifierBase.Behaviour.TAUNT`): what the next carrier
leaves behind draws the other teams' AIs to it, first within `SpellLimits.TAUNT_REACH`. It needs a
carrier that `STAYS`, or a totem on the carrier (`"or_cards"`): `taunt, totem, bolt` is the decoy
turret of old. A body (a totem) taunts itself (`Actor.RANK_TAUNTS`); a thing with no body (a
rune, a pool, a wall, a field, a black hole: each shot its launch lands; a portal: its mouth) leaves a
lure on it for as long as it lasts (`CarrierKit.lure_at`, Entities' `lure`): a plain actor no spell
hits. On a shot, a swing, a beam, a dash or a pulse it is wasted. With a totem only the totem taunts.

**Curl** (`content/spells/modifiers/curl/`; the owner, 2026-12-22): the heading of the next carrier's
way turns `behaviour_strength` degrees a second, always the same way; more cards add. What has a way of
its own takes it: a shot as it flies (`Projectiles.set_curl`), a beam along its length
(`CarrierBeam._lay_way`, bent as far as a shot of `SpellLimits.BEAM_CURL_SPEED` turns over the same
pixels), and a field hands it on. A Mirror's copy turns the other way (`Spells.curl_rate`), also once it is a black hole that starts to fly, a
field that lets its shots go, or a copy out of a portal (`Projectiles.take_way_of`). Homing with a
foe in sight steers instead, a returning shot flies straight home, a circling one circles (Orbit), a
falling shot turns only as far as it still falls and a falling beam not at all; a chain jump and a
second look lead their aim so the curve lands (`ProjectileMoves.curl_led`).

**Reel** (`content/spells/modifiers/reel/`; `CombatReels`, `gameplay/combat/reels.gd`): Pull's mirror. Whatever
the next carrier hits is drawn in all the way to its caster, on any carrier with a `HIT` of its own (a blast's
hits move nothing, as with Pull: `Events.reel_requested`).
- **The rule** (`Tow`, `gameplay/combat/tow.gd`; the Fishing Rod pulls by this card, and its `Hooks` follow it): straight in, held up by
  a wall or a prop as anyone who walks, let go just before a hole, and standing still at once as it is let go.
- **Weight:** a body of a mass up to `behaviour_strength` (more cards add) comes all the way, a heavier one that
  share of it (strength ÷ mass) at each hit. A boss stays, and so does a prop, which cannot move.
- **A friend** the spell reaches comes too, at half the pace, unharmed by it.
- **It takes the place of any other push** on the body while it lasts: a Heavy hit's shove and its slam into a wall
  do not happen with it. A caster that goes down, and a body that goes out of reach, end it.
- **Its look:** a flash and motes along the way as it catches, then a thin taut line in the spell's colour for as
  long as it draws, which fades as it lets go (`gameplay/feel/reel_lines.gd`).
- **With Pull** both move, and they meet on the way: the hit body is let go in front of where its caster is now.

**Second Look** (`content/spells/modifiers/second_look/`; the owner, 2026-12-22): the next shot stops
half way along its path for `behaviour_strength` seconds (added to Linger's: one stop), turns once to
the nearest foe of its team within `SpellLimits.SECOND_LOOK_REACH`, and flies a whole flight on;
nobody there, straight on (`Projectiles.set_second_look`). It needs what can hang in the air, as Linger
does: a `PROJECTILE`, or a field that hands it on. It aims `SpellLimits.SECOND_LOOK_AIM` before it
goes and creeps that way, which is what its target has to dodge it by, and from then on `threat`
foresees it (an AI's dodge; core/README.md). A returning shot looks before it turns home; a circling
one goes on the way round that is nearer its foe; a falling one only hangs.

**Broadside** (`content/spells/modifiers/broadside/`; `Broadside`, `core/spells/broadside.gd`): the
shots the next carrier would send out in a fan leave side by side in a straight row, all along the aim.
- **It needs a fan** (`"fanned"`): a carrier that uses both `SHOTS` and `SPREAD`, more than one shot, and
  no Orbit (a ring) or totems. It is wasted on anything else, on what stays at its caster (`ATTACHED`)
  and on the black hole, whose holes cast together open as a pack of their own.
- **The gap** is `behaviour_strength` clear pixels between two shots' edges (`Carrier.abreast_radius` is
  how wide one is), so a bigger shot never closes it; more cards add. The compiler settles it
  (`CompiledSpell.abreast`). A carrier whose cards add whole swarms puts the swarms side by side.
- **One always flies on the aim**; an even row has one more on its right. The staff's spread turns the
  whole row once. Beside a wall the row moves over by whole gaps (`Broadside.origin_of`); only between
  two walls too near for it do its outermost shots share a way. Ghost and Skyfall do not mind walls.
- **An enemy's row leaves out the shots its room has no way for** (`CarrierKit.launch_count`): two on one way hit as one
  for twice the harm, with nothing to show it. Swarms and exits do not ask it (no enemy has a row of them). `tests/content/enemies/test_foes_rows.gd` casts every enemy's rows
  between walls near and far.
- **Beams** stay as far beside the staff as they started while their caster moves and turns.

## Wisp Swarm: a loose cloud that mills ahead, and seeks with Homing

The **Wisp Swarm** card (`content/spells/carriers/wisps/`; the owner, 2026-12-16: "a loose cloud of
many tiny, weak motes"; 2026-12-17: "It should just be a swarm that moves around the spot it is
created. If the homing card is used, the swarms wisps should home") is its own carrier, `wisps`
(`wisps.gd`, `CarrierWisps`), with rows of its own as the Lob's: no row of the projectile manager.

- **Its swarms:** a launch lets go one swarm of its `shots` (eight) wisps, and a whole swarm more for
  each shot a card adds (+2, +3: `CarrierNumbers.SWARMS`; the owner, 2026-12-17: "+x ... should add
  additional whole swarms"). The swarms fan over its `spread` as a fan of shots does; each swarm's
  wisps leave the staff's tip in a fan of their own. A wisp is tiny (`radius` 3) and weak (1 damage):
  a swarm's whole is a bolt's and a half. Its blast, timers and `on expire` stay one a wisp, at full
  strength (the owner, 2026-12-17: "Keep as it is").
- **It mills:** each swarm mills round its own spot, `MILL_AHEAD` (half) of its `ray_length` ahead
  of the staff's tip along its way (75 px; nearer where a wall is in the way: `_home_of`). A wisp
  drifts out at its own pace for `DRIFT` seconds, then follows a point that circles the spot at its
  own distance (`MILL_RING_LOW` to `+ MILL_RING_SPAN`: 8 to 34 px) and speed (`MILL_RATE`), drawn
  toward it (`MILL_PULL`, at most `MILL_PACE` of its pace), swaying side to side (`SWAY`): a loose,
  living cloud that stings what comes into it, its caster too if they walk in (the owner,
  2026-12-17: "Only mill ahead").
- **With Homing it seeks** (`STEERABLE`): after `DRIFT` seconds a foe within its `ray_length` of
  where it is, picked at random among those in reach on the targets' grid
  (`ProjectileManager.homing_point`, its own seed a wisp) and kept while in reach, so a cloud spreads
  over a crowd; with none it hovers and curls (`HOVER`, `CURL`), looking again each step.
- **Reach** widens its `ray_length`: how far a wisp looks for a foe, and so how far ahead its swarm
  mills (`CarrierNumbers.REACH`).
- **A wall** turns it along the wall, never through it (a hole is no wall to a thing that floats).
- **It stings** each body it touches once (`Projectiles.sweep` round it), sparing the body it was cast
  from until it has left it; `pierce` lets it touch that many more. Spent (its last sting, or its life
  out), its card's `end_cue` (`wisp_wink`) shows there, then its `blast` and `on expire`, and it
  fades out over `FADE_OUT` seconds doing nothing more (its row `FADING`), so nothing pops
  (docs/STYLE.md, "Smooth"). Its look (`gameplay/feel/wisp_looks.gd`, from `SpellsView.wisps`, a
  `WispView`; every wisp one row of one batch, `wisp.gdshader`) fades each wisp in as well: a soft
  flickering glow, a bright middle, a speck circling it and its cards' tail motes.
- **Its step, in two passes:** every wisp moves (drifts, mills or seeks, sways, slides along walls,
  and notes whether a body is near enough to touch), then each in row order stings and is spent. The
  first pass runs in C++ (`ShotKernel.wisps_move`, `native/src/wisp_moves.cpp`; the owner,
  2026-12-17: "Just move it into native code!"), its GDScript the reference and the fallback, the
  same to the bit (`tests/core/test_native_wisps.gd`).
- **Its tags:** `HIT` (hit cards, infusions, `on hit`, `on kill` go with each sting), `FLIES`
  (chain flies a wisp that stung a foe on to the next, its spot moved there, `CarrierWisps._chain_on`),
  `DURATION` (hold keeps the swarms on; timers, `on hurt`, `on recast`, `on near` and `on any cast`
  fire from each wisp) and `STEERABLE` (homing makes it seek). It uses `speed`, `shots` (as swarms),
  `spread`, `pierce` and `reach`.
- **Wasted on it** (the owner, 2026-12-16: leave out what would need custom mechanics): every card a
  `PROJECTILE` takes (bounce, return, ghost, linger, second look, spiral, curl, sticky, plow, `on wall`), every `OBJECT`
  card (orbit, magnet, growth, zap, fence) and every `GUARD` card (shield, deflect, `on block`).

## Lob: thrown over everything, bursts where it lands

The **Lob** card (`content/spells/carriers/lob/`; the owner, 2026-12-16: "An arcing shot thrown over
enemies and low walls, its landing shadow on the floor; it bursts where it lands. Great for hitting
behind cover") is its own carrier, `lob` (`lob.gd`, `CarrierLob`), with rows of its own as a Pulse's:
it is no row of the projectile manager, so nothing there (a hit, a wall, a shield, a deflect, a well, a
field, a gate) ever meets it in the air, and the shot loop and its native kernel are untouched.

- **Its throw:** along the aim, `ray_length` from where it is cast, in its distance at its `speed`
  (`CasterMoves.move_seconds`, as a leap's time in the air), never farther than it flies in its
  `lifetime` (a Point Blank drops it at the staff's tip). A reach card throws it farther and keeps it
  in the air as much longer (`stretch_reach`), so Lumber's "3x farther" is three times its throw. A spot
  in a wall or past the room is no floor: it lands short of it, back along its throw.
- **Skyfall** casts it from the hole up the screen, and it comes down on the spot under the hole
  (`CarrierKit.on_floor`: the floor line below where its throw would end), bursting there, never
  its whole throw on down the screen.
- **In the air** it touches nothing. Its height is drawn only (`AirRules.height_at`: a leap's one
  gravity, so a faster lob flies a lower arc), over its shadow on the floor, with a ring where it
  will land that closes in as it comes down (`gameplay/feel/lob_looks.gd`, its loop in C++ where the module is built, `MoteKernel.lob_rows`; from one typed read a
  frame: `SpellsView.lobs`, a `LobView`).
- **Where it lands** it bursts: every body within its `radius` once, outward, its caster's too
  (`CarrierKit.strike_round`), and its card's `end_cue` (`lob_burst`). Then its `blast` and
  `on expire` there (with no blast, its elements touch the floor as wide as it burst).
- **Homing** (`STEERABLE`) throws it onto a target picked within its homing reach (at least its throw,
  `homes_at_once`); **Bounce** (`ARC`) hops it on where it lands, each hop `HOP_SHARE` of the last,
  each landing a burst (a homing one hops onto a target in reach; a hop that would come down in a wall or
  past the room goes back the other way, as a bouncing shot turns at a wall); **Return** (`ARC`) throws
  it home after its last landing (its bounces first), an arc to where its caster is then (a point that
  cast it: where it was thrown from), bursting there, its end (its burst hurts its caster, as a returning bolt does); **Hold** throws again each time it
  lands (`REPEATING`); **Chain** (`FLIES`) throws it on from where it landed, when its burst caught a
  foe, onto the next foe in reach of that one (`CarrierLob._chain_on`), once a jump, before its bounces.
  Shots, spread and multicasts throw more lobs; a Penta throws one from each
  point of its ring. Its triggers that fire while it flies leave from its shadow, cast by that point.
- It is no `PROJECTILE` (it meets no wall: ghost, `on wall`, linger, second look, spiral, curl, sticky and
  plow do nothing on it), no `GUARD` (shield, deflect and `on block` do nothing) and no `OBJECT` (magnet,
  growth, zap, fence and orbit do nothing).

## Thunderbolt: a bolt from the sky onto its caster

The **Thunderbolt** card (`content/spells/carriers/thunderbolt/`; the owner, 2026-12-20: "A lightning
strike. It strikes from above"; the design, every answer the owner's: docs/milestones/thunderbolt.md)
is its own carrier, `thunderbolt` (`thunderbolt.gd`, `CarrierThunderbolt`), with rows of its own as a
Lob's: it is no row of the projectile manager, so nothing there meets it.

- **Its strike:** at its cast, at once, on its caster's own spot (`CarrierKit.caster_place`: the
  wizard's body, a totem's, the shot that cast it, a point): every body within its `radius`, once,
  outward, its caster too (the owner: "Hurts its caster"; `CarrierKit.strike_round`), then its
  `blast`, `on expire` and its elements on the floor there (`CarrierKit.land`), as a lob's landing.
  Its card's `end_cue` (`thunderbolt_strike`: flash, light, shake, sparks, scorch, crack) plays there.
  Its row lasts its `lifetime` after: the look's time, and Hold's repeat.
- **Where** (`CarrierSky`, shared with the Bell): Homing (`STEERABLE`, `homes_at_once`) strikes the nearest foe within its homing reach
  instead (none in reach: its caster's spot); a Nova's eight land on a ring one strike-width out
  (`NOVA_OUT`); Skyfall on the floor under the hole; a Penta's points, a totem, an `on hit` each on its own spot.
  Added shots (+2, +3), a Mirror and spread land on the same spot at once, each with the whole
  damage, on one row (`_stacked`), drawn as one bolt with more strands.
- **Chain** (`SKY`) strikes again from the sky on the next foe, the next step (above). **Hold**
  (`REPEATING`) strikes again each time the last bolt is over: a storm. **Echo** strikes again from
  wherever its caster is then.
- **Wasted** (its tags): bounce, return, ghost, spiral, curl, sticky, linger, second look, plow, pierce, orbit (the owner, 2026-12-21: nothing to circle), the speed cards,
  growth, magnet, zap, fence, shield, deflect, taunt, and the triggers that need it to last (`on near`, `on hurt`, `on any cast`, `timer`,
  `on recast`), `on wall` and `on block`.
- **Reach** stretches its Homing's reach and its Chain's reach
  (`CompiledSpell.reach_scale`), and is wasted alone: a number field that counts only with one of some
  cards beside it is the carrier's `numbers_with_cards()` (here `REACH` with Homing or Chain),
  read by the compiler as a need's `"or_cards"` (`StaffCompiler._modifiers_on`; the owner, 2026-12-20).
- **An enemy's wind-up** is its warning (`landing_radius`: a ring on the floor round its feet, as a
  leap's landing; none for a homing one, or a Nova's); a strike from the sky's ring gathers a
  cloud's shadow inside it (`SpellsView.carrier_from_sky`, `telegraph_ring.gdshader`'s `ring_cloud`).
- **Its look** (`gameplay/feel/thunderbolt_looks.gd`, its rows in C++ where the module is built,
  `MoteKernel.strike_rows`; from one typed read a frame: `SpellsView.bolts`, a `ThunderboltView`): a
  jagged channel from above the picture with forks, hashed from its id (a replay draws the same
  bolt), growing down over 40 ms (Smooth), flickering anew twice as it fades; a near-white core over
  a glow in its infusion's tint or its caster's, crisp; two or three infusions braid it, a strand each;
  a stack is thicker with more strands (capped). Its ground: a shockwave ring out to its hit circle,
  each infusion's flourish, and a bloom in added light (the impact's flash and the light it throws on
  the ground; the owner, 2026-12-20). All of it as wide as its spell grew (`grown`).

`tests/core/test_card_rules.gd` plays every card on it; its own test
(`content/spells/carriers/thunderbolt/test_thunderbolt.gd`) checks the rest, and
`tests/core/test_size_cards.gd` that its bolt and ring are drawn as wide as it strikes.

## Bell: shuts a place in, and rings when it is struck

The **Bell** card (`content/spells/carriers/bell/`; the owner, 2026-12-24: "for 3 seconds nobody and no
shot gets in or out. Trap the worst enemy or protect yourself", "When hitting the bell, shockwaves comes
out of it damaging nearby foes") is its own carrier, `bell` (`bell.gd`, `CarrierBell`). Each bell is a
still shot of the projectile manager that is a round wall
(`ProjectileManager.set_round_solid`: a closed ring of cells in the room's grid, so bodies, shots, rays,
sight and an AI's ways meet it as they meet any wall), and a row of the carrier's own. The Wall card's
stones hurt what touches them, leave gaps and stand where they are cast; a bell hurts nobody by standing,
closes all the way round a spot, and is there to be struck.

- **Where:** on its caster, whatever the aim, but for Homing (the owner, 2026-12-24: "The bell should work
  like every other carrier. So like thunderbolt, it always just casts on the caster, unless it is using
  homing"): the Thunderbolt's own rule (`CarrierSky`), and so are Homing's reach, a Nova's ring, a Penta's
  points, a totem's, Skyfall's hole, a trigger's place and Reach.
- **Its fall:** for `SpellLimits.BELL_FALL` seconds, its shadow and a closing ring on the floor for everyone to
  see; an enemy's shows its circle through its wind-up too (`landing_radius`). Until it lands it goes along with
  the body it falls on, its caster or a homing one's foe (`_follow`). In the air it blocks nothing.
- **Its landing** hurts nobody. A body under its rim is put in or out, whichever is nearer. A boss's or
  a mini boss's (`Actors.FLAG_BOSS`), or one too big to fit, lifts it off: it rings once and is gone. A bell that
  stood on that spot before lifts off for it, so held or cast again it stands on and never piles up.
- **Beside other cards.** Whoever is under the ground (Burrow) or in the air as it lands comes back inside
  or outside, never in its rim (`Actor.stand_clear`), and a boss that comes up in it lifts it off. Its wall
  stops a Reel's pull and a fence's arc as any wall does; neither strikes it. Copycat casts one.
- **Struck** by anyone's shot, ray, swing or blast it rings, at most once every `BELL_GAP` seconds: a
  ring runs from its rim out to `BELL_RING` times its radius in `BELL_RING_TIME` and hits each foe of the
  bell's caster once with the spell's hit, whoever struck it (one that heals or gives a barrier reaches
  the caster's own side too); a wall hides a body. Struck from outside it hits those shut in as well;
  from inside only those outside. A pulse strikes it as its edge
  comes to it. A saw disc and a wisp do not strike it, a Ghost shot goes through it,
  and no ring strikes a bell, so none ever sets another off.
- **It breaks** once its strength (`BELL_STRENGTH`, 9) is spent: a strike from outside costs 1, one from
  inside `BELL_INSIDE_COST` (3), so three strikes let out whoever fights back. Its `lifetime` (3 s) ends
  it otherwise; Hold keeps it standing while held, until it breaks.
- **Cards:** hit cards, infusions, `on hit` and `on kill` go with each hit of its ring; Bigger makes it
  and its ring wider; added shots and a Mirror's stack on it: one bell stands, and its ring hits once for
  each; Chain, when it lands on a foe, drops another on the nearest foe that none stands over; Zap and
  Magnet work round it, Taunt draws foes to it; `blast` and `on expire` go off where it ends.
- **Wasted:** shield, deflect and `on block` (it stops every shot already, no `GUARD`), orbit and growth
  (`SHUTS`), and what needs a flight or a repeat.
- **The AI** knows it is a cast on itself (`CastSense`): cover against shots coming (`guard`), never an attack;
  a homing one it casts at a foe in Homing's reach, to trap it. Shut in one
  with its target outside, it beats its way out (gameplay/ai/behaviours/break_out.gd).
- **Its look** (`gameplay/feel/bell_looks.gd`, from one typed read a frame: `SpellsView.bells`, a
  `BellView`; its art `art/vfx/bell/`, tools/bell_art.py): whole under the bodies and see-through over
  them, so who is in it is seen; it rocks as it is struck, its runes flare in its element's colour, its
  cracks show as it wears, and crisp rings run out as far as they hurt.

## Saw Disc: rolls along the walls, grinding what it passes

The **Saw Disc** card (`content/spells/carriers/saw/`; the owner, 2026-12-16: "A spinning disc that
rolls along the floor and hugs walls round corners, grinding anything it passes with quick repeated
hits until its life runs out") is its own carrier, `saw` (`saw.gd`, `CarrierSaw`), with rows of its own
as the Lob's: no row of the projectile manager, so the shot loop and its native kernel are untouched.

- **Its roll:** from the staff's tip along the aim at its `speed`, `radius` pixels round, for its
  `lifetime` (a held one while it is held). Its numbers (150 px/s for 2.4 s, 8 px round) roll it about
  360 pixels, about a room's width at a corner's pace, so it reads as rolling, not flying.
- **Walls:** it never bounces. The first wall (or hole, or the room's edge) it meets turns it along the
  wall, its spin's way when head-on (a fan's discs spin each their own way, so two part along it),
  and it keeps that wall on that side round every corner: into a corner it turns away, past one it
  rolls round it at its own radius. Each step of at most `STEP` pixels it takes the way most toward
  its wall that is free (`TURN_STEP` apart), so it drifts under half a pixel off a straight wall.
  Having turned `LOST_TURN` toward its wall without touching it, the wall is gone and it rolls
  straight on (when straight on is free; else it keeps to that wall). Its look throws sparks where it grinds a wall (`gameplay/feel/saw_looks.gd`, its loop in C++ where the module is built, `MoteKernel.saw_rows`; from one
  typed read a frame: `SpellsView.saws`, a `SawView`).
- **Its hits:** each step it strikes every body it touches (`Projectiles.sweep` round it, pushed
  outward from its middle, its `on hit` payloads along its way, a wall between hiding one) that it has not struck in the last `HIT_GAP` (0.12 s): a body
  it passes takes about two hits of its small damage (2; a bolt's 5 in all), one it rolls along or
  pins takes about eight a second. It spares the body it was cast from until it has left it, then hits it as any other.
- **Its end:** its `end_cue` where its life ran out, then its `blast` and `on expire` there (with no
  blast, its elements spill there). Its elements pass over the floor along its way.
- **Reach** rolls it longer (its life; it uses `REACH`, "goes farther, whatever it is").
- **Homing** (`STEERABLE`) rolls it at a target picked within its homing reach as it is cast, and
  again whenever it lets a wall go; **Chain** (`FLIES`) lets go of its wall and rolls it on at the
  next foe from a body it hits (`CarrierSaw._chain_on`); the other hit cards ride each of its hits (`HIT`);
  **Hold** keeps it rolling while held (`DURATION`), and its timers and `on near`, `on hurt`,
  `on recast`, `on any cast` fire from where it is.
- It is no `PROJECTILE` (bounce, return, spiral, curl, sticky, linger, second look, ghost, plow and `on wall` do nothing:
  it follows walls by itself, touching one all the time), no `OBJECT` (orbit, magnet, growth, zap and
  fence do nothing) and no `GUARD` (shield, deflect and `on block` do nothing).

## Rocket: slow off the tube, then fast, and a big burst

The **Rocket** card (`content/spells/carriers/rocket/`; the owner, 2026-12-17: "Starts slow and
speeds up hard, wobbling and leaving a smoke trail; a big burst where it hits. Rewards leading your
shot from range") is its own carrier, `rocket` (`rocket.gd`, `CarrierRocket`), a flying shot of the
projectile manager as the atom's: its tags and numbers are the atom's, so every card does on it what it
does on a bolt, and the shot loop and its native kernel are untouched. Three things are its own, each
done the engine's own way:

- **Its flight:** its own speed curve (`speed_curve`, `START` 0.2, `END` 2.6, `EASE` 0.5) in place of
  every shot's burst-and-drift: it leaves at a fifth of its speed and is past twice it as its life
  runs out, so it goes as far as its speed x life says, most of it late. A card that shapes a flight
  shapes it as it shapes every shot's (its share of every shot's curve).
- **Its burst:** a blast of its own (`Carrier.own_blast`: `BURST`, 44 px round, a Blast card's is
  40), where its shot ends (a body, a wall, its life's end), with its card's `end_cue`
  (`rocket_burst`). It is a blast as a Blast card's: it hurts all near it, its caster too (the owner,
  2026-11-06); a Blast card on it adds its own (a bigger burst), Bigger grows it, and its elements
  spill there.
- **Its look:** its card's head shader (`rocket.gdshader`, from a copy of the plain head's, keeping its light and
  ramp but not its other look layers: no pierce line, homing weave or lightning flicker) draws a rocket
  along its flight, a white-hot nose, fins and a flickering flame, wobbling about its way (drawing only:
  where it hits is its shot's place); a smoke plume naming its card (`content/plumes/rocket_trail.tres`) is
  its smoke trail.

**Its staff** turns into a bazooka while it fires (its card's `staff_form` "bazooka", `StaffBazooka`,
`core/projectiles/staff_bazooka.gdshader`): its wind-up grows a fat iron tube round the staff (eased
out), it recoils as the rocket leaves, and the tube eases back into the staff after (the Smooth rule).

## Pulse: a ring from the cast point

The **Pulse** card (`content/spells/carriers/pulse/`, a carrier card like Bolt) is a ring that
grows from the point it is cast at (props W9a, owner 2026-11-12). It replaced the compiler's
fallback carriers, a rule of the compiler no card played ("the 'ugly' fallback in the
SpellCompiler ... since that one is a custom rule"): **cards with no carrier after them are now
wasted**, as a trigger with no carrier is, and a staff of only an infusion does not cast
(`fire · blast` alone does nothing; `fire · blast · pulse` sends a fire ring out round you and
explodes where it ends).

It is **one carrier**, `pulse` (`pulse.gd`, `CarrierPulse`; owner: "One carrier!"), with fixed
tags like every other: it is a `HIT`, a `DURATION` and a `GUARD` whose shield stops what touches it (as
a hammer's head), it is `REPEATING`, it uses `speed` and `pierce`, and it is a `WAVE`: it goes out all round the point it is cast at, not along an
aim (the AI reads it as an area round its caster; Return and Ghost
work on it as on a shot). Its rows are its own (as the hammer's): `launch` starts a ring, `step`
runs it, and the looks read the `pulse_*` getters.

- **Where:** the point it is cast at: where what casts it stands then (the caster's body; in a
  payload the body or shot that fired it, else the payload's point). It stays there (owner: "from
  the cast point").
- **Its ring:** its radius grows as a shot flies, `speed` on the shots' speed curve over its
  `lifetime` (owner: "using easing as bolt/atom"; `ProjectileManager.speed_factor`,
  SpellLimits.SHOT_SPEED_* times its cards' `speed_start`, `speed_end`, `speed_ease`), so a plain
  Pulse reaches 48 px (120 px/s for 0.4 s; the curve keeps its mean). Its edge, `radius` wide,
  strikes each body it crosses once (owner: "It should not hit instantly"): only what the edge
  sweeps in a step counts, never a body that comes in behind it ("only the swept band should
  count"). It strikes where its edge meets the body, outward from its centre
  (`CarrierKit.strike_bodies`), so what the hit sets off (`on hit`) leaves from there ("It should
  fire from the edge"), and it spares the body it starts on, as every carrier does (`Spells._launch`:
  the caster, "Yes it spares its caster"; for a payload, the body it starts touching). A body is
  judged by its own shape, a box's sides or a circle (`HitShape.sides`). A bare Pulse strikes for
  its card's small damage.
- **Segments:** the ring is SpellLimits.PULSE_SEGMENTS segments, each a line out from its centre
  stopped on its own (owner: "the ring should be 'individual' motes, that can be blocked
  individually"): at the first wall on its line (set when it is cast; Ghost takes it through) and
  at the first body it strikes ("if an enemy is hit, that segment should stop propagating out
  (unless pierce is on, obviously)": with Pierce it passes that many bodies, `PIERCE`). Bodies are
  judged nearest first, so a wall or a body shadows what is behind it and the rest of the ring
  goes on. Feel draws it as motes along its edge where it is now and a trail of tail motes over
  the band its edge swept since the last frame, laid by area as a shot's tail is by distance
  (owner, 2026-11-13), only where its segment still reaches (`gameplay/feel/pulse_rings.gd`, from one typed read a frame: `SpellsView.pulses`, filled by `CarrierPulse.read_view`,
  a `PulseView`, as the portals' look reads a `PortalView`). Its guard of shots (below)
  follows them too ("They should follow the segments too"): a shot behind a wall or a struck body
  is not turned or stopped.
- **Shots:** while it is out, a deflect on it turns the shots of other teams its edge sweeps that
  its segments reach outward, a shield stops them while its charges last (as a hammer's head;
  `CarrierKit.guard_shots`). A shot that comes in faster than
  the ring grows reaches its caster first: a guarding Pulse is cast ahead.
- **Return** grows it for half its life, then shrinks it back to its centre at the speed it had
  then, striking again what its edge crosses on the way in, its segments as when it was cast (a
  body it struck may have moved), as a returning shot flies home.
- **Not aimed** (`WAVE`): a Mirror casts a second ring and a Nova
  eight, on one another, and each strikes (the owner, 2026-11-30: "Let Mirror and Nova stack
  rings"; cards are not limited).
- **Its end:** when its life is out (or it is home), its `blast` goes off at its centre, hitting
  whoever is there, its caster too, as every blast does (owner: "Why did you add an exception for
  blast to spare its caster?"), and its `on expire` fires from there.
- **Its triggers that fire while it lasts** (Timer, On Hurt, On Recast) fire from its centre
  (`LC_ROW`, `tip_of`). What its end and those triggers fire is cast by that point, as a hammer's end
  or a beam's tip: a bolt they send hits a wizard still standing there (owner: "the bolt should hit
  the wizard if he is still standing at the cast point"). Its own strikes are cast by what cast it,
  as a hammer's (a pull on its hit moves that). On Near is armed on it at once
  (`SpellLasting.NEAR_ARMED_AT_ONCE`, `WAVE`; the owner, 2026-12-14: "Arm at once on a pulse"), not
  once its caster has stepped away as elsewhere: a ring round its caster is over before they could.
  Its bolt is cast by its centre, so it may hit its caster standing there, as a timer's does.
  A bell too (`SHUTS`): it shuts its caster in with it, so they could never step away.
- **Hold** casts it again every wind-up and life (`REPEATING`): `hold · fire · pulse` rings out
  round its wizard again and again.

**What fires a payload** is decided by the runtime each time it fires:

| Trigger | The payload is cast by |
| --- | --- |
| `on cast` | whoever cast the carrier |
| `timer`, `on hurt`, `on recast`, `on near` (toward the foe that set it off) | its own shot, its own body (a totem's), or what it moves (the shot that cast it, else the wizard's body); a beam's or swing's tip, a portal: a point; a Pulse: what it is round |
| `on expire` | a move's end: what it moved (the wizard's body, or the shot); a shot with `pull`: what it pulled there; a Pulse: what it is round; anything else: a point |
| `on hit`, `on kill`, `on reaction` | a shot that flies on after its hit (it pierces, sticks, or its hits never spend it: a wall), what a move moves (a dash's pass and a teleport's landing are that body's or shot's strikes: `Carrier.hit_caster`), else a point |
| `on wall` | a shot that bounces on; a dash a wall stopped head on, or whose carried body was pinned (Plow): what it moved, at its end point (boss plan OB12); else a point |
| `on block` | the shot whose shield stopped one, or the body its barrier is on (a totem, a dashing or teleporting wizard); a deflect's block is a point's |

**What fires a payload casts all of it**, every carrier in it (owner, 2026-11-06): a
payload fired from an actor's body (a totem's own, or the wizard's for a dash's timer, `on hurt`
or end, a barrier's block) is cast by that body, the way a staff's own cast is cast by the
wizard's: a dash, teleport, pull or swap in it moves that body, a circling carrier (Orbit) circles
and follows it, a returning shot comes back to it, a beam, swing or hammer is held by it, recoil pushes
it. A shot casts its payload the same way, as before. Only a point moves nothing (a move cast by
one moves the wizard, rules R4c; so the sigil Left Behind, whose casts a point makes, never casts a spell with a move in it:
`SpellCasts.cast_from_spot`). The payload's actor stays the wizard: kill credit, budgets,
colours and tag. What such a body queued and has not cast yet (a payload waiting out its wind-up
or the budget, an echo) ends with it once it is gone, down or dying (the owner, 2026-12-04): it is
never cast as a point, so a gone totem's echoed Leap moves nobody.

**The caster is one value**, the kit's `caster()`, for every carrier: the actor's own body
(`SpellRuntime.CASTER_BODY`), another actor's body (`SpellRuntime.body_caster(id)`), a live shot's
slot, or `CASTER_POINT`, carried through delayed fires and kept by the rows a caster holds. A
carrier reads it with `SpellRuntime.body_of(caster, actor)` (the body, or -1), `caster_shot()`,
`caster_body(actor)` and `caster_place(actor, origin)` (where it is now); `CasterMoves.moved_by` is
the one rule for what a move moves; `shot_caster(slot)` is who cast a shot that hits (its pull or
swap). **Everything a launch makes remembers who cast it:** a shot by the projectile manager's
caster, and a row a carrier keeps (a held beam, a swing, a hammer, a dash's pass) by the caster and
seq it was launched with; each later step of the row, its zaps and a move's landing run between
`kit.cast_as(caster, seq)` and `kit.cast_done()`, so a pull, swap or payload on those hits reads
that caster, not whoever is casting when the step comes (owner, 2026-11-06). A shot's hit is
handled as that shot's caster too, so a chain's next hit belongs to the shot that flies on (a ray's
waiting jump keeps the caster of the hit it came from).

`tests/core/test_card_rules.gd` plays every modifier and infusion on it with the Pulse card after
them (the columns `pulse`, round you; `on it`, a piercing shot's hit, and `on its body`, an
`on cast` the wizard's body casts), and the card's own test
(`content/spells/carriers/pulse/test_pulse.gd`) checks the rest.

## A body in the air casts nothing

The owner, 2026-12-01 (docs/DECISIONS.md): while a jump has a body in the air it casts nothing,
and what it asks up there waits for the landing. Nothing is dropped or skipped, and nothing is paid
before it fires. The rule hangs on the body, not on a card: its Mover's moves say it is in the air
(`Actor.is_airborne`), its row of the body table shows it (`Actors.FLAG_AIR`, written on
`Actor.air_changed`), and core/spells reads that (`SpellRuntime.body_in_air`). A later carrier
that lifts a body gets all of it.

- **A staff's cast** is refused in the air as one still in its delay is (`Spells.cast_staff`:
  nothing paid, the staff stays on that card), and the staff is not ready (`cast_ready`), so an
  AI presses nothing and a sigil's own cast waits for the floor. The body's Caster keeps a press
  made in the air, whatever its button does after, and a held button's repeat only while the
  button stays down (`Caster.cast`, `_drop_let_go`: one a staff, in the order asked), and makes it
  on the floor once that staff is free. A hold let go before the landing asks for nothing (the
  owner, 2026-12-01: "Only if still held or newly pressed"). So a held Leap chains: one jump, the
  landing, the next.
- **`on recast`** goes off at the press, in the air too, as on a busy staff: a flying shot's
  payload leaves at once, and one the body would cast waits as below. The kept cast sets none off
  again.
- **A cast wound up before the jump** runs its wind-up out in the air and leaves at the first step
  its body is down again (`SpellCasts._release_winds`). It stays winding until then: its
  telegraph stays whole, and the staff casts nothing else.
- **What the body would launch itself** waits in the queue of waiting launches
  (`SpellFires._fire`, `_held`): a payload its body fires (a Timer on its Leap, its `on recast`,
  its `on cast`), and a cast's later firing (a Burst's, an Echo's, a held carrier cast again). Each
  leaves once the body is down, oldest first, from where the body is then. A Timer that ticked
  three times in a long jump fires three payloads at the landing.
- **What is already in the world goes on:** a flying shot, a rune or a point casts its own
  payloads, a beam or a swing under way hits on, a Skyfall whose hole is open falls, statuses tick.
- **Where the body lands, in order:** the landing's own strike, `blast` and `on expire`; at the
  next step the casts that were wound up, then the launches that waited, oldest first; then the
  kept presses in the order asked. A kept cast that is a Leap takes off again, and what is left
  waits for that landing.
- **They end with the body:** down, dying or gone, its kept presses and the payloads it fired in
  the air are not made (a fall into a hole is a down). A cast's later firing that was held (a
  Burst's) goes as it always did when its caster goes down or closes. A new driver ends the old one's kept presses, as its
  wind-ups (`Caster.cancel_winds`); its payloads still fire at the landing. A body placed anew (a
  new room) keeps none.
- **One cast is one moment:** every carrier of the cast that leaves from the floor leaves with it,
  so a mirrored Leap's two jumps cancel and a Double's add up, as before.
- **State:** the kept presses are the Caster's (`_waits`), the waiting launches Spells'
  (`PendingLaunch.landing`): snapshots and the hash take them as they are.

## Leap: a jump, out of reach, and a strike where it lands

The **Leap** card (`content/spells/carriers/leap/`; `leap.gd`, `CarrierLeap`, on `CarrierMove`
beside the dash and the teleport) jumps its caster and strikes round where it lands (the owner,
2026-11-30; docs/DECISIONS.md).

- **The jump:** `ray_length` the way its body walks (along the aim standing; `mirror` jumps back),
  as every move does. It takes its distance at its `speed` (96 px at 200 px/s: 0.48 s), and for that
  long what it moves is **in the air**.
- **In the air nothing touches it, and it touches nothing** (the owner: "Nothing"): shots fly past,
  no hit, touch or new status lands on it, it touches nobody, and nothing finds it as a new
  target (homing, a pull, a healing shot; an enemy already aiming at it keeps its aim). It is not
  down: it thinks and aims (and casts nothing until it lands: "A body in the air casts nothing",
  above), and what was on it when it left the floor stays on it (a
  barrier, and its statuses go on: a burn ticks, and a chill slows the jump, which then takes
  longer over the same way; the owner, 2026-11-30). What it takes itself still lands (a
  potion's heal). The body's owner keeps this (gameplay/actor: the Mover's mode `leap`, `Actor.is_airborne`;
  gameplay/combat: `Combat.reach_changed`). So it is `AIRBORNE` and not a `GUARD`: a
  shield, a deflect, `on block` and `on hurt` do nothing on it, and the builder marks them; nor
  does `on any cast`, since no cast of its caster leaves while it is up.
- **What it crosses:** holes, bodies and what stands on the floor, a prop's ground too (the
  owner: "Holes and bodies"; in the air a body slides on the walls alone, `RoomGrid.fly_body`); it
  never comes down on a prop's ground, but short of it. A wall stops it (the Wall card's stones
  are walls): it is
  asked no farther than the first wall on its way and comes down short of it, as a teleport does
  (`Mover.jump_goal`, one rule for both); it never leaves a sealed fight. One that lands over a hole falls, as any body
  standing there does.
- **Homing** sets it down on a target in its homing reach, at the target's edge, as a homing
  teleport (`CarrierMove._aim_at_target`); with none in reach it jumps on the spot.
- **The landing:** one strike round where it lands, at once, as wide as its `radius`, each body
  once and outward (the owner: "One strike round it"; `CarrierKit.strike_round`), but the body that
  jumped. It is back on the floor first, so its own `blast` there hits it, as every blast does.
  Then its `on expire` fires from there, cast by what jumped (`CasterMoves.end`). Its timers
  tick from its body while it flies, and their payloads leave as it lands, after those (above).
- **Several at once** add up, as every move does. The body's own casts wait for the landing
  (above), so two jumps carry it at once only when one cast asks both (a mirrored leap's two, a
  Double's), or when a point's or a shot's Leap moves its wizard while it is up. Jumps that end together
  all land before any of them strikes; one that ends while another still carries the body strikes
  where the body is then, from the air, and the body stays out of reach until its last jump lands.
- **Not a way along the floor:** it is not a `TRAVEL`, so a move's speed curve, Plow and
  `on wall` do nothing on it; nor do Hold, Return, Orbit, Skyfall, Pierce or the added shots.
- **Cast by a shot** (a payload): the shot is moved its distance over its time, as a dash moves
  one, and strikes round where it stops; a shot is not taken off the floor.
- **How high** is drawn only (`AirRules`, core/base; `LeapLook`, gameplay/feel): one gravity for
  every jump, so a jump that takes longer rises higher (the owner: "slower leaps, simply jump
  higher, they dont move slower"). Nothing in the simulation reads a height.
- **An enemy's telegraph** is a ring on the floor where it will land, as wide as it strikes (the
  owner: "a ring on the floor where the enemy will land"; `Carrier.landing_radius`,
  `Spells.carrier_landing`, gameplay/feel/lanes.gd): it follows the aim through the wind-up and
  stays where the jump really goes (a homing one's target) until the body lands.

## Burrow: under the ground, steered, and a strike where it comes up

The **Burrow** card (`content/spells/carriers/burrow/`; `burrow.gd`, `CarrierBurrow`, on `CarrierMove`) takes its
caster under the ground (the owner, 2026-12-24: "You go under the ground, steer for up to about a second and a half
while nothing can hit you, and come up and hit whatever is there. Enemies see the earth move, and you can't cast
below."). A dash can be hurt on its way, a teleport is there at once and a leap goes one fixed way; this one is steered.

- **The way:** it digs in where it stands (`SpellLimits.BURROW_DIG`, hit as ever), is under and steered at its `speed`
  while its staff's button is held, and comes up as that is let go or its `lifetime` is over. One nobody holds (a
  payload, a tap) stays its whole time, or until the button is tapped. The body does it itself: gameplay/actor/README.md,
  "A Burrow card".
- **Its time has a cap:** `lifetime` is the whole way, digging in counted, and is never over `SpellLimits.BURROW_MOST`
  whatever its cards add. Reach and a faster shot take it farther, not longer.
- **Where it may go is where it could walk:** walls, shut doors, sealed fights, props, holes and the void stop it, also
  one that hovers, so it never comes up in one. It crosses no hole (`GateRule.card_meets`). Asked where there is no
  floor to dig (over a prop, a hole or the void, in the air), or while it is coming up, it strikes at once where it stands.
- **Below, nothing reaches it** and it casts nothing (`FadeAway`, gone): shots, waves and the floor's harm pass; a homing
  shot loses it and flies on; its statuses stand still; its held beam ends as it starts to dig, and what circles it ends
  quietly as it goes; a push wears off and nothing carries it. Its `on timer` payloads leave as it is up.
- **It is seen:** enemies go on after the earth that moves, and a friend sees sparks of its colour.
- **Up,** it strikes once round it, as wide as its `radius` (`CarrierKit.strike_round`), then its `blast` and `on expire`,
  as a leap's landing. It can be hit from its first step up, and casts once it is whole.
- **Its wait:** its staff rests at least `SpellLimits.BURROW_REST` once it is up, whatever its cards take off its wait,
  and for as long no other staff's or payload's burrow takes its body under again (`FadeAway.tired`): one asked then
  strikes where it stands. So nobody lives below.
- **Several at once** (a mirrored one's two) are one way under, each striking where it comes up.
- **What does nothing on it,** and is marked: `on hurt`, `on any cast`, `on recast` (its button brings it up), `on near`, `on block`,
  a shield and a deflect, Pull (a body coming up is not moved), Homing (its caster steers it) and what a move never took (Plow, Chain).
- **An enemy** steers to its target and comes up under it (gameplay/ai/README.md, "A burrow").

## Flower beds: a bed lends its element to what crosses it

The gardens' flower beds ([milestones/castle-gardens.md](milestones/castle-gardens.md), CG1). An open flower lends its element to every spell of anybody's that crosses it, players' and foes' alike, until that spell ends. A spell with an element of its own then has **both**; the same element twice adds nothing.

| Carrier | Takes the element |
|---|---|
| Flies: Bolt, Swap, Polymorph, Rocket, Chakram, Saw Disc, Wisp Swarm, Atom, Black Hole | as its middle crosses the bed |
| Beam | from where it crosses on; what it hits before gets nothing (a beam has up to four more parts: `RayHit.add_part`) |
| Stays on its caster, a wave, a strike from the sky: swings, Hammer, Javelin, Whip, Flail, Claws, Spray, Pulse, Thunderbolt | from the bed its caster stands in as it is cast (`SpellLaunches._lent_as_cast`, by its traits) |
| Dash | as it crosses |
| Lob, Bell, Leap, Burrow, Teleport, anything under Skyfall | from the bed it lands in |
| Placed: Rune, Pool, Wall, Field, Portal, a totem's own casts | from the bed it is placed in; a Field and a Portal hand it on with their cards |
| A payload | from the beds it crosses itself |

- **One place:** `SpellBeds` (core/spells/spell_beds.gd) looks a bed up, makes each lent spell and hit once and keeps it. The rule "both" is its `_with` alone: another answer there is another rule everywhere.
- **What lends** is the cover's (`CoverState.lends`, `FloorLends`; gameplay/cover/README.md). With no bed in the world `SpellBeds.live` is false and nothing else is asked.
- **The element's status and look are lent**, not its card's damage share, as a portal's cards give them.
- **A new carrier** that moves shots needs nothing. One that keeps rows of its own asks `kit.beds().lent_along` as its row moves (`lent_at` where it lands or is placed) and `hit_as` for a hit it keeps. `tests/core/test_spell_beds.gd` plays every carrier over a bed and names one that takes nothing.

## What a carrier runs

At runtime `Spells` makes its own carriers (`Carriers.make_all`), binds them and hands every launch
to its carrier. Nothing in `spells.gd` asks which carrier a spell has or names one
(`tests/core/test_carriers.gd` checks it). A carrier overrides what is its own:

| Hook | Default | Overridden by |
| --- | --- | --- |
| `launch` | a fan (or ring) of `spell.shots`, each made by `shoot` | portal (a mouth and its exits, gates of the projectile manager), dash, teleport, leap and burrow (a move, `CarrierMove`), wall (one solid line) |
| `shoot` | a shot flying along its heading | rune (still, placed ahead), pool (still, spread `ray_length` ahead, never spent), beam, swing, hammer (a row of their own), spray (a cone struck at once from the hand, its blast and `on expire` where its jet ends), the Totem (a body, `CarrierEntity`) |
| `on_hit` | nothing | hook (pulls its caster), swap (trades places) |
| `on_move_end` | nothing | teleport, leap and burrow (strike where they land), dash (its pass strikes no longer than its grace: a dash a head-on wall stopped strikes no more there, boss plan OB10) |
| `step` | nothing | dash (strikes what it passes), beam, swing, hammer (their rows), pool (forgets what it touches every `POOL_TICK`, so it strikes it again), portal (moves what went into its gates) |
| `end_of`, `end_actor`, `clear`, `reset_actor` | nothing | dash, teleport, beam, swing, hammer, the Totem (what they keep) |
| `carry_reach` | a shot's hit radius | dash (its pass's reach): how far round what it moves a body it struck may ride, for Plow (`Plow.carry`, boss plan OB11) |
| `hit_caster` | the point | dash, teleport, leap and burrow (`CarrierMove`): what they move casts their hits' payloads |
| `switch_off` | nothing | beam, swing (end), the Totem (asked to end): a held carrier switched off |
| `reach_of` | 0 | atom, beam, swing, hammer, spray (for an enemy's telegraph) |
| `lane_radius` | its hit radius | spray (its cone's half-width at its reach): how wide it strikes either side of its aim, for an enemy's AI (`CastSense.radius`) and its telegraph lane's far end (`Spells.carrier_lane`: the lane widens into the cone) |
| `pass_radius` | 0 | dash (its pass's reach for the body that casts it): how wide a move strikes either side of its way when that is its body's width, for its telegraph lane (`Spells.carrier_pass`: as wide as the pass all along, and that much longer than its way) |
| `pass_length` | 0 | dash and leap (their distance): how far a move takes its caster, its lane's length (`Spells.carrier_pass_length`) or how far off its landing ring is |
| `landing_radius` | 0 | leap (its `radius`): how wide a move strikes round where it sets its caster down, when it strikes only there; its telegraph is a ring that wide on the floor at that point (`Spells.carrier_landing`) |
| `lands_within` | INF: its full reach, short of a wall | hammer (a great head: on the nearest foe along the aim). Asked in the simulation's step alone; looks read what it found (`lands_at`) |
| `strikes_from` | 0 | hammer (its impact less `face_reach`, a great head's nearest one; 0 when its staff `strikes_along`): how far along the aim it begins to strike; who stands nearer is missed. What the AI judges it by (`CastSense.strikes_at`) |
| `burst_past` | 0 | hammer (On expire with a Nova: how far past its head its burst is within `BURST_HEED` seconds; its telegraph's ring reads the same) |
| `landing_strike` | 0 | leap and burrow (their `radius`), teleport (`SpellLimits.LAND_REACH`): how far round its landing a move strikes when it jumps its whole way and strikes only there; what the AI judges it by (`CastSense.lands`: its landing must be that near a target, gameplay/ai/README.md "Moves"). Not the ring a telegraph draws |
| `steered_reach` | 0 | burrow: how far its caster can steer it to where it strikes (`CastSense.steers`) |
| `pours_held` | false | spray: held on, it pours: a held cast right after its last skips its staff's wind-up (`Spells.cast_staff`), so an enemy telegraphs its spray once and pours while it holds; a new press winds up again (the Spitter, content/enemies/spitter/) |
| `tip_of` | INF | beam, swing: where a row is, for a `timer` or `on hurt` on it (`LC_ROW`) |
| `speed_curve` | its cards' curve over every shot's (`speed_start`, `speed_end`, `speed_ease`) | black hole (only its cards' share: it drifts steady, H11) |
| `pass_gate` | the manager moves the shot (`pass_shot`) | black hole (drops its own pull, H12) |
| `copy_through_gate` | a plain flying shot of its cards (`spawn`, `land_shot`) | black hole (a full copy of the hole: size, age, tally, life, cast, H12) |

Carriers that share a mechanism share a base or a kit: dash, teleport, leap and burrow extend `CarrierMove` (the
launch they all make, with `_aim_move`, `_move_body` and `_moved_shot` for their own part, and
`_aim_at_target` for the two that homing sets down on a target), the Totem
extends `CarrierEntity` (a body `ai` makes, ended by `entity_ended`), and every move of a
caster or of the shot that cast it (dash, teleport, hook, swap, recoil) goes through `CasterMoves`
(`core/spells/caster_moves.gd`), whose end point runs the carrier's `on_move_end`.

### What a carrier may ask of the runtime: `CarrierKit`

A carrier sees the runtime only as `kit` (`core/spells/carrier_kit.gd`, `CarrierKit`), never as
`Spells`: that one short file is all a new carrier needs to learn of the runtime. Each call is the
runtime's one rule for it, shared by every carrier:

| Group | Calls |
| --- | --- |
| The world | `projectiles`, `events`, `clock()` |
| The cast under way | `spell_of(tag)`, `carrier_of(spell)`, `caster()` (the one caster value), `caster_seq()`, `caster_shot()`, `caster_body(actor)`, `caster_place(actor, origin)`, `shot_caster(slot)`, `pick_target(actor, at, within)` (a one-off homing pick: any enemy in reach, at random, afresh each time), `cast_as(caster, seq)`/`cast_done()` (a row steps as its caster), `is_echo(spell)`, `shot_started`, `shot_ended` |
| The aim | `aim_origin`, `aim_dir`, `aim_pivot`, `aim_seen`, `walk_turn` (by actor) |
| Shots | `fan_angle`, `staff_spread`, `placed_at`, `land_shot` (every carrier that spawns a shot: a wall makes its row solid first), `travel` (a still shot set flying takes the cards that change a flight: a black hole once born) |
| Hits with no shot slot | `ray_begin`/`ray_end`, `cast_jumps`, `strike`, `strike_round`, `guard` (with the carrier's `id()` as the blocking carrier, `Projectiles.impact_carrier`), `guard_path`, `turn_shots_round` (a deflect round one point, once), `bounces`, `ghost` |
| What it leaves behind | `blast`, `fire_payloads`, `fire`, `delay` |
| Live carriers | `live_join` (`SpellRuntime.LC_SLOT`, `LC_ROW`, `LC_ACTOR`, `LC_POINT`), `live_leave` |
| Moves and entities | `moves()` (`CasterMoves`), `request_entity` |

A hit with no shot slot (a beam's, a sweep's, a strike's, a zap, a jump) goes back through the
runtime as one `RayHit` (`ray_begin`/`ray_end`), so cards, payloads and chains work the same on
every carrier. If a carrier needs something the kit does not give, add it to the kit (one rule for
every carrier), never a back door into `Spells`.

### Reading a carrier's own rows

The looks, `ai` and the tests read a carrier's own getters from that carrier's class:
`CarrierBeam.of(spells)`, `CarrierSwing.of(spells)`, `CarrierHammer.of(spells)`,
`CarrierDash.of(spells)`, `Totem.of(spells)` (each is `Spells.carrier(id)`, typed). A new
carrier with rows others read adds the same `static func of`.

### Its end: when a carrier is going

A carrier that dissolves at its end says so once, in `fade()`: the share of its life, at its end,
over which it fades out (0, the default, ends at once; a beam's is `SpellLimits.BEAM_FADE`, its last
quarter; a held one never fades, it ends when switched off). Two shared helpers on `Carrier` read
it, so the logic and the looks agree on the moment:

- `active_left(life_left, span)`: the seconds it may still act. Anything a carrier times waits
  within it, and a wait still running when it reaches 0 is dropped: a carrier that is going does
  nothing more of its own accord (owner, 2026-10-31). A won zap does this, a beam's in its rows and
  a shot's in `Spells._active_left`.
- `fade_left(life_left, span)`: how whole it looks, 1 to 0 over its fade. Feel draws a beam's fade
  from it (`CarrierBeam.beam_fade`).

To time something new on a carrier, wait at most `active_left` and check it again before acting.
To give a carrier a fade, override `fade()`, and draw its look from `fade_left`.

## Adding a carrier

1. Add `core/spells/carriers/<name>.gd`, `extends Carrier`, with `id()` returning `&"<name>"`, and
   say its tags in `traits()`, the number fields it uses in `numbers()` and its `required_fields()`. `Carriers.make_all` finds it in the
   folder by its `class_name`; give it a `step_order()` only if its rows must step before or after
   another carrier's.
2. Override the hooks it needs (at least `launch` or `shoot`), asking the runtime only through
   `kit` (`CarrierKit`, above). Nothing in `spells.gd` changes.
3. Add its carrier card under `content/spells/carriers/` with `carrier = &"<name>"`, and its looks, all
   data on the card (`CarrierCard`): a `staff_pose` (`tests/core/test_staff_poses.gd` fails without
   one), its cues (`cast_cue`, the flash on the staff, `cast` by default; `shown_cue`, where it
   shows itself; `impact_cue`, where its shots strike, `impact` by default; `end_cue`, where a
   carrier with no shot ends; `expire_cue`, where one of its shots' life runs out, a wall's crumble,
   `expire` for a bolt by default; `tests/content/spells/test_carrier_looks.gd` fails for a cue that is
   not in `content/cues/`: one file per moment, flashes from `content/flashes/`), and a `look_shader`
   (a shader in its folder, `CarrierCard.look_shader`) if its shots are not drawn plain (a carrier says what draws its
   look, `Carrier.look_drawer`). A carrier with no shot to draw tells its moments for them:
   `carrier_shown` with its card's id (`spell.carrier_card_id`) where it shows itself, which plays its
   `shown_cue`, and `carrier_ended` where it ends, which plays its `end_cue` (a carrier that moves its caster gets this from
   `CasterMoves.end`). Feel names no carrier: nothing there changes.
4. If its look strikes one point near the caster (a hammer's impact), answer true in `strikes_point()` and
   draw that look at `strike_point` (override it for a point off the aim; the runtime stops it at a
   wall; tell `StaffPoses.land_at` if the point moves before the strike). Its card's staff
   animation can then `land` the staff's tip there, with no pixels to tune. A caster whose body should
   stay, its weapon drawn out to the point, answers where its grip is in `grip_at` (a wizard's Javelin).

### Lining a staff animation up with its look

A key's `land` (0 to 1) moves the drawn staff so its tip lies on the point the carrier strikes,
whichever of the 16 head columns shows and whichever way it aims; `turn`, `lift` and `push` then
only shape the way there. Two checks keep it lined up: `tests/gameplay/player/test_staff_alignment.gd`
casts every card that lands, in 32 aims and by a wall, and fails when the drawn tip
(`StaffLook.tip_position`) or the strike's look (`carrier_shown`) is more than a pixel off the point
struck; the screenshot `shot_staff_alignment` (`ci/build/build.sh --quick --screenshots`) draws
them, a white cross on each tip and a red ring on each point struck. A card asks for nothing: it is
found because it lands. While a hit holds the caster (a local stop), the body shows the moment of
the hit, not the step before (`Actor.step`).

### A carrier no staff holds: its stand-in

A carrier that plays its own staff animation (`poses_itself`: a swing, a hammer, a javelin, a whip, a
flail, claws, a chakram) may be cast by no staff: by a point or a shot (a Penta copy on its ring, a payload), or by a
body that is not its actor's own (a totem's: its look holds a copy of the staff, which no staff animation plays).
`Carrier.stood_in` is that one rule. Then it winds up on its own before it strikes, for the wind-up
its animation is timed for (`StaffPoses.stand_in_wind`), and tells the looks of a stand-in
(`add_stand_ins`, into a `StandInView`: where it is held, whose body, the body that holds it if
any, the animation's numbers now, the point it strikes). Feel draws it
(`gameplay/feel/stand_ins.gd`): a copy of the caster's body (a `CopyLook`), playing the animation with
the same maths as the wizard's own look; one a totem holds stands in for the totem's staff, whose own copy
falls apart while it plays and comes back after, so one copy is seen (the owner, 2026-12-17:
"timer, decoy, spear": the decoy did not animate). It is only drawn: no body, no state. A new
carrier that poses itself does the same three things: its wind-up from `stand_in_wind` where
`stood_in`, `add_stand_ins` from its rows (its holder `SpellRuntime.body_of(caster, actor)`),
nothing else (the owner, 2026-11-30; docs/DECISIONS.md). `tests/core/test_payload_looks.gd` casts
every carrier straight and as `timer`'s payload on every other carrier, and fails where a part of
its look that animates cast straight does not as a payload.

The same read tells the echoes of a staff's strikes (the owner, 2026-12-17: "Draw each extra
weapon"). A cast whose cards make several strikes (Double, Triple, Plus Two) held by its actor's own
body strikes N times, but its staff plays one: the first along the aim its animation plays of the
spell it plays (`StaffPoses.played_tag`). Each other (`Carrier.echo_rank`: same actor, age and tag
but for the node) is added with `Carrier.add_echo` (`StandInView.fill_echo`, `StaffPoses.read_echo`:
the staff's own animation now for a strike of the carrier the staff plays, else its own carrier's
animation at its own age, so a Javelin + Whip Double's echo is a whip; the owner, 2026-12-17, "each
echo shows its own carrier's weapon"; along that strike's aim, its hand and the point it strikes its
own). Its rank sets it `StandInView.ECHO_SHIFT` aside so it is seen: the strikes of its own spell
before it along its aim, plus how many spells of the cast it is from the one the staff plays, so no
two of a cast are drawn in one place, of one carrier or several. Feel draws it as a see-through ghost of
the staff in its form, fading in and out, never a second wizard. The staff's own `land` takes only
the strike it plays (`StaffPoses.land_at`'s `along`). Only drawn, as a stand-in is.

### Fields: circles that catch shots and let them go

A field (`field.gd`, docs/milestones/field.md) is a still shot of the projectile manager that hits
nothing (`set_field`: no hit layers, so no guard or threat test meets it). The manager's field pass
(`shots_into_fields`, natively `ShotKernel.field_pass`, the same to the bit) hands back each shot whose
middle is inside a field's circle (or went through it) after the last step, wherever it came from
(flown in, cast or spawned inside, grown over), but still shots, held or stuck ones, falling ones
in the air and the field's own payloads, each once, the first field's it is in; the carrier holds it (a local stop), keeps only its way in (32 steps), draws it in and grows the field, and when
the field ends sends every shot it holds out along its way, giving each the field's cards (`_give`:
its infusion through `CarrierKit.infuse_shot`, its homing and its behaviours, at least the field's of
each). Its numbers shape the field itself. No other carrier knows of it.

### Black holes: wells that pull foes in

A black hole (`black_hole.gd`, docs/milestones/black-hole-carrier.md) is a shot of the projectile
manager that opens small where it is cast from (the staff's tip, a payload's or a Penta copy's point),
is born there still for `birth_time`, then flies on along its aim at its `speed` (its still shot set
flying, `set_flying`, and given the cards that change a flight, `CarrierKit.travel`: spiral, curl, return,
bounce, linger, second look, ghost, sticky, a card's speed curve, but not every shot's burst, `Carrier.speed_curve`),
growing over its life (the owner, 2026-12-03 and 2026-12-04; the carrier sizes it each step, `set_radius`).
At a wall it halts just short of it and stays open (`F_HOLE`, `ProjectileMoves.halt`). Holes pull one
another (H11): each flying hole carries a velocity of its own on top of its flight (`move_shot` each
step), changed equal and opposite by every pair of holes by one rule, softened gravity (the owner,
2026-12-04: "Plain gravity + birth push"), so they bend round, pass, orbit, slingshot or merge. Holes cast
together along one aim (a +2, a Multicast) open on a ring round the cast's point, each pushed round it, so
their middle flies on along the aim at the card's speed while gravity turns them round each other; holes
that open together do not merge until they have once been apart. A hole's own shot is no well's
(`F_HOLE`: the well pass passes it by). Through a portal it goes as a shot does (H12): the first way out
keeps it, every other makes a full copy (`Carrier.pass_gate`, `Carrier.copy_through_gate`). It crushes what touches its core every `SpellLimits.POOL_TICK` (as a pool) and collapses
where it was when its shot ends (three times its damage within half its pull reach, thrown outward).
Each step it lives it sends `Events.well_pulled`, which Combat answers with `pull_well`: every foe of
its caster within its `pull_reach` (a general `CarrierCard` field, with `pull_strength`; Bigger and
Growth widen it with its radius) is pulled toward its middle, harder near its core and harder the
bigger it is (the owner, 2026-12-04: its pull, and its bend of shots below, are its card's
`pull_strength` times its share of its full size, `CarrierBlackHole.well_pull`, at least
`SpellLimits.HOLE_PULL_FLOOR` (40%, so a just-born hole at 15% of its size pulls at 40%); its
card's at its full size uneaten, more as it eats and merges, Bigger and Growth included; at most `SpellLimits.HOLE_TUG_MOST` on foes
and `HOLE_BEND_MOST` on shots, technical bounds), the stronger pull
at a body winning where a Magnet's or another hole's reaches it too (`Combat._take_pull`, one compare
every pull shares; a tie goes to the last sent). It is a rune's traits but `GUARD` (it eats what falls in, it blocks nothing), and `PROJECTILE` (once born it flies).
Each hole is also a well of the projectile manager (`open_well`, moved with it each step): every flying
shot of any team in its reach is turned toward it, keeping its speed, and one that comes into its core is
eaten with no end point (`swallow`: no blast, no `on expire`), feeding its collapse with a fifth of its
damage, at most `SpellLimits.HOLE_FEED_MOST` times its own; a shot born in its core (its own payloads) is
spared until it has left it. At most `SpellLimits.WELLS_MOST` wells are open: a hole cast past them
collapses the oldest early. A beam ends at its core (the ray's walk stops at a well when the beam asks,
`ray_wells`, and says which, `ray_well`: drawn to the core's edge, nothing beyond it hit) and each of its
ticks there feeds the well (`feed_well`, `SpellLimits.HOLE_BEAM_FEED`: a fifth of its damage every
`POOL_TICK` it stays), which the hole takes into its collapse (`take_feed`).
It is `WELL`, so the AI reads that it pulls (`CastSense.pulls`, `pull_reach`): an enemy's fight wants it
most where foes stand together round its target. Every AI reads the open wells of the projectile manager
(`well_core`, `well_reach`): its line of fire is not clear through one, and it walks out of and round a
well's core and the inner part of its pull (`AISight.WELL_KEEP_SHARE`), whoever cast it (gameplay/ai/README.md).

### Portals: gates in the world

A portal (`portal.gd`, docs/milestones/portal.md) opens gates, rows of the projectile manager
(`open_gate`) that the other carriers meet without knowing the portal: a beam's ray stops where it
goes into one when the beam asks (`ray_gates`) and goes on from every gate it leads to as a leg of
its own (`CarrierBeam._start_leg`); a flying shot that went in is moved by the portal after the
step (`shots_into_gates`, `pass_shot`); a body by `target_move_requested`. A new carrier whose
rays should go through portals sets `ray_gates` before its ray and reads `ray_gate` after it.

Removing a carrier is deleting its script. A carrier card that still names
it is refused by the validator.

## Adding a modifier behaviour or a trigger

Add the value at the end of `ModifierBase.Behaviour` (or `TriggerBase.Event`), implement it, and,
if it does not work on every carrier, say what it needs in `ModifierBase.RULES` "needs" (or `TriggerBase.NEEDS`), traits and cards alike. If it
needs something no flag asks yet, add the flag and answer it on each carrier.

A modifier that changes **how any carrier is cast or moves** (Nova, Skyfall, Orbit) is a module of
its own beside the runtime, not code in each carrier: `core/spells/skyfall.gd` and
`core/spells/orbit.gd` hold all of theirs, and the runtime calls them at a few marked lines (Orbit:
`Spells._land_shots`, which sees every row a carrier makes, turns each into a circler with
`Projectiles.set_orbit` before its other cards are set, and the beam, which has no row there, asks
`CarrierKit.orbit_sweep` and `orbit_way`, and `orbit_centre` when it falls). An orbiting beam goes round
by itself (the owner, 2026-12-22): it starts where any beam of its caster does, at the staff's tip ("It
should fire from the staff tip like everything else"), the way it was cast, and turns round that point,
120 degrees a second times its speed cards (`CompiledSpell.speed_scale`: Slow 36,
two Slow 10.8, Faster 180). After the cast its caster's aim does not move it, and their staff is free.
It hits **every body it sweeps over**, each at most once every 0.15 s (the owner, 2026-12-22): at each
step it casts rays through the wedge turned since the last one, no further apart at its tip than it is
wide, at most `SWEEP_MOST` (64), only when a body it may hit lies there (`CarrierBeam._sweep`), and only as far as cover lets each go.
Its telegraph is a lane for each copy (Mirror, Nova, Split; `Orbit.LANES_MOST`, 8), from the tip out,
its end's arrow pointing the way it will turn (gameplay/feel/lanes.gd). A copy that starts elsewhere
(Penta, Skyfall, a totem) shows none. An enemy's staff may turn every second cast the other way
(`StaffBase.orbit_turns_back`, off by default).
To an AI it is an area as far out as its length (`Orbit.reach_of`). No other
carrier knows about them, so taking one out is its file, its card folder and those lines. What the card sets that any card could set is a general field, not the
module's (Orbit's 3 s is `ModifierBase.lifetime_base`).

## Size: what a carrier hits grows as it is drawn

A size card (Bigger: `ModifierBase.radius_mult`, 1.6 a card, multiplied) and a bigger body (boss plan
OB7, `Carrier.scale_size`) grow a carrier by one factor, its `CompiledSpell.radius_scale` (the
cards' alone: `card_scale`), and **what it hits grows by that same factor as what is drawn** (the
owner, 2026-12-18: "bigger, bigger, bigger, bigger, (melee carrier)" does seem to increase the size
of the carriers, but not the hit boxes"). Its `radius` (the shots' size, drawn by it), its blast and
the rest of what its size is (`Carrier.scale_reach`: a melee carrier's reach, a pulse's ring, a
hole's pull, a wall's row) all take the factor in one place, the compiler (`StaffCompiler`, with
`card_scale`) or `scale_size` (a body's). A look that draws a carrier by its size reads
`radius_scale` (the staff forms, `StaffPoses.staff_grown`; a beam's width, `BeamView.size`; a wisp's
square, `WispView.grown`) or its `radius` (the shots' `ProjectileManager.look_size`).
`tests/core/test_size_cards.gd` compiles every carrier card with and without four Bigger and
checks the two grow alike, and plays the melee carriers and the wisps.

A player's biggest **Bolts are suns** of their element (the owner, 2026-12-28: "Just add the sun for every element"): from
`ProjectileManager.GIANT_FROM` (14) of hit radius the shot's gem kindles, whole from 30 (four Bigger), as wide as it hits,
and growing on with it (`core/projectiles/shot_big.gdshaderinc`; a shot shader that defines `BIG_LOOK` has it). Each element
has its own drawing on the disc (`sun_face`; fire's is its boiling alone) and its own way to burn (`sun_fire`), so a new
element gets them too: `tests/core/test_shot_giants.gd` fails for one `big_element` does not tell apart. It is a look alone: nothing of the shot's size, speed or damage is changed.
Rocket, Swap and Polymorph keep their own looks at any size; an enemy's biggest are its orbs (`shot_orb.gdshaderinc`).

| Carrier | Drawn bigger by | Hits bigger by | Before (2026-12-18) |
|---|---|---|---|
| Katana (in a wizard's hands: its cuts' length and thickness, `flurry`), Scythe | staff form (`radius_scale`), swing trail at its reach | reach (`ray_length`) and radius | reach not scaled: drawn bigger, struck no further. Fixed: `scale_reach` |
| Hammer | hammer (`radius_scale`), its handle as much longer as it strikes further out, its impact cue (`face_reach`) | impact `ray_length` out, its head's striking end (`CarrierHammer.face_reach`, `radius_scale`) | impact distance not scaled. Fixed: `scale_reach` (the whole blow grows round the hand); then the caster was moved out to it, now the handle grows (below) |
| Javelin | spear (`radius_scale`) as much longer, its point on the strike point | stab `ray_length`, lane half-width `radius` | reach not scaled. Fixed: `scale_reach`; then the caster lunged out to it, now the spear grows (below) |
| Whip | lash drawn out to its strike point (`ray_length`) | lash `ray_length`, line `radius` | reach not scaled (the lash grew no longer). Fixed: `scale_reach` |
| Whip's waves | rope through the points it strikes at (`RopeView`), as thick as its `radius` | rope `ray_length`, its waves `CarrierWhipWaves.height`, all times `radius_scale` | new (2026-12-31): drawn as it hits from the start |
| Flail (in a wizard's hands, `smash`) | ball out where it is, its slam's cue (`slam_reach`) | slam `ray_length` out, `slam_reach` round it, `radius` hauled home | new (2026-12-31): drawn as it hits from the start |
| Flail (a foe's) | ball on its chain out to its reach | whirl reach `ray_length` + `radius` | reach not scaled. Fixed: `scale_reach` |
| Claws | talons (`radius_scale`), rakes at their reach | rake reach `ray_length` | reach not scaled. Fixed: `scale_reach` |
| Chakram | ring blade (`radius_scale`), thrown to its reach | throw `ray_length`, blade `radius` | reach not scaled. Fixed: `scale_reach` |
| Spray | its cue, as long as its cone | cone `ray_length`, widened by `radius` | reach not scaled (barely wider). Fixed: `scale_reach` |
| Atom, Bolt, Swap, Polymorph | shot by `radius` (`look_size`, in whole zoom steps) | shot `radius` | matched (the look grows in steps of its zoom) |
| Rocket | its head shader's rocket, its zoom-1 rocket times its zoom (`CarrierRocket.LOOK_*`, `drawn_reach`), its smoke born behind it times its zoom | shot `radius`; its burst (blast) | its rocket grew by a fixed part and a little a zoom: four Bigger drew it under three times as long while it hit six and a half times as wide (the owner, 2026-12-18). Fixed: every part of it times its zoom |
| Beam | its look at rest scaled across by growth x `BeamView.size` (`BeamUnion.add`'s `size`: bands, rim, core and glow) | half-width `radius` / 2 | width drawn fixed. Fixed: `BeamView.size`, `MoteKernel.beam_rows`; past the room's size (where a growing beam's hits stop) a bigger one is drawn as wide for its hits as a plain one. Then (2026-12-18) its rim and glow grew faster than its hits (a four-Bigger beam drawn about 100 px wide, hitting 26): fixed, the union scales the look at rest; its edge's ripple and sparkles stay 1 px (the owner: "Keep fine details 1 px") |
| Thunderbolt | bolt's core, glow, jag, braid and forks (`ThunderboltView.grown`), shockwave ring out to `radius` (`ThunderboltLooks.ring_radius`) | strike `radius` round its spot | new (2026-12-20): drawn as it hits from the start |
| Bell | its sprites, shadow and rings (`BellView.radius`, `wave`) | its wall's rim at `radius`, its ring to `BELL_RING` x `radius` | new (2026-12-24): drawn as it hits from the start |
| Lob | landing ring (`radius`); its ball and shadow (`LobView.grown`) | burst `radius` where it lands (its ball hits nothing in flight) | the ball kept its size. Fixed: `LobLooks.ball_radius` |
| Saw | disc (`radius`), teeth (`SawView.grown`) | disc `radius` | the teeth kept their size. Fixed: `SawView.grown`, `MoteKernel.saw_rows`, saw.gdshader |
| Wisps | square (`WispView.grown`), every disc in it | each wisp's `radius`; its mill ring | drawn and milled the same size. Fixed: `WispView.grown`, `MoteKernel.wisp_rows`, the ring times `radius_scale` |
| Pulse | ring motes on the ring | ring grows at `speed` to `speed` x `lifetime` | only its band grew. Fixed: `scale_reach` (speed), so the ring reaches as many times further (times Bigger's own slowing) |
| Pool, Field, Rune, Portal | by `radius` | `radius` | matched |
| Wall | each stone by `radius` | each stone `radius`; the row `spread` apart | the row stayed as long (the stones piled up). Fixed: `scale_reach` (spread) |
| Black hole | exact size, pull | core `radius`, `pull_reach` | matched (`scale_reach`, was the compiler's own line) |
| Dash | land cue `radius` | its pass: the body x `radius_scale` | a bigger body's pass grew only by its cards. Fixed (the owner, 2026-12-18, in place of 2026-11-18) |
| Leap, Burrow | land cue `radius` | landing strike `radius` | matched |
| Teleport | land cue `radius` | landing strike `LAND_REACH` x `radius_scale` | struck `LAND_REACH` whatever its size. Fixed: `landing_strike` |
| Totem | its post keeps its size | the spells it casts grow as their own cards say | no size of its own |

**A bigger weapon is longer, its caster stays** (the owner, 2026-12-18: "the caster stays in the
same location but the weapons get longer/bigger like the rest of the weapons"). The Hammer and the
Javelin land their staff on the point they strike (their animation's `land`), and a size card puts
that point further out; their caster's body is moved only as far as a plain weapon's would be, to the
point it would strike were it not grown (`StaffPoses.plain_point`: `ray_length` over
`radius_scale`), and the weapon reaches the rest: its haft (a hammer's handle, a spear's shaft, as
many times as thick) is drawn longer by what the strike reaches further out, less what its grown head
reaches itself, and turned the little it takes to point there (`StaffForms.weapon_tip`, `landed_at`,
`drawn_tip`, for the wizard's look, a soul's and the stand-ins and echoes alike). The haft's pixels
and the head's detail are drawn as they are, only longer, and it grows as the staff lands (Smooth).
Against a wall, where a grown head reaches past the point, the haft is never shorter than the staff
and the body is moved back for the rest. All this is the Hammer's and a foe's Javelin's: a wizard's body stays
at the hand, its spear, plain or grown, reaching all the way from there ("Javelin", below). Hits are unchanged: the stab's lane is the spear drawn. A hammer of any size strikes as a real hammer does, with the middle of one END of its head (a block
across the handle): the end its swing brings down, the bottom one on screen (`StaffHammer.end_side`:
the side `StaffPoses.up_side` turns it down on), which lands on the point it strikes and stays
there as the head smushes (the owner, 2026-12-18: "the center of the bottom head. Like what a real
hammer hits a nail with"; `StaffHammer.face`, `kept`). Its caster lands where it did when the middle
of the head's long side struck (`StaffForms.anchor`), and its handle turns the little it takes to
bring that end onto the point, at any size. It hits only what is under that end (the owner, 2026-12-18: "It
should hit what is "under" the heads end. Like a hammer hitting the ground and squashing thing under
it"; "Remove the ring"): the bodies within its half width round the point (`CarrierHammer.face_reach`:
`FACE_HALF`, the drawn head's half thickness, times its `radius_scale`, in whole units, as drawn), a
disc, so it is the same whichever way the haft is turned; its card's `radius` is not read. No ring:
nothing beside it is hit or pushed, and its impact cue is a small puff at the end.
The other melee carriers (the Katana, Scythe, Whip, Flail, Claws, Chakram) never move their caster
(their animations have no `land`; their `push` is the same at any size): only their reach and look
grow. `tests/core/test_size_cards.gd` checks a four-Bigger Hammer and Javelin leave their caster
where a plain one does.

Caps kept: a card's `radius_mult` is 0.25 to 4 (`ModifierBase.ranges`); a growing shot, a beam's
width and a hole's pull stop at the room's size; a shot is drawn at most `LOOK_ZOOM_MAX` (255) times its
pixel (about radius 1,020: past the whole picture each way, so a shot bigger still covers the screen
drawn as it hits; the owner, 2026-12-19, in place of 15, where six Bigger stopped growing). Nothing
else caps a stack: four Bigger is 1.6^4 = 6.55 times, look and hits; eight is 43 times.

## Added shots (+2, +3)

+2 and +3 add shots (`ModifierBase.shot_add`; the owner's decision of 2026-11-27, #972, in place of
Split's three weaker shots): each added shot has the spell's whole damage and costs
`SpellLimits.SHOT_ADD_MANA` of its mana, added over the cards, and they fan over the spread as every
carrier's shots do (`CarrierNumbers.SHOTS`, `SPREAD`). On a beam each is a beam of its own from the caster, with all
the beam's cards and the usual rules for its hits (the owner, 2026-11-27, on #977: no shared stem).

## Javelin: a spear's stab

The **Javelin** card (`content/spells/carriers/javelin/`, `javelin.gd`, `CarrierJavelin`; the owner,
2026-12-16: "The staff becomes a spear: a quick lunge forward that pierces a narrow line and knocks
back the last body hit, pinning it on a wall"; 2026-12-31: "Today's. But more like a stab, that stabs
everything from the player to the top point") is a melee carrier in the Hammer's style: a `HIT`, a
`GUARD` whose shield stops what touches its line, `ATTACHED`, over at once. It winds up (its staff
draws back and becomes a spear: its card's `staff_form` "spear", the pose's `form` channel), then:

- **In a wizard's hands** (their souls' and copies' too) it stabs (`_stab`). Its point runs out from
  `STAB_FROM` of its `ray_length` to all of it (short of a wall) in `STAB_SECONDS`, the spear drawn with
  it (`StaffPoses.land_at` each step; `strike_point` has the wind-up's blow end where it sets off), and
  holds there for the rest of its strike. It strikes every body in its **lane** once, as its point comes
  to its middle, so near to far a few steps apart. The lane (`_find_lane`) is the card's `radius` either
  side **all along**, from the hand to the point, its corners round, and never narrower than the blade
  drawn. Its card's `shown_cue` draws that lane as it sets off, its `impact_cue` a flash and sparks out
  along the stab at each body, its `end_cue` its point all the way out. A body struck stops, its caster
  does not (`Carrier.runs_through`, `HitProfile.runs_through`), or the spear drawn would hang at the first:
  its caster's stop is its end cue's.
  **The spear drawn is as long as it reaches** (the owner, 2026-12-31: "Yes, full length": "You stay
  where you are and the spear shoots out from you to its point"): the wizard's grip is drawn from
  `GRIP_BACK` behind the hand to `GRIP_LEAN` ahead of it as the point runs out (`Carrier.grip_at`,
  `StaffPoses.grip_point`), and the shaft from there to the point, longer and never stretched
  (`StaffForms.weapon_tip`, `kept_grip`), whatever its cards, for a wizard's look, a soul's, the
  stand-ins and the echoes. Against a wall nearer than its shortest spear the body is drawn as far back as that needs.
- **A foe's** (`CompiledSpell.foe`; the Castaway, the Wizard) lunges as it did (`_lunge`), so its
  warnings stay true: all of its line at once, a wedge from the hand to its `radius` either side at the end.
  Its body goes to the point with its spear, drawn as it was.

Either way the last body, the farthest, is driven back `CarrierJavelin.LAST_KNOCK` times as hard (a
plain push: the owner left the wall pin out, 2026-12-16, as it would need a mechanic of its own). Its
`blast` and `on expire` happen at its point; it uses `reach`, `shots` and `spread`
(each thrust is scattered off its line by the staff's spread, which Sniper narrows). Its numbers are its own, in its script.

## Whip: a lash's crack

The **Whip** card (`content/spells/carriers/whip/`, `whip.gd`, `CarrierWhip`; the owner, 2026-12-16:
"The staff uncoils into a long lash: a thin, far-reaching crack that pulls the struck enemy toward
you") is a melee carrier in the Javelin's style (`HIT`, `GUARD`, `ATTACHED`, over at once), found by
a blueprint. It winds up (its staff uncoils into a lash: `staff_form` "whip", `StaffWhip`), then
cracks: its thin line, `ray_length` ahead short of a wall, strikes only the first body on it (and
one more behind it for each Pierce), and pulls each toward its caster. The pull is a plain push: the
body is struck from its far edge, so Combat pushes it back along the lash, as hard as the card's
`knockback` times how far out it was struck, so it ends up about a body's length in front of its
caster wherever it was; and never nearer than `CarrierWhip.PULL_STOP` however hard it is struck
(Heavy, a Storm's gust: the hit's `knock_reach`, which Combat keeps after every factor and the
body's mass). A body struck in the lash's last 40% takes the crack, `CarrierWhip.TIP_DAMAGE` times
the hit. Its `blast` and `on expire` happen where it struck last, its blast with the usual push
(`blast_knockback`), not the lash's pull; it uses `reach`, `shots`, `spread` (a thin lash is aimed,
so Sniper steadies it) and `pierce`. Its numbers are its own, in its script. Its drawn lash ends where it
strikes (the owner, 2026-12-17): its `strike_point` is its reach, which its staff animation's
`staff_land_point` gives its form (`StaffForm.reach`) while it winds up, and its crack tells the
animation where it struck (`StaffPoses.land_at`), so the lash uncoils out to its reach (longer with
a Reach card, short of a wall) and stops on a near body it struck, eased there, never jumped. Its
animation has no `land`, so the staff itself is not moved.

### With Spiral: waves down the lash

A wizard's Whip with **Spiral** on it is a carrier of its own, `whip_waves` (`CarrierWhipWaves`), which no card names: a card
may make another kind of thing of a carrier (`Carrier.with_cards`, asked by the compiler before it asks which cards work), with
its own tags, numbers and rows (the owner, 2026-12-31, of a moving mockup of waves down a rope: "that is just how the whip
should work with the spiral card"). A **foe's** Whip stays the lash, and Spiral is wasted on it, as it was before.

Its lash is a rope five tiles long (`REACH`: 5/3 of the plain lash's three; a wave and a half fits on it), and each cast sends
one wave down it, from the hand to its end. Whoever the wave passes is struck, once a wave, and thrown to the side the rope
moves to there, in place of the pull. The rope as drawn is what strikes: one curve (`CarrierWhipWaves._point`) is both. Held,
the hand takes as long over a wave as its staff takes from one cast to the next (0.3 s to 1 s), so each wave begins where the last ends, on the rope
that is out; a wave fades in and out over half of itself, so two in a row add up to one even wave. Its rope turns with its
caster's aim, ends short of a wall, and is drawn in once its last wave has run off it. As a wave's last crest leaves the end it
cracks there: its cue, its `blast` and its `on expire`, and a bell along its line rings.

| On it | What it does |
| --- | --- |
| a second Spiral | waves twice as high: a wider lane |
| Bigger | a longer, thicker rope with higher waves |
| Faster, Slow | its waves run down it faster (longer waves, sooner at its end), or slower |
| Reach | a longer rope; its waves go on down it |
| +2, +3, Double | as many ropes, in a fan |
| Nova, Penta, Mirror | a rope all round, inward from a ring, and behind |
| an infusion | each wave gives it to everyone it passes; the rope is tinted in it |
| `on hit`, `on kill` | at most once an enemy a wave; `on expire` once a wave, at the rope's end |
| Echo | a second rope a beat behind the first, half as hard |
| Hold | one press, and the waves go on by themselves until the staff is pressed again |
| Shield, Deflect | every shot that touches the rope |
| Heavy | throws them further, and hurts them against a wall |
| Pierce | wasted: a wave strikes everyone it passes already |

What draws it is Feel's `rope_looks.gd`, from a `RopeView` a frame (`SpellsView.ropes`); its staff stays a staff and shakes it.

**Staff forms.** What a staff turns into is named by its card (`CarrierCard.staff_form`, one of
`STAFF_FORMS`: "hammer" a hammer's, "spear" a javelin's, "scythe" a scythe's, "whip" a whip's, "flail" a flail's, "wrecker" a flail's whose ball leaves it altogether (a smash's: Feel draws the ball), "claws" the claws' talons, "chakram" a chakram's, "bazooka" a rocket's, "katana" the Katana card's (the Swing card until the owner, 2026-12-18: "Rename swing into katana"): the owner, 2026-12-18, "Swing needs a morph. It shoud be a katana", `StaffKatana`, a wrapped grip, a round guard and a long curved single-edged blade past the tip) and animated by the pose's `form` channel;
every look that draws a staff shows it through `StaffForms` (gameplay/player/), one `StaffForm`
script a form (a shader, or plain lines for a lash). The whole staff morphs into it (the owner,
2026-12-17: "it should morph the whole staff. This is how every morph animation should work";
`StaffMorph`, core/projectiles/staff_morph.gdshaderinc): as `form` rises the staff's own art reshapes
into the weapon's outline (to 0.5), then the weapon takes over pixel by pixel (0.5 to 0.9), so a whole
form is the weapon alone from its grip to its end, and back the same way; the wizard's, a soul's and
Feel's stand-ins and echoes alike. A new melee carrier in this style names a form (a new one is its script,
its shader, its `outline` and `haft`, and a line in each of `StaffForms.make`, `contact`, `outline`
and `haft`), never a look of its own. A form whose
head leaves the staff (a flail's) is told where it is out at (`StaffForm.reach`, set by
`StaffForms.reach_to` from the point the animation strikes, `StaffPoses.staff_land_point`), which
its carrier moves as it goes (`StaffPoses.land_at`).
A plain pose with no change of shape (a ranged carrier's short thrust, flick, sweep, brace,
raise or plant) is the same data without a form: its card's `staff_pose` keys and no
`staff_form` (any carrier's pose plays on the body that casts it, `SpellLaunches`).

## Scythe: a swing all the way round

The **Scythe** card (`content/spells/carriers/scythe/`; the owner, 2026-12-16: "The staff grows a
blade: a full 360° spin round the wizard, hitting everyone around (unlike Swing's wedge)"; the Swing card is the Katana now) is a card
on the swing carrier, as the Bolt is on the atom: `carrier = &"swing"` with an `arc` of 360, so it is
the Katana's `HIT`, `DURATION`, `REPEATING`, `GUARD` and `ATTACHED` and every card does on it what it
does on a swing, with no code of its own. Its staff grows a crescent blade for the wind-up (its
`staff_form` "scythe") and its pose winds round the spin's own way to where the sweep starts, then
turns a whole turn and both leans at the sweep's ease, so the drawn staff stays on its trail (its
card's own look, a comet chasing the tip); each body round it is struck once (the swing's struck
list), knocked outward from the hand. Its shield and deflect guard all round it while it spins, and its
`blast` and `on expire` happen where its turn ends, behind its caster (`swing_end_point`: half its arc
round from the aim). Every payload of a whole turn (`on expire`, and those that fire while it spins:
timer, `on near`, `on hurt`, `on hit`) leaves outward from the hand through the blade (the owner,
2026-12-17: "Outward from the head"; `tip_way`), so a Scythe's never crosses its caster; a wedge's
(a Katana's) go their usual way, its `on expire` along its aim. A whole
turn has no aim: it starts on the aim, not scattered, so Sniper does nothing on it
(`numbers_of`), and no swing has a speed (its sweep's pace is its life), so Faster does nothing on one.

## Flail: a head whirled on a chain

This is a foe's Flail; a wizard's is a smash (below).

The **Flail** card (`content/spells/carriers/flail/`, `flail.gd`, `CarrierFlail`; the owner,
2026-12-16: "The staff's head breaks off on a chain and whirls round you for a moment, hitting
whatever it passes, then snaps back") is a melee carrier with the Katana's tags (`HIT`, `DURATION`,
`REPEATING`, `GUARD`, `ATTACHED`), and it differs from a swing in what it is: not a blow, a weight
that lasts. It winds up (its staff's head swells into a spiked ball: `staff_form` "flail"), then
the head breaks off and goes round its caster's hand `CarrierFlail.TURNS` (2) times over its
`lifetime` (1 s), gathering speed through its first `SPIN_UP` (35%) and keeping it: a heavy
weight. Its chain pays out from the staff's tip to `ray_length` (40) over `PAY_OUT` (0.12 s) and
is hauled back over the last `SNAP` (0.1 s), where it ends with its end cue's click on the
staff's tip; its payloads leave outward from the hand through its head (`tip_way`; `on near` too,
not toward the foe across its caster); its `blast` and `on expire` happen where its whirl ended, out on its ring along the
aim (whole turns end where they began), so they land where its caster aimed. Each step it strikes every body in the wedge its chain
and head swept (out to the head's far side, its card's `radius`), a body again only after
`REHIT_GAP` (0.3 s, under one turn at its top speed): a body in its ring is struck each time the
head comes round; its push (`knockback` 110, outward from the hand) is light, a few pixels, so a
body stays in its ring for the next turn. It is held by its caster's hand all the while, so its caster walks it into a
crowd. Its staff turns round the hand with the head (`CarrierKit.turn_staff`) and its animation
strikes where the head is (`StaffPoses.land_at`), which its form draws the chain out to. Whole
turns, so the staff ends on its aim and settles from there. It uses `reach` and `shots` (a split's heads
go round together, fanned by its card's spread), never `spread`: it whirls from the true aim, not
scattered by the staff's spread, so Sniper is wasted on it (the owner, 2026-12-17: a whirl all
round has no aim to tighten); a body of a bigger spell scale whirls it further.
It sits behind a blueprint.

## Smash: a ball flung overhead and hauled home

What the **Flail** is in a wizard's hands (its `wizard_move`, as the Katana's storm: "Flurry"; `smash.gd`, `CarrierSmash`;
the owner, 2026-12-31, of the moving mockup: "The ball flies over your head, slams down almost four tiles away and is hauled back
through enemies."), with the whirl's tags, so every card that worked on that works on it; the one more is Sniper, wasted on
a whirl all round and not on an aimed throw. Its `lifetime` runs in three legs once the staff has heaved the ball up
behind its caster (`wind_up`): **over** (`AIR_SHARE`, 0.3 s) its head, touching nobody, to `ray_length` (118) ahead along
the aim locked as it left; **down** (`LIE_SHARE`), where it strikes every body `slam_reach` (40) round it outward and lies
a moment; **home** (the rest, 0.7 s) along the floor to its caster's hand, slow at first, striking whom it meets (`radius`,
14) and shoving them off to the side. The caster walks freely all the while; held, it is a smash every 1.8 s.

**Two hits, both fixed**: the slam's is the card's, the haul's a share of it (`Carrier.later_share`: 80% of its damage, 65% of its
push), made with its spell as `CompiledSpell.later_hit` (an echo's `echo_later_hit`), infusions, `on hit` and all. A body
the slam threw outward is met again on the way home only if it stands in the way. The builder's number is the slam's.

**The chain** is taut from ball to hand, so its way home bends as its caster steps aside. A wall come between them makes
the place the hand left a corner of the chain (`_bend`): the ball comes home round it, never through a wall and never
stuck. It comes down short of a wall, and at the edge of a pit rather than in it: hard against either, right before its
caster (one that floats over a pit slams over it). A hand over a wall or a pit (it is held above the feet) holds the chain from its body's feet (`_hold_at`). A wall raised in its way, or a caster
gone where no chain follows (a teleport past a wall), lets go of it.

Cards: more shots are a fan of balls (its card's `spread`), each its own; a Nova is a ring of eight hauled in together; a
bigger spell throws a bigger ball further and strikes wider; an echo comes down where the first did; `blast` and `on expire` go off
at the slam; Shield and Deflect guard the slam's round and the ball's way home. One cast by no staff (a payload, a Penta
copy) is heaved by its stand-in and hauled back to where it was cast. Its staff's form is the "wrecker"; the ball out, its
chain, shadow and furrow are Feel's (`smash_looks.gd`, from `SpellsView.smashes`, a `SmashView`), its crash the cue `flail_slam`.

## Claws: three rakes in a row

The **Claws** card (`content/spells/carriers/claws/`, `claws.gd`, `CarrierClaws`; the owner,
2026-12-17: "The staff splits into three talons: three quick rakes in a row, each a narrow arc a
little further out. A fast combo, unlike Swing's single sweep") is a melee carrier with the Katana's
tags (`HIT`, `DURATION`, `REPEATING`, `GUARD`, `ATTACHED`), found by a blueprint. It winds up quickly
(its staff splits into three talons: `staff_form` "claws", `StaffClaws`, drawn by its shader, whose
include Feel's stand-ins' ghost batch draws too, so its echoes show talons),
then rakes `CarrierClaws.RAKES` (3) times over its `lifetime`, a third each: each rake sweeps its
card's narrow `arc` (70°) round the hand at a swing's ease, the other way from the last, and reaches
`RAKE_OUT` (20%) of its `ray_length` further out than the last (34, 41, 48). One cast is one row; each
rake is its own hit (a new struck list a rake), so a body in reach of all three is struck three
times (`hits_per_target`, the builder's numbers). Its staff animation's strike keys rake as its rows
do (a third of the strike each, pushing further out), and each rake tells its look
(`carrier_shown`, its card's `shown_cue`, from the hand along the aim as far as it reaches). Its
shield and deflect guard each rake's arc as a swing's parry does; its `blast` and `on expire` happen
where its last rake ends (its `on expire` along the aim), once a cast. It uses `reach`, `shots` and
`spread` as a swing does (each cast is scattered off its line by the staff's spread, which Sniper
narrows); no speed (its rakes' pace is its life), so Faster does nothing on it.

Its casts take turns as a swing's do (the owner, 2026-12-17: "Alternate sides like Swing"): each
starts from the side the last one ended on, so its first rake turns the other way from the last
cast's last rake (`CarrierClaws.pose_side`, by actor, as the Katana's swing, `_sw_last_side`); the casts of
one step (a split, a mirror) turn as the first, and its stand-ins and echoes show the cast's way. The
first cast of an actor turns from its aim's up side. Each rake leaves its claw marks (the owner,
2026-12-17: "Add claw-mark trails"): three thin parallel slashes along its arc that fade fast, drawn
by its card's `look_shader` (`claws.gdshader`) as a swing trail is, a row a rake in that shader's
batch (`CarrierClaws.read_view`, through `SpellsView.rakes`, into Feel's `swing_trails.gd`).

## Flurry: a storm of straight cuts

**A card can be another move in a wizard's hands** (`CarrierCard.wizard_move`; the owner, 2026-12-31, docs/milestones/weapon-moves.md):
a whole carrier card of its own, written in the card's `.tres`, that `StaffCompiler.compile` takes in its place for a
wizard's staff, their souls' and copies' too (`CarrierCard.in_hands`). It is the same card to the player: the same id,
name and cues (`move_problems`, checked by the validator), and its text, icon and place in the pools are the outer card's.
A foe with the card, one that copies it, and a staff that snips, have the outer card as it is. The Flail is another ("Smash"), and the Hammer ("A great hammer").

The **Katana** is the first (`content/spells/carriers/katana/`): a `swing` for a foe, and for a wizard a `flurry`
(`flurry.gd`, `CarrierFlurry`; the owner: "Hold the button and fast, straight cuts flash right in front of you, ten a second,
while you walk at full speed into the crowd."), with the swing's tags (`HIT`, `DURATION`, `REPEATING`, `GUARD`, `ATTACHED`), so
every card does on it what it does on a swing. One cast is a burst of `CUTS` (5) cuts. Each is a straight line as thick as
the card's `radius`, there at once, over a round patch that touches the hand and ends `ray_length` out along the live
aim; five of a burst lie 36° apart all round, and each burst stands a golden share of that past the last (by the row's
number: no die, no clock), so nothing repeats. A burst lasts until its staff's next cast could leave (`_span`), so
a held button keeps one beat with no seam; a slow staff's (past `STRETCH_MOST`) keeps its own pace and rests. A longer life (Slow) is a longer burst: held they overlap, and it goes on after the button is let go.

**A burst is one blow to each body** (`Carrier.burst_hits`): the first cut to land on it is the cast's hit, with its
infusions, `on hit`, push and all; the later ones are its damage alone (`HitProfile.bare`, `CompiledSpell.bare_hit`: no push, as a push fills the
stagger meter too). What a card makes of a hit's damage (a heal, a slam, a blast) is the whole burst's. Its shots
(`plus_two`) are patches side by side, a Nova's one on each of eight sides; Shield and Deflect guard the patch at each cut; `blast` and
`on expire` happen in the middle of the patch as the burst ends; an echo keeps the first burst's way and goes with its caster.
Its cuts are drawn by its card's `look_shader` (`storm.gdshader`), a row a cut in Feel's swing trails (`read_view`, through
`SpellsView.cuts`); a cut's hit kind, `cut`, neither stops nor much shakes the game, since ten land a second, and what it sets off does not stop its caster (`runs_through`).

## A great hammer: the Hammer in a wizard's hands

The **Hammer** is still a `hammer` for a wizard, with a great head (its `wizard_move`; the owner, 2027-01-01: "it needs to feel
more impactful"; "B's weight at A's pace": "The harder crash and the longer flattening, but as fast as today and with today's
damage per blow."). Foes keep the card itself: size, numbers, look and sounds. What is its own (`hammer.gd`, class doc):

- **Twice the head** (`CarrierCard.weapon_size`), drawn and hit alike (`face_reach`): still only what is under its end.
- **It lands on who stands nearest along the aim** (`Carrier.lands_within`), between `nearest_of` and its reach, and at its full reach
  when nobody does: a longer handle (Reach, Lumber) never carries it past who stands close. Two or more Bigger can still miss a
  foe right beside the player: a head that big is held further out (`HELD_AT`), or its caster would be drawn back. The staff's look lands there with it,
  as a wind-up works its landing out each step (`StaffPoses.step`).
- **It presses a foe flat** (`crush`, `HitProfile.crush`): `HitStop.crush` holds it that long and its look lies flat, then springs
  up (`creature_look.gd`). Only under its head: not by its blast, nor a boss, a wizard or a thing. Then it is thrown on ahead, never back over its caster.
- **A hit and a miss have cues of their own** (`lands_cue`, `misses_cue`), told once it has struck, in place of its `end_cue`.
- **Its head lies stuck where it struck** while it strikes, however its caster walks (`_slam_step`).

A cue's hold on its caster fits inside the wind-down, which runs on through it: held down, blows come as fast as a foe's Hammer's.
`tests/core/test_great_hammer.gd` checks it.

## A strike's flying edge: the sigil Flying Edge

"Your swings send their edge flying ahead, and the edge takes all your shot cards with it: homing, bounce, split and so
on." (the owner, 2027-01-01). With that sigil on a staff (`SigilBase.edge`, a `FlyingEdge`) every **strike from the hand** (a
carrier that stays at its caster, hits and plays its own staff animation: the swings, claws, hammers, spears, whips and flails;
`StrikeEdge.throws`, by its tags and never by its name) sends a shot on ahead as its blow is over.

- **It is a second spell on the strike** (`CompiledSpell.edge`, a node of its own), built by the compiler of the same cards by
  a flying shot's rules. So every shot card works on it, and a card is only wasted when neither
  the strike nor its edge can use it. It costs no mana and no time. `on cast` stays the strike's; every other trigger goes off
  from both, with one payload.
- **One a strike:** what makes more strikes (+2, Nova, Mirror, Penta, Echo, Totem) makes as many edges, in the strikes' fan
  or, with Broadside, side by side. A burst of cuts (the Katana) sends one, two cuts crossed; a whole turn (the Scythe) a ring.
- **As wide as its strike** (`StrikeEdge.half_width`), its front where the strike's ends. It deals `FlyingEdge.share` (half) of
  all the strike deals one body.
- **Whom the strike hit it spares** (`ProjectileManager.spare`) until a wall or a Return turns it back.
- **What cannot go along:** Skyfall (nothing falls that leaves a hand) and Taunt. A ring takes what a Pulse takes: no
  Homing, Bounce, Chain, Curl, Linger, Second Look, Spiral, Sticky, Magnet, Orbit, Fence, Growth, Plow or Zap. The builder strikes those out.
- **The weapons know nothing of it.** `CarrierKit.land` (a blow is over) and `shot_ended` (a strike is) tell `StrikeEdges`, which
  waits from the launch on; a new weapon that lands by them has an edge at once. One revoked or cut short sends none.

An AI swings at who is in the edge's reach (`CastSense.strikes_to`) and stands as near as without it.

## Chakram: a ring blade thrown and caught

The **Chakram** card (`content/spells/carriers/chakram/`, `chakram.gd`, `CarrierChakram`; the owner,
2026-12-17: "The staff's head becomes a ring blade, thrown and caught: it flies out, hangs spinning for
a moment, then cuts its way back to your hand. The staff shows without its head while the ring is out;
the ring returns to it. It hits on the way out and on the way back") is a melee carrier with the
Flail's tags (`HIT`, `DURATION`, `REPEATING`, `GUARD`, `ATTACHED`), found by a blueprint. It winds up
(its staff's head becomes a spinning ring blade: `staff_form` "chakram", `StaffChakram`), then the ring
is thrown along the aim locked at the cast: out to `ray_length` (72; short of a wall by its `radius`),
slowing to a stop over `CarrierChakram.OUT_SHARE` (38%) of its `lifetime` (0.9 s), hanging there
spinning over `HANG_SHARE` (22%), then straight back to its caster's staff where it is now, from
whatever side (the owner, 2026-12-17: "Catch from any side"; its staff turns round the hand to meet it,
`CarrierKit.turn_staff`), speeding up into the catch, where its end cue rings. Each step it strikes every body its ring
passed (its card's `radius` round it, in pieces about that long so a fast ring leaps over nothing) that
it has not struck on this leg: once on the way out (its hang is still the way out), once more on the
way back, pushed along its way (`knockback` 90). Its `blast` and `on expire` go off where it hangs, as
it turns back. Its payloads leave outward from the hand through the ring (`tip_way`). It is held by its
caster all the while (`ATTACHED`): it never hits its caster, even as it is caught. It uses `reach`,
`shots`, `spread` (each ring is thrown along its own aim, which Sniper steadies) and `speed`: its
card's `lifetime` is timed for its card's `speed` (`CarrierChakram.SPEED_AT`, 100), and a faster spell
flies its whole throw, out, hanging and back, in as much less time (`flight_life`; the owner,
2026-12-17: "Faster speeds the throw"); a Reach card throws it further (`ray_length`), never longer.
Return (it comes back of itself), Bounce and Homing are wasted on it. Thrown faster than its animation (Faster Casting), it flies out and back that
much faster (`StaffPoses.leave_rates`), so each ring is caught before the next winds up (#1406).
**Chain** (`FLIES`) flies the ring itself on to the next foe from each body it hits on its way out
(`CarrierChakram._chain_on`), at its mean speed out (`chase_speed`), its flight's clock and its staff's
animation waiting while it does (`_pause`, `StaffPoses.stretch_strike`); after its last jump, a miss or
with no foe in reach of the body it hit, it comes back from where it is, as from where it hangs (its
`blast` and `on expire` go off there). Each ring is its own: its caster may throw the next one whenever
the staff is ready (the owner, 2026-12-18).

**Its staff form.** The staff reshapes into the whole weapon (`StaffMorph`): a haft from the grip, a
collar, and the spinning ring blade round its tip (`StaffChakram.outline`, `haft`), its ring and
collar drawn by `staff_chakram.gdshaderinc` (its node's shader and the stand-ins' ghost batch, ghost
kind 8). Thrown, the ring is drawn where its carrier is (`StaffForm.reach`), the haft left headless,
and back on the tip when caught. A ring whose staff a newer cast took over while it still flies (thrown again
before it was caught: a chained ring chasing foes) is drawn on its own until it is caught
(`CarrierChakram.on_staff`, `StandInView.add_ring`): Feel's stand-ins draw every such ring in one batch
(`gameplay/feel/stand_in_rings.gd`, `chakram_rings.gdshader`, by the same include, with no collar), as
its staff drew it, and a caught one shrinks and fades into the hand (`GO_SECONDS` there), so
any number of rings are seen in the air at once (the owner, 2026-12-18). One its staff never threw (a Double's other, an echo
until then) stays as see-through as its echo was, all the way to its catch (`StandInView.ring_echo`).
