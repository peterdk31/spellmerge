# Parts for each staff: one weapon, four ways to fight

**Status (2026-12-31): a plan, nothing built.** The owner asked for it on 2026-12-31. What the owner said is under "The owner's answers"; everything else is Claude's proposal, the owner's to overturn. The open questions are at the end.

In one paragraph: a **part** is fitted to one staff and changes how your hands use it. The biggest is the **grip**: it turns whatever weapon the staff holds into a heavy, a flowing, a timed or an unstoppable one. A **foot** changes where you end up. A **band** makes the staff act by itself or with your other staffs; today's sigils become bands. So a Katana has no way of fighting of its own: you build it.

## The owner's answers (2026-12-31)

- Asked for: "I think we need to be clear on WHY a player should choose melee over ranged. And why he should choose eg. Whip or javelin over katana. I just don't see them as doing something differently enough atm". And: "Maybe we could implement some other mechanics that makes melee better. Gear?"
- Chosen: **parts for each staff.** Turned down for it: melee relics in today's slots, body armour with weight, no gear.
- Refused as the reason for melee: hits build a shield; foes knocked into walls, pits and each other; a struck foe takes more damage from all; hits fill your mana. Passed over: interrupting and controlling foes, momentum, simply the most damage.
- Refused as rules of single weapons: Katana cuts shots, Whip pulls you to heavy foes, Javelin doubles after a dash, Claws stronger on one foe, Hammer stuns, Scythe spins again on a kill, Flail speeds up, Chakram stronger when caught.
- Why they were refused: **"Too fixed"** (what a weapon does should come from how the player builds it) and **"Too small"** (weapons should look, move and fight in far more different ways). Not picked: too passive, too complicated.
- What feels best about melee elsewhere, all four picked: **weight, speed and flow, timing, being unstoppable.**
- "Please also look at melee weapons from other games and see if we can get inspiration from those."
- The day before: "I take too many hits", "It doesn't grow", "Hard to reach foes". A Nova set off by your own melee hit still hurts you. A Hammer hits "only the head".

**What I take from the refusals (a guess beyond those two words):** each was a bonus for something the player already did. None gave the hands anything new to do. So the test for every part here is: *does the player's thumb do something else?* If a part only makes a number bigger, it is cut.

## 1. What a part is

**"A part changes how you use one staff."**

| | It answers | Works on | Example |
| --- | --- | --- | --- |
| Card | What comes out? | the next spell in its staff | Fire, Katana |
| **Part** | How do I use this staff? | the one staff it is fitted to | hold to raise the weapon, let go to drop it |
| Relic | What is different about me? | you and all four staffs | your own spells can't hit you |

A sigil is already an item put on a whole staff, so a part beside it would be a fourth kind of the same thing. **What gives way:** sigils stop being a kind of their own and become the parts of one place, the band. The powers of [kept-staffs.md](https://github.com/peterdk31/spellmerge/pull/1969) are never built as something separate either (section 5).

Two limits keep the kinds apart:

- A part never adds what a card adds (more shots, an element, damage).
- A part's sentence names something you do or a spot on the floor: hold, let go, walk, where you stood. The ten sigils are the one exception: they keep their rules as they are.

## 2. The places on a staff

| Place | It is about | On the staff |
| --- | --- | --- |
| **Grip** | how the button works and how the weapon moves | a wide wrapping round the middle |
| **Foot** | where you, or the staff, end up | the lower end |
| **Band** | what the staff does by itself or with your other staffs | a ring with a gem under the head |

- **Every staff has all three,** empty at first. Nothing to unlock, nothing to compare.
- **One part a place.** A staff holds three sigils today, so two sigils on one staff goes away (question 3).
- **Moving a part is free,** in the menu, at any time, as cards and sigils are. The staff then rests for 2 seconds, so nobody swaps grips in the middle of a blow.
- **The builder says what a part does with these cards** (mockup 3). A melee grip on a staff with no melee card does nothing, and the builder says so. On a staff that also holds other spells, the grip works for the melee ones.
- **How it looks:** drawn over the staff's own art, with the head and wood left as they are: cloth, leather, iron, never machinery. The grip also stays on the weapon the staff turns into, so other players can see how you fight.

## 3. How parts answer the question

**Why melee?** With a ranged staff, the attack is one button and staying alive is another staff. With a melee grip **one button is both**: you dash through, turn the blow aside, walk on through it, or finish it first. That frees a staff for something else. It is a reason made of play, not of a bonus. Melee is still the riskier way.

**Why this weapon?** Three layers, each something the player chose:

1. The **weapon** gives the shape: where it hits, how far, how big (section 6).
2. The **grip** gives the way of fighting.
3. The **cards** give what each hit sets off, as today.

### The four ways

| Way | Grip | What your thumb does |
| --- | --- | --- |
| Weight | Giant's Grip | Hold. The weapon rises and grows. Walk it into place. Let go. |
| Speed and flow | Dancer's Grip | Tap, tap, tap, steering each dash with the stick. |
| Timing | Duelist's Grip | Mostly wait. Press as the blow lands. |
| Unstoppable | Whirling Grip | Hold, and walk through everybody. |

### Five worked builds

The Katana is built twice, to show that the way comes from the build. All the card lists were tried in the game's own compiler: nothing on them is wasted.

**1. Katana, flow.** *Dancer's Grip, Ghost Foot.* `fire, on expire, katana, pulse`
You go in at once. Each tap dashes you one and a half cells the way you walk, through the enemies, cutting as you pass. Where each dash began, a pale ghost of you stays and sends out the pulse. After three you are out on the other side, take a breath and pick the next line. You are never where you were, and you never stand still.

**2. Katana, timing.** *Duelist's Grip, Laden Band.* `jolt, katana`, and on another staff `overcharge, rocket`
You walk up slowly and hold your nerve. On the way you load the rocket into the blade: hold the Katana, which neither swings nor guards, and press the other staff. An enemy winds up; you press as it lands. The blow is turned aside, your cut answers by itself, and the rocket goes off with it. Nobody attacking? A press is a plain, slow swing. Press too early and you stand open. Same weapon, same three cells of floor, another game.

**3. Javelin, weight.** *Giant's Grip, Leaping Foot.* `bigger, frost, blast, javelin`
You circle the fight with a spear twice your size over your head, at half pace. A mark on the floor shows where it will land. You wait until four of them stand on it, let go, leap, and come down point first in a burst of frost. Then you need a moment to pull it out. Few blows in a fight, and everybody in the room sees each one.

**4. Whip, unstoppable.** *Whirling Grip, Leash Band.* `lightning, reach, pierce, whip`, and on another staff `nova, bolt`
You hold the button and the lash goes round you in a wide ring. It hits at the ring, not beside you, so you walk to keep the enemies on it. (While it whirls, the Whip does not pull: it would drag them inside the ring.) The last one hit stays tied to the lash: press the other staff and the nova opens **there**, three cells from you. You are the middle of a storm, steering it with your feet, until the mana runs out.

**5. Bolt, ranged.** *Bow Grip, Anchor Foot.* `bounce, pierce, plus two, bolt`
From behind a pillar you hold the button. A mark stays at your feet and shots gather on the string. You step out, line them up along the wall, let go: they all fly at once, and you are back behind the pillar.

| Build | Button | Where you are | Looks at | Risk |
| --- | --- | --- | --- | --- |
| Katana, flow | taps in threes | through and out | the gap behind them | the third dash ends among them |
| Katana, timing | one press, late | in front of one | its wind-up | pressing early |
| Javelin, weight | long hold, one release | circling, then in | the crowd's shape | slow, and stopped while it is up |
| Whip, unstoppable | held down | in the middle | the distance to the ring | the mana, and who gets inside |
| Bolt, ranged | hold and release | behind cover, out, back | the line of the wall | caught out in the open |

**Can parts do this alone? Not quite.** They give the ways of fighting. Three more things are needed:

- **The weapons must start further apart** (section 6), or a Javelin and a Katana with the same grip are too alike.
- **A grip from the first minute.** If the first one comes in room five, the first four rooms feel as they do today. So the Brawler picks one of the four at its stand (question 2).
- **Weight for the eye and ear:** the pause at a hit, the shake, the sound and how far an enemy reels, by grip. That is work in each grip's own step, not an extra at the end.

## 4. The first list

Thirteen, on purpose not more. "To the eye and hand" says how big the change is. Cost: M is about one PR, L two or three. **Bold** ones are the six to build first.

| Part | What it says | Way of playing | Trade-off | The danger | To the eye and hand | Cost |
| --- | --- | --- | --- | --- | --- | --- |
| *Grips, melee* | | | | | | |
| **Giant's Grip** | Hold: your weapon rises and grows. Let go: it falls. | weight | Half pace while it is up; a hit can stop you | One blow clears every room. It grows to twice its size, no more | Huge: a weapon as tall as a doorway, a new rhythm | L |
| **Dancer's Grip** | Each swing is a dash the way you walk, through enemies. Three, then a breath. | flow | You can't swing and stay; you may land badly | Free travel. It stops at walls and edges, and the breath is long with no enemy near | Huge: you are never still | M |
| **Duelist's Grip** | Press as a blow lands to turn it aside and strike back. Any other press is a slow swing. | timing | A press at the wrong time leaves you open for half a second | Standing in a hail of shots. One press turns one blow or shot | Huge in the hand, medium to the eye | L |
| **Whirling Grip** | Hold: your weapon goes round while you walk. Nothing pushes or stops you. | unstoppable | Uses mana while it turns, and each hit you take uses more. With none left you stop, dizzy, for a second | Never stopping. No mana comes back while it turns | Huge: a ring of steel that walks | L |
| Thrower's Grip | Your weapon flies and stands where it lands. Press again and you fly to it. | flow, weight | Until you fetch it the staff has nothing to cast | Escaping for free. Eight cells at most, in sight, and back in the hand after 4 seconds | Huge: the weapon leaves you | L |
| *Grips, ranged* | | | | | | |
| **Bow Grip** | Hold: your shots wait on the string, up to five. Let go: they all fly. | ambush | Nothing flies while you draw | Five heavy shots at once. Each is paid for as it is drawn | Large: a fan of shots round your head | M |
| Guiding Grip | Hold: your last shot turns where you aim. | steering | You can't cast this staff meanwhile | Fighting from out of sight. The shot must be in your room | Large: you fly the shot | M |
| *Feet* | | | | | | |
| **Anchor Foot** | Hold: a mark stays where you stood. Let go: you are back on it. | hit and leave | Enemies see the mark, and may wait there | A free way out. Three seconds at most, then a rest of three | Large: a line of light back to the mark | M |
| Ghost Foot | A ghost stays where your cast began. It casts what the spell sets off. | leaving things behind | What goes off is no longer where you hit | Too many ghosts. Four at most | Large: pale copies of you behind you | M |
| Leaping Foot | You leap to where you aim, and the cast goes off as you land. | leap attacks | Once in the air you can't turn | Leaping over all danger. You can be hit in the air, and three cells is the most | Large: every cast is a jump | M |
| Standing Foot | Press: the staff stands there and casts by itself until you fetch it. | crossfire | You have three staffs meanwhile | Winning from the doorway. It pays its own mana, and enemies attack it | Large: a staff of yours fights alone | M |
| *Bands* | | | | | | |
| Laden Band | Hold this staff and press another: its spell waits in the weapon for the next hit. | spells in a blade | The spell is lost if you don't hit within 6 seconds | One great load. One spell at a time, paid in full | Large: the weapon burns with the other spell | M |
| Leash Band | The last enemy you hit is tied to you. Your other staffs cast from there. | casting through an enemy | It snaps if they get too far | Casting out of sight. Four cells, in sight, 4 seconds | Large: a cord of light, spells out of the enemy | M |

And the ten sigils of today, unchanged, as bands.

**How they help melee's three troubles.** *Too many hits:* each melee grip is a different answer to a blow. *Doesn't grow:* Laden Band and Leash Band let every good spell you find also serve your weapon. *Hard to reach foes:* Dancer's, Thrower's and Leaping Foot.

**A Nova from your own hit still hurts you.** The rule stays. Ghost Foot and Leash Band only move where it opens, so distance can save you, not an exception. What you load with Laden Band goes off at the enemy, close to you.

**How near these come to what was refused:**

| Part | Near to | The difference |
| --- | --- | --- |
| Duelist's Grip | Katana cuts shots; interrupting foes | Any weapon, by the player's choice; a press at the right time, not something the blade does. It answers your later pick, "timing" |
| Whirling Grip | Hits build a shield | You store nothing. Being hit costs you mana |
| Thrower's Grip | Whip pulls you to heavy foes; Javelin doubles after a dash | You go to your weapon, not to an enemy, and the next blow is an ordinary one |
| Dancer's Grip | Momentum | No bonus for speed or for a long chain |
| Leash Band | Controlling foes; a struck foe takes more damage | The enemy walks freely and takes ordinary damage |

If one of them still feels like the old idea, cut it: none needs another.

**What works on what.** The four melee grips work on all eight weapons. Thrower's works on the solid ones: Katana, Javelin, Hammer, Scythe. All feet but Leaping need a hold or a payload to do much, and the builder says so. Where a grip and a foot both use "let go", the grip goes first: the blow falls, then you are back on your mark.

## 5. Finding and fitting them

| Where | How often (first numbers, to be tuned) |
| --- | --- |
| The Brawler's stand in the hub | One of the four melee grips, picked with the build |
| Every other build | The first chest of the run offers a part, as it offers a sigil today |
| A melee door | One of its three choices is a melee grip |
| A mini boss | One of its three choices is a part, always |
| A staff found | A rare one has a part on it 1 time in 3, a very rare one 2 in 3, a fabled one always |
| Each shop | Today's sigil spot sells parts: one always a grip or a foot, 60 to 120 coins |

By my estimate that is five to seven parts taken in a full run, enough for two staffs well fitted.

- **The shop is the way to aim for one.** About 1000 coins go unspent today ([build-steering.md](build-steering.md)). A part costs more than a plain card and less than the dearest merged ones, and the altar can be rerolled for coins.
- **What is offered fits what you hold,** as loot already leans toward your build (`LootLean`): a melee grip only while someone in the party holds a melee card, and no part twice before you have had a choice of the others.
- **Fitting:** in the builder, with the staff itself drawn beside its cards (mockup 3), or straight from the chest: "Take and fit on RT". Equipment's three sigil sockets become the three places. Each player does it in their own panel. **The game never pauses and nobody waits.** At a shop first come, first served; a chest is each player's own.
- **Lost with the run,** as cards and relics are. New parts are unlocked by blueprints as other things are; the four melee grips are open from the start.

**Kept staffs (PR #1969, put off by the owner).** Parts don't need it. If the owner takes it up again, **a part takes the power's place**: you take home a staff with one part on it and three cards. The hub's rack and the rules for what goes home stay as planned there; its twelve powers and the joining of two staffs are no longer needed, since parts can be moved. Several of its ideas live on here (Afterimage in Ghost Foot, Stand-In in Standing Foot).

## 6. What must change in the weapons themselves

Today, on the cards:

| | Reach | Wind-up, strike and rest | Shape |
| --- | --- | --- | --- |
| Katana | 1.5 cells | 0.36 s | an arc in front |
| Javelin | 1.75 cells | 0.62 s | a line |
| Whip | 3 cells | 0.68 s | a line, the first enemy on it |

Three quick hits, each over in less than 0.7 seconds. From above they feel alike, and you stand and walk the same with all three. The proposal changes their **body**, not their rules: size, pace, how it moves, what it does to your walk.

| Weapon | Where it should start from | What changes | Cost |
| --- | --- | --- | --- |
| **Katana** | *Close and quick; your feet stay free.* | Three different cuts in a row (from the left, from the right, straight down), each with its own look and sound, at full walking pace. Reach as today | M: the cuts turn already, two new strikes, no new hit shape |
| **Javelin** | *Long, narrow and planted.* | Twice today's reach, a shaft you can see. Your feet stand still while it is out, and it takes a moment to draw back. You keep enemies at its point | S to M: its numbers, a longer drawing, a hold on the walk |
| **Whip** | *Far and curved; weak up close.* | A lash that lives for a third of a second and bends as you turn your aim, so you draw it round a pillar or across a crowd. It hits along its outer half; whoever stands beside you is missed | L: the hit follows a moving curve, and a kernel may have to follow |
| All eight | *A hit you can feel.* | The pause, shake, sound and how far an enemy reels set for each weapon, not one for all | M |
| The other five | | Left alone until the three are played | |

- **The Whip already pulls** the first enemy it hits. That stays. Whether it still fits a lash that hits several is to be tried in the step.
- **Enemies hold these weapons too.** Their reach and pace must stay as they are now, or their warnings lie. #1972 gives a card a damage of its own for enemies; reach and pace need the same.
- **After #1972.** It changes the same cards' damage, so this waits until it is merged.
- **"Too fixed"?** This is the part of the plan nearest to what you refused: feet that stand still and a lash that misses whoever is close belong to one weapon, whatever you build. I propose them because they are shape and pace, not a bonus, and because a grip can overrule them: a Javelin with a Dancer's Grip does move, a Whip with a Giant's Grip falls along its whole length. It is yours to decide (question 5).

If only one can be done, do the Javelin: it is cheap, and it shows at once whether body changes are worth it.

## 7. What other games taught

Searched on 2026-12-31. A link marks what a source says; *(m)* is from Claude's memory, not looked up. Only ideas of play are taken: no names, looks or moves.

| Game | What the player does differently | Why it feels so | For us |
| --- | --- | --- | --- |
| Hades | A form of its spear throws it, then [charges you to where it landed](https://www.gamepur.com/guides/the-best-weapons-for-each-playstyle-in-hades). A form of its sword is [slower, with a protecting field round you](https://www.inverse.com/gaming/hades-excalibur-how-to-unlock-aspect-of-arthur) | One weapon, forms that play apart | The heart of this plan; Thrower's Grip |
| Nioh | One weapon held in [three stances](https://nioh2.wiki.fextralife.com/Stances): high is slow and strong, low is quick and good for dodging | The stance is chosen, not the weapon's | The grip as a way of holding |
| Bloodborne | Weapons [change shape](https://bloodborne.wiki.fextralife.com/Trick+Weapons), and each shape asks for another approach | A big, loud change you see | Change the shape, not the number |
| Monster Hunter | Great sword: [read the enemy, then one big hit](https://game8.co/games/Monster-Hunter-Wilds/archives/481586). Dual blades: [no real guard, only movement](https://game8.co/games/Monster-Hunter-Wilds/archives/482305) | Commitment: you can't take a swing back *(m)* | Giant's Grip; the planted Javelin |
| Sekiro | [Deflect just before the blow lands](https://www.pushsquare.com/news/2019/03/guide_sekiro_shadows_die_twice_combat_-_posture_deflections_shinobi_prosthetic_and_stealth); the timing is [generous, and a miss becomes a guard](https://www.superjumpmagazine.com/the-art-and-science-of-sekiros-combat/) | A sharp sound, a clear answer | Duelist's Grip: a kind window |
| Furi | Seen from above: slash, shoot, dodge and parry, [most stronger when held](https://itch.io/blog/772886/game-analysis-of-core-systems-furi) | Few buttons, each with a held form | Hold and release on one button |
| Hyper Light Drifter | Seen from above: [dash in, one slash, dash out](https://www.pcgamer.com/hyper-light-drifter-is-a-beautiful-high-octane-brawler) | Skill is where you go, not long combos | Dancer's Grip |
| God of War (2018) | An axe thrown and called back. The hit [stops for a moment](https://blog.playstation.com/2022/10/04/game-developers-explain-what-makes-god-of-war-2018s-combat-tick/), and the [call, flight and catch each have a rumble](https://powerup-gaming.com/2018/05/03/recalling-leviathan-axe-god-of-war) | Weight is made of pauses, sound and rumble | A feel for each grip |
| Diablo IV | One build [spins and walks](https://www.gameskinny.com/tips/diablo-4-best-barbarian-build-guide/) for as long as its anger lasts; another smashes *(m)* | Fuel, not a wait, ends it | Whirling Grip on mana |
| Curse of the Dead Gods | Seen from above: spears [hit hardest at the tip](https://curseofthedeadgods.gamepedia.com/File:COTDG-Icon-BarbedJavelin.png); a hammer's held blow is a spinning lunge | Distance is the weapon's skill | The Javelin's and the Whip's bodies |
| Dead Cells | Weapons with [a condition each for a stronger hit](https://deadcells.wiki.gg/wiki/Swift_Sword) | You play to the condition | **Not taken:** a fixed rule a weapon, just what the owner refused |

**By the owner's four ways.** *Weight:* Monster Hunter, God of War. *Speed and flow:* Hyper Light Drifter, Hades. *Timing:* Sekiro, Furi. *Unstoppable:* Diablo IV.

**What does not carry over:**

- **Long combos from two or three buttons.** Each of our four buttons is a staff. So: tap, hold and let go, nothing more.
- **Stances changed in the fight.** It needs a button we don't have. Changing staff is our stance change: two staffs, two grips.
- **Slow motion or a stopped game** for one player's perfect moment. Four play at once. The pause at a hit must stay as short as today's.
- **A stamina bar.** Each staff's mana does that job.
- **High and low blows,** which nobody can read from above.

## 8. Balance and enemies

- **Elites and bosses keep their sigils** (bands) as today. They use no grips or feet at first: one rolled on an elite's staff does nothing for the elite, and drops with the staff if it drops. Later (step 9) an elite may use Giant's or Whirling, the two that warn by themselves. The dance and the turned blow are hard to answer fairly.
- **Bosses:** a turned blow is turned, but a boss does not stagger from it more than from any hit. Beams, pools and floors on fire can't be turned.
- **Do the ways differ?** A test nobody has yet: from a recorded fight, count what the hands did (presses a second, share of time held, distance walked, distance to the nearest enemy). Two grips on the same weapon must differ clearly in at least two of the four. If they don't, the part is too small.
- **Strength:** the bots of #1972 (`tests/bots/build_fights.gd`) learn to hold, let go and press in time, and play each grip in the same fights. A grip should land within 25% of the others in time to clear, and no melee grip should lose more health than the bare weapon.
- **Bots can't judge Duelist's Grip:** they press perfectly. Give them a person's delay, and trust the owner's playtest.
- **Together:** co-op uses nothing special. Everything still hurts everybody, a whirling friend too.

## 9. How it fits the engine

| Part of the engine | What it needs |
| --- | --- |
| **Content** | One folder a part, `content/parts/<id>/`: its `.tres`, icon, `assets.json`, test. A base class in `core/base`, with its place. Sigils stay where they are and are read as bands |
| **On the staff** | `ItemStack` gets a grip and a foot, by id, beside `sigils`; a new row in `ItemKinds` |
| **What a grip is** | A small script between the button and `Caster.cast`: it is told pressed, held, let go, the stick and the time, and says when to cast and how. As active relics' effects are scripts of their own (`gameplay/actor/uses/`), grips and feet are too. `Caster` knows no part by name |
| **Reused** | A cast that leaves from another place (`Spells.stand_staff`), the mover's dashes and leaps, a weapon's size and reach (`scale_reach`), staff forms and poses. Relics' `CardGraft` and `CardChange` do **not** fit: they change cards, and that is a relic's work |
| **New** | Turning a blow aside (Combat has guards against shots, none against blows), a body that can't be pushed or interrupted for a while, casts that wait on the string |
| **State** | What a part counts (how long raised, which dash, what is loaded) is ordinary state on the body: snapshots, hashes and the determinism tests cover it. No clock or dice of its own |
| **Input** | Unchanged. Pressed and held are in each `InputFrame` already, so letting go is known, and online needs nothing new |
| **Menu** | Two commands, to put a part on and take one off, at the end of `InputFrame.COMMAND_NAMES` |
| **Start, saves, replays** | A new last section in `PlayerLoadout`; older saved runs still load. The replay's format number goes up by one |
| **Native kernels** | None for the parts. Only the Whip's curve (section 6) may need one, mirrored to the bit |
| **Souls and Copycat** | A soul casts plainly, without the grip. A copied spell uses the grip if it is a melee one |

## 10. Two shapes of the whole idea

**A. Three places (recommended).** Grip, foot and band, as above. The parts combine: a Giant's Grip is one thing, with a Leaping Foot another. Sigils become bands, so the game has cards, parts and relics.

**B. One grip a staff, nothing else.** Eight or nine grips, each carrying the best of the feet inside it (the Giant leaps by itself). Sigils stay as they are. Simpler to learn, one thing to look at, each find is large. But nothing combines, in a game about combining, and sigils and grips are then two kinds of item that sit on a staff.

I honestly doubt which is better: the owner's "too small" speaks for B, the game's first pillar for A. **Both need steps 1 to 3,** the four grips, so choose after playing those. With B the grips would then grow a little (the Giant would leap). My guess is A.

## 11. Build order

Each step is one PR unless it says otherwise.

| Step | What | Playable after it |
| --- | --- | --- |
| 1 | The part, the grip's place, **Dancer's Grip** on all eight weapons, handed out by the hub's cheat code | **The first playable:** one grip in the hub and in a run |
| 2a, 2b, 2c | **Giant's Grip**; **Whirling Grip**; **Duelist's Grip** (side by side; Giant's and Duelist's may take two) | The four ways, to be judged by the owner |
| 3 | The Brawler picks a grip at its stand; the test of what the hands do | Every melee run has a way from the first minute |
| | **The owner plays. A, B or stop?** | |
| 4a, 4b | Sigils become bands, one a staff (4a). Then finding parts in chests, at mini bosses, melee doors and shops, and fitting them in the builder and in Equipment (4b) | A run where you build it |
| 5 | The Javelin's body, then the Katana's (two PRs) | Weapons further apart |
| 6 | The foot's place with **Anchor Foot**; **Bow Grip** (two PRs) | Ranged has parts too |
| 7 | Laden and Leash Band (two PRs) | Worked builds 2 and 5 whole; 4 but for the Whip's new body |
| 8 | The Whip's body; Ghost, Leaping and Standing Foot; Thrower's and Guiding Grip (a PR each) | The whole list |
| 9 | Elites with Giant's or Whirling | |

Steps 1 to 3 are the bet. If the four grips on a plain Katana don't feel like four ways to fight, nothing after them will save it.

## Lines of DESIGN.md that would change

Not edited here; each waits for the owner's yes.

| Line | Proposed |
| --- | --- |
| Build elements | A new row: "Parts: fitted to one staff, they change how it is used: a grip, a foot, a band" |
| "Starting cards" and the unlocks, which name sigils | "sigils" becomes "bands" |
| "there is no separate attack or dodge, only what the player puts in their staffs" | Stays true: "... only the cards and parts the player puts in their staffs" |

## Mockups

Drawn in the game with its own art, palette and font by a throwaway script. The parts and their icons are stand-ins. On the branch `shots/claude/staff-parts-plan`:

1. `parts_1_play.png`: three fitted staffs in a fight: the dancing Katana with the staffs it left behind, the raised Javelin and the mark where it will land, the whirling Whip; below, the staffs with their parts
2. `parts_2_found.png`: parts as found, in a pick of three
3. `parts_3_fitting.png`: fitting a grip in the builder

## Open questions for the owner

1. **Are these four grips the right heart of it?** Giant, Dancer, Duelist, Whirling, each on any weapon. Recommended: yes, build those four first and play them before anything else is decided.
2. **Does the Brawler pick a grip before the run?** Recommended: yes, all four free from the start. The other way, finding the first one in the run, makes it more of a find but leaves the first rooms as they are today.
3. **May sigils become bands, one a staff in place of three?** Recommended: yes, or the game has two kinds of item that sit on a staff. It takes away builds with two sigils on one staff.
4. **Three places, or one grip only (section 10)?** Recommended: three, but answer it after step 3.
5. **May the weapons' bodies change** (a planted, twice as long Javelin; a Whip that bends and misses whoever is close)? These are fixed traits of one weapon, so near to what you refused. Recommended: yes, the Javelin first, and stop there if it feels fixed.
6. **Is Duelist's Grip all right,** though you refused the Katana that cuts shots? Recommended: yes, since any weapon can have it and the player does it.
7. **Do kept staffs carry a part in place of a power,** if you take that plan up again? Recommended: yes.
8. **Are parts lost with the run?** Recommended: yes, as cards are.
