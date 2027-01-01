# The Staffsmith: cards built into a kept staff

**Status (2027-01-01): made** ("Steps"). He builds on the kept staffs ([kept-staffs.md](kept-staffs.md)): what he works on is a staff on the hub's rack, what he is paid in is Heartwood.

## What the owner said (2027-01-01, through the orchestrator)

> "That seems like a good way of giving players the opportunity to upgrade their staff with on with built-in cards"

> "We need a crafting station. "The Staffsmith". For some Heartwood he can add extra built-in card slots and he can also randomize a slots card"

1. **How many cards:** "More and more expensive": there is no limit. The first place is cheap, and each one after it costs a lot more Heartwood than the one before. A staff with four or five is a project for many runs.
2. **Which cards:** modifiers and infusions. No triggers, no carriers.
3. **Taking a card out:** only with "As it was found" on the rack: "gives you all the Heartwood back. Built-in cards go with it. So nothing is ever wasted, and the Staffsmith only needs two buttons".
4. **Pierce, Bounce and Chain** may come up: "Yes, let them in".
5. **His look:** "He is the hammer": "He hits your staff with his own forehead, and has a bandage on it from all the work."

The prices, which cards come up and the staffs he won't touch are the session's proposals; the orchestrator took the prices and the staffs.

## What a player does

They walk up to him and pick a staff of the rack. Its built-in cards are shown as places. Two things can be done:

- **Add a place.** It holds a card at once, drawn by chance.
- **Another card** for one place. It never draws the card that is there now.

"As it was found" on the rack takes all of it out again and gives back every Heartwood that went in, the other cards' too.

A built-in card is on every spell the staff casts, costs no mana of its own and takes no slot, as the boss staffs' own are. Shots it adds are paid for, as everywhere in the game: a +2 makes each spell dearer. It is always at the first level.

## What it costs

| Place | The place | All so far | Another card in it |
|---|---|---|---|
| 1st | 40 | 40 | 10 |
| 2nd | 95 | 135 | 25 |
| 3rd | 230 | 365 | 60 |
| 4th | 555 | 920 | 140 |
| 5th | 1325 | 2245 | 330 |
| 6th | 3185 | 5430 | 795 |

Each place costs 2.4 times the one before, and it goes on so without an end. A won run gives about 250 Heartwood: the first two places are a run's work, four are about four runs, five about nine, without what other cards cost. Growing all of a good late staff's numbers is about six runs.

**Why so steep, measured.** A staff of 5, 14 and 25 cards fought one foe and a crowd that never fall, 20 seconds each, 2 to 4 seeds, played by the bot that plays as a person does. Damage a second against the same staff with nothing built in:

| Built in | 5 cards: one foe, crowd | 14 cards: one foe, crowd | 25 cards: one foe, crowd |
|---|---|---|---|
| +2 | 1.2, 1.3 | 2.3, 1.7 | 1.8, 1.8 |
| Homing | 2.1, 1.2 | 3.0, 1.3 | 1.8, 1.3 |
| Bigger | 1.1, 1.3 | 1.3, 1.4 | 0.7, 1.0 |
| Pierce | 0.9, 1.4 | 1.0, 2.0 | 0.9, 1.0 |
| Fire | 1.0, 1.1 | 1.0, 1.0 | 0.6, 0.6 |
| Overcharge (very rare) | 2.2, 1.8 | 2.0, 2.1 | 1.2, 1.6 |
| +2, Homing and Fire together | 2.7, 1.6 | 5.7, 2.5 | 3.0, 3.5 |

- **A built-in card does not fade as a staff grows.** A card in a slot is one of 25; a built-in one is on every spell. One that suits is worth a third to three quarters more in a crowd, whatever the staff, and three together are worth more the bigger the staff is (1.6, 2.5 and 3.5 times). Only a steep price keeps the next place a decision.
- Against the other way to more damage: from 100% to 120% costs 60 Heartwood, from 240% to 260% costs 415. A place with a card that suits is worth about as much as two or three such steps, so the second place is a bargain, the third is fair and the fourth is for who has grown the rest.
- **The numbers jump between seeds,** the 25 cards' most: one fight there went from 0.4 to 1.2 with Bigger. Read a single number as a third off either way, and the whole as the pattern. Fire did nothing for the small staffs and seemed to hurt the big one, whose cards already burn and freeze; that is two or three fights, not a finding.

**Another card costs a quarter of the place, and always the same.** A price that rises with each draw would punish bad luck twice. If a third of what he draws suits a build (a guess, not measured), a place its player is glad of costs about one and a half to two times its price.

## Which card comes up

- **Only what does something on most carriers by itself.** Worked out from the card rules (`StaffCompiler.card_works`), never from a list: a card must do something on more than half of all carrier cards with no other card's help. 41 of the 61 modifiers and infusions do. Left out are, for one, Broadside, Spill and Outbreak (they need a fan or an infusion), and Return and Spiral, which do nothing on a swing, a pool or a beam. **Pierce, Bounce and Chain come up although they do nothing on those**, by the owner's decision ("Yes, let them in"; `also` in `staffsmith.tres`). A new card is judged by itself.
- **Rarer cards come up less often**, by their colour: 8, 6, 4, 3 and 2 to one another from common to fabled.
- **Only unlocked cards.** A card whose blueprint is not built yet never comes up. (What a run is told of a save is what is unlocked, not each page of the codex read, so "not yet found" means this.)
- **The same card may stand twice** where two do more than one: two Homings turn harder, two +2s are +4. Not what is on or off (Totem, Hold, Deflect, Pull, Mirror), and no infusion: a second Water wets no more, but takes its share of the damage again.
- **Some cards change a staff a lot** (Totem, Hold, Skyfall, Lumber). They stay in: they are why the draw is exciting, and the next draw is the way back; his menu says what a card does before another is paid for.

## Nothing wasted, and nothing for nothing

Since everything comes back, draws that simply went on after an undo would be free: spend all there is on other cards, undo, and spend it again. So:

- **Each place of a staff has a row of cards of its own,** in an order only the staff decides. Adding the place gives the first, each other card is the next.
- **"As it was found" starts each row over.** The same place has the same cards again, for the same Heartwood (a blueprint built since may bring its card in between, and an update of the game that changes the cards or a staff's numbers may change a row; the prices stay). So a staff holding a place's tenth card always has the Heartwood of the place and of nine other cards in it.
- Quitting and reloading change nothing, and neither does which place is worked on first, but where a card that may stand only once is already in another place.
- **What it does mean:** Heartwood in a staff is lent, not lost. A player may look how far a row goes, undo it, and build up to the card they liked. They never lose by trying, and they never get a card for less.
- Should a later version of the game lose a card, its place stays, empty, and he fills it for nothing. The save keeps the lost card's name until then.

## Staffs he won't touch

**The bosses' staffs and the Wellspring.** They are the ones that never grow, by the owner's decision ("unique staffs (that can't be upgraded), but with special abilities"), and "truly late game a good upgraded staffs built correctly outperforms all" only stays true if he leaves them alone. He says so in his own words: "Somebody already finished that one."

## Who he is

A living staff with a hammer's head for a forehead, the owner's pick of three ("He is the hammer"). He hits your staff with it himself, so there is a plaster on it, and he is a little proud of that. He has an anvil on an oak block, a low hearth of Heartwood, an apron and one glove, and stands in the hub between the Armory and the great circle.

- **With nobody there** he breathes, blinks, and every few seconds rubs his plaster and winces.
- **A staff looked at in his menu** lies down on his anvil; he bends over it and holds it. With several players it is the one looked at last, and one that is paid for is laid down before he hits it.
- **A new place is a hard blow:** he leans back, comes down with his whole forehead, eyes screwed up, stays there a moment, and rises dazed, his eyes each their own way and sparks going round his head. **Another card is a light knock.**
- **Where he hit, the wood glows,** and out of the glow comes the icon of the card that went in; it fades back into the wood. The menu's running icons settle at the same moment.
- **His sounds** are from code: a hollow knock with the anvil ringing under it and his ears ringing after, and a small woody knock. He mumbles as the Runekeeper does.
- **His lines** (`content/story/staffsmith.tres`) come over his head: one as somebody steps up (not more often than every 20 seconds), and one after every other hard blow.

His shaft bends in one even curve from foot to neck, as a cane does, and every part of him sits on that curve, so the broad face of the hammer lies flat on the anvil at the end of it (`tools/staffsmith_art.py`).

## Together, online and in replays

- As at the rack, any player may ask him, and it is the one save's Heartwood: the host's, online. It goes by the hub's place command, so every machine does the same, and a replay and a snapshot have it.
- A staff somebody has with them is worked on in their hands at once.
- An old save's staffs have no places. Replays from before are refused, as with every change of their format (now 46).

## How it is built

- `StaffNumbers.built_in`: the cards, part of what a staff is, so they go where its numbers go (the ground, a loadout, a saved run; `StaffTail` writes them). `applied_to` adds them to the staff's own as grafts, and the compiler reads them by the rules it has.
- `KeptStaff.draws`: how many cards were drawn for each place. What they cost is in `spent`.
- `Staffsmith` (`content/meta/staffsmith.tres`): prices, how often what is drawn, and his two rows (`OpenPlaceRow`, `AnotherCardRow`). Progression, the rack and the save keeper needed no change: to them a staff has grown.
- **Himself:** the prop `content/props/staffsmith` is his forge and his hub place. `SmithLooks` (gameplay/feel) hears what the rack and his place tell and says what he does; `SmithFigure` draws him among the bodies of the world. View only: nothing in the game reads either.

## Steps

| Step | What | State |
|---|---|---|
| SM1 | The logic and the save | made |
| SM2 | His menu: the staffs, the places, the draw shown as icons running past and settling | made |
| SM3 | The man himself: his look, his hammering, his lines and sounds; the staff shows its new card | made |
