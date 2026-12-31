class_name CarrierNumbers
extends RefCounted
## The number fields a carrier uses (`Carrier.numbers`, a set of these flags): where a number card's
## number counts (`StaffCompiler._numbers_count`), and nothing else. They are not tags
## (`CarrierTraits`): no card's need names them. `radius`, damage and the cast's timing are not
## here: every carrier has a size, damage counts where it is a `CarrierTraits.HIT` (or blasts), and
## `lifetime` where it uses SPEED or is a `CarrierTraits.DURATION`.

## It uses `speed`: it, or the shots it is made of, travels (not a teleport, over at once, nor a
## totem or a portal, which stand where they are made).
const SPEED: int = 1 << 0
## It fires `shots` (a split makes more).
const SHOTS: int = 1 << 1
## Its shots leave along a fan or a line that `spread` widens.
const SPREAD: int = 1 << 2
## Its hits spend `pierce`.
const PIERCE: int = 1 << 3
## It goes a distance `reach` stretches (its flight or its `ray_length`).
const REACH: int = 1 << 4
## Its `shots` come as whole swarms of its card's own `shots` (a wisp swarm's eight): a card that adds
## shots (+2, +3) adds that many swarms (the owner, 2026-12-17: "+x ... should add additional whole
## swarms"). Its spell's `swarm_shots` is a swarm's count.
const SWARMS: int = 1 << 5

## Its blow goes through each body it strikes and on to one more behind it for each `pierce` (`Blow`): a
## weapon that strikes all in its reach at once, so no hit spends its pierce.
const PASSES: int = 1 << 6

## Every number field.
const ALL: int = (1 << 7) - 1
