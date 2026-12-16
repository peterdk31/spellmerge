class_name StatsSection
extends RulingSection
## The `stats` section of a run's `MetaRuling` (docs/milestones/meta-progression.md, `StatEffect`):
## the changes of run stats (`StatChange`s of `RunStats` rows) the meta makes, every seat's, in the
## order the effects were applied. Read by Rewards as a run of rooms begins (never in the hub), before
## the run's own changes and a player's relics; Flow and the party map read it from MP14 on.

const ID: StringName = &"stats"

## The changes, in order (content's own, shared: read-only).
var changes: Array[StatChange] = []


func id() -> StringName:
	return ID


## The changes `ruling` holds (empty with no ruling or no section): what a reader takes.
static func changes_of(ruling: MetaRuling) -> Array[StatChange]:
	var found: StatsSection = ruling.section(ID) as StatsSection if ruling != null else null
	return found.changes if found != null else ([] as Array[StatChange])
