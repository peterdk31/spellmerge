# Card audit: does every card earn its place?

The owner, 2026-12-23: "Also please go over each card and make sure it makes sense to have in the game! - check that they make sense and that they a different enough to exist".

All 100 cards in `content/spells/` were looked at: 28 carriers, 48 modifiers, 12 triggers, 8 elements and 4 multicasts. **Nearly all of them are good:** 89 stay as they are. Of the other eleven, two should go and nine need a change of numbers or of a rule. +2 and +3 are close enough to ask about. The owner answered on 2026-12-23 and all of it is done: the next part says what changed and what it measures now. Parts 1 to 3 are the audit as it was asked, with the numbers from before.

## Done (2026-12-23)

The owner's answers, and what each card does now.

| Card | The owner's answer | Now |
| --- | --- | --- |
| Lightning | "The zap should simply just jump to a random valid target in reach! And that could be anyone!" | The arc goes to one body picked at random among all that can be hit within its reach of the charged one: foe, friend or caster. Props are not picked. This replaces the rule of 2026-10-28 |
| Scatter, Relay | Cut | Gone, with the code only they used. A save, a loadout or a replay header that names one still loads: the card is an empty slot (`tests/gameplay/player/test_cut_cards.gd`) |
| Scythe, Javelin | Yes | Damage 2 to 3, and 3 to 4 |
| Overcharge | Yes | Mana ×2 to ×1.5 |
| Lumber | Yes | Wind-down ×1.3 to ×2, which a weapon with no mana cost pays too |
| Slow | Yes | Mana ×1.5 |
| Linger | Yes | Stops for 2 seconds, was 1 |
| Burst | "Change all three" | Each of its two repeats costs half the group's mana, the price +2 asks for a shot. A second Burst pays for the first one's firings too. At least 4 mana, its old price, so a weapon's burst costs what it did |
| Blast | "Change all three" | Mana ×1.5 |
| +2, +3 | Both stay | As they were |

**Before and after**, damage per second and (mana over the ten seconds). The audit's own bench was not kept, so both columns come from one rebuilt from "How it was measured". It gives the audit's numbers again except for groups, whose exact layout is a guess (a Blast bolt does 45 there, 63 in the audit), so compare these columns with each other, not with part 1.

| What | Where | Before | After |
| --- | --- | --- | --- |
| Bolt, for scale | near | 9.5 (95) | 9.5 (95) |
| Lightning bolt | ring | 9.5 (95), 27 to yourself | 11.3 (95), 9 to yourself |
| Lightning bolt | group | 9.0 (95), 27 to yourself | 10.8 (95), 9 to yourself |
| Lightning katana | ring | 12.0 (0), 36 to yourself | 14.9 (0), 7 to yourself |
| Scythe | one foe / ring | 3.2 / 25.6 (0) | 4.8 / 38.4 (0) |
| Javelin | one foe / line | 4.2 / 4.2 (0) | 5.6 / 5.6 (0) |
| Overcharge bolt | near | 19.0 (190) | 19.0 (142) |
| Overcharge rocket | near | 19.6 (196) | 28.0 (210) |
| Lumber bolt | near | 22.5 (206) | 16.5 (151) |
| Lumber katana | near / group | 10.2 / 71.4 (0) | 9.0 / 63.0 (0) |
| Lumber chakram | near / group | 20.7 / 80.1 (0) | 17.1 / 66.6 (0) |
| Slow beam | near | 38.4 (92) | 38.4 (138) |
| Slow saw | group | 43.8 (130) | 43.8 (195) |
| Linger bolt, On Near a bolt | beside the path | 71.0 (190) | 96.0 (190) |
| Linger bolt, alone or with Timer | near, far, group | 9.0 to 9.5 | the same |
| Blast bolt | near / group | 19.0 / 45.0 (95) | 19.0 / 45.0 (142) |
| Burst bolt | near | 27.5 (171) | 27.5 (190) |
| Burst rocket | near / group | 46.2 / 135.8 (198) | 29.4 / 95.9 (196) |
| Burst lob | one foe / group | 21.6 / 86.4 (208) | 14.4 / 57.6 (216) |

- **Lumber** still doubles what a weapon does, and lets it reach a group; it no longer comes close to tripling it. On a bolt it is now behind Overcharge in damage and ahead in reach.
- **Burst** on a dear carrier now runs the staff dry: 7 casts of rockets in ten seconds, where it made 11. It still does nearly twice a plain rocket's damage, for a quarter more mana.
- **Linger** is still a card for payloads beside the path; the longer stop does nothing for the shot itself.

**The enemies and bosses keep their pace.** Slow's price would have left the Fallen Fire unable to cast at all (7.5 mana from a pool of 5). Each of these got it back in its own staff, never in the fight:

- the three Fallen, the shooting dummy, the Tomb Cudgel and the Runekeeper's two last waves: half more mana and half more of it a second;
- the Old Broom: its Sweeps' cooldowns are shorter by the 0.26 s Lumber adds (2.34, 19.74 and 1.88 s for its double Sweep), and the double Sweep's pool pays for Slow. Inside the double Sweep the second Sweep starts 0.26 s later than it did, and the next one 0.26 s sooner;
- the Bound Three: the Flare's embers hang for 2 seconds, so its first Flare comes a second sooner and they fly when they did;
- the Last Mourner needed nothing: its staffs get 200 mana a second and no cast costs more than 92.

The storm enemies' lightning can now zap their own side, as the owner asked.

## 1. What to cut, merge or change

The most certain comes first. Numbers are damage per second and mana is the total over a ten-second test, unless they say otherwise ("How it was measured", below).

**Certain enough to do on a yes**

1. **Lightning: change its rule.** A charged foe zaps *its own* foes, so the arc hits you and your friends, never the enemies beside it. Against a ring, a clump or a line of foes it adds nothing over no element at all (0 more damage with a bolt, beam, pulse or katana). It costs you health instead: about 27 in ten seconds with a bolt at close range, 36 with a katana in a ring, of a wizard's 100. It only pays through its reactions, or when you charge yourself. Nearest card: Void, which adds damage to every hit (11.8 against a bare bolt's 9.5). *Recommendation:* the arc jumps to other enemies when a wizard set the charge, as it did before 2026-10-28. That rule was the owner's own choice, so this is a question, not a fault.
2. **Scatter: cut.** Nearest card: Triple. Both fire three carriers for 4 mana, but Scatter picks random directions: three bolts do 0.5 at range where Triple's do 12.0, and three lobs do 9 to a group where Triple's do 63. On anything without an aim (a pulse) they are identical, 124.8 each. Its one win is three katanas in a ring, 18.6 to 16.2. For "all round me" there is Nova. One thing to weigh: Scatter is rare and Triple very rare, so without it a three-carrier card is harder to find. *Recommendation:* cut, and make Triple rare if that is missed.
3. **Scythe: change.** Nearest card: Flail. The Flail beats it at all it is for: 38.4 to 25.6 in a ring, 7.2 to 3.2 on one foe, and it reaches 52 px to the Scythe's 40. The Scythe is only 0.04 seconds quicker to its first hit. *Recommendation:* damage 2 to 3, which by the numbers ties it with the Flail in a ring (38.4) and leaves it shorter but quicker. Not a cut: the melee pool needs it.
4. **Overcharge: change.** It is very rare, and the poorest buy of the damage cards: twice the damage for twice the mana gives a bolt 1.0 damage per point of mana, the same as with no card, where +2 gives 1.5 and Blast 2.0. Lumber is easier to find and does more: 22.5 to 19.0, with three times the reach. *Recommendation:* make Overcharge cheaper (mana ×1.5).
5. **Lumber: change, with Overcharge.** Its price is mana, and the eight no-mana weapons pay none. A Lumber katana hits from 110 px away and does 71.4 to a group it could not touch before, for 0 mana; a Lumber chakram does 90.0 there, up from 7.8. Reach, Overcharge, +2 and +3 are free on those weapons in the same way, but Lumber gains the most. *Recommendation:* more wind-down on Lumber (×1.3 now), a price a weapon also pays.
6. **Slow: change.** It gives three times the life for no mana. On a carrier that lasts, that is up to three times the damage: a beam goes from 13.4 to 38.4, where Overcharge gives 26.8 for twice the mana. A saw goes from 20.4 to 49.6 on a group. Its text speaks of crawling, so the best use is hidden. *Recommendation:* ask some mana for it (×1.5).

**Less certain**

7. **Relay: cut.** Nearest cards: Fire, Frost and the other elements. It gives the shot the element of whatever it hits, so it needs a shot that lives on after a hit, on a body that has just cast an element. An element card does the same every time, for the same mana (none). *This is judgement from the rule and the card's own tests:* no fair scene for it was measured. The owner chose on 2026-10-28 to keep it for any actor, so it may have a charm the numbers miss. *Recommendation:* cut.
8. **Javelin: change.** Nearest card: Chakram, which does 8.1 to its 4.2 on one foe and 15.6 to its 4.2 along a line, and reaches 88 px to its 64. The Javelin staggers more (0.35 of a foe's mark to 0.25) and shoves harder. *Recommendation:* damage 3 to 4. Not a cut: it is a melee card.
9. **Linger: change.** Nearest card: Slow. It changed no damage alone or with Timer in most scenes. It helps a bit with On Near or Timer against foes beside the path (40.3 to 30.7), where Slow does 72.7. *Recommendation:* a longer stop (one second now).
10. **Burst and Blast: change the price.** Burst fires three times for a flat 4 mana, so the dearer the carrier, the better the deal: a rocket goes from 15.4 to 44.8, lobs on a group from 54.6 to 151. Blast costs nothing and takes a bolt from 9 to 63 on a group; its only price is that it hurts you up close. *Recommendation:* a share of the carrier's mana for each. Play them before changing anything: strong cards are also fun.
11. **+2 and +3: keep both, or merge?** They differ by one shot, and +3 is very rare: 28.5 and 34.0 on one foe, for 190 and 212 mana. The owner asked for both on 2026-11-27, so this is the weakest line here. *Recommendation:* keep both, unless two so alike feel dull to find; then +3 becomes +2 at a higher level.

### If the answer is yes: what else uses them

| Card | Used by | To do with it |
| --- | --- | --- |
| Scatter | No enemy, boss, staff, starter build, relic or deed | Its folder and two combos; `MulticastBase`'s random mode and its code in `core/spells`; `tools/icon_art.py`; the DESIGN.md card list; the tests that use it as an example |
| Relay | No enemy, boss, staff, starter build, relic or deed | Its folder and two combos; `ModifierBase.RULES` and `spell_hits.gd`; `tools/icon_art.py`; the DESIGN.md card list; the tests that use it as an example |
| +3 (if merged) | The Last Mourner, the Frostfire Cascade staff | They would take +2 at the level that gives three |
| Slow | The Old Broom, the Last Mourner, the three Fallen, the Tomb Cudgel, the shooting dummy, the Runekeeper, the Glacier Engine staff | A new price needs their fights checked |
| Lumber | The Old Broom | Agree it with the session reworking the Old Broom's cards |
| Linger | Bound Three | Check its Flare mark |
| Scythe, Javelin, Overcharge | No one | Numbers only |

- **Saves are safe.** A save keeps the ids of cards it has built or found, and an id the game no longer has is kept and ignored (`core/save/save_meta.gd`). A staff skips a card it does not know. A player who paid for a cut card would not get the runedust back.
- **The themed chests are not thinned.** Neither cut is a fire, trigger or melee card.

## 2. All 100 cards

"Nearest" is the card a player would most likely weigh it against. A verdict of *change* or *cut* is explained above.

### Carriers (28)

| Card | What it is for | Nearest | What sets it apart | Verdict |
| --- | --- | --- | --- | --- |
| Atom | The quickest stream of tiny hits | Bolt | 1.3 to a bolt's 9.5 on a 0.2 s staff, 9.0 on a staff with no cooldown. It carries per-hit cards: Siphon pays back more than it costs | keep |
| Beam | Steady damage on one foe while held | Bolt | 13.4 at any range up to 240 px, never missing a still foe | keep |
| Black Hole | Gathering a group | Pool | Pulls foes in and swallows shots; 13.0 to a group | keep |
| Bolt | The plain shot | Beam | The simplest thing to build on | keep |
| Chakram | Melee that hits a line twice | Javelin | Goes out and back: 15.6 on a line | keep |
| Claws | Fast melee with several hits | Katana | Three hits a cast; 4.8 to 4.0 on one foe, but shorter | keep |
| Dash | Getting out, or through | Teleport | It strikes, carries what it hits, and meets walls | keep |
| Field | Holding shots for one volley | Wall | Does no damage of its own; it stores yours | keep |
| Flail | Melee against a crowd | Scythe | 38.4 in a ring, the best of the weapons | keep |
| Hammer | One heavy melee hit | Javelin | The hardest shove away and stagger of the weapons | keep |
| Javelin | A melee lunge along a line | Chakram | Staggers and shoves more; half the damage on one foe, about a quarter on a line | changed |
| Katana | The plain melee weapon | Claws | Widest quick cut: 12.0 in a ring | keep |
| Leap | Getting out, landing hard | Dash | Out of reach in the air; 19.6 to a group where it lands | keep |
| Lob | Hitting a group over walls | Rocket | Goes over foes and walls: 54.6 to a group, nothing up close | keep |
| Pool | Holding ground | Rune | Hits all that stand in it, again and again | keep |
| Portal | Moving shots and bodies | Teleport | Nothing else moves what isn't yours | keep |
| Pulse | Clearing what surrounds you | Flail | 80.0 in a ring for 3 mana, nothing past its edge | keep |
| Rocket | One big burst at range | Lob | Direct, bursts on the first foe; hurts you up close | keep |
| Rune | A trap | Pool | Waits, then one strong hit | keep |
| Saw Disc | Rooms with walls, and lines | Chakram | Follows walls round corners; 19.8 on a line | keep |
| Scythe | A quick spin round you | Flail | Less damage and less reach | changed |
| Spray | Pushing foes back while held | Beam | Little damage (2.9); its use is the push, and wetting or burning many | keep |
| Swap | Trading places | Teleport | Moves a foe as well as you | keep |
| Teleport | Getting out cleanly | Dash | Farther and cheaper (96 px for 20 mana, to 80 for 25), but does not strike on the way | keep |
| Thunderbolt | A big hit at a price | Hammer | 15.6 up close, but 156 to yourself in ten seconds | keep |
| Wall | Cover | Field | The one card that blocks bodies and shots both | keep |
| Whip | Bringing a foe to you | Chakram | The longest weapon; drags what it hits | keep |
| Wisp Swarm | A cloud of small hits near you | Atom | Eight at once, 11.3 up close; asks for Homing | keep |

### Elements (8)

| Card | What it is for | Nearest | What sets it apart | Verdict |
| --- | --- | --- | --- | --- |
| Fire | More damage over time | Void | Burns on after the hit: 18.2 to 9.0 in a small room, 11.4 to 9.5 on one foe | keep |
| Frost | Slowing and freezing | Storm | The one status that stops a foe | keep |
| Lightning | Charging a foe | Void | Its arc hits you, not the foes | changed |
| Mend | Healing | Barrier | The only heal | keep |
| Oil | Preparing the floor | Fire | Stays on the floor, burns long once lit; less damage alone | keep |
| Storm | Shoves into walls | Heavy | Doubles every shove on the foe, whoever makes it | keep |
| Void | More damage from everything | Fire | 11.8 to 9.5 on a bolt, and it helps your friends' hits too | keep |
| Water | Setting up reactions | Frost | Weaker alone; reacts with every other status | keep |

### Multicasts (4)

| Card | What it is for | Nearest | What sets it apart | Verdict |
| --- | --- | --- | --- | --- |
| Double | Two carriers in one cast, or in one payload | Triple | Adds no damage by itself (11.0 to 11.5); its use is what it holds together | keep |
| Triple | The same with three | Double | The largest payload of different carriers | keep |
| Burst | The next group three times | Echo | Quick, at full strength | changed |
| Scatter | Three carriers at random | Triple | Only that it can't be aimed | cut (done) |

### Triggers (12)

| Card | What it is for | Nearest | What sets it apart | Verdict |
| --- | --- | --- | --- | --- |
| On Any Cast | One staff answering all your others | On Cast | Hears every staff you hold | keep |
| On Block | Payback for a blocked shot | On Hurt | Needs Shield or another block; fires where the shot was stopped | keep |
| On Cast | A second spell from where you stand | Double | Fires a second carrier with no extra wind-down: 16.7 to Double's 11.7 (bolt and pulse) | keep |
| On Expire | A spell where a shot, swing or move ends | On Wall | Works in open space | keep |
| On Hit | A spell where the shot lands | On Kill | The plain one: 30.6 to a group with a pulse, to 9.0 without | keep |
| On Hurt | Payback when hurt | On Block | Fires from you, with no block needed | keep |
| On Kill | Chains through weak foes | On Hit | Only on a kill, so only good against many | keep |
| On Near | A mine, or a shot that needn't hit | Timer | Aims itself at the foe that comes near | keep |
| On Reaction | A prize for mixing elements | On Hit | Needs two elements | keep |
| On Recast | A spell when you say so | Timer | The only one set off by hand | keep |
| On Wall | A spell at a wall | On Expire | Fires at each bounce, and on a dash into a wall | keep |
| Timer | A spell over and over in flight | On Near | Steady; best on what lasts | keep |

### Modifiers (48)

| Card | What it is for | Nearest | What sets it apart | Verdict |
| --- | --- | --- | --- | --- |
| Barrier | Protecting a friend | Mend | Before the hurt, not after | keep |
| Bigger | Hitting wider | Growth | Wide from the start, and stronger: 10.4 on foes beside the path, to Growth's 7.0 | keep |
| Blast | A burst at the end of a shot | Spill | Damage all round, you too | changed |
| Bounce | Shots off walls | Ghost | Uses walls instead of ignoring them | keep |
| Chain | Jumping between foes | Pierce | Finds foes off the line: 17.6 in a room to Pierce's 8.1 | keep |
| Charge | One big hit | Overcharge | Nearly a bolt's damage for a fifth of the mana (20 to 95), in rare hits | keep |
| Curl | Shooting round a corner | Spiral | Hits foes to the side (7.0), and misses those ahead | keep |
| Deflect | Turning shots back | Shield | Sends the shot back as yours | keep |
| Echo | A second, half-strength shot | Burst | Half as much again for no mana; very rare | keep |
| Faster | Hitting moving foes | Homing | 4.2 to 3.0 on a moving foe, keeping your aim | keep |
| Faster Casting | More casts | Overcharge | 13.0 to 9.5, for more mana | keep |
| Ghost | Shooting through walls | Bounce | The only way through a wall in flight | keep |
| Growth | Hitting wider far away | Bigger | Grows with distance and costs no speed | keep |
| Heavy | Shoving hard | Jolt | Moves a foe; into a wall, it hurts | keep |
| Hold | Keeping a spell going | Slow | One price for as long as you like | keep |
| Homing | Not having to aim | Second Look | 8.1 to 3.0 on a moving foe | keep |
| Jolt | Breaking a foe's cast | Heavy | Staggers without moving the foe | keep |
| Linger | A stop in mid-air | Slow | A stop, then normal speed; a small gain | changed |
| Lumber | Reach and a hard hit | Overcharge | More damage and three times the reach | changed |
| Magnet | Pulling foes to the path | Black Hole | Turns any lasting shot into a gatherer: a pool on a group does 63 to 9 | keep |
| Mirror | Hitting behind you | Nova | Two ways for no mana; very rare | keep |
| Nova | Hitting all round | Penta | 16.8 in a ring with a bolt, for 80 mana | keep |
| Orbit | A spell that guards you | Hold | Circles you; a beam does 66.0 in a ring | keep |
| Overcharge | Twice the damage | Lumber | Only that it slows nothing | changed |
| Penta | Five shots into the middle | Nova | Aimed inward, so best round something: a payload's bolts do 18.0 on one foe to Nova's 7.0. Cast plainly, it hurts you | keep |
| Pierce | Hitting a line | Chain | Keeps its aim and nearly all its damage: 8.6 to Chain's 7.6 on one foe | keep |
| Plow | Carrying foes into a wall | Heavy | Holds them in front: 32.0 on a line | keep |
| +2 | Two more shots | +3 | One shot fewer, less mana | keep |
| +3 | Three more shots | +2 | One more shot, and rarer (item 11) | keep |
| Point Blank | Setting off a payload at your side | On Cast | Ends the shot at once; bare, it is worth nothing | keep |
| Possess | Borrowing an enemy | Taunt | Nothing else does it | keep |
| Pull | Hooking yourself to a target | Whip | Moves you, not the foe | keep |
| Reach | Going farther | Lumber | Farther and nothing else, for little mana | keep |
| Recoil | Moving by shooting | Dash | A step back for free on any staff | keep |
| Relay | Borrowing an element | Fire | Needs a target that has one | cut (done) |
| Return | Hitting on the way back | Bounce | Two passes for piercing shots: 9.9 to 6.3 beside the path | keep |
| Second Look | A second chance to hit | Homing | Flies true, then turns: 8.5 on a moving foe | keep |
| Shield | Blocking a shot | Deflect | Stops one shot for no mana | keep |
| Siphon | Mana back | Faster Casting | The only card that gives mana | keep |
| Skyfall | Striking from above | Lob | Ignores what stands between; for payloads, as cast plainly it lands on you | keep |
| Slow | Making things last | Hold | Three times the life, free | changed |
| Sniper | Steadying a wild staff | Homing | Nothing on a steady staff; 9.0 to 3.0 at 200 px on one with 10° of spread | keep |
| Spill | A wide wet or burning splash | Blast | Spreads the element, not damage | keep |
| Spiral | Covering a wider path | Growth | Weaves: with Pierce, 16.2 to 6.3 beside the path | keep |
| Sticky | A bomb on a foe | On Hit | The shot lives on, on the foe: with On Near, 93 to 9 on a group | keep |
| Taunt | Drawing foes away | Possess | A decoy from anything that stays | keep |
| Totem | A second caster | Burst | Fires by itself for 4 seconds: 42.5 to 9.5 with a bolt, for 200 mana to 95 | keep |
| Zap | Extra hits near the path | Chain | Needs no hit first: 11.8 to 5.5 beside the path | keep |

## 3. Gaps

- **Foes that move.** Most shots lose two thirds of their damage on a strafing foe (a bolt does 3.0 instead of 9.0). Only Homing, Second Look and Faster are for that.
- **Mana back.** Siphon is the only card that gives any.
- **Playing together.** Mend and Barrier are the only cards made for helping a friend.
- **Multicasts.** Without Scatter there are three, and two of those (Double and Triple) differ only in how many they hold.

## How it was measured

- **Measured:** damage, reach, mana, self-damage and stagger. Each card was played in the test arena for ten seconds of held fire, on one and the same staff (0.2 s cooldown, 3° spread, 100 mana, 12 mana back a second), with only the card swapped. There were ten layouts: one foe near, far, moving or off to the side; a ring of eight at 44 px; a group of seven at 100 px; a line of four; pairs beside the path; and a small room. Every carrier was played alone, and every modifier and element on ten carriers. The cards that looked alike were then played on more.
- **What that misses:** foes in the arena stand still unless a scene moves them, and they never fight back. So shields, wards, escapes, taunts and the triggers that need an enemy's attack were judged by what they do, not by a number. A dash's pass was only counted where it landed.
- **Judgement:** what a card is for, its nearest card, the gaps, and every recommendation. The suggested new numbers were not played.
- **Only playing can tell:** how the weapons feel beside each other (Katana and Claws, Hammer and Javelin); whether Linger, Point Blank, Recoil and Sniper are fun to find; and whether Burst, Blast and Totem are too strong or just good.

## Fixed along with this audit

Four descriptions said something the card does not do. The cards are unchanged; each text now has a test.

| Card | It said | It does |
| --- | --- | --- |
| Lightning | It zaps "the others near" | It zapped the charged foe's own foes: you (anyone near since the same day, above) |
| Beam | It burns "everything on its line" | It stops at the first foe |
| Pierce | It goes through "a couple of foes" | One card goes through one |
| On Expire | It casts "where the shot ends" | Not when a foe stops the shot |
