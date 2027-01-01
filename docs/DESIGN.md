# Spellmerge design

The vision and pillars. **Owner-only:** only peterdk31 changes this file. Claude checks every milestone design, task and PR against it; anything that contradicts it is out. Drawn from docs/PLAN.md ("Game design" and "Quality bar").

## The game

Spellmerge is a 2D top-down action roguelite for 1–4 co-op players (local co-op now, online co-op later: the owner, 2026-11-04), where the build comes from spells you assemble mid-run, in the spirit of Noita's wands and Ember Knights' co-op.

*Merge spells. Cause chaos. Together.*

## Pillars

1. **Deep spell building:** few components, many combinations.
2. **Nobody waits for anybody:** 1–4 players act independently at all times. The only stops for everyone are the pause menu, a boss's intro and an unplugged gamepad (the no-waiting rules below).
3. **A mix of tones:** a self-aware, slightly comic magic world with real stakes.
4. **Readable chaos:** pixel art on a 32-unit grid, drawn at 64×64 a cell in a 1280×720 picture (the owner, 2026-11-21, confirmed 2026-11-25: more detailed art at the same size on screen; the world and the simulation unchanged), clear telegraphs, player colours.

## Build elements

| Element | Role |
| --- | --- |
| Staff | The player character is a living staff (the owner, 2026-10-28): a floating face and four personalities, one per staff button, each with its own head and face. Cosmetics only beyond that. |
| Staffs | Four per player, one per shoulder button (RB, RT, LB, LT; the face buttons work the menus). A staff is a row of slots; there is no separate attack or dodge, only what the player puts in their staffs. Staffs found later differ in slots, wind-up and cooldown (docs/milestones/cast-timing.md), rolled from the run's seed (the owner, 2026-12-02). |
| Spells | Cards placed in a staff in any order and read left to right: carriers (what leaves the caster), modifiers and infusions (change the next carrier, or the caster when none follows), multicast (more carriers per cast), triggers (the next cast becomes the payload) and copies (the card before it, or the staff's last spell, once more). Reading wraps around the staff. Every arrangement is legal and does something; there is no complexity budget. Two copies of a card merge into a stronger level of it at a Spellmerger, for coins (the owner, 2026-12-02). |
| Relics | Passives found in runs, some altering how cards behave. |

Starting cards: carriers (bolt, beam, rune, dash, teleport, swap, wall, swing, hammer (the slam until 2026-12-18), portal: the owner, 2026-11-05; the familiar removed 2026-12-04, its place taken by the Staff Souls sigil; the decoy removed 2026-12-17, its place taken by the Totem and Taunt modifiers), modifiers (split, pierce, homing, chain, bigger, faster, shield, blast, hold, recoil, bounce, echo, linger, heavy, siphon, overcharge, sticky, magnet, ghost, spiral, mirror, growth, sniper, reach, return, slow, arc, possess, deflect, pull, penta: the owner, 2026-11-05; nova, skyfall and orbit, 2026-11-09, which replaced the nova, rain and orbit carriers; barrier, 2026-11-12; totem and taunt, 2026-12-17; fence, 2026-12-24; snip and outbreak, 2027-01-01), infusions (fire, frost, storm, void, lightning, mend; water, 2026-11-16), triggers (on hit, on expire, timer, on block, on kill, on cast, on wall, on hurt, on reaction; on recast; on near, 2026-11-12), multicast (double, triple, burst; scatter and the modifier relay were cut on 2026-12-23, the owner). A new save starts with a core set of them, and of the relics and sigils; the rest are unlocked by blueprints found in runs and built at the hub (the owner, 2026-12-15: "More cards, relics and sigils can be unlocked when blueprints are found"; [docs/milestones/meta-progression.md](milestones/meta-progression.md)). The hub's cheat code still gives every card.

Spell rules (chosen on 2026-10-26, the pivot at C2):

- **Everything hurts everything** (the owner, 2026-10-28): a spell hurts every body it hits, its caster's included. Players' spells hurt each other, and enemies' spells hurt enemies; there is no friendly-fire setting. Teams only decide whom things aim at (the AI, homing), never whom a hit hurts. A ward relic blocks one element's damage to its holder, from any source, while the hit still lands (the owner's decision of 2026-12-02: "if a player wants builds that would otherwise hurt them, they need to look for relics + a matching modifier"; [docs/milestones/run-loop.md](milestones/run-loop.md)). Two relics make what their holder casts pass through a body as if it were not there: the self ward through the holder, the team ward through the other players; nothing else does, and there is still no friendly-fire setting (the owner's decision of 2026-12-03).
- **Every staff has its own mana pool** (the owner, 2026-11-01; was one pool per player): the staff sets its size and regen, a cast pays from its own staff's pool, and sustained spells reserve part of that pool.
- **No build limits** beyond what the engine needs to run; limits are added only when measurements ask for them.
- **Small shots:** a shot is a small core; its cards add its look in layers.
- **The hub is where builds are tried:** a run starts with a starter build each player picks at the hub's Armory (the owner's decision of 2026-12-02: "Staffs. With starter builds. Like melee or ranged. Balance is important."; [docs/milestones/run-loop.md](milestones/run-loop.md)); for trying builds the hub has Play's dash and bolt in the bag, every card and the premade staffs behind the hub's cheat code (the owner, 2026-11-19; the staffs moved off the hub's rack by the owner's decision of 2026-12-03: "The chest code should give the staffs. They should not be in the hub"; [docs/milestones/hub-awakening.md](milestones/hub-awakening.md)), and training dummies (the owner, 2026-11-16: "Remove the sandbox. We have the hub now."). It grows with meta progression: islets joined by bridges of runes, each a place a rescued folk keeps (the owner, 2026-12-15: "Rescue raises it. But the first time a player needs to interact, to raise it in a cool animation."; [docs/milestones/meta-progression.md](milestones/meta-progression.md)).

## No-waiting co-op rules

1. No player controls another player's choices; there is no leader and no shared menu.
2. Menus are per-player (the builder) and never pause the game for others; only the pause menu does (rule 6). A boss's intro is no menu: it offers no choice (rule 7).
3. A chest is rolled per player, each player's own pick; loot in the world (foes' drops) is shared, first come: anyone may take any drop, and nobody waits for anyone to take or leave one (the owner's decision of 2026-12-02, because "Rewards rng makes it difficult to focus on a build"; [docs/milestones/run-loop.md](milestones/run-loop.md)).
4. An unpicked chest carries over as an unspent icon.
5. Shared decisions are made by walking (the door rule).
6. Of the menus only the real pause menu stops the game, and any player can open it. Online (later) it stops nothing: it opens like the builder, for that player only (the owner, 2026-11-04).
7. A boss's intro stops the game for everyone, on every machine, and any player's A moves it on, so nobody waits for one player in particular (the owner, 2026-11-16; [docs/milestones/boss-intro.md](milestones/boss-intro.md)). Besides these, an unplugged gamepad stops the game for everyone until it is back or its seat leaves (the owner, 2026-11-13).

## One game, the same everywhere

Chosen by the owner on 2026-11-04, so online co-op can be added ([docs/milestones/online-ready.md](milestones/online-ready.md)):

- **The same inputs give the same game,** to the bit, on every platform (Linux, Windows, the web). Online co-op will send only the players' inputs.
- **All game logic runs on the simulation's tick,** never on real time, live input, the camera or anything drawn; what is drawn never feeds back into the game.
- **Nobody waits online either:** a slow connection hurts only its own player, never the others (pillar 2).

## What makes it fun

- **Game feel from day 1:** every hit has hit-stop, screen shake, knockback, particles and sound. A step's hits of one spell on one body are one hit, with one of each (the owner, 2026-11-17).
- **Meaningful choices:** a chest is "pick 1 of 3" with trade-offs (the owner, 2026-11-18, raised from 2 by the owner on 2026-11-19; connected biomes decision 17), coins are spent at altars that sell by type, toward a build, and foes' drops lean toward the party's builds (the owner's decision of 2026-12-02, after "Not sure the reward system is even right for this game"; [docs/milestones/run-loop.md](milestones/run-loop.md)); relics add choices, and meta progression adds three: Runedust taken in a run in place of power now (the owner, 2026-12-15: "Does he want to be stronger in the current run or use it to enhance future runs"), pacts (harder runs with richer Runedust piles) and run perks, one of each group at a time (the owner's answers of 2026-12-15: "only one per group can be selected at once"; [docs/milestones/meta-progression.md](milestones/meta-progression.md)).
- **Surprising combos:** components interact across systems; every new component needs at least 2 interesting interactions.
- **Growing power fantasy:** weak at the start, overpowered by the end. Across runs, meta progression adds small permanent boosts (the owner's answer of 2026-12-15: small permanent boosts are allowed, not only variety).
- **Short loops:** about 3 seconds from death to a new run (a little over with the departure's rise into the rune circle: the owner's decision of 2026-12-03). A run has no length limit (the owner, 2026-12-09: "The max run length is NO LONGER a rule"; docs/milestones/open-world.md, decision 15).
- **Fair difficulty:** every attack is telegraphed and every death is understandable.
- **Discovery:** a codex of found reactions, combos and foes whose pages pay a little Runedust, secret interactions, blueprints found in runs, folk rescued who move into the hub, and unlocks through play (the owner's answers of 2026-12-15; [docs/milestones/meta-progression.md](milestones/meta-progression.md)).

Real player feedback outranks Claude's own judgement, and the owner's weekly playtest is the highest-priority input on feel, fun and direction.

## Quality

Professional-looking, very few bugs, genuinely good art, music and gameplay. Quality beats speed everywhere; cut scope, never quality; work that is only "OK" isn't done. Small and excellent beats big and mediocre.

## Art direction (locked)

Chosen on 2026-10-28 (docs/milestones/M2-living-staffs.md): every character is a living staff. A player is a floating staff that points where it aims, with cartoon floating eyes and brows drawn over its grip; its four staffs are four personalities, each with its own head and face, and the player's colour is only on the heads. Enemies are thrown-out staffs with glowing eyes and angry brows. The style N wizard of 2026-10-23 (a narrow dusk robe with a Spark placket, belt and hem, two big tall eyes and no mouth, under a big pointed hat) is now the villain. The rules and golden examples are in docs/STYLE.md and art/kit/golden.json. Spell shots are the one thing that glows (the owner, 2026-10-27): small white-hot cores, long cooling tails and a soft glow in their colour, drawn by the shot shader (docs/milestones/M2-staffs.md, "The look of a shot"). More detailed art (the owner's decision of 2026-11-21, confirmed 2026-11-25): every sprite is redrawn at 64×64 for its 32-unit cell, at the same size on screen, in a 1280×720 picture, in this order: players and enemies, spells and effects, rooms and props, HUD and font; the HUD and the font at 2x detail at the same size on screen (docs/STYLE.md, "The picture and the art's detail").
