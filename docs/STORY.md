# Story

The words, tone and canon for every text in Spellmerge. Story text (`content/story/`), component descriptions, item names and any other text in the game are written to fit this file. The vision is in [DESIGN.md](DESIGN.md) (pillar 3, "A mix of tones"). Claude maintains this file. It is short on purpose, so new writing has room to add things. Anything not fixed here is open, but must not contradict what is.

## Tone

The owner, 2026-12-24: "Go over every text line in the game. Right now, most of them sound very AI like." The rules below are the answer.

**There are two kinds of text, and they never mix.**

- **Text that explains** (cards, relics, sigils, potions, perks, pacts, upgrades, deeds, settings, menus, errors): only what it does. "The next shot steers toward the nearest enemy." Short, plain, the same words every time. No jokes.
- **Text that somebody says or tells** (bosses, the Runekeeper, the folk, the intro, a boss's one-line story): this is where the humour and the story are. It is funny because of who says it, and the danger stays real.

## One word for each thing

Use these words wherever a player can read them, and no others for the same thing.

| Say | For | Not |
| --- | --- | --- |
| **enemy** | everything that fights you ("stray" is a word of the story, below) | foe, imp, body |
| **you**, **every player** | whoever is playing | wizard (that is the one who threw you out), hero, seat, party member |
| **ally** | another player, or what fights on your side | friend, teammate, team |
| **the wizard** | only the one who drops the staffs | a player |
| **staff** | what you cast with, in a staff slot | hand, wand |
| **card** | what you put in a staff | component, part |
| **spell** | what a staff casts: one carrier card with the cards before it that change it | payload, group, cast (as a thing), "it" when it is unclear |
| **shot** | a spell, or a piece of one, that flies | projectile, bullet |
| **Carrier, Modifier, Element, Trigger, Multicast** | the five kinds of card, as labels only; in a sentence a carrier is "spell" | infusion |
| **cast** | to use a staff | fire (that is an element; a shot may be "fired") |
| **hit** | when a spell touches something | strike, bite, touch, catch |
| **damage** | what a hit takes from health | hurt (as a number), Dmg outside the number lines |
| **health**, **max health** | | HP in a sentence, life, most health |
| **heal** | to give health back | mend, whole |
| **mana** | | power, energy |
| **barrier** | what blocks whole hits | ward, shield (Shield is the card's name) |
| **downed**, **revive** | a player at 0 health, and helping them up | dead, killed |
| **kill**, **beat** | an enemy; a boss | down (of an enemy) |
| **chest, shop, altar** | where things are given or sold | shelf |
| **room, run** | one place to fight; from the Landing until you win or lose | chamber |
| **level** | how far a card is merged | rank |
| **rank** | how far an upgrade is bought in the hub | level |
| **computer** | what somebody plays on | machine |
| **version** | which release of the game | build (a "starter build" is a set of staffs) |

## What a card says

A card's description is one or two whole sentences, at most 90 characters (`StoryValidator.MAX_DESCRIPTION_CHARS`), and the builder's note shows all of it at both text sizes, at every level of the card.

- **Say what must be known to use it, and nothing else.** Numbers where they matter: how long, how many, how much. The mana, the damage and the delay already stand under the text.
- **It is true.** Read the card's `.tres` and its rule before writing, not the old text. A number in the text is the card's at level 1; the line over it says what a higher level adds.
- **A carrier** starts with what it does: "Fires a...", "Throws a...", "Places a...".
- **A modifier** starts with "The next shot" when it needs something that flies, and "The next spell" otherwise.
- **An element** says what it does to what the next spell hits.
- **A trigger** says when "the spell after it" is cast: "When the next spell hits, it casts the spell after it there."
- **A combo** (the Spell atlas) says what the whole spell does for you, not what happens in its test: "you" and "enemy", and what must be true for it to work ("If the bolt hits nobody").
- **A multicast** says how many spells and how they leave.
- **A row in a hub menu** (an upgrade, perk or pact) has one line about 55 characters long (`tests/hud/test_place_menu.gd` measures it).
- **A relic** says what changes while you wear it, or what using it does. Relics, sigils and items have a wider box and no fixed limit; keep to three short sentences.

## How the characters talk

Each has its own way. If a line could be said by another of them, rewrite it. At most 60 characters a line.

| Who | How | Notices |
| --- | --- | --- |
| The Old Broom | fusses, like somebody whose floor you just crossed | dirt, smells, where you walked |
| The Last Mourner | kind in a frightening way; never raises its voice | how tired you look, your size |
| The Runekeeper | tired of newcomers; has given this talk many times | that there is one more of you |
| The Wright | gruff and practical | bad workmanship |
| The Scribe | writes everything down, loses the thread | spelling, ink, paper |
| The Binder | always selling something | what a thing costs |
| The Archivist | a strict librarian | noise, drinks, running |
| The Steward | packed weeks ago | labels, luggage |
| The Peddler | cheerful about terrible things | customers |
| The Magician | a showman who has had no audience for years | whether you are watching |
| The Stirrer | fussy; lives by a clock that is wrong | what time it is, tea |
| The Honey Dipper | sorry about everything; things stick to it | what you touch, what it has of yours |
| The Match | sour and short; four seconds of fame | fire, draughts, whoever got replaced |
| The wizard | says very little and explains nothing | nothing |

**A boss's one-line story** has a twist, and each is built differently. Start from something particular that happened to this staff, and write it as you would tell a friend, in at most 90 characters (`StoryValidator.MAX_LORE_CHARS`: two lines in its intro). Two in a row are never built alike. "The wizard's first staff, until the floor needed sweeping and it was the nearest stick."

## Habits to avoid

Each gives a text away as written by a machine. One is an accident; the game had them everywhere.

1. **A cute remark at the end.** "Slows; the third chill in a row freezes. Patient." It tells nothing and is the same joke each time. Stop when the card is explained.
2. **Flat statement, then a short reversal.** "Nobody buried it. It has a grave ready for you." Good once, a mould the third time. The same goes for "not X but Y".
3. **Poetic and vague.** "What the next spell leaves behind draws your foes to it." If it must be read twice, write what happens: "Enemies attack it first."
4. **Several words for one thing.** A new player thinks a foe and an enemy are two things. Use the list above.
5. **Chopped sentences** held together by semicolons and colons, and loose phrases like "whatever it hits" and "all it passes". Write whole sentences.
6. **Three of everything.** Two examples, or one, is also fine.
7. **Feelings for things.** Fire is not eager. Characters have feelings; cards do not.
8. **Understatement as the only joke.** "A bit rude", "politely", "slightly". Let the characters exaggerate, complain, boast or misunderstand too.
9. **Explaining the joke.** Drop the sentence after the funny one.

Read each line aloud. If nobody would say it, write what they would say.

**In menus and errors:** say what happened, then what to do, in everyday words. "Could not connect to the other player. Try again, or try another network."

## Canon (fixed)

The characters and the story were rewritten on 2026-10-28 at the owner's word (docs/milestones/M2-living-staffs.md).

1. **The staffs.** Every character is a living staff. The players are staffs a wizard threw out, climbing back home together. A staff holds four personalities, one per staff, each with its own head and face; taking a new staff is a personality swap. They are not chosen ones. They are the ones who got dropped.
2. **Magic is built, not learned.** A spell is assembled from cards on a staff: a **carrier** (what it is: a bolt, a beam, a rune), **elements** (what it is made of), **modifiers** (how it behaves) and **triggers** (what happens next, holding another spell). The motto is the game's tagline: *Merge spells. Cause chaos. Together.* Staffs treat a clever combination as a point of pride and a failed one as "an experiment".
3. **The four elements:** fire, frost, storm and void. Fire burns and is eager; frost slows and is patient; storm is quick and spreads; void is quiet and a little rude (it takes things away). Elements react with each other, and the world finds this normal.
4. **The place.** The wizard's tower, on a crag, and everything he dropped under it: a long shaft straight down from a hole in the tower floor. Home is up. The shaft ends on **the Landing**, a small bare island of black stone in a deep void under the land, the lowest place there is, dark until it is struck awake. The way down is one fall; **the way home goes round the shaft, and up** (the owner, 2026-12-31, docs/milestones/journey-map.md): the Vaults on its one side and the Graveyard on the hill over them, across the shaft by a bridge, the Lost Shore on its other side and the Castle Gardens on the cliff over it, then the castle's own door. Its rooms are not the same from one visit to the next. The Runekeeper stands in its middle (canon 9), and in the island's middle is **the great rune circle**, the biggest rune on the island, which, once woken, opens the way into the crypt's rooms. A later place follows the same tone.
   - **The Vaults** (the crypt's rooms, right above the Landing; docs/milestones/crypt-rework.md, the owner's answer of 2026-11-16): old burial halls, dug by someone long before the wizard, cracked by the weight of what hangs above them and pierced by its roots. Their floors have broken into slabs hanging in the dark, and the light from above falls in through cracks in the vault as pale shafts, dust drifting in them: home is up, and you can see it.
   - **The Graveyard** (on the hill above the Vaults, docs/milestones/graveyard.md): where the staffs who did not survive the fall are buried. Nearly everyone survives it: they land badly and get up again. A few don't, and the Last Mourner carries them up here from the Landing. Lanterns, bare trees, a fence that has seen better days, broken staffs standing where they were set, and more stones than anyone likes to count. One grave is always open. It is very neatly dug.
   - **The Lost Shore** (docs/milestones/third-place.md): across the shaft from the Graveyard, where the caves in the cliff come out: a beach nobody visits, and a jungle that would like it back. The wizard came here on holiday once and left most of the luggage.
   - **The Castle Gardens** (docs/milestones/castle-gardens.md): up from the shore, under the castle's walls. Straight walks, clipped hedges and very fine flowers, all looked after by the garden tools the wizard threw over the hedge, who will not have anybody on the lawn.
5. **The wizard.** Throws staffs away just because: new is better. Drops the old staff down the hole on new-staff day, says "Oops.", and walks off. From the staff's point of view it was an accident. Obviously. Never explains, because there is nothing to explain.
6. **The foes.** **Strays** are the wizard's earlier staffs, all "accidentally" dropped. They are not evil, just sour about it, territorial, and here first. **Bosses** are powerful old staffs with a grudge, each with a reason, which a line of lore can give. The final boss is **the Favourite**, the wizard's current staff, polished and smug; after it, the wizard picks the Favourite up.
   - **The Old Broom** (the crypt's boss, docs/milestones/boss-old-broom-2.md) was the wizard's first staff. It was not dropped down the hole: it was demoted to sweeping, and has swept the crypt ever since. Its grudge is the demotion. It sweeps everything in the crypt, staffs included, into the walls, and what it swept under the rug has begun to live there (the mites); pushed hard enough, its bristles catch fire ("Spring cleaning") and it cannot stop sweeping, straight through its own dust. Its one-line story: *The wizard's first staff, until the floor needed sweeping and it was the nearest stick.*
   - **The Last Mourner** (the Graveyard's boss, docs/milestones/graveyard.md) was the first staff to die of the fall. Nobody had thought to bury anyone yet, so nobody did. That is its grudge. It stayed, as a ghost, and has buried every one since, properly, with a stone. It thinks it means well. It has a grave ready for you, and it is not used to being told you are not finished with being alive.
     - **It sleeps in the middle of its graves,** a bare broken staff in the ground with only the tip of its ring showing, until somebody walks up to it. Then the graves, the stones and the broken staffs lend it their light, and that light is its shroud.
     - **The staffs it buried stand by it.** It wakes them to lend it their fire, frost and storm, and to keep it from harm while its own light is out. At the very end the nearest of them close a ring round it, one last procession. When they break they lie down again. They are not angry; they were asked.
     - **Beaten, it is buried at last.** Its eyes close, its light goes back to the graves it came from, and the earth takes the staff. Then a stone comes up over it, a little finer than the others, its broken ring carved in it and one small light at its foot. Nobody has owned up to the stone. It got what it wanted. It never rests long: somebody always falls.
     - Its one-line story: *It has waited years for a funeral of its own, and practises on everybody who falls in.*
   - **The Castaway** (the beach's boss, docs/milestones/third-place.md) was made to hold up a beach parasol. The wizard took it on holiday, once, told it to guard the towel, went to buy ice cream, and took the boat. It is still guarding the towel, half the jungle has grown on it, and it asks everybody who lands about the ice cream. It keeps its parasol open before it; pressed, it lets the jungle come up round it, and at last the sea. **Beaten, it floats:** one last wave lifts it upside down and it sails off over the edge in its own parasol, very pleased, at last on its way home. It leaves the towel, so the next time it is back. Its one-line story: *The wizard told it to guard the towel, went for ice cream, and took the boat.*
   - **The Fishing Rod** (the beach's mini boss, docs/milestones/mini-bosses.md) came along on the same holiday as the Castaway. The wizard fished for a week, caught nothing but their own hat, and broke the rod over one knee. It mended itself, and it is still trying. You will do. In the end it gets the bite it always wanted, and is taken out to sea, delighted.
     - Its one-line story: *It fished for a week and caught the wizard's hat. The wizard broke it over one knee.*
   - **The Shears** (the castle gardens' boss, docs/milestones/castle-gardens.md) was one long staff, sawn in two along its length to make handles. It kept the hedges for years and never cut one crooked. Then the wizard wanted to see the moon rise, and a hedge was in the way. The Shears would not cut it, so it was thrown out, over that same hedge. It has cut its way back in. It cuts every hedge you hide behind, and now and then its own two halves get stuck in each other. **Beaten,** its blades come down on their points in the lawn and stand there, dead straight.
     - Its one-line story: *Its hedges were perfect. The wizard wanted a view.*
   - **The Spade** (a mini boss of the Graveyard, docs/milestones/mini-bosses.md): the wizard wanted to dig for treasure, once. After forty holes and no treasure, the Spade was thrown down the last one. At the bottom it found work: it digs the Mourner's graves, very neatly, and nobody mentions it. It is tired, and thorough. Its one-line story: *After forty holes and no treasure, the wizard threw it down the last one.*
   - **The Rake** (the castle gardens' first mini boss, docs/milestones/mini-bosses.md) was left in the grass, teeth up, as one does. The wizard trod on it on the way to a wedding. The nose healed in a week. The Rake went over the hedge the same minute, and has lain in the grass ever since, hoping for another go. It is a good rake and a poor loser: when the joke works it laughs, and when it does not it shakes to its tines and has to stand there while you hit it.
     - Its one-line story: *The wizard trod on it on the way to a wedding, and has a purple nose in every picture.*
   - **The Bound Three** (a mini boss of the crypt, kept in a secret lair): three staffs the wizard dropped on the same new-staff day, a fire staff, a frost crook and a stone-headed one, who tied themselves together at the hilt with a frayed cord so that none of them would fall alone again. Bound, their three heads take turns: a volley of fire, a lobbed frost, a slam of stone. Pushed hard enough, the cord snaps and the three fly apart, the **Flare Staff**, the **Rime Staff** and the **Cairn Staff**, each fighting on alone. Its one-line story: *Three staffs tied together. If one falls, now they all do.*
   - **The Crutch and the Cane** (the two at the castle's front door, docs/milestones/boss-duo.md) carried the wizard for the whole of one winter, after a fall nobody is allowed to mention. Then the leg got better, and the two went down the hole on the same afternoon. That is their grudge: they were the only staffs who ever held the wizard up, and nobody said thank you. They climbed all the way back, leaning on each other, and they are waiting at the door to be let in.
     - **They wear the same bandage,** and neither goes anywhere without the other. When one falls, the other picks it up, ties it on with what is left of the bandage, and goes on for both.
     - **Beaten, they go down together,** the one still holding the other. They lie at the door side by side. It is the nearest to home they have been.
     - Their one-line story: *The day the leg healed, the wizard danced all night. They watched from the umbrella stand.*
   - **The Snuffer** (the castle's mini boss, docs/milestones/wizards-castle.md) went round every evening and put out twelve candles, one after another, and was never thanked. Then the wizard learned to clap, and every light went out at once. It was dropped down the hole and came back in by a window. It still does its round, because nobody told it to stop.
     - Its one-line story: *It put out every light, every night. Then came clapping.*
   - **The Lightning Rod** (on the castle's roof, docs/milestones/boss-lightning-rod.md): a staff with a copper weathercock for a head, which crowed at every flash until the wizard threw it out in the middle of a storm. The storm came down after it. Nobody else has ever come looking for a staff that was thrown out. It went back up to the roof, because the storm did not fit indoors.
     - **How it talks:** it shouts, and it crows. Years of thunder have left it half deaf, and it hears you wrong. It wants to be the tallest thing around, and it notices height first.
     - Its one-line story: *It crowed at every flash until the wizard threw it out. The storm followed it down.*
7. **The stakes and the ending.** If a run ends, the staff lands at the bottom of the shaft again: on the Landing, in the dark, where the island has gone back to sleep and has to be struck awake once more, every time. If the staffs win, the wizard picks one of them up, says "Huh. Still works.", and drops the Favourite down the hole. New is better; or is it?
8. **Relics** are other things the wizard dropped down the hole. Each has a short, odd history of when and why.

9. **The Runekeeper** (hub awakening, docs/milestones/hub-awakening.md, the owner's answers 12 and 18): an old staff the wizard dropped long before anyone else, so long ago it has stopped being sour about it, mostly. Bent, knotted and carved all over with the island's runes, it stands on the Landing at the bottom of the shaft, where every dropped staff ends up. The runes answer it: strike it and they wake, and it has been struck awake for every staff that ever got up again. The great circle is the rune it keeps most of all. It never fights, never moves and never climbs: it has decided the bottom is fine. Dry, helpful the way a tired neighbour is.

## Writing rules

- Names are plain nouns, two words at most ("Hexed Bolt", not "The Bolt of Eternal Hexing"). Spell parts keep the names of the registry: Bolt, Beam, Rune, Orbit; Fire, Frost, Storm, Void; Pierce, Homing, Chain, Bigger, Faster, Nova; On Hit, On Expire, Timer.
- A description never promises something the component does not do.
- Humour is aimed at the wizard, the staffs and the magic. It never mocks the real player for playing badly or losing, and never targets real groups of people.
- No swearing, no real-world politics or religion, no graphic violence.
- **Original.** No names, quotes, characters or places from other works, and no real people (AGENTS.md, copyright).
- **Together.** Nothing in the story needs one player to wait for another, and no character talks about "the player" or "the hero". Several staffs are always possible.
- Speech is in lines of at most 60 characters: a boss's intro (at most three lines, docs/milestones/boss-intro.md), the Runekeeper's (docs/milestones/hub-awakening.md, `content/story/runekeeper.tres`), the hub folk's (`content/folk/`) and the cup's lodgers' (`content/lodgers/`).
- The limits are constants of the story validator (`core/story/story_validator.gd`): 90 for a card's description and for a boss's one-line story, 60 for a line of speech.
10. **The Magician** (docs/milestones/magician.md, the owner, 2026-12-24): a black wand with white ends, two white gloves with nobody in them, and a small stage he sets up in side rooms. The wizard loved the trick with the vanishing dinner, until it was time to eat. He is delighted to have an audience, is a little absent-minded about where things went, and wants to play his tricks to the end. He is nobody's enemy yet.

## Not fixed yet

The biomes after the Castle Gardens, the other bosses' names and stories, and all dialogue beyond the intro's lines. A PR that adds these must fit the tone and canon above; Claude records the new canon here when it merges.
