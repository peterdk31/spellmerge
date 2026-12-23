class_name EliteRolls
extends RefCounted
## The elites' staffs as a run's rooms are told (Run, `run_room_filled`), room after room: what rolls
## them (`EliteStaffs.rows_of`) and how many are rolled so far, which keys the next. A run's start's
## scratch, never state.

const DERIVED: Array[StringName] = [&"rules", &"cards", &"sim", &"pool", &"filled"]

## The roll tiers' rules by id (Run's `elite_rules`), the cards a staff may hold, and the run's chance
## and pool.
var rules: Dictionary = {}
var cards: RewardCards = null
var sim: Sim = null
var pool: ContentPool = null
## How many staffs are rolled so far.
var filled: int = 0


func _init(of_rules: Dictionary, of_cards: RewardCards, of_sim: Sim, of_pool: ContentPool) -> void:
	rules = of_rules
	cards = of_cards
	sim = of_sim
	pool = of_pool


## By enemy of room `room`, `depth` deep: its rolled staffs' rows (none for one that is no elite, its
## card in `elites` empty).
func staffs_of(elites: Array[StringName], room: int, depth: int) -> Array:
	var staffs: Array = []
	for card: StringName in elites:
		var rows: Array = []
		if card != &"":
			rows = EliteStaffs.rows_of(rules, cards, sim, room, depth, filled, pool)
			filled += EliteStaffs.count_at(depth)
		staffs.append(rows)
	return staffs
