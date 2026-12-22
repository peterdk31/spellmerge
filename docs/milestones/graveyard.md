# The graveyard and the Last Mourner

**Status (2026-12-22): a plan and mockups for the owner to approve. Nothing is built.** The place and its boss are two halves: either can be built, or deleted, without the other.

**The pictures** are on the branch `shots/graveyard-plan` (not for merging). They were drawn by the real game from throwaway rooms, props and card lists, so the light, the shots and the beams are the engine's own. "What the mockups staged" below says what a script faked.

Card lists are in slot order, as in [boss-old-broom.md](boss-old-broom.md): modifiers and elements before their carrier. Pixels are the world's (the view is 640×360 of them). "Wizard" here means a player's staff, as in the code.

## Decided by the owner (2026-12-22)

1. **The second biome is a graveyard of fallen staffs:** tombstones, and broken staffs lying about and stuck in the ground.
2. **Its boss is the Last Mourner,** a big ghostly undead staff that hovers. The first staff to die from the fall. Nobody buried it, so it stayed as a ghost to bury everyone after it, and it has a grave ready for you.
3. **It is a bullet hell boss:** rotating beams and slow bullets, as a first draft.
4. **The fallen wake:** it raises broken staffs as turrets, each with a small pattern of its own. Players choose between breaking them and hitting the boss.
5. **Borrowed magic:** a raised staff has an element, which the boss's bullets and beams take on until that staff is broken.
6. **Ghost form** at each phase change (twice): it fades and can't be hurt, and three glowing staffs hold it here. Breaking them stuns it, and it takes extra damage.
7. **Last Rites,** the finale: it pulls the broken staffs into a ring round itself for one last dense pattern.
8. **Tombstones are cover that breaks.** They block beams and bullets, crack and finally break, so safe spots run out. Players' spells break them too.
9. **It moves both ways:** a slow drift over the tombstones, settling in the middle for beams; and fading out and reappearing elsewhere, with a glow showing where.
10. **Density for one player is medium and builds up,** from sparse to dense, always with room to aim and cast. Shots are slow throughout.
11. **The music for this place** is the piece first written for the hub (`staff_graveyard`, in PR #1492).

Everything below is **proposed**, and the owner may change any of it. The questions only the owner can answer are at the end.

## The fight in short

| Phase | Health | What it asks |
| --- | --- | --- |
| 1. The Vigil | 100 to 65% | Can you walk with a turning beam and step through a ring? |
| Ghost form | at 65% | Who breaks which holding staff? |
| 2. The Waking | 65 to 30% | Break the staff that lends the element, or hit the boss? |
| Ghost form | at 30% | The same, with fewer tombstones |
| 3. Last Rites | 30 to 0% | Which staff do you break to open a way in? |

## Part 1: the biome

### How it joins the world

- **A new biome, `graveyard`,** takes the place of the crypt's rooms in the run's second level: `content/runs/crypt.tres`, level `deep_vaults`, `biome = &"graveyard"`. The level's id stays, because tests name it. Its shown name becomes "The Graveyard".
- **The way in** is as today: the boss's hall of the Vaults has the main join, barred until that boss falls. The Vaults' bridge ends at the graveyard's `rest` room.
- **The Lower Vaults stay as they are:** the crypt again, deeper, as the third level. The flag `world_lower_vaults` is still earned when both bosses of a world fall, so saves keep working with no change. Today the Vaults and the Deep Vaults are guarded by the same boss, the Old Broom; with the Mourner in the second, the two fights differ.
- **It needs a lot of rooms.** A level lays 20 to 28 rooms, and each needs a template of its biome (`Registry.piece_shapes`). A template may stand four times, once in each mirroring. Beside its fight rooms it needs a rest, a boss's hall, a shop, a Spellmerger, a fountain, treasure, a challenge, a lair, puzzles, a secret room, the pocket rooms, walkways and seams.
- **So one general piece comes first: a biome may borrow another's rooms** (`MapRules.borrows`, a list of biome ids). The graveyard starts with fight rooms, a rest and a boss's hall of its own, and borrows the crypt's special rooms as old vaults opening off it. Each can be replaced later by one of its own, a small PR each. The borrowed lair needs a mini boss of this biome, so the Bound Three list `graveyard` too.

### What it looks like

Picture 01 is a fight room, 02 and 03 the boss's arena.

| | Reused | New |
| --- | --- | --- |
| Ground | `turf` (dark grass) and `earth` (paths, worn patches), edge `crypt_edge`: islands of meadow hanging in the dark, as the crypt's slabs do | none |
| Light | the spell light and the crypt's kind of `shade`, colder: `ambient` 0.62 to 0.66 | an iron lantern with a cold flame |
| Mist | `RoomMist` with new numbers: thicker, greener, more of it in the middle | none |
| Weather | the mist's drift, the air's motes | a few dead leaves in the air (a `MoteKind`). No rain: it would hide small shots |
| Props | how a pillar cracks in stages (`crypt_pillar_states.tres`) | a tombstone in three shapes: a round top, a cut slab, a carved staff ring. **No crosses** (docs/STORY.md: no real-world religion) |
| Decor | rubble | broken staffs lying, leaning and stuck, stumps, open graves with a heap of earth, a bent iron fence, a bare tree |

- **A tombstone** has 40 health, a body of 22×34 and ground of 24×10. It blocks shots, beams and feet, shows cracks at two thirds and one third of its health, and ends as rubble that blocks nothing.
- **An open grave is flat decor.** It never drops a wizard: a hole in a bullet hell floor would be a second thing to watch.
- **Any stuck staff might be a foe.** Most in a fight room are only decor. A Fallen Staff among a room's enemies rises from the ground (the `rise` spawn style) looking just like them, so the boss's trick is taught before the boss.

### Rooms

- **Eight fight rooms** to begin with: 704×416 to 960×576, two or three sockets on the 32 px grid. Each is one idea: a path between rows of stones; a fenced plot with a gap; three open graves in a ring; a tree in the middle; a long lane; a crowded corner and an empty one; two plots joined by a neck; a round clearing. With four mirrorings each that is 32 places, enough for a level's fights.
- **A rest room** with two sockets at least, quiet: one lantern, one bench-high slab, and a row of small graves with names worn off.

### Enemies

Existing ones that fit, by adding `graveyard` to their `biomes`: **Bone Husk, Bone Scepter, Tomb Cudgel, Crypt Mite, Rime Crook, Storm Fork**. The Cinder Rod, Spitter and Splinter stay in the crypt, so the two places play differently.

New, each a folder of its own:

| Enemy | What it does | Cards |
| --- | --- | --- |
| **Fallen Staff**, three folders: fire, frost, storm | A broken staff that rises, stands still and fires four slow bolts, a quarter turn apart, turned a little more each time. 20 health | `four_ways · bigger · steady · slow · fire · bolt` (`frost` or `lightning` for the others) |
| **Grave Lantern** | A lantern on a crook. Drifts behind the others and mends them. Break it first | `homing · mend · bolt` |
| **Pallbearer** | A slow heavy one carrying a slab before it, which blocks shots from its front | a Shield card kept up, and `heavy · hammer` |

The Fallen Staff comes first, since the boss needs it. The other two are later and optional.

### Sound

- **Music:** the rooms need a calm track. `staff_graveyard` is dramatic, so it is the boss's (question 5). Until there is a calm one, the rooms play the crypt's.
- **Ambience:** a low wind, a far bell heard now and then, wood creaking, the lantern's chain. No birds.

## Part 2: the boss

### The body

- About 60 px wide and 116 tall, hovering over its shadow. Hurt circle 22 px. Three looks to choose from (picture 04): **A**, a crook with a face in a hanging lantern; **B**, a gravedigger's spade; **C**, a veiled mourner with a broken crescent head. The shaft is snapped in all three, its pieces floating in line.
- **C is my pick:** it says "mourner" at a glance, its dark cloth stands out on every ground, and a veil is easy to move well. Its crescent reads a little like horns in the mockup; the real art should show it plainly as a ring-shaped staff head that broke.
- 1,000 health for one player and 0.7 of that more for each other player (the Old Broom: 900 and 0.7). `spell_scale` 1.5, mass 20 so nothing pushes it, `stagger = &"boss"`.

### The new cards

All three are only numbers on behaviours that exist. They are cards like any other, so players may find them too (question 3).

| Working name | What it is | Numbers | Why |
| --- | --- | --- | --- |
| **Steady** | The next shot keeps an even pace | `speed_start` 0.4545, `speed_end` 4.0 | Every flying shot bursts out at 2.2 times its speed and ends at 0.2. Slow shots then bunch up far out, which spoils a pattern. This gives 1.0 to 0.8 all the way |
| **Wheel** | A slow, long orbit | `behaviour_id` orbit, strength 0.035, reach 36, `lifetime_base` 8, `mana_mult` 1.5 (Orbit's but for the turn and the time) | Orbit turns a beam 120° a second, far faster than anyone walks. This is 12.6° a second |
| **Four Ways** | The next spell, four ways at once | `behaviour_id` nova, strength 4, `damage_mult` 0.6, `wind_down_mult` 3, `mana_mult` 2 (Nova's but for the count) | Four beams, and the Fallen Staffs' pattern |

### Phase 1: the Vigil

Picture 05 is the warning, 06 the attack. It settles in the middle for beams and drifts at 30 px/s between them.

| Attack | Cards | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Watch-light | `mirror · wheel · beam`: two beams, opposite, 240 px long, turning for 8 s | 1.2 s | a thin lane where each beam will be | 5 s rest | Walk the way it turns; you are faster. Or stand behind a stone |
| Knell | `nova · bigger · steady · slow · bolt`: a ring of 8 | 0.4 s | a bell tone, the gem glows | about 2.4 s | Step through a gap |

`nova` makes its carrier's wind-down three times as long, so a bolt's 0.35 s becomes 1.2 s with Bigger. That is half of the 2.4 s, and the plan's rhythms count it. Each cast of a Nova is also turned a little from the last by the engine, so rings in a row make a slow spiral with no work.

### Ghost form (twice)

Picture 08. At 65% and at 30% it fades, stops casting and can't be hurt. Three stuck staffs light up, each tied to it by a line of light.

- Staffs already raised fall apart as it starts, and no beam or bolt of the boss's is left: this is the breather.
- Each holding staff has 60 health for one player, stands on open floor and is rooted (mass 20).

| Attack | Cards, on each holding staff | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Four bolts | the Fallen Staff's own | 0.5 s | its gem flares, and four short lanes | about 2 s, the three out of step | Walk between two bolts |

- When the third breaks, the boss falls to the ground **stunned for 4 s and takes half as much damage again**.
- **No soft lock:** after 30 s the lines snap by themselves and it comes back with no stun. The staffs are never placed behind a stone or in a corner.

### Phase 2: the Waking

Picture 07, moving in 11. Three Fallen Staffs wake, one at a time over 2 s, one of each element. The boss takes the element of the one raised last. Break it, and it takes the next one's; break all, and its magic is plain until it raises more, 12 s later. The raised staffs fire the same four bolts as in ghost form. A broken one falls back into the grass as a lying staff, which can be raised again, so they never run out.

| Attack | Cards | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Four lights | `four_ways · wheel · (element) · beam`: four beams, 240 px long, turning for 8 s, then a stop, then 8 s the other way | 1.2 s, and 1.2 s at the turn | a lane for each beam, both times | 4 s rest | Walk in your quarter; at the stop, look which way the lanes lean |
| Spiral | `faster_casting · nova · bigger · steady · slow · (element) · bolt` | 0.2 s | the gem's glow | about 0.8 s, for 6 s, then 3 s of rest | Side-step a little with every ring |
| Shroud | `plus_three · plus_three · bigger · steady · slow · (element) · bolt`: a curtain of 7 across 30° | 0.6 s | a lane | about 4 s | Go round its end |

- **What an element changes:** only what the element's card does today. Fire burns, frost chills, storm chains. **Frost is the hard one:** a chill takes 40% of a wizard's speed, and three in a row freeze them for a second, which a beam does in under half a second. That is why no beam here has a Reach card (see "Fairness"), and why a frozen wizard is only ever passed over, never followed.
- **Its own beams hurt its own staffs.** No spell in the game takes sides, and the mockups showed it at once: a beam turning across a raised staff wears it down, stops there and shadows what is behind it. I would keep that. It is fair, it is funny, and a clever player can wait for it. A pass costs a staff about 12 of its 60 health, so the boss alone needs some 45 s to break one. The spiral would add to that, so raised staffs always stand at least 190 px from the middle, where its bolts have run out.
- **Fading away** (phases 1 and 2): between patterns, at most every 10 s, it fades out for 0.6 s, a glow stands where it will be for 0.8 s, and it appears. Never within 96 px of a wizard, and it cannot cast for 0.5 s after.

### Phase 3: Last Rites

Picture 09. It settles in the middle and stays there. The eight nearest broken staffs, standing or lying, slide in and circle it at 92 px, 20° a second. The arena holds sixteen; should fewer be left, the rest rise from the ground.

| Attack | Cards, on each ring staff | Wind-up | Warning | Again after | How to dodge |
| --- | --- | --- | --- | --- | --- |
| Last Rites | `plus_two · bigger · steady · slow · bolt`: a fan of three, straight outward | 0.5 s | the gem flares, one lane outward | 1.8 s for each staff: every second one fires, then the others 0.9 s later | Stand between two fans, and walk along with the ring as it turns |

- **The ring fires, not the boss.** I first had the boss fire a ring of sixteen from the middle. In the mockup its own staffs stopped more than half its bolts, and they would stop its beams the same way.
- **It reads and it is a choice.** The ring shields the boss from most shots. Break one staff and there is a hole in the pattern, and a way in for your spells. Break them all and it is stunned for 4 s, as after a ghost form, and then raises the ring once more, with half as many.
- **The ring's bolts have no element.** With mixed ones, neighbours set off reactions on each other.
- **No beams here,** so nobody has to read two things at the densest moment.

### Checked against the engine

Every list in the phases was compiled by the game's own staff compiler with stand-ins for the three new cards, and none wastes a card. All but the Shroud were also cast in the running game for the mockups, as was one turn of the four lights. `ModifierBase.RULES` asks Orbit for a projectile, an object or a ray (a beam is a ray), and asks nothing of Nova or Mirror. **Not proven: the AI choosing these by itself.** In the mockups a script said when to cast (see the table below, "An orbiting beam seen as far as it reaches"). Steady, Slow and Bigger are plain numbers. No list uses a trigger, so `TriggerBase.NEEDS` does not come in.

**What existing cards cannot make:** an even-paced bullet, a slow long orbit and exactly four ways (the three cards above); a beam that turns the other way; a straight wall of bolts side by side (the Shroud's curved curtain is as near as it gets, and I would not build more for it).

### General engine pieces

None of these knows this boss. Each works for any enemy, by data.

| Piece | What there is today | What it needs |
| --- | --- | --- |
| **A held camera** | The camera follows wizards only, inside the whole biome's edges. A tall boss in the middle slides under the HUD when its wizard is more than about 30 px below it | `RoomBase.holds_view`: while a fight has the room shut, the camera's limits are the room's own. It still frames only wizards (the owner, 2026-11-23) |
| **Waking a prop** | `EnemyAdds` places at a `RING` or at `SPAWNS`, all at once; `rise` is a spawn style; waves come by a fixed clock | A third place, `AT_PROPS`: an add takes the place of a prop with a given role, and the prop goes. With no such prop left it falls back to the ring. Also a gap between one add and the next, and a wave that comes so long after the last add fell |
| **Adds with their own numbers** | An add is an enemy's id, with that enemy's health and staffs | An entry may say its health, its share more for each player, and its card list. So one Fallen Staff serves in rooms, as a raised, a holding and a ring staff |
| **An orbiting beam seen as far as it reaches** | The AI takes anything that orbits to touch only what is within its circle (`CastSense`: about 40 px), so it would hold these beams until a wizard hugged it | For a ray that circles, the beam's length counts |
| **An element lent** | A phase's `staffs` are fixed. The staffs can be rebuilt mid-fight already, for a changed spell size | An add's entry says `lends`, an element card; the caller's staffs that have a free place for it are built again with it, until that add is gone |
| **Held by others** | `Health.invincible`, always on or off; `Health.protect(seconds)`; a phase's `transition` | `EnemyPhase.held_by`: can't be hurt while that adds' entry lives, at most so many seconds; then a daze |
| **Extra damage while dazed** | The daze (2 s, from the stagger meter). No damage factor | `StaggerRules.dazed_damage`, a daze's length, and how much more a dazed body takes; both given by the phase that asks for the daze. An ordinary daze from the stagger meter stays as it is, 2 s and no extra |
| **Circling a body** | Orbit is for shots only | `EnemyAdds` with a circle: a radius and a turn speed; the add is placed on it every step |
| **Drifting over props** | Every body walks round a prop's ground | `EnemyBase.hovers`: a walk passes over props' ground, never over a wall or the void |
| **Fading elsewhere** | Teleport goes 96 px at once, with `vanish` and `appear` looks. A leap's landing shows a ring | A move with a fade, a wait and an end shown before it: the landing's ring drawn for it as for a leap |
| **A turn the other way** | `Orbit.drift_of` counts only a strength above 0 | A sign on the sweep, given by the cast: a new yes-or-no on the enemy's staff makes every second cast turn the other way |
| **A beam that keeps its way** | A live beam follows its caster's aim. `aim_lock` holds the aim only while it winds up, so a boss that then aims at someone drags its beams with it | The AI profile holds its aim for as long as its own orbiting beam lives |
| **A lane for each copy** | Only one lane shows, along the aim, for a mirrored or four-way beam (seen in the mockups; the comments in `lanes.gd` say an orbit shows none) | A lane for each copy up to four, and none for a ring of eight, which has the gem's glow instead |

**Already there, so not built again:** phases by health, a new profile, stats and look per phase, adds with counts per player, the boss's bar and intro, music by phase, the stagger meter, boss lanes (on by default), breaking props in stages, one staff's cast overlapping another's.

## Fairness and co-op

A wizard's hurt circle is 8 px, and they walk 90 px/s. Speeds, sizes and counts of shots were read from the running mockups, and damage from the compiled spells. "Power" is the boss's damage multiplier (`ActorStats.power`); it is 2, as the Old Broom's is.

**Beams.** At 12.6° a second a beam's tip, 240 px out, moves 53 px/s, and nearer in it is slower. **Walking always beats it, even chilled** (54 px/s). A Reach card would make it 384 px and 84 px/s, too fast for someone chilled, so it has none. With four beams the space between two is 157 px wide at 100 px from the boss and 314 px at 200.

**Rings of 8.** The bolts are 12 px in radius and fly at 56 slowing to 45 px/s. The free gap is what is left between two bolts' edges once a wizard's own 16 px is taken off:

| Distance from the boss | Between bolts | Free gap |
| --- | --- | --- |
| 80 px | 63 px | 23 px |
| 120 px | 94 px | 54 px |
| 160 px | 126 px | 86 px |

**The spiral** sends such a ring every 0.8 s, and the engine turns each by about 28°. Someone who stood in the middle of a gap at 150 px finds the next ring's bolt 14 px from them and needs 20: a step of 6 px, with time to walk 72.

**Last Rites.** The ring's staffs are of an ordinary size, so their bolts are 8 px in radius. The fans start 92 px out, so at 150 px from the boss each covers about 12° of the circle. Counting both halves of the ring, eight fans, about 33° stay free between two: some 54 px once the bolts and the wizard are taken off. That lane turns with the ring, at 52 px/s there. If it proves too kind for a finale, the fans become five bolts.

**How far bolts reach.** About 180 px, and the beams 240, so the far ends of the arena are quiet in the Vigil. That is on purpose: somewhere to breathe. In the Waking raised staffs stand there. If it is still too easy, the spiral gets a Reach card (290 px).

**The arena** is 768×448, smaller than the Old Broom's 832×512. With the camera held to it, a boss in the middle is never off the picture, wherever you stand, and four players almost never split the screen.

**Tombstones.** Twelve. At power 2 one of the Vigil's beams breaks a stone in 1.5 s, one of the four lights' in 2.5 s, and a pass over one takes about 1 s at 150 px. So a stone hides you for one pass and falls in the second or third. **No stones left is no soft lock,** since every pattern can be walked. They don't come back.

**Readability** (picture 10, four players casting):

- It holds up, with one honest problem: **a wizard's frost bolts and the boss's borrowed frost bolts look the same.** docs/STYLE.md already gives enemies' spells their own colour, Blight, as the counterpart of a player's. So a borrowed element should colour the boss's bolts' core and keep a dark Blight rim. That is a general fix for every enemy's elemental shot (question 4).
- The four corner panels cover the arena's corners, so nothing that matters stands there: no holding staff, no raised staff, no landing within 140×60 px of a corner.
- Ring bolts are small. They are the thing to look at, so they are drawn at their true size and brighter than any mote near them.

**For more players:**

| | 1 | 2 | 3 | 4 |
| --- | --- | --- | --- | --- |
| Health | 1,000 | 1,700 | 2,400 | 3,100 |
| Raised at a time | 3 | 4 | 5 | 6 |
| Holding staffs | 3 | 3 | 3 | 3 |
| Their health, and a ring staff's | 60 | 100 | 140 | 180 |

The boss's own patterns never get denser with more players: the same gaps must hold everyone. More comes from more staffs. In the mockup four wizards broke a 60-health staff within 5 s, which is why that number grows. A holding staff is always three, so a group can split up and nobody has to wait.

**Damage,** at power 2: a ring's bolt about 7 of a wizard's 100, a beam 4 every 0.15 s in the Vigil and 2.4 with four. Standing still while one crosses you costs about 20 or 12.

**Length:** I aim for 3 to 4 minutes, about 80 s a phase and 15 s a ghost form. That is a wish until it is played: the health is tuned to it, not the other way round.

**Accessible by sound and shape:** every warning is a shape on the floor and a sound, never a colour alone.

## What it costs

| Moment | Shots alive | Beams |
| --- | --- | --- |
| The Vigil | 8 to 16 | 2 |
| The Waking, one player | 41 | 4 |
| The Waking, four players casting | 47 | 5 |
| Last Rites | 38 (48 with nothing in their way) | 0 |
| **Worst I can work out** (an estimate)**:** the Waking with six staffs, a Reach card and four players' busy builds | about 200 | 8 |

The first four rows are from the mockups (the Vigil's 16 is two rings at once). The manager holds 1,000 shots on the web and 6,000 on the desktop, and a step with 6,000 takes about 1 ms ([shot-scale.md](shot-scale.md)). So shots are no concern. What costs is hits, and a beam hits every 0.15 s but stops at the first thing it meets: four beams make at most 27 hits a second, eight 53. **The mist and the lights are more likely to cost a slow machine,** so the arena is measured in the benchmark before it ships.

## The story

**Where it meets canon, and what I would write.** Every dropped staff lands on the Landing, and in every run the players' staffs land there alive. The Runekeeper was dropped "long before anyone else" and stands there still. So the fall cannot be deadly as a rule. What fits: *nearly* everyone survives it, the Mourner was the first who did not, and the Runekeeper, dropped before it, simply landed better. It also makes the stakes real, as canon asks: some did not get up.

**Canon to add to docs/STORY.md** once approved, in the list of places and the list of bosses:

> - **The Graveyard** (below the Vaults): where the staffs who did not survive the fall are buried. Most staffs land badly and get up again. A few don't, and are carried down from the Landing by the first of them. There are more stones than anyone likes to count, and the grass is very well kept.
> - **The Last Mourner** (the Graveyard's boss): the first staff to die of the fall. Nobody had thought to bury anyone yet, so nobody did. That is its grudge. It stayed, as a ghost, and has buried every one since, properly, with a stone. It thinks it means well. It has a grave ready for you, and it is not used to being told you are not finished with being alive.

**Its lore line** (47 characters): *Nobody buried it. It has a grave ready for you.*

**Its intro,** three lines of at most 60 characters:

> "You fell a long way. You must be tired."
> "I have dug you a good one. It faces the light."
> "Please. Lie down."

And when it is beaten: the veil sinks into the last open grave, the raised staffs lie down again, and somebody has put up a stone. It got what it wanted.

## The steps

Small PRs, each with its tests. Those in one row can be built side by side.

| Step | What | Needs |
| --- | --- | --- |
| **GY1** | The three cards: Steady, Wheel, Four Ways | nothing |
| **GY2** | A lane for each copy; a beam that keeps its way; the AI seeing an orbiting beam's reach | nothing |
| **GY3** | The held camera, on for the Old Broom's hall too if the owner likes it there | nothing |
| **GY4** | Enemies' elemental shots marked with Blight | question 4 |
| **GY5** | The tombstone and the graveyard's decor | nothing |
| **GY6** | A biome that borrows rooms | nothing |
| **GY7** | The Fallen Staff, playable in the crypt's rooms at once | GY1 |
| **GY8** | The graveyard: a rest, a boss's hall and eight fight rooms, light, mist, ambience; the run's second level points at it. The Old Broom and the Bound Three list it, so it has its bosses for now | GY5, GY6 |
| **GY9** | The Mourner's body and look, the owner reviewing it alone | question 1 |
| **GY10** | The Vigil: the boss playable, one phase, in its hall; the Old Broom leaves the graveyard's list. It walks round stones until GY13 | GY1, GY2, GY3, GY8, GY9 |
| **GY11** | Waking a prop; adds with their own numbers; an element lent; a beam's turn the other way | nothing |
| **GY12** | Held by others; extra damage while dazed; circling a body | nothing |
| **GY13** | Hovering; fading elsewhere | nothing |
| **GY14** | The Waking, ghost form and Last Rites | GY4 (if approved), GY7, GY10 to GY13 |
| **GY15** | Sound, music, the intro, canon in docs/STORY.md | GY14 and PR #1492 |
| **GY16** | A playtest and tuning with the owner; the benchmark | GY15 |
| Later | The Grave Lantern, the Pallbearer, special rooms of the graveyard's own, a calm track | GY8 |

**The two halves stay apart.** The boss names no room: its `biomes` lists `graveyard`, and without that place it can list `crypt`. With no staffs to wake it raises them in a ring round itself, and with no tombstones it is harder but fair. The Fallen Staff is an enemy of its own that both use and neither owns. The graveyard names no boss: if the Mourner goes, putting `graveyard` back in the Old Broom's list is the whole repair.

## Open questions for the owner

1. **Which look?** A, the lantern crook; B, the spade; C, the veil. *My pick: C.*
2. **May the camera hold still on a boss's room?** It would still never follow an enemy, but in a boss fight it would stop at the room's edges. *My pick: yes; without it, this boss is often half under the HUD.*
3. **Are Steady, Wheel and Four Ways cards players can find too?** *My pick: yes, all three. A slow turning beam is fun to own.*
4. **May every enemy's elemental shot get a dark ochre rim?** It changes how today's enemies look. *My pick: yes; it is the one real readability problem I found.*
5. **Is `staff_graveyard` the boss's music, with something calmer for the rooms?** *My pick: yes. `staff_graveyard` would tire over twenty rooms, and it makes the boss an arrival.*
6. **Do the Lower Vaults stay the crypt?** *My pick: yes, for now; they come after the graveyard as a return to older halls.*
7. **Is the story right:** nearly everyone survives the fall, and the Mourner was the first who didn't? *My pick: as written above. One word to weigh: "Last Rites" is also a church's word, and docs/STORY.md keeps real religion out, so if the finale's name is ever shown in the game I would call it "The Last Row".*

## What the mockups staged

Real: the ground, light, mist, tombstones and their cracks, every bolt and beam and its hits, the raised staffs' own casts, the four wizards' spells, the HUD. A script stood in for what is not built:

- it said when each staff cast, and held the boss, the wizards and the raised staffs in place and unhurt; the ring was moved by it
- the camera was held to the room, as question 2 asks (picture 03 is zoomed out by hand)
- in 05 the second lane; in 08 the fade, the glows and the lines; in 09 the thin circle
- the art is a first draft drawn by a script, not the final sprites

| Picture | Shows |
| --- | --- |
| `01_graveyard_room.png` | an ordinary fight room, with today's enemies and one Fallen Staff |
| `02_arena_at_rest.png`, `03_arena_whole_zoomed_out.png` | the boss's arena |
| `04_boss_looks_a_crook_b_spade_c_veil.png`, `04b_boss_looks_in_the_arena.png` | the three looks, in full colour and in the arena's light (04b brightened) |
| `05_vigil_warning.png`, `06_vigil.png` | the Vigil |
| `07_waking_frost_borrowed.png`, `11_waking_moving.mp4` | the Waking, with frost borrowed |
| `08_ghost_form.png` | ghost form and its three holding staffs |
| `09_last_rites.png` | Last Rites |
| `10_four_players.png` | the Waking with four players casting |
