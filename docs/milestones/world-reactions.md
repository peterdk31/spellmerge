# World reactions: elements meet elements everywhere

**Status (2026-12-10): design, for the owner to read.** The owner asked how Spellmerge can make room for emergent, unexpected spells, as Noita does, and chose two directions to design: this one (elements and the floor reacting in the world) and [body-numbers.md](body-numbers.md) (numbers every body shares). Nothing here is built. Numbers are first guesses, to be tuned in play; the decisions that are the owner's are at the end. An independent review against docs/DESIGN.md and the code (2026-12-10) corrected the first draft.

## Why

[foundations.md](foundations.md) named three things a spell could not do. The second was "**meet another spell and change it**". Since then the floor answers (floor.md, oil-spill.md), and a field or a portal hands its element to a shot that passes. But an element never *reacts* with another element except on a body:

| Where two elements meet | Today |
| --- | --- |
| On a body (a status and a hit) | The reaction table, `content/spells/reactions.tres`: 13 reactions, run by Combat (`combat.gd` `_reaction_for`, `_react`) |
| On the floor (a cell's state and a touch) | The cover's own rows (`content/cover/floor/floor.tres`): water, frost, fire, lightning and oil |
| Shot against shot | **Nothing.** `merge_hit` only adds the elements a shot lacks |
| A shot over the floor | **Nothing.** No shot reads the cell under it; a shot with no element does not even trail (`spell_launches.gd`, `set_trail` only for elemental shots) |
| Storm and void on the floor | **Nothing.** No cover row names them |

Each "nothing" is a place where two cards from two staffs, or two players, could meet and make something neither designed. That is where Noita's surprises come from: not from a rule per card, but from a few rules for the world that every card passes through. This design fills the three gaps with **rules for the world, never rules for a card**. No card's file changes, and every element card gains uses it never had.

It serves "Surprising combos: components interact across systems" and "Discovery: a codex of found combos, secret interactions" (docs/DESIGN.md), and pillar 1: few components, many combinations.

## What the players see

- **Crossfire.** A frost bolt crossing a fire bolt in the air makes a burst of steam where they meet: Thaw, in the air, with no body needed. Two players aiming at one crowd from two sides make reactions *between* their shots, before either lands.
- **Douse the volley.** A water Nova's ring of shots puts out the fire bolts of an enemy's volley that it meets.
- **Shots take the floor.** A plain bolt fired across burning oil comes out the far side a fire bolt. A bolt across a live lake comes out charged with lightning. One player lays the floor; everybody's shots over it carry it on.
- **Storm fans the fire.** A storm shot over a burning cell blows the fire on to oil it could not reach: across a gap of up to two cells, in the gust's direction.
- **Void eats the floor.** Void on any state drains it back to bare floor: a way to put out your own fire road, unfreeze a bridge, or drain a lake before a foe's lightning lands in it.
- **Steam is something.** Lightning into steam charges it: a shock cloud. Steam stops being only a look.

## The rules

### 1. Shots react in the air

**When two shots with elements meet, the pair's reaction goes off where they meet**, if the body table has that pair. One set of pairs: a player who has learned Thaw on a body already knows Thaw in the air.

- **Meeting** is a swept test: the two shots' paths this step (`_prev` to `_pos`) come within the sum of their radii. A test of where they end the step would miss almost every crossing: an atom flies about 40 px a step at its start speed (`atom.tres` 1100 × `SHOT_SPEED_START` 2.2) with a radius of 1.5.
- **Which reaction.** The body table pairs a status with an element, and its two rows of one pair may differ (superconduct is EXTEND one way, CONSUME the other; rime is FREEZE one way, EXTEND the other). In the air there is no status and no way round, so **each reaction has one air entry of its own**, new data beside its rows (below), and the order of the shots never changes the outcome.
- **A shot of several elements** reacts with the first of its elements, in the order Combat walks them, that has a pair with an element of the other shot.

**The air entries** (one per reaction; damage and radius first guesses):

| Reaction | In the air |
| --- | --- |
| thaw, flare, overload | its burst, at the meeting point, with the body version's damage and radius |
| rift | its burst and its pull, at the meeting point |
| current | a short chain from the meeting point to the nearest two bodies within 80 px, lightning 3 each |
| kindle, squall | both shots take both elements and fly on |
| douse | both shots end, with a puff of steam |
| shatter, drown | a burst of the reaction's look, damage 3, radius 32 |
| stillness, rime, superconduct | a small frost burst, damage 2, radius 32, that chills (one stack) what it hits |

- **Combat runs it.** Reactions are Combat's ("gameplay/combat implements each kind once", `reaction_row.gd`), and Combat sends `reaction_landed`. The new pass in Spells finds a meeting and asks for it with a new event, `air_reaction_requested(point, reaction, tag_a, tag_b)`; Combat runs the entry and sends `reaction_landed` for each shot's caster. Spells never names Combat.
- **`on reaction` hears it**: each caster hears its own shot's part. This is how chains start: an `on reaction` payload that only goes off when a teammate's shot crosses yours.
- **Whose harm it is.** Everything hurts everything, so the burst hurts every body in it. Its kills follow today's rule for reactions: no spell's own (`combat.gd`, a reaction's kill counts for no `on kill` and pays no Siphon). Open point 5 asks whether to change that.
- **Any team's shots.** An enemy's fire bolt crossing your frost bolt reacts too, as a field, a portal and a deflect serve every team.

**What keeps it bounded** (each a rule, each tested):

- **A shot reacts in the air at most once in its life.** A shot that reacted keeps flying unless its entry ends it, and meets nothing more.
- **Not within one cast.** Two shots under the same press (one `SpellTag` root: its multicast, its payloads, its relays and its echoes) never react with each other. So a fire-and-frost split does not blow up in your face, and an `on reaction` payload never reacts with the shots of the cast that set it off.
- **Shots born of an air reaction do not react in the air.** The shots of an `on reaction` payload that an air reaction set off carry a mark (on their relay) and take no part in rule 1. A chain across many casters can still happen through bodies, as today, but not as a loop in the air.
- **Shots only.** A beam or a spray (a cone that is over at once, `spray.gd`) makes no shots and takes no part. Open point 4.

### 2. Shots take the floor they cross

**A shot that enters a cell whose state gives an element takes that element**, as a shot through a field takes its element. A new column of `CoverState`, `gives_element`, on a few states only:

| State | Gives a shot |
| --- | --- |
| floor `catching`, `burning` | fire |
| floor `live` | lightning |
| floor `freezing`, `ice` | frost |
| cobweb `burning` | fire |
| every other state | nothing |

- **Wet and oiled give nothing**: a shot through a puddle does not become a water bolt. Only states that are *active* (burning, live, cold) give, so the rule reads at a glance: what glows passes on.
- **Once per element per shot.** Through a long corridor of fire a shot takes fire once.
- **The giving is the shot's caster's**, as with a field, and its look is the field's: the core's tint cross-fades in (docs/STYLE.md, "Smooth").
- **Which shots do not take**: a field's held shots (`field.gd` turns their trail off) and a Skyfall shot while it is still high (its trail is skipped above its band, `projectile_moves.gd` `_pass_trail`). Every other shot, ghost and orbiting shots included, takes.
- **It is decided in the same step**, by Spells, not a step later by Cover (below), so the shot that crossed is the shot that takes.

### 3. The floor learns storm and void

New rows on `content/cover/floor/floor.tres` and `content/cover/cobweb/cobweb.tres`:

| Element | On | Becomes |
| --- | --- | --- |
| storm | floor `catching`, `burning`; cobweb `burning` | the same, and **the fire jumps**: the first `oiled` cell (or cobweb) within 2 cells in the gust's direction catches. Walls stop the jump; bare `dry` floor does not catch, as today |
| storm | floor `wet` | `wet`, and the `dry` cell next to it in the gust's direction becomes `wetting` (a gust of spray) |
| storm | floor `steam` | `dry` at once (the gust clears the steam) |
| void | every floor state but `dry`; cobweb `burning` | a new state, `draining`: the state's look shrinks to its middle (4 frames, 0.4 s), then `dry` (the cobweb: its rest). Oil, water, ice and fire are all gone |
| lightning | floor `steam` | a new state, `charged_steam`: a shock cloud for 1 s that strikes lightning 2 every 0.5 s to who stands in it, then `dry` |

- **Steam lasts longer**: 2 s, not 0.5 s (`floor.tres`, `steam_after`), so a shock cloud can be made on purpose. Steam still gives nothing by itself.
- **The gust's direction** is the storm shot's heading (a blast's: away from its middle). It comes with a new event of its own, `floor_gusted(point, heading)`, sent beside `floor_touched` and `floor_passed` only for storm. The listeners there are today (Flow's secret rocks, `lock_doors.gd`, Feel's `lock_looks.gd`) are not changed.
- **`draining` is harmless and gives nothing.** **`charged_steam` harms**, so the AI's look marks it and enemies walk out of it.
- **Mend** does nothing on the floor (open point 3).

### 4. Not in it

- **Element locks** (foundations.md): still docs only.
- **Steam blocking sight or aim**: a new system for the AI and homing. Later, if steam wants more.
- **Oil on a body** (oil-spill.md: an oiled body burns longer): a status of its own; later.
- **New reactions.** This design adds places, not pairs.

## The builds it opens

| # | The build, as played | Rule |
| --- | --- | --- |
| 1 | **Crossfire.** Two players on two sides of a crowd, one with fire bolts, one with frost: their shots meet over the crowd and burst. | 1 |
| 2 | **Douse the volley.** `water · nova · bolt` toward an enemy's fire volley: the ring's shots put out the fire bolts they meet. | 1 |
| 3 | **The gun line, drawn.** An oil dash, lit; then every teammate's plain bolts fired across the burning road come out fire bolts. | 2 |
| 4 | **The charged lake.** A water Nova and one lightning atom: the lake goes live, and every bolt fired over it while it is live carries lightning on to the foes beyond. | 2 |
| 5 | **The firestorm.** An oil spray down a broken corridor, a match, then storm bolts over the fire: it jumps the gaps from oil to oil. | 3 |
| 6 | **The clean slate.** A void Nova round your feet drains the burning floor you are standing on. | 3 |
| 7 | **The thunderhead.** A fire bolt into a puddle makes steam; a lightning atom into the steam makes a shock cloud at a door. | 3 |
| 8 | **The chain.** `frost · on reaction · fire · nova · bolt` beside a teammate's fire staff: when their shot crosses yours, a fire Nova goes off at the meeting point. Its shots are born of an air reaction, so they react only on bodies. | 1 |

## Engine work

### Shots meeting shots

- **A broad pass**, new: a grid of 32 px cells of the shots that have an element, built each step from each such shot's swept box, then the swept test for each pair in a cell, in slot order. Only shots with an element take part, and a pair is skipped when it is one cast, already met, or has no air entry. The cost is one insert per elemental shot per step and a few tests per crowded cell; it is measured before anything reacts (WR3), with a budget set from that measure. The grid is scratch (DERIVED) and allocated once (no allocation per frame).
- **Where it runs:** in GDScript, after the hit pass, in a new script beside `spell_strikes.gd`, `core/spells/spell_meets.gd`. The kernel is touched only if the measure asks; then its pass mirrors the GDScript to the bit (native/README.md).
- **New state:** a shot's "has reacted in the air" and "born of an air reaction" marks, on its relay. Simulation state, hashed and snapshotted by default, walked by `test_state_walked.gd`.
- **Data:** each reaction's air entry, beside its rows in `reactions.tres` (a new resource, `AirReaction`, one per reaction name).

### Shots taking the floor

- **Every shot trails, but only elemental shots touch.** Today only elemental shots trail. Plain shots would make passes the cover must apply (measured in floor.md: 1.3 to 1.8 ms for 2,048 passes), which they need not do. So a shot with no element trails *only to read*, and sends no `floor_passed`.
- **The read is a grid in `core/`**, not a call into Cover: `FloorGifts` (a byte a 16 px cell: the element its state gives, or none), written by Cover whenever a cell moves to or from a giving state, read by Spells in `_trail_shots` in the same step. DERIVED: rebuilt from the cover's state after a snapshot (`rebuild_derived`). Areas still talk only through `core/`.
- **The cost** is the trail pass on every shot (native: 8 to 10 µs at 2,048 shots, floor.md) plus one byte read per cell crossed. Measured with WR2.
- **The infuse** is the field's: `CarrierKit.infuse_shot` → `SpellHits._infuse_shot`. No new way to give an element to a live shot.

### The floor's new rows

- **The fire's jump** (storm): one new rule in `cover.gd` `_apply_touches`, walking up to 2 cells along the gust's heading to the first `oiled` cell, stopped by walls.
- **Two new states** (`draining`, `charged_steam`), each with its 4-frame look (docs/STYLE.md, "Smooth"), in the floor's palette and the Lightning material.

### Looks and sound

- A reaction in the air uses its body reaction's look and sound at the meeting point (BACKLOG.md: the reaction's look moved into `ReactionRow`).
- A shot taking the floor: its core's tint cross-fades in, and a flick of the state's sparks where it left the cell.

## What it costs and risks

- **Readability (pillar 4).** Reactions in the air with four players is more on screen. Each is the same look as its body version, and the bounds keep them from cascading. The stress run's screenshots are checked for it.
- **Self-harm by accident.** A player whose two staffs carry fire and frost will meet their own shots. That is a combo, and a ward relic (run-loop.md) is the way to make it safe; "not within one cast" keeps one press from blowing up in your face.
- **Fair difficulty.** Enemy volleys now react with players' shots. A burst in the air is telegraphed by the two shots coming together, which the players see.
- **Balance.** Free fire on every bolt over a burning floor is strong. It is bounded: the floor burns 6 s, a shot takes it once, and the floor is everyone's, foes' shots too.
- **Determinism.** Pairs are tested in slot order, nothing new is rolled, and the new state is declared. `test_determinism.gd`, `test_content_determinism.gd` and the snapshot tests cover it.
- **The card rules.** No card's "needs" change: rules 1 and 2 work on every carrier that makes shots and on none that does not. `test_card_rules.gd` needs no new row.

## Tests

- `tests/core/test_spell_meets.gd`: two crossing atoms at full speed meet (the swept test); each air entry; a shot reacts once in its life; one cast never reacts with itself, its payloads, relays and echoes included; shots born of an air reaction do not react; an enemy's shot reacts; a shot of two elements picks by Combat's order; `on reaction` is heard by both casters; douse ends both.
- `tests/gameplay/cover/test_floor_gives.gd`: a plain shot over `burning`, `live` and `ice` takes fire, lightning and frost once, in the step it crosses; over `wet` and `oiled` it takes nothing; a field's held shot and a high Skyfall shot take nothing; `FloorGifts` is the same after a snapshot.
- `tests/gameplay/cover/test_floor_storm_void.gd`: storm makes fire jump to oil within 2 cells, not through a wall, not onto dry floor; storm on wet spreads; storm clears steam; void drains every state through `draining`; lightning on steam makes `charged_steam`, which strikes and then dries.
- The determinism and snapshot tests, with shots meeting and floors giving in their scenes.
- A combo for each build above, in the element cards' `combos/` folders.

## The work, in order (one session a step)

1. **WR1, the floor learns storm and void**: `floor_gusted`, the jump, the new rows, `draining`, steam at 2 s, the looks. Builds 5 and 6, with no change to shots.
2. **WR2, shots take the floor**: `gives_element`, `FloorGifts`, every shot reading, the infuse, measured. Builds 3 and 4.
3. **WR3, the spike**: the broad pass of elemental shots and the swept test, measured in the stress run, before anything reacts.
4. **WR4, shots react in the air**: the air entries, `spell_meets.gd`, `air_reaction_requested`, the bounds, `on reaction`. Builds 1, 2 and 8.
5. **WR5, steam that shocks**: `charged_steam`. Build 7.
6. **WR6, the owner's playtest** on `/preview/`, with the builds above as premade staffs behind the hub's cheat code.

WR1 and WR2 do not depend on WR3 to WR5, so they can be built and played first.

## Open points for the owner

1. **Shots react in the air (rule 1).** Proposed: yes, any team, each reaction's one air entry. The other way is only shots of one team, or only shots of two different players (no self-combos at all).
2. **Shots take the floor (rule 2).** Proposed: only active states give (burning, live, cold). The other way is every state with an element, so a puddle makes a water bolt and oil an oil bolt.
3. **Mend on the floor.** Proposed: nothing; mend stays the healer. The other way is a mend cell that heals who stands in it, which is a Pool's job today.
4. **Beams and sprays.** Proposed: neither reacts with shots nor takes the floor in the first build. The other way is a beam or a spray taking the floor's element past the cell it crosses, as through a portal, and reacting with the elemental shots it crosses: a new pass on the beam's ray walk and its native mirror, and on the spray's cone.
5. **Whose kills an air reaction's are.** Proposed: as every reaction's today, no spell's own. The other way is the caster of the shot that arrived later in the step (the lower slot on a tie), so its kills count for `on kill` and pay Siphon, as the owner chose for the floor's fire on 2026-11-25.
6. **Every shot reads the floor.** Proposed: yes, by the trail pass and a byte read, with no cover pass for plain shots. The other way is only elemental shots taking the floor, which costs nothing new but means a plain bolt never becomes a fire bolt: rule 2's main build.
