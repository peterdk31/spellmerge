# The Staffsmith: cards built into a kept staff

**Status (2027-01-01): being built** ("Steps"). He builds on the kept staffs ([kept-staffs.md](kept-staffs.md)): what he works on is a staff on the hub's rack, what he is paid in is Heartwood.

## What the owner said (2027-01-01, through the orchestrator)

> "That seems like a good way of giving players the opportunity to upgrade their staff with on with built-in cards"

> "We need a crafting station. "The Staffsmith". For some Heartwood he can add extra built-in card slots and he can also randomize a slots card"

1. **How many cards:** "More and more expensive": there is no limit. The first place is cheap, and each one after it costs a lot more Heartwood than the one before. A staff with four or five is a project for many runs.
2. **Which cards:** modifiers and infusions. No triggers, no carriers.

Everything below this line is a proposal until the owner has seen it.

## What a player does

They walk up to him and pick a staff of the rack. Its built-in cards are shown as places. Three things can be done:

- **Add a place.** It holds a card at once, drawn by chance.
- **Another card** for one place. It never draws the card that is there now. What it costs is gone for good.
- **Take out the last place.** What the place cost when it was added comes back. This is the answer proposed for the question the owner left open, whether a card can be taken out: the rack already promises that trying something out costs nothing ("as it was found" gives all Heartwood back), and the same should hold here.

A built-in card is on every spell the staff casts, costs no mana and takes no slot, as the boss staffs' own are. It is always at the first level.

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
| Pierce (never drawn, for comparison) | 0.9, 1.4 | 1.0, 2.0 | 0.9, 1.0 |
| Fire | 1.0, 1.1 | 1.0, 1.0 | 0.6, 0.6 |
| Overcharge (very rare) | 2.2, 1.8 | 2.0, 2.1 | 1.2, 1.6 |
| +2, Homing and Fire together | 2.7, 1.6 | 5.7, 2.5 | 3.0, 3.5 |

- **A built-in card does not fade as a staff grows.** A card in a slot is one of 25; a built-in one is on every spell. One that suits is worth a third to three quarters more in a crowd, whatever the staff, and three together are worth more the bigger the staff is (1.6, 2.5 and 3.5 times). Only a steep price keeps the next place a decision.
- Against the other way to more damage: from 100% to 120% costs 60 Heartwood, from 240% to 260% costs 415. A place with a card that suits is worth about as much as two or three such steps, so the second place is a bargain, the third is fair and the fourth is for who has grown the rest.
- **The numbers jump between seeds,** the 25 cards' most: one fight there went from 0.4 to 1.2 with Bigger. Read a single number as a third off either way, and the whole as the pattern. Fire did nothing for the small staffs and seemed to hurt the big one, whose cards already burn and freeze; that is two or three fights, not a finding.

**Another card costs a quarter of the place, and always the same.** A price that rises with each draw would punish bad luck twice. If a third of what he draws suits a build (a guess, not measured), a place its player is glad of costs about one and a half to two times its price. It is not given back: if it were, every staff would have exactly the cards its owner wants for nothing.

## Which card comes up

- **Only what does something on most carriers by itself.** Worked out from the card rules (`StaffCompiler.card_works`), never from a list: a card must do something on more than half of all carrier cards with no other card's help. 41 of the 61 modifiers and infusions do. Left out are, for one, Broadside, Spill and Outbreak (they need a fan or an infusion), and also **Pierce**, Bounce, Return, Spiral and Chain, which do nothing on a swing, a pool or a beam. A new card is judged by itself.
- **Rarer cards come up less often**, by their colour: 8, 6, 4, 3 and 2 to one another from common to fabled. A named common card is about one draw in 31, Penta one in 125.
- **Only unlocked cards.** A card whose blueprint is not built yet never comes up. (What a run is told of a save is what is unlocked, not each page of the codex read, so "not yet found" means this.)
- **The same card may stand twice** where two do more than one: two Homings turn harder, two +2s are +4. Not Totem, Hold, Deflect or Pull, which are on or off (as Ghost, Plow and Taunt are, which never come up).
- **Some cards change a staff a lot** (Totem, Hold, Skyfall, Lumber). They stay in: they are why the draw is exciting, and the next draw or taking the place out is the way back.

## The wood remembers

- The next card follows from the staff itself and how many cards were ever drawn for it. Quitting and reloading change nothing.
- A place taken out and added again holds the card it held, so taking out is no cheap way to another card. "As it was found" closes his places too and gives back what they cost; the wood still remembers.
- Should a later version of the game lose a card, its place stays, empty, and he fills it for nothing.

## Staffs he won't touch

**The bosses' staffs and the Wellspring.** They are the ones that never grow, by the owner's decision ("unique staffs (that can't be upgraded), but with special abilities"), and "truly late game a good upgraded staffs built correctly outperforms all" only stays true if he leaves them alone. He says so in his own words: "Somebody already finished that one."

## Together, online and in replays

- As at the rack, any player may ask him, and it is the one save's Heartwood: the host's, online. It goes by the hub's place command, so every machine does the same, and a replay and a snapshot have it.
- A staff somebody has with them is worked on in their hands at once.
- An old save's staffs have no places. Replays from before are refused, as with every change of their format (now 46).

## How it is built

- `StaffNumbers.built_in`: the cards, part of what a staff is, so they go where its numbers go (the ground, a loadout, a saved run; `StaffTail` writes them). `applied_to` adds them to the staff's own as grafts, and the compiler reads them by the rules it has.
- `KeptStaff.wood`, `place_prices`, `rolls`, `burned`: what the wood remembers, what each open place cost, how many were drawn, and what that cost. `spent` is still all that comes back.
- `Staffsmith` (`content/meta/staffsmith.tres`): prices, how often what is drawn, and his three rows (`OpenPlaceRow`, `AnotherCardRow`, `ClosePlaceRow`). Progression, the rack and the save keeper needed no change: to them a staff has grown.

## Steps

| Step | What | State |
|---|---|---|
| SM1 | The logic and the save | made |
| SM2 | His menu: the staffs, the places, the draw shown as icons running past and settling (any button skips it) | – |
| SM3 | The man himself: his look, his hammering, his lines and sounds; the staff shows its new card | – |
