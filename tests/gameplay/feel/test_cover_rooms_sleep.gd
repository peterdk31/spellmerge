extends "res://tests/support/suite.gd"
## Ground cover views asleep (gameplay/feel/cover_rooms.gd, "Asleep"; web performance, 2026-12-25): one
## that gives off nothing and whose bodies stand still is not stepped while it is switched off, or shown
## with its cells off the picture. Played beside the same rooms never let sleep, through moves of the
## picture, switches, fires, water and walkers: what the picture meets is the same every frame.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const CoverRoomsScript := preload("res://gameplay/feel/cover_rooms.gd")
const CoverScript := preload("res://gameplay/feel/cover.gd")
const CoverFlatScript := preload("res://gameplay/feel/cover_flat.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
var fixture_grass: CoverKind = preload("res://tests/core/fixtures/cover_content/cover/test_grass/test_grass.tres")

const ROOM: StringName = &"arena_04"
const ROOMS: int = 5
const SPACING: float = 1100.0
const FRAMES: int = 900
const PICTURE := Vector2(640.0, 360.0)

var _registry: RegistryScript
var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func after_each() -> void:
	_world.free_all()


## ROOMS rooms in a row, grown with the test grass and every flat kind of the game, thinly.
func _rooms(sleeps: bool) -> CoverRoomsScript:
	var rooms := own(CoverRoomsScript.new(0)) as CoverRoomsScript
	rooms.registry = _registry
	rooms.lets_sleep = sleeps
	root.add_child(rooms)
	var room: RoomBase = _registry.get_resource(&"rooms", ROOM) as RoomBase
	var kinds: Array[CoverKind] = []
	for found: Resource in _registry.get_all(&"cover") + [fixture_grass]:
		var kind := found as CoverKind
		if kind == fixture_grass or kind.look == CoverKind.Look.FLAT:
			kind = kind.duplicate(true) as CoverKind
			kind.biomes = [room.biome] as Array[StringName]
			kind.fill_density = 0.05
			kinds.append(kind)
	rooms.first().use_kinds(kinds)
	for number in ROOMS:
		var layout := own(room.build()) as Node2D
		layout.position = Vector2(number * SPACING, 0.0)
		rooms._on_room_built(ROOM, number, layout)
		rooms._views[number].lay(rooms.first().laid_at(ROOM, layout.position, 0))
	return rooms


## What view `view` draws with, as handed over by its last step.
func _drawn(view: CoverScript) -> Array:
	var out: Array = [view._times.get_data(), view._times_dirty, view._sent_count, view._send[view._sent].slice(0, maxi(view._sent_count, 0)), view._stirs_version, view._dirty, view._shown, view.motes.given]
	for index in view._batches.size():
		out.append(view._rows[index])
		var flat: CoverFlatScript = view._flats[index]
		if flat != null:
			out.append_array([flat._cells.get_data(), flat._open.picture.get_data(), flat.is_settled()])
	return out


## Some cells of room `number` in any of their states (`lit`), or every cell back at rest.
func _change(both: Array[CoverRoomsScript], dice: RandomNumberGenerator, number: int, lit: bool) -> void:
	var laid: CoverLayout = both[0].view_of(number).layout
	var cells := PackedInt32Array()
	var states := PackedInt32Array()
	for cell in laid.cells.size():
		if laid.cells[cell] > 0 and (not lit or dice.randf() < 0.1):
			cells.append(cell)
			states.append(dice.randi_range(0, laid.kinds[laid.cells[cell] - 1].states.size() - 1) if lit else 0)
	for rooms in both:
		rooms._on_cover_changed(number, cells, states)


func test_a_view_asleep_draws_as_one_stepped_every_frame() -> void:
	var slept: CoverRoomsScript = _rooms(true)
	var stepped: CoverRoomsScript = _rooms(false)
	var both: Array[CoverRoomsScript] = [slept, stepped]
	var walker: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	# Pillars in the grass: they never move, and each room has some.
	for n in 12:
		_world.actor(Vector2((n / 3 + 1) * SPACING + 90.0 + (n % 3) * 150.0, 120.0 + (n % 2) * 100.0), [&"mover"])
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var picture := Rect2(Vector2.ZERO, PICTURE)
	var differs: String = ""
	var asleep_shown: int = 0
	var asleep_hidden: int = 0
	var met: int = 0
	var walked: int = 0
	var woke_met: int = 0
	var was: PackedByteArray = slept._asleep.duplicate()
	for frame in FRAMES:
		var now: float = 1.0 + frame / 60.0
		if frame % 40 == 0:
			picture.position = Vector2(dice.randf_range(-300.0, SPACING * ROOMS), dice.randf_range(-200.0, 300.0))
		picture.position.x += 6.0
		if frame % 25 == 0:
			walker.global_position = Vector2(dice.randf_range(0.0, SPACING * ROOMS), dice.randf_range(60.0, 300.0))
			walker.placed()
			_world.run(1)
		elif frame % 25 < 8:
			# Then a short walk through the grass, and a stand.
			walker.global_position.x += 7.0
			_world.run(1)
		if frame % 30 == 0:
			_change(both, dice, 1 + (frame / 30) % (ROOMS - 1), frame % 90 == 0)
		for rooms in both:
			rooms.step(now, _world.table, picture.get_center(), null, picture)
		for number in range(1, ROOMS):
			walked += slept._reach.counts[number]
			var view: CoverScript = slept._views[number]
			asleep_shown += 1 if slept._asleep[number] == CoverRoomsScript.ASLEEP_SHOWN else 0
			asleep_hidden += 1 if slept._asleep[number] == CoverRoomsScript.ASLEEP_HIDDEN else 0
			if view.visible and picture.intersects(view.layout.rect()):
				met += 1
				woke_met += 1 if was[number] != CoverRoomsScript.AWAKE else 0
				if slept._asleep[number] != CoverRoomsScript.AWAKE:
					differs = "view %d sleeps on the picture at frame %d" % [number, frame]
				elif _drawn(view) != _drawn(stepped._views[number]):
					differs = "view %d at frame %d" % [number, frame]
		was = slept._asleep.duplicate()
		# Shown and hidden after the step, as Feel's `unseen_rooms.gd` does.
		if frame % 13 == 0:
			var number: int = dice.randi_range(1, ROOMS - 1)
			var on: bool = dice.randf() < 0.7
			for rooms in both:
				rooms._views[number].visible = on
			if on and picture.intersects(slept._views[number].layout.rect()) and _drawn(slept._views[number]) != _drawn(stepped._views[number]):
				differs = "view %d shown at frame %d" % [number, frame]
		if differs != "":
			break
	check_equal(differs, "", "every view on the picture draws the same, let sleep or not")
	check(asleep_shown > 100 and asleep_hidden > 50, "views slept shown and switched off (%d, %d)" % [asleep_shown, asleep_hidden])
	check(met > 300 and woke_met > 5, "views met the picture (%d), some straight from sleep (%d)" % [met, woke_met])
	check(walked > 50, "and were walked (%d)" % walked)


## Both rooms' views 1 shown beside the picture and stepped for `frames` from `from`.
func _step_both(both: Array[CoverRoomsScript], from: float, frames: int, pools: Array = [null, null]) -> void:
	var picture := Rect2(Vector2(SPACING + 760.0, 0.0), PICTURE)
	for frame in frames:
		for n in 2:
			both[n].step(from + frame / 60.0, _world.table, picture.get_center(), pools[n], picture)


## The water of view 1, stood on every cell or taken away.
func _flood(both: Array[CoverRoomsScript], stands: bool) -> void:
	var laid: CoverLayout = both[0]._views[1].layout
	var cells := PackedInt32Array()
	var states := PackedInt32Array()
	for cell in laid.cells.size():
		if laid.cells[cell] == 0:
			continue
		var kind: CoverKind = laid.kinds[laid.cells[cell] - 1]
		for state in kind.states.size():
			if kind.look == CoverKind.Look.FLAT and both[0]._views[1]._flats[laid.cells[cell] - 1]._is_open(state):
				cells.append(cell)
				states.append(state if stands else 0)
				break
	check(not cells.is_empty(), "some kind has a state that is water")
	for rooms in both:
		rooms._on_cover_changed(1, cells, states)


func test_water_that_changes_after_a_long_sleep_eases_from_then() -> void:
	var both: Array[CoverRoomsScript] = [_rooms(true), _rooms(false)]
	_step_both(both, 1.0, 5)
	_step_both(both, 9.0, 1)
	check_equal(int(both[0]._asleep[1]), CoverRoomsScript.ASLEEP_SHOWN, "it sleeps")
	_flood(both, true)
	_step_both(both, 9.0 + 1.0 / 60.0, 20)
	check_equal(_drawn(both[0]._views[1]), _drawn(both[1]._views[1]), "water let in while it slept")
	check(both[0]._views[1]._flats.any(func(flat: Variant) -> bool: return flat != null and (flat as CoverFlatScript)._open.is_easing()), "it still eases")
	# Long settled and asleep again, switched off, dried, and shown soon after.
	_step_both(both, 13.0, 200)
	_step_both(both, 30.0, 1)
	for rooms in both:
		rooms._views[1].visible = false
	_step_both(both, 30.0 + 1.0 / 60.0, 3)
	_flood(both, false)
	for rooms in both:
		rooms._views[1].visible = true
	_step_both(both, 30.1, 2)
	check_equal(_drawn(both[0]._views[1]), _drawn(both[1]._views[1]), "water gone just after it was switched off")


func test_a_fire_lit_after_a_long_sleep_owes_no_motes_of_the_sleep() -> void:
	var look := MoteSource.new()
	look.kind = &"source_test"
	look.rate = 6.0
	look.from = MoteSource.From.AREA
	look.size = Vector2(12.0, 6.0)
	look.colours = [&"fire", &"spark"] as Array[StringName]
	fixture_grass = fixture_grass.duplicate(true) as CoverKind
	fixture_grass.states[1].motes = [look] as Array[MoteSource]
	var mote := MoteKind.new()
	mote.id = &"source_test"
	mote.count = 1
	var both: Array[CoverRoomsScript] = [_rooms(true), _rooms(false)]
	var pools: Array = []
	for rooms in both:
		var pool := own(MotesScript.new(4096, 0, [mote] as Array[MoteKind])) as MotesScript
		root.add_child(pool)
		pools.append(pool)
		rooms.set_ramp_table(RampTableScript.new())
	_step_both(both, 1.0, 5, pools)
	_step_both(both, 9.0, 1, pools)
	check_equal(int(both[0]._asleep[1]), CoverRoomsScript.ASLEEP_SHOWN, "it sleeps")
	var laid: CoverLayout = both[0]._views[1].layout
	var cells := PackedInt32Array()
	for cell in laid.cells.size():
		if laid.cells[cell] > 0 and laid.kinds[laid.cells[cell] - 1].look != CoverKind.Look.FLAT:
			cells.append(cell)
	var states := PackedInt32Array()
	states.resize(cells.size())
	states.fill(1)
	for rooms in both:
		rooms._on_cover_changed(1, cells, states)
	_step_both(both, 9.0 + 1.0 / 60.0, 6, pools)
	var owed: Array = both.map(func(rooms: CoverRoomsScript) -> Array: return rooms._views[1].motes._streams.map(func(stream: Variant) -> float: return stream.owed))
	check_equal(owed[0], owed[1], "what its fires owe is the same")


func test_a_new_world_wakes_a_sleeping_view_before_it_lays_it_empty() -> void:
	var rooms: CoverRoomsScript = _rooms(true)
	_world.actor(rooms._views[1].layout.rect().get_center(), [&"mover"])
	_step_both([rooms, rooms] as Array[CoverRoomsScript], 1.0, 4)
	check(rooms._asleep[1] != CoverRoomsScript.AWAKE and rooms._reach.counts[1] > 0, "it sleeps round a body that stands in it")
	var room: RoomBase = _registry.get_resource(&"rooms", ROOM) as RoomBase
	rooms._on_room_built(ROOM, EventsScript.FIRST_ROOM, own(room.build()) as Node2D)
	check_equal(int(rooms._asleep[1]), CoverRoomsScript.AWAKE, "awake as the new world is laid")
	check(rooms._views[1].layout.cells.is_empty(), "and empty")


func test_a_quiet_view_is_not_stepped_and_wakes_for_a_walker() -> void:
	var rooms: CoverRoomsScript = _rooms(true)
	var walker: Actor = _world.actor(Vector2(-4000.0, 0.0), [&"mover"])
	var picture := Rect2(Vector2(SPACING + 1000.0, 0.0), Vector2(60.0, 60.0))
	for frame in 3:
		rooms.step(1.0 + frame / 60.0, _world.table, picture.get_center(), null, picture)
	check_equal(int(rooms._asleep[1]), CoverRoomsScript.ASLEEP_SHOWN, "shown beside the picture, it sleeps")
	var cells: Rect2 = rooms._views[1].layout.rect()
	walker.global_position = cells.get_center()
	walker.placed()
	_world.run(1)
	rooms.step(1.1, _world.table, picture.get_center(), null, picture)
	check_equal(int(rooms._asleep[1]), CoverRoomsScript.AWAKE, "a body in it wakes it")
	rooms.step(1.2, _world.table, picture.get_center(), null, picture)
	check_equal(int(rooms._asleep[1]), CoverRoomsScript.ASLEEP_SHOWN, "and one that stands still lets it sleep")


## A tuft stands on its foot, in its cell: past it reach its frame, its sway (at most twice the kind's) and
## the leans of `cover.gdshader` (the bodies', a shot's, a blast's, a boss's aim).
func test_no_tuft_draws_past_the_margin() -> void:
	const LEANS: float = CoverScript.BEND_PIXELS + 2.5 + 10.0 + 3.0
	for found: Resource in _registry.get_all(&"cover"):
		var kind := found as CoverKind
		if kind.look == CoverKind.Look.FLAT:
			continue
		var drawn: Vector2 = Vector2(kind.frame_size) / float(ArtDetail.of(kind.sheet))
		var reach: float = maxf(drawn.x * 0.5 + kind.sway * 2.0 + LEANS, drawn.y)
		check(reach <= CoverRoomsScript.DRAW_MARGIN, "%s's tufts reach %.0f px past their cells" % [kind.id, reach])
