extends "res://tests/support/suite.gd"
## The crypt's seven with a trick each (docs/milestones/crypt-enemies.md): all are met, none in the first rows, where a new
## player learns to play, and no fight room as the game fills it holds more than two different ones.

const SEVEN: Array[StringName] = [&"brand_stave", &"glare_rod", &"hoar_stave", &"root_stave", &"tide_rod", &"twain_staff", &"whirl_rod"]
## The first row of the crypt any of them stands in.
const FIRST_ROW: int = 3
## The chamber run's crypt: its rows; and a budget above its biggest room's with four players.
const ROWS: int = 12
const BUDGET: int = 40

var _content: RunContent = null


func before_each() -> void:
	_content = (root.get_node("Registry") as Node).call("run_content") as RunContent


func _pool(depth: int) -> Array[EnemyBase]:
	return _content.enemy_pool(&"crypt", depth)


func _tricky(pool: Array[EnemyBase]) -> Array[StringName]:
	var found: Array[StringName] = []
	for foe in pool:
		if foe.has_trick:
			found.append(foe.id)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found


func test_the_first_rows_have_none_and_the_last_all_seven() -> void:
	for depth in FIRST_ROW:
		check_equal(_tricky(_pool(depth)), [] as Array[StringName], "row %d" % depth)
	check_equal(_tricky(_pool(ROWS - 2)), SEVEN, "all are met before the boss")


func test_a_room_holds_two_kinds_of_them_at_most() -> void:
	var met: Dictionary[StringName, bool] = {}
	for depth in range(FIRST_ROW, ROWS):
		var pool: Array[EnemyBase] = _pool(depth)
		var tricky: Array[StringName] = _tricky(pool)
		for key in 40:
			var picked: Array[StringName] = RoomFill.spend(pool, BUDGET, MapDice.new(Sim.seeded(key), &"test", depth, 1), 0)
			var kinds: Dictionary[StringName, bool] = {}
			for id in picked:
				if tricky.has(id):
					kinds[id] = true
					met[id] = true
			check(kinds.size() <= 2, "row %d: %s" % [depth, picked])
	check_equal(met.size(), SEVEN.size(), "and every one of them comes")
