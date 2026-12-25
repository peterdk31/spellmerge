extends "res://tests/support/suite.gd"
## What an AI makes of the gardens' flower beds (docs/milestones/castle-gardens.md, "Enemies"): one that
## looks for a bed stands so its shot crosses one, and not for ever (gameplay/ai/behaviours/across_bed.gd);
## one that tends throws water at a burnt bed a throw away (tend.gd); and the floor's map says which
## element brings a shut cell back (core/base/floor_lends.gd, gameplay/cover/cover_moves.gd).
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const MovesScript := preload("res://gameplay/cover/cover_moves.gd")
const FROST_BED: CoverKind = preload("res://content/cover/frost_bed/frost_bed.tres")
const FIRE_BED: CoverKind = preload("res://content/cover/fire_bed/fire_bed.tres")
const CELL: float = float(CoverLayout.CELL)

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.entities = own(EntitiesScript.new()) as EntitiesScript
	fx.entities.events = fx.bus
	fx.entities.projectiles = fx.projectiles
	root.add_child(fx.entities)
	fx.players[0].health.max_health = 100000.0
	fx.players[0].health.health = 100000.0
	fx.players[0].set_local_place(Vector2(200.0, 0.0))


func after_each() -> void:
	fx.free_all()


## A bed of `columns` by `rows` cells from `at` in room `room`, told as the cover area tells it: open and lending
## fire, or `burnt` and brought back by water.
func _bed(at: Vector2, columns: int, rows: int, burnt: bool = false, room: int = 0) -> FloorLends:
	var bed := FloorLends.new()
	bed.lay(at, columns, rows)
	bed.elements = [&"fire"] as Array[StringName]
	bed.menders = [&"water"] as Array[StringName]
	bed.bounds = Rect2(at, Vector2(columns, rows) * CELL)
	for cell in columns * rows:
		bed.put(cell, 0 if burnt else 1, 1 if burnt else 0)
	fx.bus.floor_lends_told.emit(room, bed)
	return bed


## A foe of `rows` of cards that looks for a bed `seeks` seconds, and keeps staff `tends` for tending.
func _foe(rows: Array, at: Vector2, seeks: float = 0.0, tends: int = -1) -> Actor:
	var data: EnemyBase = Fixture.staffed(rows)
	if tends >= 0:
		data.staffs[tends].uses = [StaffUses.TEND] as Array[StringName]
	var body: Actor = fx.enemy(data.scene, data, at)
	var profile := Fixture.exact().duplicate() as AIProfile
	profile.seeks_beds = seeks
	Fixture.ai(body).profile = profile
	Fixture.ai(body).started(body)
	return body


func _crosses(bed: FloorLends, body: Actor) -> bool:
	return bed.crossed(body.aim_pivot(), fx.players[0].aim_pivot(), PackedFloat64Array(), PackedByteArray()) > 0


func test_it_walks_till_a_bed_is_on_its_line_then_shoots() -> void:
	var bed: FloorLends = _bed(Vector2(136.0, 64.0), 8, 2)
	var body: Actor = _foe([["bolt"]], Vector2(80.0, 0.0), 6.0)
	check(not _crosses(bed, body), "the bed is off its line at first")
	var shots: Array[bool] = []
	body.caster.cast_done.connect(func(_staff: int, _from: Vector2, _way: Vector2) -> void: shots.append(_crosses(bed, body)))
	fx.run_all(160)
	check(not shots.is_empty(), "it shoots")
	check(shots.all(func(across: bool) -> bool: return across), "only across the bed: %s" % [shots])


func test_without_the_habit_it_shoots_from_where_it_is() -> void:
	var bed: FloorLends = _bed(Vector2(136.0, 64.0), 8, 2)
	var body: Actor = _foe([["bolt"]], Vector2(80.0, 0.0))
	fx.run_all(80)
	check(not _crosses(bed, body), "it never looked: %s" % body.position)


func test_it_does_not_look_for_ever() -> void:
	_bed(Vector2(136.0, 64.0), 8, 2)
	var body: Actor = _foe([["bolt"]], Vector2(80.0, 0.0), 2.0)
	# It cannot get there.
	body.mover.speed = 0.0
	var shot: Array[int] = [0]
	body.caster.cast_done.connect(func(_staff: int, _from: Vector2, _way: Vector2) -> void: shot[0] += 1)
	fx.run_all(24)
	check_equal(shot[0], 0, "it looks first")
	fx.run_all(40)
	check(shot[0] > 0, "then it shoots as it stands")


func test_with_every_bed_shut_it_does_not_look() -> void:
	_bed(Vector2(136.0, 64.0), 8, 2, true)
	var body: Actor = _foe([["bolt"]], Vector2(80.0, 0.0), 6.0)
	fx.run_all(8)
	check(Fixture.ai(body).brain.behaviour.name() != "across a bed", "nothing to look for")


func test_it_waters_a_burnt_bed_a_throw_away() -> void:
	var bed: FloorLends = _bed(Vector2(40.0, 120.0), 6, 4, true)
	var body: Actor = _foe([["bolt"], ["slow", "water", "lob"]], Vector2(80.0, 0.0), 0.0, 1)
	var wet: Array[Vector2] = []
	fx.bus.floor_touched.connect(func(_actor: int, element: StringName, at: Vector2, _radius: float, _tag: int) -> void:
		if element == &"water":
			wet.append(at))
	fx.run_all(200)
	check(not wet.is_empty(), "it throws")
	check(wet.all(func(at: Vector2) -> bool: return bed.bounds.grow(CELL).has_point(at)), "at the bed: %s in %s" % [wet, bed.bounds])
	check(body.is_inside_tree(), "and stands")


func test_no_burnt_bed_no_water() -> void:
	_bed(Vector2(40.0, 120.0), 6, 4)
	_foe([["bolt"], ["slow", "water", "lob"]], Vector2(80.0, 0.0), 0.0, 1)
	var wet: Array[int] = [0]
	fx.bus.floor_touched.connect(func(_actor: int, element: StringName, _at: Vector2, _radius: float, _tag: int) -> void:
		if element == &"water":
			wet[0] += 1)
	fx.run_all(120)
	check_equal(wet[0], 0, "its water is kept for the beds")


func test_the_spot_is_a_throw_away_and_amid_others() -> void:
	var bed: FloorLends = _bed(Vector2.ZERO, 12, 3, true)
	check_equal(bed.shut, 36, "all shut")
	var spot: Vector2 = bed.mend_spot(&"water", Vector2(0.0, 24.0), 100.0)
	check(absf(spot.x - 100.0) <= CELL and spot.y == 24.0, "in the middle row, 100 px off: %s" % spot)
	check_equal(bed.mend_spot(&"fire", Vector2.ZERO, 100.0), Vector2.INF, "fire brings none back")
	bed.put(18, 1, 1)
	check_equal([bed.shut, bed.thirsty, bed.open], [35, 1, 1], "one open, that water would make spread")
	check_equal(bed.mend_spot(&"water", Vector2.ZERO, 100.0, true), Vector2(6.5, 1.5) * CELL, "asked for by itself")
	for cell in 36:
		bed.put(cell, 1)
	check_equal([bed.shut, bed.mend_spot(&"water", Vector2.ZERO, 100.0)], [0, Vector2.INF], "none shut")


## Worked out from the kinds' own rows: water for what burnt, fire for what froze, nothing for an open flower.
func test_the_kinds_say_what_brings_them_back() -> void:
	var moves: RefCounted = MovesScript.of([FROST_BED, FIRE_BED] as Array[CoverKind])
	for case: Array in [[0, FROST_BED, &"burnt", &"water"], [0, FROST_BED, &"open", &"water"], [0, FROST_BED, &"watered", &""], [0, FROST_BED, &"sated", &""], [1, FIRE_BED, &"frozen", &"fire"], [1, FIRE_BED, &"open", &"water"]]:
		var number: int = moves.mends_table[int(case[0]) * moves.width + (case[1] as CoverKind).state_at(case[2])]
		check_equal(moves.elements[number - 1] if number > 0 else &"", case[3], "%s, %s" % [(case[1] as CoverKind).id, case[2]])


## Its throw at a spot is no attack its team is called to: a call would turn it at its target.
func test_it_calls_nobody_to_a_bed() -> void:
	var bed: FloorLends = _bed(Vector2(40.0, 120.0), 6, 4, true)
	var body: Actor = _foe([["bolt"], ["slow", "water", "lob"]], Vector2(80.0, 0.0), 0.0, 1)
	Fixture.ai(body).brain.profile.teamwork = 1.0
	fx.staffed_enemy([["bolt"]], Vector2(80.0, -40.0))
	var wet: Array[Vector2] = []
	fx.bus.floor_touched.connect(func(_actor: int, element: StringName, at: Vector2, _radius: float, _tag: int) -> void:
		if element == &"water":
			wet.append(at))
	fx.run_all(200)
	check(not wet.is_empty(), "it throws")
	check(wet.all(func(at: Vector2) -> bool: return bed.bounds.grow(CELL).has_point(at)), "at the bed: %s in %s" % [wet, bed.bounds])


func test_it_takes_the_bed_beside_it_whatever_room_is_told_first() -> void:
	_bed(Vector2(2000.0, 120.0), 6, 4, true, 0)
	var near: FloorLends = _bed(Vector2(40.0, 120.0), 6, 4, true, 1)
	var body: Actor = _foe([["bolt"], ["slow", "water", "lob"]], Vector2(80.0, 0.0), 0.0, 1)
	var wet: Array[Vector2] = []
	fx.bus.floor_touched.connect(func(_actor: int, element: StringName, at: Vector2, _radius: float, _tag: int) -> void:
		if element == &"water":
			wet.append(at))
	fx.run_all(200)
	check(not wet.is_empty() and wet.all(func(at: Vector2) -> bool: return near.bounds.grow(CELL).has_point(at)), "the near one: %s" % [wet])
	check(body.position.x < 400.0, "it goes to no far bed: %s" % body.position)
