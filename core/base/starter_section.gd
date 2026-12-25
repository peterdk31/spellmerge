class_name StarterSection
extends RulingSection
## The `starter` section of a run's `MetaRuling` (docs/milestones/meta-progression.md,
## `StarterCardEffect`; MP11, the Armory's ranks): how many of each starter build's own rank cards
## (`StarterBuild.rank_cards`, the first `cards` of them) its bag holds. Read by Flow's Armory as a run
## or the hub begins (`Armory.begin`), and in the hub as a rank is built there (`cards_at`).

const ID: StringName = &"starter"

## How many of each build's rank cards, added (0: the builds as they are).
var cards: int = 0


func id() -> StringName:
	return ID


## The rank cards `ruling` gives each build (0 with no ruling or no section): what a reader takes.
static func cards_of(ruling: MetaRuling) -> int:
	var found: StarterSection = ruling.section(ID) as StarterSection if ruling != null else null
	return found.cards if found != null else 0


## The rank cards `effects` give each build with `rank` ranks built (0 below rank 1): one entry's
## share, so a rank built in the hub is worked out alone (`cards_at(e, rank) - cards_at(e, rank - 1)`).
static func cards_at(effects: Array[MetaEffect], rank: int) -> int:
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(effects, rank, ruling)
	return cards_of(ruling)
