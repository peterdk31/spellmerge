# The Favourite (the King): the last boss

The wizard's own staff, and the only boss that was never thrown out. Look: "B, the King" (docs/BOSS-DESIGN.md, `favourite.king`). Its place in the story, its lines and the ending: [wizards-castle.md](wizards-castle.md). It is built and tried in the wizard's room, lit, from the developer menu only ("The wizard's room", `king_trial`), until the owner opens the castle.

## The fight

**What makes it different: it casts what you just cast.** Every other boss brings its own spells. In the middle of this fight you bring them. The wizard nearest to it arms it, with their last cast, and can choose what that is.

| Phase | Health | What it does | The opening |
| --- | --- | --- | --- |
| 1. Showing Off | 100 to 65% | Plays the four starter staffs, each perfectly, one at a time, in an avenue between two files of guards who never stop | After the Bow and the Curl it shuts its eyes to be admired: 1.4 s, and every hit counts 1.25 times |
| 2. "I Have That One Too" | 65 to 30% | Holds your spell up, pinned to its cloak, then casts it with a fan of its own behind it. Its own figures rise out of the hole in the floor, two voices in one, and go on turning while it makes its next attack | The same after the Copy and the Bow, 1.2 s |
| 3. Undone | 30 to 0% | The curl springs open, half the cloak tears off, plain wood shows. The loose curl whirls, the figures of phase 2 come undone and lie two over one another; no more copying | It stumbles after All of It and the Loose End: 0.8 s, hits count 1.25 times |

**Harder towards the end** (the owner, 2026-12-27, shown that it got gentler as it broke: "His first phase stays as it is. The second and third get denser patterns and faster attacks, so the last phase is the hardest. The fight stays at about two minutes."). (Since 2026-12-29 the first has changed too, below.) What had made it gentle: in the second phase it had one ring, one fan and one blow between copies held to 14 points each, and in the third 6 to 14 shots an attack, slow, light and thrown wide, then 1.2 s of rest. In the air there were 2.7 shots on average in his second phase, 2.4 in his first. Then some 50 to 110 were in the room at any moment of the second and 50 to 190 of the third. The pictures get fuller step by step, and none is as thick as the wizard's after him ([wizard-boss.md](wizard-boss.md)).

**It hits harder, from afar too** (the owner, 2026-12-29: late bosses are "simply not very difficult. And their attacks are very slow and has too much of a delay between attacks", "for a ranged character they are too easy", "bosses should hit harder"; chosen: "Clearly harder"). A far player had nothing to dodge for 89 % of his first phase, lost a fifth of their health in the whole fight, and a typical hit was 2 of 100. Now:

- **0.4 s between two attacks,** and he rests only after his showpieces. In the later phases he plants a figure and goes straight on to a fan while it turns.
- **The Guard of Honour** (new, phase 1) crosses the whole hall, all phase long. Only the narrow strip behind where it sets off is free of it, and his other attacks reach there.
- **What hits hard is large:** a guard, a coin or a gem of a figure takes 7 to 14 of 100, two shots of a fan at once some 20, a hammer, a rune or the loose curl 25 to 28. The Volley and the Curl gain a `bigger`, the Crown's coins and All of It a second one, and the figures' coins and gems, large already, fly half as fast again: they cross the hall sooner, so fewer are in the air than before (44 on average in the second phase and 81 in the third, with four players and nobody shooting back; 53 and 115 before).
- **Nothing limits what one cast may cost** (the owner, 2026-12-29: "Don't add custom limits. Attacks should hurt, and if a player is not positioner correctly they shall pay"): walk into a whole figure and each of its coins hits. Each is seen coming. All of It, whose fan can hit with several shots at once, throws five a fan for that and not seven, each lighter.

**His own numbers, not the place's** (`EnemyBase.own_harm`): damage by place would have made all his hits 1.8 times as hard alike, his copies of your spells and his great blows too. His figures needed five to seven times, his blows a little, the copies nothing. So he stays out of it, and the numbers above are his data's.

**Attacks** (player cards only; no new card is needed):

- **The Guard of Honour** (phase 1, its first, and there all through it): two files of guards, gold above and violet below, march across the hall the same way, rank after rank, for the King. Each file is closed (`broadside plus_three bigger bigger`: less than a wizard fits between two), and between them lies an avenue some 125 px wide. Stay in it: the ranks sway as they march (`spiral`) and the whole guard turns slowly to and fro (`StaffPlant.veers`), so the avenue bends and drifts, and you walk with it. He plays everything else into it. (Until the same day rows from both walls against each other, which five other bosses have.)
- **The Volley** (the Marksman's staff): `plus_three plus_two bigger fire bolt`, a fan at the one it looks at. Step through a gap.
- **The Bow** (the Brawler's): `bigger heavy hammer`, struck along the floor where its head comes down. A king's bow, and it hits. Step aside; the head lies there for a moment.
- **The Runes** (the Stormcaller's until 2026-12-31): a pirouette, and `bigger rune` round you, which bursts into three large bolts. Leave the ring, then the bolts' way.
- **The Curl** (its own): it winds itself tight and lets go, `nova bigger curl bolt`, a ring of bolts that bend. Walk with the bend.
- **The later phases' figures** are bodies, not specks (`StaffBase.throws_orbs`), in two voices: gold coins (`bolt`) and violet gems (`void bolt`), all slow. The staff that casts them stands in the middle of the hole and goes on for some seconds after the King has turned to his next attack (`AttackPlan.plants`, `stays`), so a figure is always turning round one spot everybody can see, and not where he happens to hover (but in No, Thank You, which leaves him himself). **His curl in light lies there** (`StandMarks`, `curl_mark.gdshader`; the owner, 2026-12-28): it winds out of the hole as the staff is planted, horns, gem and studs, turns while anything there still casts, and winds back in when the last figure is over.
- **The Copy** (phase 2, every 7.5 s): the Copycat sigil. It casts the last spell of the closest wizard it can see, and **the Fan** at you after it. Dodge your own spell, then step out of the fan's way.
- **The Ruff** (phase 2): nested rings of 24 coins, each turned on a little, so that their gaps wander; between them **the Pearls**, rings of 8 large gems. Stand in a gap, and walk with it as it wanders.
- **The String of Pearls** (phase 2): eight strings of gems that swing. Stay between two and swing with them.
- **The Crown** (phase 2): a crown of coins that opens, with **its Points**, 8 large gems, between. Go out through the gap it opens to.
- **The Fan** (phase 2, its first, so that a far wizard has something to dodge at once; and after every figure): seven coins at you that fold back to him (`return`). Step aside twice, as they go and as they come.
- **The Bow** (phase 2, near it): the blow of phase 1.
- **No, Thank You** (phase 2): the spell it is offered is harmless. It rolls its eyes, and lets a crown of coins go and a fan after it.
- **The Minuet** (phase 3): two wheels in one, He a ring of 24 coins that turns one way, She a ring of 8 gems that turns the other. Walk round with one and let the other pass.
- **The Ruff, Undone** and **the Crown, Undone** (phase 3): those of phase 2, quicker. The strings of pearls lie over both, in the Ruff in place of its large gems.
- **All of It** (phase 3, its first, and after every figure): one fan after another, folding and unfolding.
- **The Loose End** (phase 3, near it): the loose curl swung as a `flail`, the gem on its end.

## Copying, and odd spells

- It copies cards only: never the staff's numbers, sigils or relics.
- What it holds is seen from across the room, before it is cast: the cards fly over from the wizard it took them from, trailing gold, and hang large on its cloak, for 3 s at least. Its curl takes the colour of their element, more as it winds up.
- Cards that only make sense in your hand are left out of the copy (healing, shields, walls, portals, teleports, totems, souls, "on kill", "on hurt", "on block"). Every card says so itself, and a test asks each new card.
- What is left must still hurt somebody, and not its caster. If not, it passes that spell over. Then it rolls its eyes and makes an attack of its own (No, Thank You), on the same clock and harder: a harmless spell is a trick worth playing, never a way to switch the phase off.
- One copied cast takes at most about 14 of 100 health from one wizard, however good the build; it fires at most 12 shots with all its payloads, none faster than a bolt can be dodged. A weak spell is made a little stronger, at most three times.
- A copy is never copied back and forth.

## One player and four

- One wizard always chooses what it copies. With four it is the closest one, so somebody can step in with a harmless spell on purpose.
- It turns to another wizard after every attack; no attack asks for a second player.
- Health 60% more a player, damage the same. Its openings are as long for four as for one.

## As built

- **Health is 2100** (1920 until 2026-12-29), and 60% more for each extra player (50% until 2026-12-27: four were through it in 96 s). As first built, with 50% and before its later phases grew harder, against dodging bots holding their ready-made staffs (six seeds each): alone they win 5 of 6, in 100 s (standard deviation 6); two win 6 of 6 in 138 s (16), three in 90 s (10), four in 91 s (6). Two are the slowest because the bots' second player heals more than it hurts; one share per player cannot bring all four between 100 and 130 s.
- **What he costs one who stays far off** (2026-12-29; computer players who keep their distance and dodge, with two strong staffs, seeds 1 to 4, and 1 and 2 with no dash; "quiet" is the share of the time with nothing to dodge near, a bar is 100 health):

  | | Fight | Quiet, by phase | Between attacks | Bars lost, by phase |
  | --- | --- | --- | --- | --- |
  | 1 player, before | 68 s | 44 % (89 / 12 / 39) | 1.4 s | 0.2 |
  | 1 player | 66 s | 33 % (31 / 24 / 42) | 0.5 s | 2.4 (0.5 / 0.6 / 1.2) |
  | 1 player, no dash | 64 s | 35 % (29 / 30 / 45) | 0.5 s | 3.1 (1.1 / 1.3 / 0.7) |
  | 4 players, before | 66 s | 41 % | 1.4 s | 0.1 each |
  | 4 players | 63 s | 38 % (41 / 26 / 47) | 0.5 s | 1.0 each |

  The longest quiet is his coming undone, 6 s of a scene nobody should have to dodge in; without it the last phase is quiet for about a quarter.
- **What it cost, by phase, before 2026-12-29** (2026-12-27, "Harder towards the end"): health a player loses a minute to the King alone, computer players with the fourth boss's builds in his room at three times its health, seeds 1 to 3 (`tests/screenshots/shot_boss_fight.gd --boss=favourite --run=king_trial --grown=4 --sturdy --scale=3 --players=N --seed=N`):

  | Players | Before, phases 1 / 2 / 3 | Now | The fight |
  | --- | --- | --- | --- |
  | 1 | 27 / 35 / 18 | 27 / 43 / 102 | 146 s (141 before) |
  | 2 | 42 / 39 / 13 | 44 / 68 / 95 | 130 s (124) |
  | 4 | 33 / 30 / 20 | 33 / 60 / 85 | 107 s (96) |

  Burns are not in it, and single seeds vary by half. The later phases' hits were light then (about 2 each): the rise was in how many there were.

  A search that plays the real game (`tests/bots/wizard_perfect.gd --king`) finds a walk through 30 s of the first phase, 24 s of the third and 23.5 s of the second, in which nobody is ever hit, with no dash, alone (2026-12-29); for one of four through 24 s of the first and 12 s of each later phase. With `--casts` the walker shoots at it, so it copies: 14 s of the second phase are walked unhit too. `test_favourite_ways.gd` shows it of every attack by itself, cast again and again from one spot, for wizards who start all round it at 90 and 130 px; the layers together are the search's. While it is open for an attack only what it left standing goes on, in the hole or, the Guard, where its files set off (`test_favourite.gd`).
- **It never leaves its carpet** (`AIProfile.stays_in`): nobody leads it into a corner, and its room and the desk stay in the picture.
- **It hovers** (the Trailing Hem), over the hole too, and keeps 24 px below the lowest wizard: it is so tall that its face would be under the boss bar otherwise.
- **It admires itself in the light:** as it shuts its eyes the light of the room gathers on it, gold falls, and nobody claps. Hit it then and its eyes snap open.
- **Coming undone takes 5.6 s:** the curl strains and trembles; one horn goes (0.75 s), then two (1.45 s); at 2 s it springs open and whips once round the hall, and its gust (`Gusts`) rocks the candles and the papers and throws the wizards' own staffs about; half the cloak tears off; it is quiet; it looks at its curl, at its cloak, and at the desk. Nobody turned round.
- **Its end:** it falls over whole, wide-eyed, and lies there for 14 s. Then the wizard's ending takes it from there ([wizards-castle.md](wizards-castle.md), "The ending").
- **The wizard's room** is his study: a round carpet with the hole you came up through (it says so in its intro), his desk and his back, shelves of books and jars along the wall, two windows with the night and the rain in them, his bed, the stand of new staffs, heaps of those he threw aside, rolled papers, and a cat that is not involved. The middle is clear. He notices nothing.
- **Its sounds** (`content/bosses/favourite/sounds/`, a recipe each): gold, velvet, and good old wood under it, all round one chord, F. A silvery chord as it admires itself, a flick of paper and a small gold note as your cards are taken and pinned, a clock spring for the curl, a dry tutting when it turns a spell down. Undone, a wind-up is a loose spring rattling on bare wood. Every wind-up lasts until its blow.
- **Its music** (`audio/music/boss_favourite/`, `content/bosses/favourite/music.tres`): a pompous court march with a shake on every note. In phase 2 it plays your own tune back at you, the hub's: a felt piano has it as you know it, and the King plays along in gold, with shakes. Undone, nothing of the march is left: the King's own tune once more, plain, on a cello and two violas, over running strings in D minor.
- **The quiet:** the music sinks to almost nothing as the curl strains (24 dB down, under the rain) and stays there until the fight goes on (the `duck` of `king_strains`, `king_undone` and `king_cloak_tears`, each at least as long as the time to the next). What is left is rain on the windows and the wizard's pen (`content/rooms/castle/wizards_room/study_ambience.tres`). The pen writes through the whole fight, and after it.
- **Not here yet:** the runs; the dark.

## Its moments, for the sounds

Each is a cue in `content/cues/`. Times are seconds from the start of the attack or the change.

- **Wind-ups** (each a staff's own `wind_cue`): `king_volley` 0.8, `king_bow` 1.05, `king_runes` 1.1, `king_curl` 1.1 (0.9 for the Ruff and the String of Pearls, 1.0 for the Crown), `king_copy` 1.4, `king_sniffs` 1.0 (it turns a harmless spell down), and undone `king_fling` 0.7 to 0.9 and `king_swing` 0.75, which may overlap.
- **Blows:** `king_bow_lands` (its head hits the floor), `king_curl_springs` (the ring lets go).
- **Admired:** `king_adored`, once each time it admires itself (asked for with each shimmer; `ONCE_IN`, core/audio/audio.gd).
- **Copying:** `king_card_taken` as the cards leave the wizard, then `king_card_pinned` for each card from 0.42 on, 0.09 apart, five at most.
- **Undone** (5.6 in all): `king_strains` 0, `king_horn_drops` 0.75 and twice at 1.45, `king_undone` 2.0 (the whip lasts till 2.95), `king_cloak_tears` 2.85, then nothing but rain; it looks at its curl 3.5, its cloak 4.1, the desk 4.75.
- **Its end:** `king_falls` as it hits the floor. **Intro:** `king_intro_dark`.
- The wizard's pen never stops, not even then.
