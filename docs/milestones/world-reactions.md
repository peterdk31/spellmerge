# World reactions: elements meet elements everywhere

**Status (2026-12-10): design, for the owner to read.** The owner asked how Spellmerge can make room for emergent, unexpected spells, as Noita does, and chose two directions to design: this one (elements and the floor reacting in the world) and [body-numbers.md](body-numbers.md) (numbers every body shares). Nothing here is built. Numbers are first guesses, to be tuned in play; the decisions that are the owner's are at the end.

## Why

[foundations.md](foundations.md) named three things a spell could not do. The second was "**meet another spell and change it**". Since then the floor answers (floor.md, oil-spill.md) and a field or a portal hands its element to a shot that passes. But an element never *reacts* with another element except on a body:

| Where two elements meet | Today |
| --- | --- |
| On a body (a status and a hit) | The reaction table, `content/spells/reactions.tres`: 13 reactions, read by Combat (`combat.gd` `_reaction_for`, `_react`) |
| On the floor (a cell's state and a touch) | The cover's own rows (`content/cover/floor/floor.tres`): water, frost, fire, lightning and oil |
| Shot against shot | **Nothing.** `merge_hit` only adds the elements a shot lacks |
| A shot over the floor | **Nothing.** No shot reads the cell under it |
| Storm, void and mend on the floor | **Nothing.** No cover row names them |

Each "nothing" is a place where two cards from two staffs, or two players, could meet and make something neither designed. That is where Noita's surprises come from: not from a rule per card, but from a few rules for the world that every card passes through. This design fills the three gaps with **rules for the world, never rules for a card**. No card's file changes, and every element card gains uses it never had.

It serves "Surprising combos: components interact across systems" and "Discovery: a codex of found combos, secret interactions" (docs/DESIGN.md), and pillar 1: few components, many combinations.

## What the players see

- **Crossfire.** A frost bolt crossing a fire bolt in the air makes a burst of steam where they meet: Thaw, in the air, with no body needed. A lightning bolt shot through a teammate's water spray conducts along it. Two players aiming at the same foe from two sides make reactions *between* their shots, before either lands.
- **Shots take the floor.** A plain bolt fired across burning oil comes out the far side a fire bolt. A bolt across a live lake comes out charged with lightning. One player lays the floor; everybody's shots over it carry it on. The floor becomes a field anyone can draw.
- **Storm fans the fire.** Storm on a burning cell blows the fire one cell further in the gust's direction, across a gap it could not cross by itself. A storm spray behind a burning corridor drives the fire down it.
- **Void eats the floor.** Void on any state drains it back to bare floor: a way to put out your own fire road, unfreeze a bridge, or drain a lake before a foe's lightning lands in it.
- **Steam is something.** Lightning into steam charges it for a moment: a shock cloud. Steam stops being only a look.

## The rules

### 1. Shots react in the air

**When two shots with elements touch, the pair's reaction from the body table goes off at the point where they meet**, if the table has a row for that pair. One table, one set of pairs: a player who has learned Thaw on a body already knows Thaw in the air.

- **Which row.** The body table pairs a status with an element. In the air there is no status, so each shot's element stands for its status (fire for burn, frost for chill and so on), and the pair is looked up both ways round; the row the table finds first is used, so it is one lookup and deterministic.
- **What each effect does in the air.** The table's effects were written for a body. In the air each effect becomes one of three things, and this is a column of data on `ReactionRow`, never code per reaction:

| Effect on a body | In the air | Reactions |
| --- | --- | --- |
| BURST | the same burst, at the meeting point | thaw, flare, rift, overload |
| CONDUCT | a burst along both shots' line, as a short chain | current |
| SPREAD | both shots take both elements and fly on | kindle, squall |
| REMOVE | both shots end (a fizzle with its puff) | douse |
| CONSUME, EXTEND, FREEZE | the burst of the reaction's look, at half the damage of its body version | shatter, superconduct, stillness, rime, drown |

- **Who it belongs to.** Everything hurts everything, so the burst hurts every body in it. Its harm is the caster of the shot that arrived later in the step (the one that hit the other), with the lower shot slot breaking a tie, so it is the same on every machine. Its kills count for that caster's `on kill`, and Siphon pays that shot's spell.
- **`on reaction` hears it.** A reaction in the air is a reaction: `reaction_landed` is sent for both shots' casters (each hears its own shot's part). This is how chains start: an `on reaction` payload that only goes off when a teammate's shot crosses yours.
- **Each shot reacts once** with each other shot (the pair is marked), and a shot that reacted keeps flying unless its row ends it. Pierce does not matter: a reaction is not a hit.
- **Any team's shots.** An enemy's fire bolt crossing your frost bolt reacts too. This is the rule everywhere else (a field, a portal, a deflect serve every team).
- **Not with itself.** Two shots of the same spell cast never react (a split fire-and-frost volley would explode in your face). Two casts of the same staff do.
- **Shots only, not rays.** A beam crossing a shot is the first build's edge: left out, to come later with the beam's own ray walk (open point 4).

### 2. Shots take the floor they cross

**A shot that enters a cell whose state gives an element takes that element**, as a shot that passes through a field takes its element. A new column of `CoverState`, `gives_element`, set on a few states only:

| State | Gives a shot |
| --- | --- |
| floor `catching`, `burning` | fire |
| floor `live` | lightning |
| floor `ice`, `freezing` | frost |
| cobweb `burning` | fire |
| every other state | nothing |

- **Wet and oiled give nothing**: a shot through a puddle does not become a water bolt. Only states that are *active* (burning, live, cold) give, so the rule reads at a glance: what glows passes on.
- **Once per state per shot.** A shot that already has the element takes nothing more. Through a long corridor of fire it takes fire once.
- **The giving is the lighter's.** The element is the shot's from then on, and its harm is the shot's caster's, as with a field.
- **Its look** is the field's: the shot's core takes the element's tint as it crosses (no jump: the tint comes in over its usual cross-fade).
- **Shots that touch nothing do not take**: ghost shots still do (they pass *over* the floor), a buried or orbiting shot still does. Only a shot that skips the trail (a field's held shots, `field.gd`) does not.

### 3. The floor learns three elements

New rows on `content/cover/floor/floor.tres` and `content/cover/cobweb/cobweb.tres`, on the rules the cover has today plus one new one (the gust):

| Element | On | Becomes |
| --- | --- | --- |
| storm | `catching`, `burning` (floor, cobweb) | the same, and **the fire jumps one cell** in the gust's direction, across one cell of anything (new: a directed spread) |
| storm | `wet` | `wet`, and the water spreads to the dry neighbours in the gust's direction (a gust of spray) |
| storm | `steam` | `dry` at once (the gust clears the steam) |
| void | every state but rest | a new state, `draining`: the state's look shrinks to its middle (4 frames, 0.4 s), then rest. Oil, water, ice and fire are all gone |
| lightning | `steam` | a new state, `charged_steam`: a shock cloud for 1 s that strikes lightning 2 every 0.5 s to who stands in it, then `dry` |
| mend | anything | nothing (open point 3) |

- **The gust's direction** is the touching shot's heading (or, for a touch with no heading, a blast, away from its middle). The cover gets it with the touch: one more number on `floor_touched` and `floor_passed`.
- **`draining` is harmless and gives nothing.** The AI ignores it.
- **`charged_steam` harms**, so the AI's look marks it and enemies walk out of it.

### 4. Not in it

- **Element locks** (foundations.md, "more touches reach the other listeners"): still docs only.
- **Steam blocking sight or aim**: a new system for the AI and homing. Later, if steam wants more.
- **Oil on a body** (oil-spill.md: an oiled body burns longer): a status of its own; later.
- **New reactions.** This design adds places, not pairs. The 13 reactions there are today become 13 reactions in four places.

## The builds it opens

| # | The build, as played | Rule |
| --- | --- | --- |
| 1 | **Crossfire.** Two players on two sides of a crowd, one fire, one frost: their shots meet over the crowd and burst. | 1 |
| 2 | **Douse the volley.** A water spray in front of you puts out an enemy's fire volley in the air. | 1 |
| 3 | **The gun line, drawn.** An oil dash, lit; then every teammate's plain bolts fired across the burning road come out fire bolts. | 2 |
| 4 | **The charged lake.** A water Nova and one lightning atom: the lake goes live, and every bolt fired over it while it is live carries lightning on to the foes beyond. | 2 |
| 5 | **The firestorm.** An oil spray, a match, then a storm spray behind it: the fire races down the corridor and jumps the gaps. | 3 |
| 6 | **The clean slate.** A void Nova round your feet drains the burning floor you are standing on. | 3 |
| 7 | **The thunderhead.** A fire bolt into a puddle makes steam; a lightning atom into the steam makes a shock cloud at a door. | 3 |
| 8 | **The chain.** `frost · on reaction · fire · nova · bolt` beside a teammate's fire staff: when their shot crosses yours, a fire Nova goes off at the meeting point, which may meet more frost. | 1 |

## Engine work

### Shots meeting shots

- **The test is new**, and it is the cost. Only shots with an element take part, and only pairs that have a row. The projectile manager already hands back every shot that enters a new 16 px cell (`trail_pass`, native and GDScript, `trail_count` / `trail_slot`). A **cell map of elemental shots** (cell to the slots in it this step, built from the trail hand-back and the shots that stay in their cell) gives the candidates; a candidate pair is then tested by distance (radius plus radius). Cost: one map insert per elemental shot per step, and a distance test per pair in a cell. Measured in the stress run before it merges (at most 0.3 ms a step at 2,048 shots, to set from the measure).
- **Where it runs:** in GDScript, after the hit pass, in a new script beside `spell_strikes.gd` (`core/spells/spell_meets.gd`), not in the kernel. The kernel is touched only if the measure asks for it; then its pass mirrors the GDScript to the bit (native/README.md).
- **New state:** each shot's met pairs (a small fixed list per shot, cleared when it ends). Hashed and snapshotted by default (simulation state), and walked by `test_state_walked.gd`.
- **`ReactionRow`** gains `in_air` (BURST, CONDUCT, SPREAD, REMOVE or a half burst): data on every row in `reactions.tres`.

### Shots taking the floor

- **Where:** in the trail hand-back, which already runs once per cell crossed (cost measured in floor.md: 8 to 10 µs native at 2,048 shots, 1.3 to 1.8 ms for the cover to apply 2,048 passes). The cover already looks up the cell's state there; reading `gives_element` from the same state is one more read.
- **Through the field's path:** `CarrierKit.infuse_shot` (`carrier_kit.gd`) → `SpellHits._infuse_shot`. No new way to give an element to a live shot.
- **Areas don't call each other.** The cover hears `floor_passed` today; it answers with a new event, `floor_gave(slot, element)`, which Spells hears and infuses. Cover never names Spells.

### The floor's new rows

- **A directed spread** (storm): a cover state's spread today goes to every neighbour by chance. A gust's spread is one cell, in one of 8 directions, from the touch's heading. One new field on the touch and one rule in `cover.gd` `_apply_touches`.
- **Two new states** (`draining`, `charged_steam`), each with its 4-frame look (docs/STYLE.md, "Smooth"). Art: the floor's own palette and the Lightning material.

### Looks and sound

- A reaction in the air uses its body reaction's look and sound, at the meeting point. `ReactionRow`'s look (BACKLOG.md: the reaction look moved into the row) is the one place for it.
- A shot taking the floor: its core's tint cross-fades in, and a small flick of the state's sparks where it left the cell.

## What it costs and risks

- **Readability (pillar 4).** Reactions in the air with four players is more on screen. Each is the same look as its body version, so nothing new has to be learned, and the half bursts are smaller. The stress run's screenshots are checked for it.
- **Self-harm by accident.** A player whose two staffs carry fire and frost will meet their own shots. That is the point of rule 1 (it is a combo), and a ward relic (run-loop.md) is the way to make it safe. "Not with itself" keeps one cast from blowing up in your face.
- **Balance.** Free fire on every bolt over a burning floor is strong. It is bounded: the floor burns 6 s, a shot takes it once, and the floor is everyone's, foes' shots too.
- **Determinism.** Pairs are tested in slot order, the owner of a reaction is decided by order and slot, and no new chance is rolled. `test_determinism.gd`, `test_content_determinism.gd` and the snapshot tests cover it by themselves once the new state is declared.
- **The card rules.** No card's "needs" change: rule 1 and rule 2 work on every carrier that makes shots, and on none that does not. `test_card_rules.gd` needs no new row.

## Tests

- `tests/core/test_spell_meets.gd`: each reaction's air effect at its meeting point; each shot reacts once with each other; two shots of one cast never react; an enemy's shot reacts; the owner is the later shot, the lower slot on a tie; `on reaction` is heard by both casters; a shot ended by douse leaves its puff.
- `tests/gameplay/cover/test_floor_gives.gd`: a shot over `burning`, `live` and `ice` takes fire, lightning and frost once; over `wet` and `oiled` it takes nothing; a field's held shot takes nothing.
- `tests/gameplay/cover/test_floor_storm_void.gd`: storm makes fire jump one cell in its heading, across a gap; storm on wet spreads water; storm clears steam; void drains every state through `draining`; lightning on steam makes `charged_steam`, which strikes and then dries.
- The determinism and snapshot tests, with shots meeting and floors giving in the scenes they play.
- A combo for each build above, in the element cards' `combos/` folders.

## The work, in order (one session a step)

1. **WR1, the floor learns storm and void**: the directed spread, the new rows, `draining`, the looks. Builds 5 and 6, with no change to shots.
2. **WR2, shots take the floor**: `gives_element`, `floor_gave`, the infuse. Builds 3 and 4.
3. **WR3, the spike**: the cell map of elemental shots, measured in the stress run, before any reaction goes off.
4. **WR4, shots react in the air**: `in_air` on every row, `spell_meets.gd`, the owner rule, `on reaction`. Builds 1, 2 and 8.
5. **WR5, steam that shocks**: `charged_steam`. Build 7.
6. **WR6, the owner's playtest** on `/preview/`, with the builds above as premade staffs behind the hub's cheat code.

WR1 and WR2 do not depend on WR3 to WR5, so they can be built and played first.

## Open points for the owner

1. **Shots react in the air (rule 1).** Proposed: yes, any team, the table's own pairs. The other way is only shots of one team, or only the shots of two different players (no self-combos).
2. **Shots take the floor (rule 2).** Proposed: only active states give (burning, live, cold). The other way is every state that has an element, so a puddle makes a water bolt and oil an oil bolt.
3. **Mend on the floor.** Proposed: nothing; mend stays the healer. The other way is a mend cell that heals who stands in it, which is a Pool's job today.
4. **Beams.** Proposed: a beam neither reacts with shots nor takes the floor in the first build. The other way is a beam taking the floor's element past the cell it crosses, as through a portal, and a beam reacting with every elemental shot it crosses: a new pass on the beam's ray walk and its native mirror.
5. **Who owns a reaction in the air.** Proposed: the later shot's caster. The other way is both casters, each counting it (each `on kill`, each Siphon), which pays twice for one burst.
