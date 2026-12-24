extends "res://tests/support/screenshot.gd"
## Screenshots of the elites' bullet patterns (content/staff_recipes, role `pattern`; docs/milestones/
## run-loop.md, RL5b): `elite_pattern_<id>`, each let go again and again by an elite spitter in the split test
## map's court (tests/support/biome_maps.gd), P1 walking a way through it that the solver found
## (tests/support/way_through.gd, on the same casts): the thin line is that way, the bright part the second
## to come, both of its hurtbox. A wizard touched on it fails the script. `--only=<id>` takes one alone.

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const RunScript := preload("res://gameplay/run/run.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const WEST: int = 1
const EAST: int = 2
## A hand the elite never casts from, so its casts count from none as the solver's do (a ring's turn goes by it).
const HAND: int = 3
## An open room, so nothing stands in a pattern's way.
const OPEN_ROOM: StringName = &"crypt_lair"
## How long each is played, and from when on the picture may be taken.
## The way keeps this much clearer of the shots than it must: a tick's flight, which the two worlds may differ by.
const CLEAR: float = 6.0
const SECONDS: float = 6.0
const FROM: float = 2.0
## The ticks before the picture in which the wizard has walked, and after it whose way is drawn bright.
const AHEAD: int = 60

var _flow: Node
var _registry: Node
## What touched the wizard.
var _touched: PackedStringArray = PackedStringArray()


## The way drawn over the floor: all of it thin, what is to come bright.
class Way:
	extends Node2D
	var way: PackedVector2Array = PackedVector2Array()
	var ahead: PackedVector2Array = PackedVector2Array()

	func _draw() -> void:
		if way.size() > 1:
			draw_polyline(way, Color(1.0, 1.0, 1.0, 0.35), 1.0)
		if ahead.size() > 1:
			draw_polyline(ahead, Color(0.55, 1.0, 0.6, 0.95), 2.0)
			draw_circle(ahead[ahead.size() - 1], 3.0, Color(0.55, 1.0, 0.6, 0.95))


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Registry", "Spells", "Projectiles", "Tick"]):
		return
	_flow = root.get_node("Flow")
	_registry = root.get_node("Registry")
	EventBus.of(root).hit_landed.connect(func(_caster: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
		if target == _flow.call("get_wizard", 0):
			_touched.append("%s/%s %.1f" % [kind, card, amount]))
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var only: StringName = &""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = StringName(arg.get_slice("=", 1))
	for found: Resource in _registry.call("get_all", StaffRecipe.FOLDER):
		var recipe := found as StaffRecipe
		if recipe.role == StaffRecipe.PATTERN and (only == &"" or only == recipe.id):
			if not await _picture(recipe):
				return


## `recipe`'s own cards with a fire in its first open slot of an element, so it has a colour.
func _build(recipe: StaffRecipe) -> Array[StringName]:
	var out: Array[StringName] = []
	for at in recipe.slots.size():
		if recipe.open_kind(at) == &"element":
			out.append(&"fire")
		elif recipe.open_kind(at) == &"":
			out.append(recipe.words(at)[0])
	return out


func _picture(recipe: StaffRecipe) -> bool:
	var build: Array[StringName] = _build(recipe)
	var staff := StaffBase.new()
	staff.id = &"pattern"
	staff.slots = 8
	staff.cooldown = 0.6
	staff.max_mana = 1000.0
	staff.mana_regen = 1000.0
	var elite: Actor = await _staged(recipe)
	if elite == null:
		return false
	var spells := root.get_node("Spells") as SpellsScript
	var compiled: CompiledStaff = spells.compile_staff(build, staff)
	var wait: float = compiled.casts[0].wind_up + compiled.casts[0].delay + 0.1
	var solved: WayThrough = _solved(compiled, wait, _floor_round(elite))
	# Straight below it.
	var way: PackedVector2Array = solved.path_from(2 + WayThrough.ANGLES)
	if way.is_empty():
		fail("%s: no way through" % recipe.id)
		return false
	# The fullest moment past FROM, a second's way before its end.
	var best: int = int(FROM * 60.0) / WayThrough.STEP
	for step in range(best, way.size() - AHEAD / WayThrough.STEP):
		if solved.shots_at[step] > solved.shots_at[best]:
			best = step
	spells.install_staff(elite.id, HAND, compiled)
	return await _played(recipe, elite, wait, way, best)


## The open room with an elite standing still in its middle, letting go of nothing by itself; null (and a
## fail) when it does not come to that.
func _staged(recipe: StaffRecipe) -> Actor:
	var map: BiomeMap = BiomeMaps.split(_registry, [0, 0, 0], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, OPEN_ROOM] as Array[StringName])
	map.room_kinds[WEST] = &"fight"
	map.room_kinds[EAST] = &"challenge"
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.of([&"spitter"], 0, 0, 0.0, 0.0, [&"faster"], [[]])]
	if not _flow.call("start_biome", 0, map, fights) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null):
		fail("%s: the biome did not start" % recipe.id)
		return null
	await settle(20)
	Actor.set_place_of(_flow.call("get_wizard", 0) as Actor, BiomeMaps.socket_point(_registry, map, 0, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 48.0)
	await settle(10)
	_flow.call("stand_all_now")
	var found: Array[Actor] = []
	if not await wait_for(func() -> bool:
		found.clear()
		for enemy: Node in _flow.get(&"_enemies"):
			var body := enemy as Actor
			if body != null and body.is_elite() and not body.is_spawning():
				found.append(body)
		return not found.is_empty(), 240):
		fail("%s: the elite did not stand" % recipe.id)
		return null
	var elite: Actor = found[0]
	elite.ticking = false
	var grid: RoomGrid = elite.projectiles.grid()
	Actor.set_place_of(elite, grid.place_rect(grid.place_at(elite.place())).get_center())
	return elite


## The room's floor round `elite`, up to the wall each way.
func _floor_round(elite: Actor) -> Rect2:
	var grid: RoomGrid = elite.projectiles.grid()
	var out := Rect2()
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		var far: float = 0.0
		while far < 400.0 and not grid.circle_blocked(elite.place() + way * (far + 2.0), 0.0):
			far += 2.0
		out = out.expand(way * far)
	return out


## The same casts in a world of the solver's own with `floor_round` for a room.
func _solved(compiled: CompiledStaff, wait: float, floor_round: Rect2) -> WayThrough:
	var shots := ManagerScript.new()
	shots.events = EventsScript.new()
	var spells := SpellsScript.new()
	spells.registry = _registry
	spells.bind(shots, shots.events)
	shots.set_cap(2048)
	var solved := WayThrough.new(spells, shots)
	solved.keep = true
	solved.body += CLEAR
	solved.room = floor_round
	solved.play([compiled] as Array[CompiledStaff], PackedFloat32Array([wait]), SECONDS, 0.0)
	spells.free()
	shots.free()
	return solved


## The same casts in the game, the wizard on its way `way`, and the picture after step `best` of it.
func _played(recipe: StaffRecipe, elite: Actor, wait: float, way: PackedVector2Array, best: int) -> bool:
	var wizard := _flow.call("get_wizard", 0) as Actor
	var spells := root.get_node("Spells") as SpellsScript
	var middle: Vector2 = elite.place()
	var overlay := Way.new()
	overlay.z_index = 50
	elite.get_parent().add_child(overlay)
	Actor.set_place_of(overlay, elite.global_position)
	# The way is its hurtbox's, over its feet.
	var feet: Vector2 = middle - wizard.hurtbox.offset
	Actor.set_place_of(wizard, feet + way[0])
	await settle(40)
	_touched.clear()
	var since: float = INF
	for tick in (best + 1) * WayThrough.STEP:
		# Its own step, which would say where it casts from, does not run.
		elite.projectiles.call("set_anchor", elite.id, middle)
		spells.set_aim(elite.id, middle, Vector2.RIGHT)
		if since >= wait and spells.cast_staff(elite.id, HAND, middle, Vector2.RIGHT, 1000.0) != SpellsScript.REFUSED:
			since = 0.0
		Actor.set_place_of(wizard, feet + way[mini(tick / WayThrough.STEP, way.size() - 1)])
		await physics_frame
		since += 1.0 / 60.0
	if not _touched.is_empty():
		fail("%s: the wizard was touched on the way the solver found (%s)" % [recipe.id, _touched])
		return false
	overlay.way = way.slice(0, best + 1)
	overlay.ahead = way.slice(best, best + AHEAD / WayThrough.STEP)
	overlay.queue_redraw()
	save(await grab(), "elite_pattern_%s" % recipe.id)
	_flow.call("stop_run")
	await settle(10)
	return not _failed
