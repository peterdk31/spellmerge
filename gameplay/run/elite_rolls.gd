class_name EliteRolls
extends RefCounted
## The elites' staffs as a run's rooms are told (Run, `run_room_filled`), room after room: what rolls
## them (`EliteStaffs.rows_of`) and how many are rolled so far, which keys the next. A run's start's
## scratch, never state.

const DERIVED: Array[StringName] = [&"rules", &"builder", &"sim", &"pool", &"filled", &"_styles"]

## The roll tiers' rules by id (Run's `elite_rules`), what puts a staff's cards together, and the run's
## chance and pool.
var rules: Dictionary = {}
var builder: StaffBuilder = null
var sim: Sim = null
var pool: ContentPool = null
## How many staffs are rolled so far.
var filled: int = 0
## How each enemy fights (`EliteStaffs.style_of`), by id.
var _styles: Dictionary[StringName, StringName] = {}


func _init(of_rules: Dictionary, of_builder: StaffBuilder, enemies: Array[EnemyBase], of_sim: Sim, of_pool: ContentPool) -> void:
	rules = of_rules
	builder = of_builder
	for enemy: EnemyBase in enemies:
		_styles[enemy.id] = EliteStaffs.style_of(enemy)
	sim = of_sim
	pool = of_pool


## By enemy of room `room` (`enemies`, their elite cards in `elites`), `depth` deep in the run's `place`th place
## (1: the first): its rolled staffs' rows (none for one that is no elite, its card empty).
func staffs_of(enemies: Array[StringName], elites: Array[StringName], room: int, depth: int, place: int) -> Array:
	var staffs: Array = []
	for at in elites.size():
		var rows: Array = []
		if elites[at] != &"":
			var style: StringName = _styles.get(enemies[at] if at < enemies.size() else &"", StaffRecipe.FAR)
			rows = EliteStaffs.rows_of(rules, builder, sim, room, depth, filled, style, pool, place)
			filled += EliteStaffs.count_at(depth)
		staffs.append(rows)
	return staffs
