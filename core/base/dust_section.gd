class_name DustSection
extends RulingSection
## The `dust` section of a run's `MetaRuling` (docs/milestones/meta-progression.md, "One scale for every
## pile"; the hook of MP5b, filled by MP13's pacts): the run's shares of Runedust, in basis points,
## added (`shares_bp`), which every pile's scale takes (`MetaRules.scale_bp`). Written by `DustEffect`s
## (each pact on has one; pacts stack, their shares added: answer 22); with none it is absent and the
## scale is × 1. Read by Rewards as it lays a pile.

const ID: StringName = &"dust"

## The shares, in basis points, added (a pact's × 1.75 is 7500).
var shares_bp: int = 0


func id() -> StringName:
	return ID


## Add `bp` basis points.
func add(bp: int) -> void:
	shares_bp += bp


## The shares `ruling` holds (0 with no ruling or no section): what a reader takes.
static func shares_of(ruling: MetaRuling) -> int:
	var found: DustSection = ruling.section(ID) as DustSection if ruling != null else null
	return found.shares_bp if found != null else 0
