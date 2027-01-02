extends "res://tests/support/screenshot.gd"
## Elites with their rolled staffs against fighter bots that read the shots and walk by them
## (tests/support/pattern_reader.gd), one elite a fight, in the split test map's court: how long it lives,
## what it takes of the wizards, how often it downs one, and what it does to itself. For the difficulty of
## the staffs an elite is rolled (gameplay/run/elite_staffs.gd); it checks only that each fight was
## played. Not a test: run it by hand, a stretch of `--fights` at a time.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/bots/elite_fights.gd -- --depth=5 --fights=0-19
##
## `--depth=N` (5: its staffs' number and tiers), `--fights=A-B` (0-9: each its own roll and elite),
## `--players=N` (2), `--limit=S` (45: the most seconds a fight), `--recipe=<id>` (every elite holds that
## recipe on one staff of the recipe's own tier, whoever it suits).
##
## A line a fight, `ELITE <tab-separated>`: depth, fight, enemy, seconds, fell (1) or not, health taken of
## the wizards, downs, health it took of itself, its casts, the cards of each staff. Then `ELITES`: the means.

const BotScript := preload("res://bench/bots/bot.gd")
const GrownScript := preload("res://bench/bots/grown_builds.gd")
const ReaderScript := preload("res://tests/support/pattern_reader.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const RunScript := preload("res://gameplay/run/run.gd")
const EAST: int = 2
const FOES: Array[StringName] = [&"ember_imp", &"bone_husk", &"storm_fork", &"splinter", &"rime_crook", &"crypt_mite", &"bone_scepter", &"spitter",
	&"hoar_stave", &"whirl_rod", &"root_stave", &"brand_stave", &"tide_rod", &"glare_rod", &"twain_staff"]
## How far off the elite the wizards begin, and how much of its own health an elite here has: the more, the
## longer its staffs are seen.
const BEGIN_AT: float = 130.0
const HEALTH: float = 540.0


## A fighter that reads the shots in the room and walks by that.
class Reading extends "res://bench/bots/bot.gd":
	var reader: ReaderScript = null
	var foe: Actor = null
	var wizard: Actor = null
	var floor_box := Rect2()
	var goal: Vector2 = Vector2.INF
	var ticks: int = 0

	func fill_frame(frame: InputFrame, delta: float) -> void:
		super.fill_frame(frame, delta)
		if not is_instance_valid(foe) or not is_instance_valid(wizard) or foe.is_dying() or wizard.is_down():
			return
		if ticks % ReaderScript.LOOK_EVERY == 0:
			goal = reader.way_out(wizard, foe.place(), floor_box)
		ticks += 1
		var way: Vector2 = goal - wizard.place()
		frame.set_move(way.limit_length(1.0) if way.length() > 1.0 else Vector2.ZERO)


var _flow: Node = null
var _registry: Node = null
var _players: int = 2
var _depth: int = 5
var _limit: float = 45.0
var _recipe: StringName = &""
var _bots: Array[Reading] = []
var _elite: Actor = null
var _taken: float = 0.0
var _own: float = 0.0
var _downs: int = 0
var _casts: int = 0
## What the elite hurt the wizards and itself with, by the hit's kind and card.
var _taken_by: Dictionary[String, float] = {}
var _own_by: Dictionary[String, float] = {}
var _sums := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Events", "Projectiles"]):
		return
	_flow = root.get_node("Flow")
	_registry = root.get_node("Registry")
	var fights := Vector2i(0, 9)
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--depth": _depth = value.to_int()
			"--fights": fights = Vector2i(value.get_slice("-", 0).to_int(), value.get_slice("-", 1).to_int())
			"--players": _players = clampi(value.to_int(), 1, 4)
			"--limit": _limit = value.to_float()
			"--recipe": _recipe = StringName(value)
	var events: EventBus = EventBus.of(root)
	events.player_downed.connect(func(_player: int) -> void: _downs += 1)
	events.hit_landed.connect(_on_hit)
	events.cast_winding.connect(_on_winding)
	for index in _players:
		var bot := Reading.new()
		if not bot.join(index, BotScript.Mode.FIGHTER, root.get_node("PlayerInput"), _flow):
			fail("bot %d could not join" % (index + 1))
			return
		_bots.append(bot)
	for fight in range(fights.x, fights.y + 1):
		if not await _play(fight):
			break
	for bot in _bots:
		bot.leave()
	var count: float = maxf(_sums[0], 1.0)
	print("ELITES depth %d %s: %d fights, %.1f s, %.0f%% fell, took %.1f (%.2f a second), %.2f downs, %.1f of itself, %.1f casts" % [_depth, _recipe, int(count), _sums[1] / count, 100.0 * _sums[2] / count, _sums[3] / count, _sums[3] / maxf(_sums[1], 1.0), _sums[4] / count, _sums[5] / count, _sums[6] / count])


## The staffs of fight `fight`'s elite `foe` as Run would roll them; with `--recipe`, one staff of it.
func _rows(fight: int, foe: EnemyBase) -> Array:
	var rules: Dictionary = RunScript.elite_rules(_registry)
	var builder: StaffBuilder = RunScript.elite_builder(_registry, (_registry.call(&"run_content") as RunContent).cards)
	var sim := Sim.seeded(fight + 1)
	if _recipe == &"":
		return EliteStaffs.rows_of(rules, builder, sim, EAST, _depth, 0, EliteStaffs.style_of(foe))
	var recipe := _registry.call(&"get_resource", StaffRecipe.FOLDER, _recipe) as StaffRecipe
	for again in 40:
		var stack: ItemStack = StaffRoll.roll(rules[EliteStaffs.TIER_RULES[recipe.least_tier]], StaffRoll.dice_of(sim, EliteStaffs.PURPOSE, EAST, again))
		var build: Array[StringName] = builder.fill(recipe, stack, mini(EliteStaffs.BUILD_CARDS[recipe.least_tier], stack.slots()), StaffBuilder.Dice.new(sim, EliteStaffs.BUILD_PURPOSE, EAST, again * EliteStaffs.BUILD_ROLLS))
		if not build.is_empty():
			stack.cards = stack.fit(build)
			return [StaffRow.of(stack)]
	return []


func _play(fight: int) -> bool:
	var foe := _registry.call(&"get_resource", &"enemies", FOES[fight % FOES.size()]) as EnemyBase
	if _recipe != &"":
		var recipe := _registry.call(&"get_resource", StaffRecipe.FOLDER, _recipe) as StaffRecipe
		foe = _registry.call(&"get_resource", &"enemies", [&"ember_imp", &"rime_crook"][fight % 2] if recipe.suits.has(StaffRecipe.FAR) else [&"bone_husk", &"splinter"][fight % 2]) as EnemyBase
	var rows: Array = _rows(fight, foe)
	var map: BiomeMap = BiomeMaps.split(_registry)
	map.room_kinds[1] = &"fight"
	map.room_kinds[EAST] = &"challenge"
	seed(fight + 1)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.of([foe.id], 0, 0, 0.0, 0.0, [&"faster"], [rows])]
	if not _flow.call("start_biome", 0, map, fights) or not await wait_for(func() -> bool: return _flow.call("get_wizard", _players - 1) != null):
		fail("fight %d did not start" % fight)
		return false
	for bot in _bots:
		# Its whole build, as it leaves the hub: the premade staff the hub's errand would put on its hand with it.
		if not bot.draw(_players) or not GrownScript.grow(_flow.call("get_wizard", bot.player) as Actor, bot.build, 0):
			fail("P%d has no build" % (bot.player + 1))
	# Into the court, whose fight then begins.
	for seat in _players:
		var door: Vector2 = BiomeMaps.socket_point(_registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 48.0
		Actor.set_place_of(_flow.call("get_wizard", seat) as Actor, door + Vector2(0.0, 6.0 * seat))
	await settle(10)
	_flow.call("stand_all_now")
	_elite = null
	if not await wait_for(_find, 300):
		fail("fight %d: the elite did not stand" % fight)
		return false
	_elite.health.max_health = HEALTH
	_elite.health.health = HEALTH
	var reader := ReaderScript.new()
	var grid: RoomGrid = _elite.projectiles.grid()
	var box: Rect2 = grid.place_rect(grid.place_at(_elite.place()))
	for seat in _players:
		var wizard := _flow.call("get_wizard", seat) as Actor
		var bot: Reading = _bots[seat]
		bot.reader = reader
		bot.foe = _elite
		bot.wizard = wizard
		bot.floor_box = box.grow(-40.0)
		var way := Vector2.from_angle(TAU * float(seat) / float(_players) + 0.4) * BEGIN_AT
		Actor.set_place_of(wizard, (_elite.place() + way).clamp(bot.floor_box.position, bot.floor_box.end))
	_taken = 0.0
	_own = 0.0
	_taken_by.clear()
	_own_by.clear()
	_downs = 0
	_casts = 0
	var ticks: int = 0
	while is_instance_valid(_elite) and not _elite.is_dying() and ticks < _limit * 60.0 and _stands():
		await physics_frame
		ticks += 1
		if is_instance_valid(_elite):
			reader.look(_elite.projectiles, _elite.spells)
	var fell: bool = not is_instance_valid(_elite) or _elite.is_dying()
	var held := PackedStringArray()
	for row: Array in rows:
		held.append("+".join(row[StaffRow.CARDS] as PackedStringArray).rstrip("+") + "x%.2f" % (row[StaffRow.NUMBERS] as PackedFloat64Array)[7])
	print("ELITE\t%d\t%d\t%s\t%.1f\t%d\t%.1f\t%d\t%.1f\t%d\t%s\t%s" % [_depth, fight, foe.id, ticks / 60.0, int(fell), _taken, _downs, _own, _casts, " | ".join(held), "%s itself %s" % [_taken_by, _own_by]])
	for at in _sums.size():
		_sums[at] += [1.0, ticks / 60.0, float(fell), _taken, float(_downs), _own, float(_casts)][at]
	_elite = null
	_flow.call("stop_run")
	await settle(3)
	return true


func _find() -> bool:
	for enemy: Node in _flow.get(&"_enemies"):
		var body := enemy as Actor
		if body != null and body.is_elite() and not body.is_spawning():
			_elite = body
	return _elite != null


func _stands() -> bool:
	for seat in _players:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null and not wizard.is_down():
			return true
	return false


func _on_hit(caster: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	if not is_instance_valid(_elite) or caster != _elite.id or kind == &"heal":
		return
	var by: String = "%s/%s" % [kind, card]
	if target == _elite:
		_own += amount
		_own_by[by] = _own_by.get(by, 0.0) + amount
	elif target is Actor and (target as Actor).home_controller != null and (target as Actor).home_controller.seat >= 0:
		_taken += amount
		_taken_by[by] = _taken_by.get(by, 0.0) + amount


func _on_winding(caster: int, _staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, _seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _cards: Array[StringName], _shares: PackedFloat32Array) -> void:
	if is_instance_valid(_elite) and caster == _elite.id:
		_casts += 1
