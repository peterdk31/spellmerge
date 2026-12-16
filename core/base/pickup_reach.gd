class_name PickupReach
extends RefCounted
## How near a body's feet must come to a thing to take it by walking over it (meta progression MP5d; the
## owner, 2026-12-16: "Make it easier to pickup gold and Runedust piles (and any other pickups in the
## future). I think they should simply have a bigger box"). The one default every walk-over pickup
## uses, so a new one gets it without a number of its own: the floor's coins and a foe's coins on the
## ground (gameplay/rewards `COIN_REACH`, gameplay/items `PickupRule.WALK_REACH`), the piles of
## Runedust (`DustPiles.REACH`) and the keys (gameplay/flow `LockDoors.KEY_REACH`). A kind may still
## set its own reach in its own constant. Not for what is taken with A (an item on the ground,
## `PickupRule.REACH`) nor for what is stood at (a shrine, a shelf, a stone): those are reaches of
## their own.
##
## In pixels from the feet: 18, up from 10 for coins and keys and 12 for a pile (1.8 and 1.5 times);
## a pile is drawn 30 wide, so its edge is reached, and a foe's coins (spread 6 round where it fell)
## and its pile are taken together.
const WALK_OVER: float = 18.0
