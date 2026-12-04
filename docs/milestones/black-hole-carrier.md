# Black Hole: a carrier that pulls foes and shots in, and crushes what reaches it

**Status: approved by the owner (2026-12-03), with the answers below; to be built in steps BH1 to BH7, beside the hub awakening where files do not overlap.** A black hole was proposed as the hub's run starter. The owner: "I'm not sure the black hole actually fits this game. I do want it as a new carrier though", and asked for its design to start now, beside the hub plan (#1099, which it does not touch). This note is the design; the owner's answers are at the end.

Mockups (composed from the game's own art, on the branch `shots/design/black-hole-carrier`, not for merging): `shots/black-hole-carrier/black_hole_pull.png` (a crypt fight: player 4's hole drags foes in and bends every shot toward it), `black_hole_collapse.png` (its collapse and the frames of each stage) and `black_hole_closeup.png` (its look close up, by infusion, and the painted fallback).

## Why it fits the pillars

- **Deep spell building (pillar 1).** A hole is a place on the floor that changes where everything else goes: foes walk into a fire rune behind it, a teammate's bolts curve into its core, an enemy's volley is eaten. Its cards do what they do on any carrier that stays and hits (a rune, a pool): no rule of its own for any card.
- **Surprising combos.** It works across systems: magnet, growth, zap, triggers, Orbit, Penta, Skyfall and every infusion do something new with it (the table below). A hole fed with shots collapses harder, so a party firing into its own hole is a play.
- **Everything hurts everything.** Its core crushes any body in it, the caster's and teammates' included, and bends every team's shots. The pull itself drags only foes, as Magnet's does (`Combat.pull`, `foes_only`), so it is a trap you set, not a trap you fall into by walking past.
- **Nobody waits (pillar 2).** It never stops anyone's turn: a pulled body still walks, at a cost, and can walk out at its edge.
- **Readable chaos (pillar 4).** Its reach is a dotted ring in the caster's colour (Blight for an enemy's, docs/STYLE.md "Palette"), so everyone sees where the pull begins; the core is the darkest colour of the palette, nothing else on the floor is that dark and round.

## The card

A carrier card, `content/spells/carriers/black_hole/`, `carrier = &"black_hole"`, a new `core/spells/carriers/black_hole.gd` (`CarrierBlackHole`). Starting numbers, for the owner's playtest:

| Field | Value | What it means on a hole |
| --- | --- | --- |
| `mana_cost` | 24 | above the portal (20) and the field (18): it is crowd control and damage |
| `wind_up` / `wind_down` | 0.35 s / 0.8 s | a slow, deliberate cast (docs/milestones/cast-timing.md) |
| `lifetime` | 5 s | open, then it implodes and bursts (was 3 s; the owner, 2026-12-03: "fly further and last longer") |
| `radius` | 10 | its core: what is in it is crushed, a shot whose middle enters it is eaten |
| `speed` | 40 | how fast it drifts on from where it opens, px/s (H1, the owner's answer of 2026-12-03; 24 until 2026-12-04: about 180 px over its life now); it opens at its origin, so it has no `ray_length` |
| `grow_from` / `birth_time` / `grow_time` (new) | 0.15 / 0.4 s / 0 | it is born a point this share of its full core and pull, still for this long, then grows to them over this long while it drifts, or with 0 over the rest of its life (H1; 0.25 / 0.4 s / 1.2 s as first built, changed 2026-12-04) |
| `pull_reach` (new) | 72 | where its pull begins, from its middle (2.25 cells) |
| `pull_strength` (new) | 240 | the pull at its core, px/s; it falls off in a straight line to `SpellLimits.HOLE_EDGE_SHARE` (1/6: 40 px/s) at the reach |
| `shots` / `spread` | 1 / 30° | more holes are fanned, as for any carrier that fires `shots` |
| `base_damage` | 2 | each crush, every `SpellLimits.POOL_TICK` while a body is in its core |
| `knockback` | 160 | the collapse throws what is left outward |
| `complexity` / `rarity` | 4 / 4 (fabled, the owner's answer 6) | see "Balance" |

`pull_reach`, `pull_strength`, `grow_from`, `birth_time` and `grow_time` are new general `CarrierCard` fields (0 on every other card; their ranges in `ranges()`, required for a hole in `required_fields()`, but `grow_time` since 2026-12-04, H1), so a later carrier or relic can pull, or open small, by data. Bigger and Growth scale `radius` and `pull_reach` together (the card's size factor); Faster makes it drift faster. Reach does nothing on it: it opens at its origin.

**Description** (60 characters at most, docs/STORY.md): "Drags foes in, swallows shots and crates, then bursts." (2026-12-04; was "A small hole that drags foes in and eats shots.")

## The rules

**H1. One cast opens one hole at its origin, which drifts on and grows** (as first built; how it grows since 2026-12-04 is the next paragraph) (the owner's answer of 2026-12-03, on PR #1119: "Open on the ring point. A black hole should always start at the origin point, not ahead. And then it grows a bit while flying forward."). It opens where it is cast from: the staff's tip, the point a payload fires from (`on hit · bolt · black_hole` opens one where the bolt hit) or a multicast's own point (a Penta copy on its ring). Its life has two parts (the owner, 2026-12-03: "So it starts as a rotating point sucking in motes in a spiral and then it grows and flies forward."): **its birth**, `birth_time` (0.4 s) at its origin, a still point `grow_from` (0.25) of its full size, its pull as small as it is (a quarter of its reach: it draws in only what is right at it); then **it grows and flies**, in a straight line to its full core and pull over `grow_time` (1.2 s), while it drifts on along its aim at its `speed` (40 px/s since 2026-12-04, about 180 px over the rest of its life; 24 before). It stops just short of a wall and stays open there. It is a still shot (`MOTION_STILL`) of the projectile manager that the carrier moves each step (`move_shot`, `set_radius`), so homing creeps it toward a target as it creeps a rune (`SpellLimits.HOMING_DRIFT`) and Orbit circles it (an orbiting hole does not drift). As any shot, it spares the body it was cast from until it has left it, so a hole opened at a staff's tip never crushes its own caster as it opens.

**As changed (2026-12-04):** it starts smaller and grows its whole life and by eating (the owner: "A black hole can start smaller, but it can grow bigger. It seems there is a cap on growth atm"). It opens at 15% of its full size (`grow_from` 0.15) and, once born, grows steadily over the rest of its life (its card has no `grow_time`: `CarrierBlackHole.grown_share`), so a hole that eats nothing reaches its full size (1x) only as its life ends, when it implodes. Every thing it swallows (a shot or a prop) grows it by `SpellLimits.HOLE_MEAL_GROW` (5%) of its full size more; a beam feeding it grows it too (the owner's answer on #1160), by as many meals as the shots of the hole's own damage that would have fed it as much (`CarrierBlackHole.beam_growth`: a beam as strong as the hole grows it a meal every `POOL_TICK` it stays); and a hole it merges with (H10) by area, past 1x with no fixed most: its pull is held only to the room's longer side (`ProjectileManager.room_size`), the technical bound. It grows at most `SpellLimits.HOLE_GROW_RATE` (1x) a second, so a meal or a merge swells it over a few frames. Its core and pull grow together; its look's eased opening and its implosion from whatever size it reached are as they were.

**H2. It pulls foes.** Every step, every body of a team foe to the caster's whose middle is within `pull_reach` is pulled toward the hole's middle at `pull_strength` at the core, falling in a straight line to `HOLE_EDGE_SHARE` of it at the reach (240 × 1/6 = 40 px/s; that a mass-6 body at the core also feels 40 px/s is a coincidence of the numbers) (no curve: no `pow`, nothing platform-dependent). A pull is Combat's (`Combat.pull`, the push that the next pull replaces): its force is divided by the body's mass, so a heavy body is slowed, never pinned (the Old Broom's mass 6 makes 40 px/s at the core). Where two pulls reach a body in one step (two holes, or a hole and a Magnet), the stronger at that body wins (ties: the last sent, as Magnet's pulls always had it; decided on PR #1119, 2026-12-03), one compare shared by `Combat.pull` and `Combat.pull_well`, so the answer never depends on the order of events but for a tie. A foe is a foe of the caster's team (`Actors.is_foe`): an enemy's hole drags players. The pull reaches over walls and pits as Magnet's does (it is cheap and readable); a prop, which cannot move, is never pulled. A pulled body walking straight out at the edge gets away; near the core it does not.

**H3. It crushes what is in its core.** A body whose hit circle touches the core is struck every `SpellLimits.POOL_TICK` (as a pool strikes), any team, its caster too (everything hurts everything). Its hits never spend it. This is its `CarrierTraits.HIT`, so every hit card works on it.

**H4. It bends shots and eats them.** Every flying shot (`MOTION_STRAIGHT`: a bolt, a swap, a dash's shot, a homing or returning one; any team) within `pull_reach` is turned toward the hole, by up to `pull_strength / SpellLimits.HOLE_BEND_PER` radians a second at the core (240 / 48 = 5 rad/s as first built; 240 / 8 = 30 since 2026-12-04, below), falling off as the pull does, keeping its speed (as homing keeps it: its reach and damage stay what its cards made them). Bent past, it slingshots on; bent in, a shot whose middle enters the core is **eaten**: it ends there with no end point (no blast, no `on expire`, no hit: nothing of it comes out), and its damage feeds the hole (H6). A shot born inside a core (the hole's own payloads, an Echo's copy, any cast made in it) is not eaten until it has left that core, as `CarrierKit.spared` spares an attached carrier's body until it has left it: a hole's `timer · bolt` leaves from its middle and goes, bent by nothing it has not left. Still shots (a rune, a pool, a wall's stones, a lingering shot), orbiting shots, a field's held shots and Skyfall's falling ones do not travel, so a hole neither bends nor eats them (as a portal passes them by, docs/milestones/portal.md P5).

**As changed (2026-12-04):** it bends six times as hard (the owner: "A black hole should curve shot waaay more. All of them (including other black holes)"; "6x+, nearly a trap"): `SpellLimits.HOLE_BEND_PER` is 8, so 240 / 8 = 30 rad/s at its middle, 5 at its reach. Turning alone does it: the turn is never past the way to its middle and grows toward it, so a shot that comes in swings round over a few steps and is eaten rather than orbiting or jittering; a bolt at its speed (220 px/s) is eaten from anywhere across its reach, and only a very fast one skimming its edge gets by. No inward pull was added. Other holes were bent too, toward the way that skims their core, until H11 replaced it the same day (holes pull one another instead). Beams (H5) are as they were.

**H10. Holes that come right together merge** (the owner, 2026-12-04: "They orbit/pass but they can also merge, if they are very close"). Holes bend each other (H4) and mostly orbit or pass; where one's middle comes within another's core, the smaller (the younger of two as big) falls into the bigger. The bigger takes its tally (`hole_fed`, `hole_eaten`, so The Big Bang counts what both ate), grows to hold both by area (its radius to the root of the sum of their squares, smoothly) and keeps its own life, with its eat cue. The smaller's well closes at once (it pulls, bends, eats and swallows nothing more) and it spirals into the bigger's middle over `SpellLimits.HOLE_MERGE_TIME` (0.3 s), `CarrierBlackHole.MERGE_SPIN` round, its distance and its core shrinking to nothing together, then ends quietly: no burst, no `on expire`; one bigger burst later. Holes cast together (a Penta ring, a spread, opened on one spot) never merge (until 2026-12-04, below: plain gravity), a frozen hole swallows none, and a hole still being born or in its last suck or freeze is never swallowed: a quick recast from the spot the last hole opened at does not merge into it (the older drifts on while the newer is born), and a dying hole bursts as its own. A falling hole's crush strikes nothing new.

**H11. Holes pull one another and keep flying** (the owner, 2026-12-04: "A staff with "+2, black hole" or just with even more black holes, makes the black holes rotate around each other immediately and they almost don't move forward. They should still have forward momentum, but also still attract each other. So we get like orbiting planets moving forwards."). Once born a hole is a flying shot (`set_flying`), and on top of its flight it carries a velocity of its own, its pull (`CarrierBlackHole._bh_pull`, moved each step with `move_shot`). Every pair of holes changes the two pulls equal and opposite as their sizes go, so the middle of a group flies on as their flights do while they swing round it. Holes cast together (a +2, a Multicast, a Split) are a pack (until the same day's plain gravity, below): each pair is held `SpellLimits.HOLE_PACK_GAP` (1.6) times their two cores apart plus `HOLE_PACK_GAP_PX` (8 px), by a damped spring, and turned round each other toward `HOLE_PACK_SPIN` (3.5 rad/s, anticlockwise), within `HOLE_PACK_REACH` (3) times that gap: three card holes fan out, settle round their middle in about a second and circle it, wider as they grow, as it drifts on at nearly the card's speed. Holes of other casts pull each other within the wider one's pull reach as gravity does (`HOLE_ATTRACT`, softened by `HOLE_ATTRACT_SOFT`, times the puller's size and pull share: a frozen one pulls none), so they bend round, pass, orbit or merge (H10). A hole is moved only while it flies: one being born, halted at a wall, frozen, merging or circling its caster still pulls the others but is moved by none. A lone hole flies steady at its card's speed: every shot's burst of speed is not a hole's, only its cards' speed curve curves it (`Carrier.speed_curve`). This replaces turning each hole's heading toward the way that skims another's core (2026-12-04, #1160), which made two holes cast together circle in place.

**H12. Through portals** (the owner, 2026-12-04: "black holes should enter and exit portals"). A flying hole whose middle goes into a gate comes out of where it leads, both ways, as a shot does (`CarrierPortal._pass_shots`, which asks the shot's carrier how it passes and is copied: `Carrier.pass_gate`, `Carrier.copy_through_gate`). The first way out keeps the hole: its own pull is dropped and it comes out at its flight's turned speed; its well and look go with it. Every other way out makes a full copy: a hole of its own, flying, as big and as old, with its tally (`hole_fed`, `hole_eaten`: each copy's burst counts what the hole ate, as a copied shot hits as hard), its whole life (`ProjectileManager.set_span`, so its growth, ending and speed curve go on where the hole's were), its cast (so it never merges with the hole it came from nor that hole's pack, and swings with them where they come out together; since the plain gravity below, it is kin to that hole instead and does not merge with it until they have once been apart) and a well of its own (room made for it as for a hole cast, H7). A copy's look opens from a point at the exit, as a new hole's does.

**As changed (2026-12-04, the second time):** a hole's own shot is no well's (`ProjectileManager.F_HOLE`: the well pass passes it by, in the GDScript and the native kernel alike); holes pull one another instead (H11).

**As changed (2026-12-04, the third time): plain gravity + birth push.** The owner asked "Is the code to keep +2 holes moving without merging custom??" and chose "Plain gravity + birth push": one rule for every pair of holes, the orbits left to emerge, less tidy (lopsided orbits, slingshots, now and then a merge, even within one cast). The pack's own pull is gone (`pack_pull`, `SpellLimits.HOLE_PACK_*`), and so is H10's "holes cast together never merge". Now:
- Every pair of holes pulls as gravity does (`CarrierBlackHole.gravity_pull`: `HOLE_ATTRACT` 120000 over the cube of their distance softened by `HOLE_ATTRACT_SOFT` 16 px, times the puller's size and pull share), at any distance, no longer only within the wider one's pull reach (a pack is born wider than a new hole's reach). Under the softening the pull is a spring's, so holes circling close keep their orbits as they grow, a little tighter.
- Holes cast together along one aim (one step, one caster, aims within `HOLE_BIRTH_AIM`, a cosine of 0.7: a +2's or +3's fan, a Double's two holes) open on a ring round the cast's point, `HOLE_BIRTH_GAP` (30 px) between neighbours, the first on the left of the aim; all fly along the middle of their aims, and each is pushed round the ring, clockwise on screen, at `HOLE_BIRTH_SPIN` (1.2) times the speed that would hold the ring in a circle at its birth size (`CarrierBlackHole.circle_speed`; `_gather`). The pushes add up to nothing, so the pack's middle flies on along the aim at the card's speed. Tuned (by a simulation of the rule) so a pack of two to four card holes circles its middle two to three times in its life, its holes some 8 to 30 px apart and the orbits lopsided, and does not merge on its own; a wall, another hole or a card's flight changes that. A launch's open cues are shown once its holes are placed (`launch`).
- H10's exceptions now: a hole still being born neither swallows nor is swallowed (it opens at the staff's tip), and holes that open together do not merge until they have once been apart (`_bh_kin`): those of one cast (a Penta's ring, aimed all round, is no pack and opens on one spot) and a copy out of a portal with the hole it was copied from (H12).

**As changed (2026-12-04, the fourth time): its pull grows with its size.** The owner asked "Do gravity for a bh increase with its mass?" and chose "Yes, with size". Its pull on other holes already did (H11); now its pull on foes (H2, the strength sent with `well_pulled`) and its bend of shots (H4, the well's bend at its middle and its edge) do too: each is its card's `pull_strength` times its size share (`_bh_grown`: 0.15 at its birth, 1 at the end of its life uneaten, more with meals, merges and beams; its radius over its card's, so Bigger and Growth count too, as they already did for its reach) times its ending's `pull_share` (`CarrierBlackHole.well_pull`). A hole twice as big pulls twice as hard and reaches twice as far; at its full size uneaten it pulls exactly as the card's numbers (240 px/s, 30 rad/s). A portal copy carries its size, so it pulls as the hole it was copied from; a hole that merged pulls as its new size. Two technical bounds keep a well fed hole (up to the room-size bound, some 17x) from snapping shots round in one step or throwing a foe through its core each step: its bend is at most `SpellLimits.HOLE_BEND_MOST` (90 rad/s: 1.5 rad a step at 60 steps a second; `bend_of`) and its pull on foes at most `HOLE_TUG_MOST` (1200 px/s before mass: 20 px a step; `tug_of`), both above a full-size hole's suck (75 rad/s, 600 px/s), and its edge stays `HOLE_EDGE_SHARE` of its middle. The AI's well reading (`AISight.in_well`, `well_along`) keeps out of a well's core and reach, which already grew with its size, and reads no strength, so it is unchanged. The native kernel is unchanged: the bend is per well.

**H5. Beams stop at its core.** A beam's ray that meets a core stops there (as it stops at a portal's mouth, `ray_gates`) and feeds the hole every `POOL_TICK` it stays (H6); a beam's ray is not bent (a bent ray is a curve of many legs; it can come later, a question below).

**H6. It collapses** (as first built; its ending since 2026-12-04 is the next paragraph). At its life's end every body within half its `pull_reach` takes `SpellLimits.HOLE_COLLAPSE` (3) times its damage, plus a fifth of the damage of every shot it ate (and of each beam tick it took), at most `SpellLimits.HOLE_FEED_MOST` (10) times its damage, and is thrown outward with its `knockback`. Its end point is its middle: `blast`, `on expire`, its `end_cue` and a Spill's touch of the floor happen there. With `hold` it stays while the button is held and reserves its mana, and collapses when let go.

**H6, as changed on 2026-12-04: it implodes, then bursts** (the owner, 2026-12-03: "it needs a "crazier" ending"; "implode then burst"). In the last `SpellLimits.HOLE_SUCK` (0.5 s) before its freeze its pull and its bend of shots are `HOLE_SUCK_PULL` (2.5) times as strong while it shrinks to a point; for its last `HOLE_FREEZE` (0.15 s) it is frozen, holding still and pulling and swallowing nothing; then its life is out and it bursts: the strike above, its throw `HOLE_BURST_THROW` (1.5) times its knockback. The look is Feel's: its card's `look_fade` (0.65 s) is the suck and the freeze, over which its art shrinks to a point in 3 frames and holds it (no crush ring any more), and its end cue `black_hole_collapse` is the burst: a white ring the size of its strike, its ramp's ring inside, 40 motes thrown out twice its strike's reach and a ring of white sparks, and a shake (0.5). A hole whose shot ends early (a held one let go, H7's oldest) bursts at once, with no suck nor freeze; Feel plays the rest of its shrink at a frame a stage. A hole that lives less than its suck and freeze over `HOLE_END_SHARE` (a quarter) sucks and freezes over that share of its life (its look keeps its card's `look_fade`).

**H7. The same on every machine.** Holes are rows on the carrier and wells rows of the projectile manager (state by default, core/sim/README.md: each hole's slot, birth, the damage it has eaten, the time to its next tick). Shots are bent in slot order, wells in row order, bodies in the order of Combat's target query. The turn goes through `DMath` (`DMath.angle`, `DMath.rotated`); the falloff is a straight line; nothing rolls a die but a Zap card's rolls (`sim.chance`, as on any carrier that stays). Snapshots save and restore it with no code of their own; a well row's lookup of its hole's slot is set up again in `rebuild_derived()`.

**H8. It swallows breakable props, and keeps a tally** (the owner, 2026-12-03: "it should "swallow" props on it's way"; answer 2: breakable props only). Every step it lives but its freeze it sends `Events.well_engulfed`; every prop that is `PropBase.swallowable` (not `invincible`, no `role`: a crate, a jar, a barrel, a pillar that crumbles; not the fountain, the dust heap, the fire pit, the hub's props) standing in a state it can be hit in, its middle within `HOLE_SWALLOW_REACH` (half) of the hole's pull reach, falls in: it sends `Events.prop_swallowed` and dies at once, quietly (no `death` trigger, no `gone` state, no rubble: an exploding barrel does not blow inside it), and Feel draws its body's art falling into the hole's middle, spiralling in smaller and turning a little every frame and fading at its end since 2026-12-04 (`gameplay/feel/swallowed_props.gd`). Props are still never pulled. **The tally** is two numbers on each hole, kept until it bursts: `hole_fed`, the damage it was fed (HOLE_FEED_SHARE of each eaten shot's damage and of each swallowed prop's most health, plus what beams fed it), which its burst adds; and `hole_eaten`, how many things it swallowed (shots and props). A later relic, "The Big Bang", reads them to grow the burst.

**As built (BH3, 2026-12-03):** a ray stops at a core when its caller asks (`ray_wells`, the beam's
alone: a zap or a jump passes wells by), at whichever of a core, a gate or a wall it meets first, and says
which well (`ray_well`; -1 when it was spent on a target before it got there, or started inside the core:
a beam cast from in a hole leaves it). `ProjectilePlaces.well_cut` is `gate_cut`'s sum on the cores, and
`ShotKernel.ray_walks` has it to the bit, so open wells no longer keep the beams from walking together
(`walks_batch`). A beam's tick that ends at a core feeds its well through the manager (`feed_well`), and
the hole takes it into its collapse at its next step (`take_feed`): `SpellLimits.HOLE_BEAM_FEED`, a fifth
of the beam's damage every `POOL_TICK` it stays, paid on its ticks (a beam ticks every `BEAM_TICK`, so a
tick feeds 0.15 / 0.5 of that), so a hole fed by a beam and one fed by bolts grow alike. H5's "every `POOL_TICK` it stays" and H6's "each beam tick it took" were read as one rule, H5's
(the orchestrator's answer on #1128, 2026-12-03; its tuning is BH7's playtest). A beam that feeds a hole
plays its eat cue (`black_hole_eat`) as an eaten shot does, at most once a step a hole however many shots
and beams fed it, and the cue's `every` holds it to a few a second.

## Its traits, and what every card does on it

`traits()`: `OBJECT | HIT | DURATION | STEERABLE`, a rune's minus `GUARD`; and `PROJECTILE` since 2026-12-04 (H11: once born it flies, so what changes a flight changes it). It is not `GUARD`: a hole stops no shot it should stop. It eats what falls in, as a portal takes what goes in (not a shield's or a wall's block), so Shield, Deflect and `on block` do nothing on it, marked in the builder (as on a portal). It is not `RAY`, `WAVE`, `MOVEMENT`, `ATTACHED`, `GRANTS`, `MINION` or `GATE`.

`numbers()`: `SPEED | SHOTS | SPREAD` (its drift; the owner's answer of 2026-12-03). Not `REACH` (it opens at its origin; its `lifetime` counts because it is `DURATION`), not `PIERCE` (its hits never spend it).

The table names every card whose answer is not plain; any other number card counts where its number is one the hole uses. Worked out from `ModifierBase.RULES` "needs" and `TriggerBase.NEEDS`, with no row added and no special case, so `tests/core/test_card_rules.gd` plays every card on it as on any carrier:

| Card | On a hole | Why (its need) |
| --- | --- | --- |
| fire, frost, storm, void, lightning, water | its crushes and its collapse carry the element and its status | it hits (`takes_element`) |
| mend | it heals what is in its core, and its collapse heals: a mend hole drags foes in and heals them, a joke the rules tell honestly | it hits |
| homing | it creeps toward the nearest foe while it is born, then turns its flight toward one | `STEERABLE` |
| split, double, triple, burst, scatter | more holes, fanned | `SHOTS`, `SPREAD` |
| mirror, nova, penta, echo | more holes: behind, all round, in a ring round its caster (round the hit, as a payload: a cage), or a second one later | none |
| reach | it opens further ahead | `REACH` |
| bigger, growth | a wider core and pull; Growth widens them over its life | size; `OBJECT` |
| slow, hold | it stays open longer; it stays while held | `DURATION` |
| magnet | Magnet's own pull, from Magnet's reach: foes beyond the hole's edge are drawn to it; where both reach a body, the stronger wins (H2) | `OBJECT` |
| zap | it zaps foes near it | `OBJECT` |
| blast | a blast where it collapses, on top of the crush ring, with its infusion | none |
| chain, heavy, siphon, relay, possess, barrier, pull, overcharge | on its crushes and its crush ring, as on any hit | `HIT` |
| on hit, on kill, on reaction | from its crushes and its crush ring | `HIT` |
| timer, on near, on recast, on hurt, on any cast | its payload fires from its middle while it lives, spared by its core until it has left it (H4) | `DURATION` |
| on expire | its payload fires from its middle as it collapses | none |
| orbit | it circles its caster: a moving well that drags foes round you | `OBJECT`, not `GATE` |
| skyfall | it falls from the sky and opens where it lands | not `ATTACHED` |
| spill | its collapse touches the floor wide with its element | not `MINION`, `GATE`, `GRANTS`; infused |
| point blank | its life is cut to the card's most (0.05 s): it opens and collapses at once, a crush ring with no pull | `DURATION` |
| sniper | its holes open truer to the aim | `SPREAD` |
| plus two, plus three | more holes | `SHOTS` |
| lumber, charge | their damage counts on its crushes and ring (Lumber's reach moves it further; its move curve does nothing: it is not `TRAVEL`) | `HIT`, `REACH` |
| on cast, recoil, quick hand, faster casting | as on any carrier | none |
| faster | it flies faster | `SPEED` |
| the speed curves | they curve its flight (it has no curve of its own, H11) | `PROJECTILE` |
| pierce | nothing: its hits never spend it | numbers |
| spiral, return, bounce, linger, ghost, sticky, plow | as on a shot: it weaves, flies home in its second half, bounces off walls (then halts), hangs a while at half its life, flies through walls, sticks to what it first hits, carries what it hits (2026-12-04) | `PROJECTILE` |
| on wall | its payload fires off the wall's face as it halts there (or bounces) | `PROJECTILE` |
| shield, deflect, on block | nothing: it eats, it does not block | `GUARD` |

The AI needs one more thing from it: that it pulls, so an enemy casts it into a crowd of players and a bot steers out of its reach. A new tag, `CarrierTraits.WELL`, read only by the AI's summary (`CastSense.pulls`), as `GATE` and `MINION` are; no card's need names it (step BH6).

## Pull as general engine work

None of it knows about holes: a well is a circle that pulls and eats, and any later carrier, relic or boss move can open one.

**Bodies: Combat, through an event.** A hole sends `Events.well_pulled(caster, position, reach, core_strength, edge_strength, tag)` every step it lives (beside `pull_requested`, Magnet's, which keeps its own constant pull). Combat hears it and calls `Combat.pull_well`, which shares `Combat.pull`'s body (foes only, mass, who moved it last, the pull cue) with the straight-line falloff and the stronger-wins rule (H2). The push is the knock the body already walks with, so the mover and **`BodyKernel` do not change**: a body's walk against the walls is the same code, the same bits. Cost: one target query per hole a step (`targets_in`, the grid the hits use), as Magnet's.

**Shots: the projectile manager and `ShotKernel`, mirrored to the bit.** Wells are rows of the projectile manager, as gates and fields are (`open_well(position, core, reach, bend, tag) -> row`, `move_well`, `close_well`; `_well_on`, `_well_pos`, `_well_core`, `_well_reach`, `_well_bend`, state). In the move of a straight shot, after its homing turn and before it moves, each live well in reach turns its velocity toward the well's middle by the well's bend times its falloff times `delta`, never past the way to the well (`DMath.angle`, `DMath.rotated`); a shot whose middle is then inside a core is listed (`wells_eaten`: pairs of a shot and its well, in slot order, each shot once), and the hole ends it in GDScript after the manager's step, as the field carrier does with `shots_into_fields`. **`ShotKernel` gets the same bend in its move loop and the same list** (each span of `jobs::for_spans` reads the wells and writes only its own shots), so `tests/core/test_native_kernel.gd` gets wells in its world (straight, homing, returning, still and circling shots; two wells; a well that moves; a shot born inside a core), and `native/bin/` is rebuilt for all three platforms with its stamp. Beams: the ray's walk stops at a core when its caller asks (`ray_wells`, as `ray_gates`), in the GDScript walk and `ShotKernel.ray_walks`, compared by `tests/core/test_ray_walks.gd`.

**As built in BH2 (2026-12-03), where it differs from the paragraph above.** The bend and the eating are one pass of the manager, `_pass_wells` (natively `ShotKernel.well_pass`), run by `step` after the hits and the passes after them while a well is open, not inside the move: a shot's turned velocity flies from the next step (a sixtieth of a second later, which no one sees), and no behaviour pass, wait or catch-up had to change. A well is `open_well(at, core, reach, bend, edge)` (the bend at its reach given, so the manager names no hole's share; no tag: its opener keeps its row). "Born inside a core" needs no state of the shot's: a shot is eaten only when its step came into the core from outside it (its last place outside, its place now or its path inside), so one born, or left, in a core is spared until it has left and comes back. The hole keeps its well's row on its own row (state), so nothing is set up again in `rebuild_derived()`. An eaten shot ends by `ProjectileManager.swallow` (its spell told its shot ended; no expiry event), and a hole cast past `WELLS_MOST` ends the oldest's life (`end_life`: it expires, with its blast, at the next step, and collapses at the hole's step after) and closes its well at once.

**The cost at scale.** Nothing runs while no well is open (one count checked a step). With wells open, each straight shot checks each well: at the cap of `SpellLimits.WELLS_MOST` (16; a seventeenth hole collapses the oldest early, which plays its collapse) and 4096 shots, 65,536 distance checks a step, which the native kernel does in an estimated 60 to 100 µs (the field's pass, 2048 shots against 16 fields, measures about 150 µs with more work per pair). `tests/core/test_well_budget.gd` holds it natively and prints the GDScript fallback's (`BUDGET:` lines), run under the shared bench lock. Measured in BH2 (2026-12-03, 4096 shots, 16 wells, one thread, under the lock): the native pass 570 to 600 µs a step, more than the estimate (most of a storm's shots are in some well's reach, and each turn is a DMath atan2 and sincos), the GDScript fallback about 14 ms; the whole native step 40 µs with no well, 860 µs with 16. With no well open nothing runs: the shot scale storm at 10,000 shots stepped in 2.75 ms against main's 2.9 to 3.1.

**Motes: drawn only, MoteKernel unchanged.** A hole's motes are born on its reach ring and aimed in with a sideways part along the converge look's path (look 20, shared with magnet, siphon and possess), so they spiral in by themselves; no new force on motes, so the motes' kernel and `test_native_motes.gd` do not change. Bending the room's air motes as well would be a mote force mirrored in `MoteKernel`: left for later.

## How it looks and sounds

**Its birth and growth** (the owner, 2026-12-03: "So it starts as a rotating point sucking in motes in a spiral and then it grows and flies forward."): for its `birth_time` it is a tiny rotating point at its origin (a few pixels of Outline with a turning rim in the caster's light shade), and motes spiral into it along the converge look's path (look 20, as magnet, siphon and possess), within the motes' limits below; then, as it grows and drifts, the point opens into the core and arcs drawn below and the motes go on spiralling in at its widening reach. Its frames scale with the hole's size (its shot's radius), so the timing reads; BH1's placeholder (the plain still quad) already scales with it.


- **The art** (`black_hole@2x.png`, 64×64 frames, the palette only): a core of Outline (`#14121f`, the darkest colour, nothing else on the floor is that dark and round), a 1 px inner edge in its first infusion's shadow shade (Void's with none), a 1 px rim in the caster's light shade and three short arcs in the caster's base shade swirling in (a portal mouth's language, turned inward), and a two-pixel glint top-left (light from the top-left, docs/STYLE.md). An enemy's is ringed in Blight.
- **Smooth** (docs/STYLE.md): it opens from a point in 3 frames, swirls in an 8-frame loop, collapses to a point in 3 and its crush ring goes out in 3; each stage's last frame is the next one's first. Whole pixels, no fades: the collapse mockup shows the strip.
- **The lens.** A canvas shader shows the floor round the core drawn in toward it: in three bands outside the core, each picture pixel shows the floor 3, 2 or 1 whole pixels further out along its ray, with nearest filtering and no blending (no blur). Reading the screen twice costs a full-screen copy a view, so the lens does not read it itself: Feel's light apply, which already reads the screen once (`gameplay/feel/light_apply.gdshader`), gets a short list of warp circles (at most 8 a view, a uniform array, a fixed loop with no `return`), which any look may fill; the hole's look fills one. It compiles and looks the same on Mobile and Compatibility (a few uniforms, no new varyings), and `renderer_shaders.gd` draws it. The hole's own quad shader (`content/spells/carriers/black_hole/black_hole.gdshader`, its rim, arcs and frames) is listed with `ShaderWarmup.want`. **Fallback:** with the Effects row low, or a view past its warp budget, the painted art alone is drawn (the close-up mockup shows both).
- **Shots being eaten** stretch to a sliver at the rim over 3 frames and are gone; a small inward spark (`black_hole_eat`, a cue) marks it.
- **Motes:** at most 24 a hole at a time, 48 at the collapse, within the motes' limits; the Effects row scales them as it scales every look.
- **Light:** its rim casts a dim light of the caster's colour; its core takes light away from its cell (`gameplay/feel/light_grid.gd` reads a negative light, a band at a time), so the hole reads as a hole in the light too. Optional; dropped if the light grid has no subtracting light (a question for the build step, not the owner).
- **Cues** (`content/cues/`): `cast_gather` (as the portal's), `black_hole_open` (`shown_cue`), `black_hole_eat`, `black_hole_collapse` (`end_cue`).
- **Sound** (recipes in `tools/sound.py`, baked `.ogg`, `audio/manifest.json`; deep, never piercing): `black_hole_cast` (combat: a soft, muffled pop drawn backwards), `black_hole_open` (combat: a low whump that rises), `black_hole_hum` (held: a sub drone with filtered noise rushing in, its filter turning slowly; one loop a hole, the nearest two heard), `black_hole_eat` (combat: a short soft suck, quieter when it comes again soon), `black_hole_collapse` (big: a swell drawn in, then a dull thump; void's voice, quiet and a little rude).
- **Staff pose:** the rune's (placing), with a slow pull back as it opens.
- **Icon:** 16×16 and 32×32 (`tools/icon_art.py`): a dark disc with a rim and three in-swirling arcs.

**As built (BH4, 2026-12-03):** the art is drawn by its card's shader at the art's detail (`black_hole.gdshader`: core, inner edge, rim, three arcs, glint, the enemy's Blight ring, by whole art pixels at any size), as every still card's is, not a `black_hole@2x.png` sheet: a still shot's quad has no texture of its own, and drawn this way it keeps its pixels whole at every size its shot grows through and takes the caster's and the infusions' shades. Its stages are the plan's: born a turning point (`look_open`, its `birth_time`), opening in 3 frames, an 8-frame swirl loop, a collapse in 3 and a crush ring in 3 (`look_fade`). The lens (`gameplay/feel/hole_looks.gd`, the light apply's `warps`) is half its hit size deep at its core (5, 3 and 2 pixels for the card's core of 10): the plan's 3, 2 and 1 read as nothing on the crypt's floor. Its spiralling motes are a kind of their own (`content/motes/hole_drift.tres`), 24 a hole, and its collapse cue throws 24 more. Its card's body is drawn at its exact size (`ProjectileManager.exact_size`, its hit size as drawn its radius, in the GDScript and the native kernel alike), so it grows by every art pixel and is drawn as large as it hits; a hole whose shot ends before its collapse (a held one let go) still plays its collapse and crush ring, drawn by Feel from its last row (the orchestrator's answers on #1125, 2026-12-03).

**As changed (2026-12-04):** its arms are motes thrown from 3 spots turning round it, each falling on its own way into its core (`gameplay/feel/hole_arms.gd`; the owner: "they should just be emitted from a rotating black hole, at 3-4 spots around it"), not a drawn spiral. And its look is smooth, never in steps (the owner: "The collapse of the black hole should happen more smoothly"): it opens over 0.25 s eased out and implodes over the suck eased in, its art's size, its core and its lens changing a little every frame (`HoleLooks.state_of`, mirrored in `black_hole.gdshader`); the lens falls off evenly from its core to its edge instead of three bands; a hole ended early shrinks smoothly from where it was; its motes move sub-pixel. The 3-frame stages and the three bands above are what was first built.

## Balance

- **Among the carriers:** a rune or a pool hits what walks into it; a hole brings them in, which is worth more and costs more (mana 24, a long wind-down). Its damage is low until it is fed: alone, its collapse is 3 times its damage; fed by a party's bolts, up to 10 times. It makes no other card obsolete: Magnet on any carrier still pulls further and cheaper, and a portal still moves things across the room.
- **Rarity:** fabled (`rarity = 4`, the owner's answer 6 of 2026-12-03), beside `possess`, `penta` and `portal` (docs/milestones/run-loop.md, "Rarity tiers", which lists it there): about 1.2% of a fight's cards in today's crypt, so it is a run's big moment, not a plan. Its look and sound on the floor are the fabled tier's. It needs no edit to any loot table: `RewardCards` finds it by folder. It is not a starting card, and not in an Armory starter build.
- **Co-op:** its core hurts teammates (everything hurts everything), but it never drags them; it bends their shots, which their own aim can use (curve a bolt round a pillar) or lose. A teammate standing in a hole is a choice, not an accident.
- **Bosses:** pulled by mass, as by Magnet now: the Old Broom (mass 6) is slowed at most to a sixth of the pull, its charge and its sweep go on. A hole eats the boss's shots like any other, so it is a fair shield against a volley and no answer to a charge.
- **Enemies with holes:** once the AI reads it (BH6), an enemy staff may hold one: a pulling trap the players see by its Blight ring. Not added to any enemy in this plan.

## The combos (each in the card's `combos/` folder)

- `black_hole_fire_rune`: staff 0 `fire · rune`, staff 1 `black_hole` cast past the rune: two imps are drawn over the fire rune and burn (`checks`: `status` burning, `damaged`).
- `black_hole_feed`: staff 0 `black_hole`, staff 1 `split · bolt` into it: the bolts are eaten and the collapse kills an imp a plain collapse would not (`checks`: `damaged` more than a plain hole's collapse, `max_shots`).
- `black_hole_frost_cage`: `on hit · bolt · penta · frost · black_hole` at an imp: where the bolt hits, five holes open on a ring round it (Penta rings its caster, here the hit; each opens on its ring point, H1) and drag it into a core, chilled (`checks`: `status` chilled, `lost_at_least`).
- `black_hole_fire_pool` (BH1, for the fire rune above: a rune lies too near the staff for a hole drifting from it to pull across): staff 0 `fire · pool`, staff 1 `black_hole`: the hole opens at the staff and drifts toward the pool, and drags two imps beyond it back in through the flames (`checks`: `status` burning).

## Tests

- `content/spells/carriers/black_hole/test_black_hole.gd`: the card; a hole opens ahead, short of a wall; it pulls a foe and not a teammate or its caster; the pull falls off with distance and is divided by mass; a prop is not pulled; two holes, the stronger wins; its core crushes any team, its caster too, every tick; a straight shot is bent, keeps its speed and slingshots past; one bent in is eaten with no end point and feeds the collapse; still, orbiting, held and falling shots are left be; a beam stops at its core and feeds it; the collapse's damage, its cap and its throw; hold keeps it open; homing creeps it; the seventeenth hole collapses the oldest.
- `tests/core/test_card_rules.gd`, `tests/core/test_carriers.gd`, `tests/core/test_behaviour_table.gd`: every card on it, by the traits alone.
- `tests/core/test_native_kernel.gd` (wells), `tests/core/test_ray_walks.gd` (`ray_wells`), `tests/core/test_well_budget.gd` (the cost).
- `test_determinism.gd`, `test_content_determinism.gd`, `test_snapshot.gd`, `test_snapshot_game.gd`: the card and its combos twice and through a snapshot, by themselves.
- `tests/smoke/renderer_shaders.gd` (the lens and the hole's shader on both renderers), the warmup test (its shader listed).
- Screenshots `tests/screenshots/shot_black_hole.gd`: a hole pulling foes and shots, its collapse, the close-up by infusion, the fallback.

## The work, in order (one session a step)

| Step | What | Files | Waits on |
| --- | --- | --- | --- |
| BH1 | The card and the carrier, bodies only: H1-H3, H6 with no feed yet, H7 for its rows on the carrier (no wells, no cap, no shot bending yet: shots pass it), the shared stronger-wins pull, the two card fields, `well_pulled` and `Combat.pull_well`, a placeholder look (a still quad and the cues), icons, two combos | `core/base/carrier_card.gd`, `core/spells/validator.gd`, `core/spells/limits.gd`, `core/spells/carriers/black_hole.gd`, `core/events/events.gd`, `gameplay/combat/combat.gd`, `content/spells/carriers/black_hole/`, `content/cues/`, `tools/icon_art.py`, `docs/CARRIERS.md` | the owner's answers |
| BH2 | Shots bend and are eaten (H4), the feed (H6), wells and their cap (`WELLS_MOST`, H7): wells in the projectile manager, the mirror in `ShotKernel`, `native/bin/` rebuilt; `black_hole_feed` | `core/projectiles/projectile_manager.gd` (and its move job), `native/src/shot_kernel.*`, `native/bin/`, `core/spells/carriers/black_hole.gd`, `tests/core/test_native_kernel.gd`, `tests/core/test_well_budget.gd` | BH1 |
| BH3 | Beams stop at a core and feed it (H5): `ray_wells` in the walk and `ShotKernel.ray_walks` | `core/projectiles/`, `core/spells/carriers/beam.gd`, `native/src/shot_kernel.*`, `native/bin/`, `tests/core/test_ray_walks.gd` | BH2 (the same kernel files) |
| BH4 | The look: the art and its frames, the hole's shader and warmup, the warp list in the light apply, the motes, the fallback, screenshots | `content/spells/carriers/black_hole/` (art, shader), `gameplay/feel/` (a hole look, `light_apply.gdshader`, the warp list), `core/projectiles/shader_warmup.gd`, `tests/screenshots/shot_black_hole.gd` | BH1 (beside BH2 and BH3) |
| BH5 | The sound: five recipes, baked, listed | `tools/sound.py` recipes, `content/spells/carriers/black_hole/sounds/`, `audio/manifest.json` or its `assets.json` | BH1 (beside BH2 to BH4) |
| BH6 | The AI: `CarrierTraits.WELL`, `CastSense.pulls`; enemies cast it into crowds, bots steer out of its reach | `core/spells/carriers/carrier_traits.gd`, `core/spells/carriers/black_hole.gd`, the AI's `CastSense` and steering, `docs/CARRIERS.md`, their tests | BH1 |
| BH7 | The owner's playtest, then tuning by data | the card's `.tres`, `SpellLimits` | BH1 to BH6 |

## The owner's answers (2026-12-03)

The owner approved the plan on PR #1115 with these answers:

1. **Name and look:** Black Hole, drawn as magic (A).
2. **Its pull:** foes only, as Magnet (A); its core still hurts anyone in it.
3. **Shots:** every team's are bent and eaten (A).
4. **Eaten shots** feed its collapse (A).
5. **Bosses:** pulled by mass (A).
6. **Rarity: fabled** (B), not the very rare first proposed: `rarity = 4`, beside Possess, Penta and Portal.
7. **Beams** stop at its core and feed it (A).

On PR #1119 (step BH1, 2026-12-03):

8. **Where it opens:** "Open on the ring point. A black hole should always start at the origin point, not ahead. And then it grows a bit while flying forward." And: "So it starts as a rotating point sucking in motes in a spiral and then it grows and flies forward." H1 above: it is born a still point at its origin for `birth_time`, its pull as small as it is (the build step's call), then grows over `grow_time` while it drifts on at its `speed`; it stops short of a wall (the build step's call). Its look: "How it looks and sounds".
9. **Equal pulls in one step** (the orchestrator's call): the last sent wins, as Magnet's did before.

On PR #1129 (step BH6, the orchestrator's calls of 2026-12-03):

10. **Every AI keeps out of every hole,** whoever cast it (a well carries no team): its core crushes any team and it eats every team's shots. A keep-out that knows the hole's team (teammates minding only the core) can come with BH7's tuning if the playtest asks for it.
11. **BH7 tunes the AI's numbers as data:** the keep-out circle (`AISight.WELL_KEEP_SHARE`, 0.6 of the way from the core to the pull's edge) and the crowd worth of a pulling cast (`fight.gd`: `PULL_ALONE` 0.5, `PULL_CROWD` 0.5 a foe, at most `PULL_CROWD_MOST` 3).
12. **Feeding a hole is later:** a well is no line of fire to the AI, so no AI feeds a hole with its shots; teaching bots to feed one is a refinement for after this plan.

The questions as they were asked:


1. **Does "fits the game" mean a different name or look?** A literal black hole is space, and the game is staffs in a crypt; void's voice ("quiet and a little rude, it takes things away", docs/STORY.md) suits it either way.
   - **A. Black Hole, drawn as magic (pick):** the plain name, a dark core with a rim in the caster's colour and swirling arcs, as in the mockups. Plain words, and players know what it does at once.
   - **B. Vortex:** the same rules, drawn as a void-coloured whirl with no dark core.
   - **C. Sinkhole:** a hole torn in the crypt floor, rubble and dust falling in; it reads as the crypt's, but looks like the pits players fall into.
   - **D. Singularity Rune:** a rune drawn on the floor that pulls; it fits the staffs-and-runes tone, but reads like the Rune card.
2. **What does its pull drag?**
   - **A. Foes only (pick):** as Magnet; its core still hurts anyone in it.
   - **B. Every body but its caster:** teammates are dragged too.
   - **C. Every body:** the caster as well; the purest "everything hurts everything", and the hardest to play near.
3. **Which shots does it bend and eat?**
   - **A. Every team's (pick):** a teammate's bolts curve in and feed it, an enemy's volley is eaten.
   - **B. Only the shots of its caster's foes:** a shield against enemies, which yours ignore.
   - **C. None:** it pulls bodies only; simplest, and no change to the shot kernel (BH2 and BH3 go).
4. **What happens to the shots it eats?** (Only if question 3 is A or B.)
   - **A. They feed its collapse (pick):** a fifth of each one's damage, up to 10 times its own.
   - **B. They are spat out at the collapse,** all round, as a burst: close to the Field's own idea.
   - **C. Nothing:** eaten and gone.
5. **Bosses?**
   - **A. By mass, as Magnet (pick):** the Old Broom is slowed, never stopped.
   - **B. Not at all:** bosses ignore every pull.
   - **C. Fully:** a boss is pulled as an imp is.
6. **Its rarity?**
   - **A. Very rare (pick):** beside Triple, Burst and Echo.
   - **B. Fabled:** beside Possess, Penta and Portal.
   - **C. Rare.**
7. **What does it do to beams?** (Only if question 3 is A or B; with C, beams pass it by.)
   - **A. No: a beam stops at its core and feeds it (pick):** one more stop in the ray's walk.
   - **B. Yes, beams curve round it:** a ray of many short legs; costly in the kernel and harder to read.
   - **C. Beams pass it by.**
