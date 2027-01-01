# Copy cards, mana and recharge

**Status:** built (the owner, 2027-01-01: "Do it", on the proposal to "start with two or three copy cards, such as one that casts the staff's last spell again and one that copies the card before it. Then I'd add one card for mana and one for recharge. Copies would pay full mana, so the staff's mana holds them back and we don't need a limit").

Why: late staffs of hundreds of spells a second are fun because of the cards that put them together, not because of a damage number. A staff here had no card that refers to another card. These do.

## The cards

| Card | Kind | Its line | Tier | Level 2, 3 |
| --- | --- | --- | --- | --- |
| **Encore** | copy | "Casts this staff's last spell here too, with the cards on it." | very rare | its copy's cards are 1, 2 levels higher |
| **Likewise** | copy | "Copies the card before it." | rare | its copy is 1, 2 levels higher |
| **Wellspring** | modifier | "Casting the next spell gives 12 mana back, but takes 0.3 seconds longer." | uncommon | 16, 20 mana |
| **Quick Recharge** | modifier | "The next spell makes the staff recharge 30% faster, for a little more mana." | uncommon | 40%, 50% |

Copy is a sixth kind of card (`CopyBase`, `content/spells/copies/`): neither card changes a spell or adds a draw of its own, each stands for other cards. The Copycat sigil and the Favourite's copies (`CopyRules`) are another thing: a whole staff that casts what somebody else cast.

**Only two copy cards.** The staff's *first* spell is Encore on the same row turned round, and Likewise behind a spell already repeats any one in the middle. A neighbour staff's last spell would tie the reading of one staff to another's cards, and be rebuilt whenever that one changes, for a build Encore already makes on one staff.

## The reading rule: copies are written out first

Before a staff is read, each copy card is replaced, in its own slot, by the cards it stands for. Then the row is read by the rules there were (M2-staffs.md, "Reading a staff"). Nothing else in the reading knows of copies.

1. **Likewise** becomes the card in the nearest filled slot to its left, whatever that is. Worked out from the left, so a second Likewise copies what the first became, and one after an Encore is an Encore. It copies the card alone, not what stands on it. With no card to its left it is wasted.
2. **Encore** becomes the staff's **last spell**: the last carrier in the slots (a Likewise that became a carrier counts), and before it **its own cards**, which are the modifiers, elements and triggers between it and the spell before it (a carrier or an Encore). A multicast standing there is the group's, not the spell's, and is left out. With no carrier in the staff it is wasted.
3. A copied card is at the level of the card it copies, plus the copy card's own (1 more at level 2, 2 more at level 3; level 3 is the top).
4. **Every copy pays its full mana**, and counts in what a chain costs (`ChainPrice`), as the same cards in slots of their own would.

What follows from it:

- Cards kept before an Encore go on its spell too, as on any carrier.
- A copied trigger fires the group read **after the copy**, as a trigger there would.
- **Reading always ends.** An Encore stands for carriers and their cards, never for an Encore, so nothing is written out twice, and it is one use of its slot ("use once"). A row of `n` slots holds at most `n` spells however many copies it has, so nothing can explode: the longest row 20 slots can write out is 110 cards, and the worst reading is that of a 110-slot staff.

| The staff | Reads as |
| --- | --- |
| `fire · bolt · encore` | `fire · bolt`, then `fire · bolt` |
| `overcharge · encore · blast · bolt` | `overcharge · blast · bolt`, then `blast · bolt` |
| `triple · encore · encore · +3 · bolt` | three `+3 · bolt` at once, paid three times |
| `double · fire · bolt · likewise` | a fire bolt and a plain bolt: only the card is copied |
| `overcharge · likewise · likewise · bolt` | three Overcharges on the bolt (x8) |
| `on hit · likewise · bolt · nova · bolt · pulse` | two On Hits: the first fires `nova · bolt`, the second the pulse |
| `on hit · bolt · encore · encore` | a bolt whose hit fires a bolt whose hit fires a bolt; the last On Hit finds nothing |
| `encore · on hit · bolt` | `on hit · bolt`, whose payload is the staff's own `on hit · bolt` |
| `bolt · encore · _ · blast · frost · pool` | `bolt`, then two blasting frost pools (the empty slot is passed over) |
| `encore · likewise · bolt` | three bolts |
| `likewise · bolt` | `bolt`; Likewise is wasted |
| `encore · fire` | nothing: no carrier, all wasted |

## Mana and recharge

- **Wellspring** gives its mana as the cast leaves, *after* the cast is paid, never above the staff's pool. So a cast must still be affordable whole: the pool is what holds copies back, and Wellspring is how fast the next one comes. Given once a cast, as every card is paid once a cast, in a payload too. Its 0.3 s is wind-up, so it costs time wherever it stands. Against Siphon: Siphon gives 1 a hit, costs no time, and wins on many hits (wisps, beams, pierce through a crowd); Wellspring is the same 12 on a miss, a dash or a heal.
- **Quick Recharge** multiplies the staff's `cooldown` by 0.7 when its cycle ends, for each one a spell of the cycle carries. Faster Casting halves the time a spell takes; this touches only the rest after the row. Several multiply, so it never reaches zero and needs no floor.
- Mana a full pool cannot hold is lost; a broken wind-up (a stagger) pays and gets nothing back; a skipped cast gives nothing.

## What the builder shows

- A copy's slot has a small icon in its corner: the card it became (Encore: the spell). It cross-fades as the staff is rebuilt. Its info panel says it in words: "Now: Fire, Bolt".
- The tree writes an Encore out: its own tile, then the tiles of what it copied in a copy's frame, and a row for each copied trigger.
- A cast's mana has every copy in it. What Wellspring gives back is a note under the cast ("+24 mana back").
- A copy with nothing to copy is marked like any wasted card, and its info panel says "Nothing to copy".

## Foes

- A spell a foe copies is the row **written out** (`CompiledCast.cards`), so the Favourite and the Copycat cast what was cast, and never hold a copy card. Encore and Likewise say `foes_copy` yes; Wellspring (as Siphon) and Quick Recharge (the rest after its row is a foe's opening) say no.
- Elites may roll Encore (`BuildCheck` turns down a build that is too harsh). Not Likewise, which their builder would put first, where it copies nothing; nor Wellspring or Quick Recharge, for the reasons above.
