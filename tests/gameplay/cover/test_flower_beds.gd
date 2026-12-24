extends "res://tests/support/suite.gd"
## The gardens' flower beds (CG1, docs/milestones/castle-gardens.md, "What happens to a bed"): the kinds
## `<element>_bed` and their rims of buds, `<element>_bed_rim` (content/cover), played through the real cover
## area. What lands on a bed changes it, what flies over never; only open flowers lend; water opens the
## rim's buds, one square wider for a while. What a spell makes of it is tests/core/test_spell_beds.gd's.

const Kit := preload("res://tests/gameplay/cover/cover_kit.gd")
const BEDS: Array[CoverKind] = [preload("res://content/cover/fire_bed/fire_bed.tres"), preload("res://content/cover/frost_bed/frost_bed.tres"), preload("res://content/cover/lightning_bed/lightning_bed.tres")]
const RIMS: Array[CoverKind] = [preload("res://content/cover/fire_bed_rim/fire_bed_rim.tres"), preload("res://content/cover/frost_bed_rim/frost_bed_rim.tres"), preload("res://content/cover/lightning_bed_rim/lightning_bed_rim.tres")]
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"lightning"]
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")

var _kit: Kit


func after_each() -> void:
	if _kit != null:
		_kit.free_all()
		_kit = null


## A new room of `kind`; the cell tried.
func _bed(kind: CoverKind) -> int:
	if _kit != null:
		_kit.free_all()
	_kit = Kit.new(root, kind)
	return _kit.cell(5, 4)


## `element` lands on `cell`, and `seconds` go by.
func _land(element: StringName, cell: int, seconds: float = 0.0) -> void:
	_kit.touch(element, _kit.middle(cell))
	_kit.steps(1)
	if seconds > 0.0:
		_kit.wait(seconds)


## The room of the kit's cover (its first).
func _room() -> CoverRoom:
	return _kit.cover._rooms[0]


func _lent(cell: int) -> StringName:
	return _room().lends.at(_kit.middle(cell))


func test_their_data_is_sound() -> void:
	for kind: CoverKind in BEDS + RIMS:
		check_equal(kind.frame_size.y, kind.sheet.get_height(), "%s: a frame is as tall as its sheet, in the sheet's own pixels" % kind.id)
		_bed(kind)
		check_equal(_kit.problems(), PackedStringArray(), "%s: its data" % kind.id)
		check(kind.biomes.is_empty(), "%s: only a room's fields place it" % kind.id)
		for state in kind.states:
			check(state.lends == &"" or String(kind.id).begins_with(String(state.lends)), "%s: it lends its own element" % kind.id)
			for row in state.triggers:
				check(row.when != CoverTrigger.When.ELEMENT or (row.landing and (state.lends == &"" or row.element != state.lends)), "%s: only what lands, and never its own element on open flowers" % kind.id)


func test_an_open_bed_lends_and_a_rim_does_not() -> void:
	for i in 3:
		var cell: int = _bed(BEDS[i])
		check_equal(_lent(cell), ELEMENTS[i], "%s lends" % BEDS[i].id)
		cell = _bed(RIMS[i])
		check_equal(_lent(cell), &"", "%s: buds lend nothing" % RIMS[i].id)


func test_what_flies_over_never_hurts_it() -> void:
	for i in 3:
		var cell: int = _bed(BEDS[i])
		for element in ELEMENTS + ([&"water", &"void"] as Array[StringName]):
			_kit.world.bus.floor_passed.emit(PackedInt32Array([0]), PackedInt64Array([0]), [element] as Array[StringName], PackedVector2Array([_kit.middle(cell)]))
			_kit.steps(1)
			check_equal(_kit.state_of(cell), &"open", "%s over %s" % [element, BEDS[i].id])


func test_fire_burns_it_to_bare_soil_and_it_grows_back() -> void:
	for i in [1, 2] as Array[int]:
		var cell: int = _bed(BEDS[i])
		_land(&"fire", cell)
		check_equal([_kit.state_of(cell), _lent(cell)], [&"burning", &""], "%s burns, and lends nothing" % BEDS[i].id)
		_kit.wait(0.7)
		check_equal(_kit.state_of(cell), &"burnt", "bare soil")
		_land(&"fire", cell, 0.1)
		_land(&"frost", cell, 0.1)
		check_equal(_kit.state_of(cell), &"burnt", "where fire and frost do nothing")
		_kit.wait(11.5)
		check_equal(_kit.state_of(cell), &"burnt", "for twelve seconds")
		_kit.wait(0.5)
		check_equal([_kit.state_of(cell), _lent(cell)], [&"budding", &""], "then buds, which lend nothing")
		_kit.wait(3.1)
		check_equal([_kit.state_of(cell), _lent(cell)], [&"open", ELEMENTS[i]], "then flowers again")


func test_water_grows_a_burnt_bed_back_at_once() -> void:
	var cell: int = _bed(BEDS[1])
	_land(&"fire", cell, 1.0)
	_land(&"water", cell, 0.5)
	check_equal([_kit.state_of(cell), _lent(cell)], [&"open", &"frost"], "open")


func test_frost_freezes_it_six_seconds_and_again() -> void:
	for i in [0, 2] as Array[int]:
		var cell: int = _bed(BEDS[i])
		_land(&"frost", cell, 0.5)
		check_equal([_kit.state_of(cell), _lent(cell)], [&"frozen", &""], "%s frozen lends nothing" % BEDS[i].id)
		_kit.wait(4.0)
		_land(&"water", cell, 0.1)
		check_equal(_kit.state_of(cell), &"frozen", "water does nothing")
		_land(&"frost", cell, 5.5)
		check_equal(_kit.state_of(cell), &"frozen", "frost freezes it for six seconds again")
		_kit.wait(1.0)
		check_equal(_kit.state_of(cell), &"open", "then it thaws")


func test_fire_thaws_a_frozen_bed_and_no_more() -> void:
	for i in [0, 2] as Array[int]:
		var cell: int = _bed(BEDS[i])
		_land(&"frost", cell, 0.5)
		_land(&"fire", cell, 0.5)
		check_equal(_kit.state_of(cell), &"open", "%s: open, not burnt" % BEDS[i].id)


func test_its_own_element_lightning_and_void_do_nothing() -> void:
	for i in 3:
		var cell: int = _bed(BEDS[i])
		for element: StringName in [ELEMENTS[i], &"lightning", &"void", &"storm", &"oil"]:
			_land(element, cell)
			check_equal(_kit.state_of(cell), &"open", "%s on %s" % [element, BEDS[i].id])


## A bed with its rim in a room of floor, as a room lays them: water landing in the middle.
func test_water_opens_the_rim_one_square_wider_for_ten_seconds() -> void:
	for i in 3:
		_bed(FLOOR)
		var layout := own(Node2D.new()) as Node2D
		for part: Array in [[RIMS[i], Rect2(32.0, 32.0, 112.0, 80.0)], [BEDS[i], Rect2(48.0, 48.0, 80.0, 48.0)]]:
			var field := CoverField.new()
			field.kind = (part[0] as CoverKind).id
			field.position = (part[1] as Rect2).position
			field.size = (part[1] as Rect2).size
			layout.add_child(field)
		var kinds: Array[CoverKind] = [BEDS[i], RIMS[i]]
		_kit.cover.use_kinds(kinds)
		_kit.world.bus.room_built.emit(Kit.ROOM, 0, layout)
		_kit.world.bus.room_entered.emit(Kit.ROOM, 0)
		var lends: FloorLends = _room().lends
		check_equal(lends.open, 15, "five by three open")
		_kit.touch(&"water", Vector2(88.0, 72.0))
		_kit.wait(1.5)
		check_equal(lends.open, 15 + 16, "%s: every bud beside a flower opened" % BEDS[i].id)
		check_equal(lends.at(Vector2(40.0, 72.0)), ELEMENTS[i], "and lends")
		_kit.wait(8.0)
		check_equal(lends.open, 31, "for ten seconds")
		_kit.wait(4.0)
		check_equal(lends.open, 15, "then the buds close")


func test_the_spells_are_told_once_and_only_of_a_room_with_beds() -> void:
	var heard: Array = []
	_bed(BEDS[0])
	_kit.world.bus.floor_lends_told.connect(func(room: int, lends: FloorLends) -> void: heard.append([room, lends]))
	_land(&"frost", _kit.cell(5, 4), 2.0)
	check_equal(heard, [], "the same map goes on")
	_bed(FLOOR)
	check(_room().lends == null, "a room without beds has none")
