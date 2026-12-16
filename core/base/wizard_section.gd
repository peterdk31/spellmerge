class_name WizardSection
extends RulingSection
## The `wizard` section of a run's `MetaRuling` (docs/milestones/meta-progression.md, `WizardEffect`;
## MP10, the tome): how much more of each of a wizard's base stats every seat's wizard has, in basis
## points added (10000 = × 1 more: 1500 is +15%; below 0 a stat lowered, a pact's: -2500 is × 0.75,
## MP13). Read by Player as it stands a seat's wizard
## (gameplay/player, `WizardBoosts`), and in the hub as a rank is built there (`shares_at`).
##
## The stats (`STATS`), each read where the wizard's body keeps it:
## - `most_health`: its Health's most (and its health with it).
## - `power`: its Stats' `power`, × the damage of its spell hits.
## - `move_speed`: its Mover's walking `speed`.
## - `staff_regen`: every staff's pool's mana back a second (its Caster's `regen_scale`, so a staff
##   built or taken later gets it too).
## A new stat is its name here and its line in `WizardBoosts`; a new entry raising one is a folder.

const ID: StringName = &"wizard"

const MOST_HEALTH: StringName = &"most_health"
const POWER: StringName = &"power"
const MOVE_SPEED: StringName = &"move_speed"
const STAFF_REGEN: StringName = &"staff_regen"
## The stats a `WizardEffect` may name.
const STATS: Array[StringName] = [MOST_HEALTH, POWER, MOVE_SPEED, STAFF_REGEN]
## Basis points in one whole (× 1).
const WHOLE_BP: int = 10000
## The least share of a stat the shares may leave it, in basis points (× 0.1): however many shares
## below 0 are added, a wizard keeps a tenth of each stat (never none, never less than none).
const LEAST_BP: int = 1000

## By stat: the basis points added (a stat absent: 0).
var shares: Dictionary[StringName, int] = {}


func id() -> StringName:
	return ID


## Add `bp` basis points to `stat`.
func add(stat: StringName, bp: int) -> void:
	shares[stat] = shares.get(stat, 0) + bp


## The shares `ruling` holds, by stat (empty with no ruling or no section): what a reader takes. A copy.
static func shares_of(ruling: MetaRuling) -> Dictionary[StringName, int]:
	var found: WizardSection = ruling.section(ID) as WizardSection if ruling != null else null
	return found.shares.duplicate() if found != null else ({} as Dictionary[StringName, int])


## The shares `effects` give with `rank` ranks built (empty below rank 1): one entry's, so a rank
## built in the hub is worked out alone (the shares at `rank` less those at `rank - 1`).
static func shares_at(effects: Array[MetaEffect], rank: int) -> Dictionary[StringName, int]:
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(effects, rank, ruling)
	return shares_of(ruling)


## What a stat is multiplied by with `bp` basis points added (1.0 at 0; below 1 for shares below 0,
## never below `LEAST_BP`'s × 0.1).
static func times(bp: int) -> float:
	return float(maxi(WHOLE_BP + bp, LEAST_BP)) / float(WHOLE_BP)
