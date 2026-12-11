extends "res://tests/support/suite.gd"
## The gates' need marks in the world (gameplay/feel/gate_world_marks.gd): a mark over each key door and
## rock, dimmed while no seat holds what passes it, lit once one does, gone once its gate is passed,
## each change eased (never a jump); a secret's rock shows none until found, and nothing shows where
## nobody has seen. It reads who holds the answer from the Y map's marks (gate_marks.gd), never on its
## own. On a bus of its own.

const GateMarksScript := preload("res://gameplay/feel/gate_marks.gd")
const GateWorldMarksScript := preload("res://gameplay/feel/gate_world_marks.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")

const MOUTH := Rect2(96, 64, 32, 8)
const ROCK := Rect2(200, 64, 16, 16)
## Room 1 behind the key door, room 2 behind the rock, room 3 a secret behind a rock.
const KEY_ROOM: int = 1
const ROCK_ROOM: int = 2
const SECRET_ROOM: int = 3

var bus: EventBus
var marks: GateMarksScript
var world: GateWorldMarksScript
var secret_found: bool = false


func before_each() -> void:
	super.before_each()
	secret_found = false
	bus = own(EventBus.new()) as EventBus
	marks = GateMarksScript.new()
	marks.bind(bus)
	world = own(GateWorldMarksScript.new()) as GateWorldMarksScript
	world.marks = marks
	world.secret_hidden = func(room: int) -> bool: return room == SECRET_ROOM and not secret_found
	world.bind(bus)
	bus.gates_shown.emit([&"", GateRule.GATE_KEY, GateRule.GATE_ROCK, GateRule.GATE_ROCK] as Array[StringName], [&"", GateRule.NEED_KEY, &"frost", &"fire"] as Array[StringName], PackedByteArray([0, 0, 0, 0]), false)
	bus.key_door_shown.emit(0, MOUTH, false, KEY_ROOM)
	bus.secret_rock_shown.emit(0, ROCK, &"frost", false, ROCK_ROOM)
	bus.secret_rock_shown.emit(1, ROCK.grow(40), &"fire", false, SECRET_ROOM)
	ViewLater.run()


## Long enough for every change to end.
func _settle() -> void:
	ViewLater.run()
	for i in 20:
		world.advance(0.05)


func test_a_mark_shows_dimmed_over_each_door_until_a_seat_holds_the_answer() -> void:
	check_equal(world.count(), 3, "a mark for each key door and rock")
	var door: int = world.door_mark(0)
	var rock: int = world.rock_mark(0)
	check_equal(world.room_of(door), KEY_ROOM, "the key door's mark is its room's")
	check_equal(world.room_of(rock), ROCK_ROOM, "the rock's mark is its room's")
	check_equal(world.shown_of(door), 0.0, "told, it is not there yet")
	world.advance(0.1)
	check(world.shown_of(door) > 0.0 and world.shown_of(door) < 1.0, "it fades in, never in one jump: %s" % world.shown_of(door))
	_settle()
	check_equal(world.shown_of(door), 1.0, "shown")
	check_equal(world.shown_of(rock), 1.0, "shown")
	check_equal(world.light_of(door), 0.0, "nobody holds a key: dimmed")
	check_equal(world.light_of(rock), 0.0, "nobody holds frost: dimmed")
	check(not world.is_moving(), "at rest")


func test_a_mark_lights_smoothly_once_any_seat_holds_the_answer() -> void:
	_settle()
	var door: int = world.door_mark(0)
	var rock: int = world.rock_mark(0)
	bus.bag_changed.emit(3, &"currency", [KeyBase.ID] as Array[StringName], PackedInt32Array([1]), -1, PackedInt32Array([1]))
	bus.bag_changed.emit(0, &"cards", [&"frost"] as Array[StringName], PackedInt32Array([1]), -1, PackedInt32Array([1]))
	ViewLater.run()
	world.advance(0.1)
	check(world.light_of(door) > 0.0 and world.light_of(door) < 1.0, "it brightens, never in one jump: %s" % world.light_of(door))
	_settle()
	check_equal(world.light_of(door), 1.0, "seat 3's key lights the key door's mark")
	check_equal(world.light_of(rock), 1.0, "frost in seat 0's bag lights the rock's mark")
	bus.bag_changed.emit(3, &"currency", [] as Array[StringName], PackedInt32Array(), -1, PackedInt32Array())
	_settle()
	check_equal(world.light_of(door), 0.0, "the key spent: dimmed again")


func test_a_mark_goes_once_its_gate_is_passed() -> void:
	bus.bag_changed.emit(3, &"currency", [KeyBase.ID] as Array[StringName], PackedInt32Array([1]), -1, PackedInt32Array([1]))
	_settle()
	var door: int = world.door_mark(0)
	var before: Vector2 = world.corner_of(door)
	bus.key_door_shown.emit(0, MOUTH, true, KEY_ROOM)
	bus.gate_passed.emit(KEY_ROOM, GateRule.GATE_KEY)
	ViewLater.run()
	world.advance(0.1)
	check(world.shown_of(door) > 0.0 and world.shown_of(door) < 1.0, "it fades out, never in one jump: %s" % world.shown_of(door))
	check(world.corner_of(door).y < before.y, "rising as it goes")
	_settle()
	check_equal(world.shown_of(door), 0.0, "passed: gone")
	check_equal(world.shown_of(world.rock_mark(0)), 1.0, "the rock's stays")


func test_a_secret_s_rock_shows_no_mark_until_found() -> void:
	_settle()
	var secret: int = world.rock_mark(1)
	check_equal(world.room_of(secret), SECRET_ROOM, "the secret's rock")
	check_equal(world.shown_of(secret), 0.0, "a secret not found: no mark")
	secret_found = true
	_settle()
	check_equal(world.shown_of(secret), 1.0, "found and its gate still there: shown")


func test_a_mark_shows_where_its_door_or_rock_is_drawn() -> void:
	var mask := UnseenMaskScript.new()
	mask.rects = [Rect2(0, 0, 150, 150), Rect2(180, 40, 60, 60)] as Array[Rect2]
	world.unseen = mask
	_settle()
	check_equal(world.shown_of(world.door_mark(0)), 1.0, "the door into a room drawn dimmed: seen from outside, its mark")
	check_equal(world.shown_of(world.rock_mark(0)), 1.0, "the rock in its dimmed room's mouth: seen from outside, its mark")
	mask.voids = [Rect2(0, 0, 150, 150), Rect2(180, 40, 60, 60)] as Array[Rect2]
	_settle()
	check_equal(world.shown_of(world.door_mark(0)), 0.0, "the door in the void: no mark")
	check_equal(world.shown_of(world.rock_mark(0)), 0.0, "the rock in the void: no mark")


func test_after_a_restore_what_is_told_is_drawn_as_it_stands() -> void:
	bus.bag_changed.emit(3, &"currency", [KeyBase.ID] as Array[StringName], PackedInt32Array([1]), -1, PackedInt32Array([1]))
	bus.key_door_shown.emit(-1, Rect2(), true, -1)
	bus.key_door_shown.emit(0, MOUTH, false, KEY_ROOM)
	ViewLater.run()
	var door: int = world.door_mark(0)
	check_equal(world.shown_of(door), 1.0, "restored: shown at once")
	check_equal(world.light_of(door), 1.0, "restored: lit at once")
	check_equal(world.count(), 3, "the rocks kept: only the key doors were forgotten")


func test_a_restore_heard_before_its_gates_stands_as_they_say_by_the_frame() -> void:
	bus.secret_rock_shown.emit(-1, Rect2(), &"", true, -1)
	bus.gates_shown.emit([] as Array[StringName], [] as Array[StringName], PackedByteArray(), true)
	bus.secret_rock_shown.emit(0, ROCK, &"frost", false, ROCK_ROOM)
	bus.gates_shown.emit([&"", GateRule.GATE_KEY, GateRule.GATE_ROCK, GateRule.GATE_ROCK] as Array[StringName], [&"", GateRule.NEED_KEY, &"frost", &"fire"] as Array[StringName], PackedByteArray([0, 0, 0, 0]), true)
	bus.bag_changed.emit(0, &"cards", [&"frost"] as Array[StringName], PackedInt32Array([1]), -1, PackedInt32Array([1]))
	ViewLater.run()
	world._process(0.0)
	var rock: int = world.rock_mark(0)
	check_equal(world.shown_of(rock), 1.0, "the rock told before its gates: shown at once by the frame's end")
	check_equal(world.light_of(rock), 1.0, "and lit at once")


func test_a_mark_draws_over_an_unvisited_rooms_dim_under_the_void() -> void:
	var dark := preload("res://gameplay/feel/unseen_dark.gd")
	check(GateWorldMarksScript.Z > dark.DIM_Z, "over the dim (the owner, 2026-12-10: draw over the dark): %d over %d" % [GateWorldMarksScript.Z, dark.DIM_Z])
	check(GateWorldMarksScript.Z < dark.Z, "under the void's black: %d under %d" % [GateWorldMarksScript.Z, dark.Z])


## OW5b (and OW5's water): a mark over each gate's band across a bridge, the same as the Y map's, lit
## once a seat holds what meets its need (a light, a push, a crossing: `GateRule.card_meets`, read from
## the registry), gone once passed; a band's -1 forgets its gate's bands alone.
func test_a_mark_stands_over_each_band_and_lights_to_a_card_that_meets_its_need() -> void:
	var bands := own(EventBus.new()) as EventBus
	var band_marks := GateMarksScript.new()
	band_marks.registry = root.get_node("Registry")
	band_marks.bind(bands)
	var band_world := own(GateWorldMarksScript.new()) as GateWorldMarksScript
	band_world.marks = band_marks
	band_world.bind(bands)
	bands.gates_shown.emit([&"", GateRule.GATE_DARK, GateRule.GATE_HOLE, GateRule.GATE_WATER] as Array[StringName], [&"", GateRule.NEED_LIGHT, GateRule.NEED_HOLES, GateRule.NEED_FROST] as Array[StringName], PackedByteArray([0, 0, 0, 0]), false)
	bands.gate_band_shown.emit(0, GateRule.GATE_DARK, Rect2(0, 0, 80, 24), Vector2.RIGHT, 0, 1)
	bands.gate_band_shown.emit(0, GateRule.GATE_HOLE, Rect2(200, 0, 80, 24), Vector2.RIGHT, 0, 2)
	bands.gate_band_shown.emit(0, GateRule.GATE_WATER, Rect2(400, 0, 80, 24), Vector2.RIGHT, 0, 3)
	ViewLater.run()
	for i in 20:
		band_world.advance(0.05)
	var dark: int = band_world.band_mark(GateRule.GATE_DARK, 0)
	var hole: int = band_world.band_mark(GateRule.GATE_HOLE, 0)
	check_equal(band_world.count(), 3, "a mark over each band")
	check(dark >= 0 and hole >= 0 and band_world.band_mark(GateRule.GATE_WATER, 0) >= 0, "the dark's, the hole's and the water's")
	check_equal(band_world.shown_of(dark), 1.0, "shown")
	check_equal(band_world.light_of(dark), 0.0, "nobody holds a light: dimmed")
	# In front of its band, on the side it is come to from (the way runs toward the gated room), clear
	# of the band's own look.
	var corner: Vector2 = band_world.corner_of(dark)
	var side: float = float(GateMarksScript.MARK_SIDE)
	check(corner.x + side <= 0.0, "the dark's mark stands before its band, not over it: %s" % corner)
	check(corner.y + side * 0.5 > 0.0 and corner.y + side * 0.5 < 24.0, "level with the band's middle: %s" % corner)
	bands.bag_changed.emit(1, &"cards", [&"lightning", &"dash"] as Array[StringName], PackedInt32Array([1, 1]), -1, PackedInt32Array([1, 1]))
	ViewLater.run()
	for i in 20:
		band_world.advance(0.05)
	check_equal(band_world.light_of(dark), 1.0, "lightning lights the dark way's mark")
	check_equal(band_world.light_of(hole), 1.0, "a dash crosses the hole: lit")
	check_equal(band_world.light_of(band_world.band_mark(GateRule.GATE_WATER, 0)), 0.0, "no frost: the water's stays dimmed")
	bands.gate_passed.emit(1, GateRule.GATE_DARK)
	ViewLater.run()
	for i in 20:
		band_world.advance(0.05)
	check_equal(band_world.shown_of(dark), 0.0, "passed: gone")
	bands.gate_band_shown.emit(-1, GateRule.GATE_DARK, Rect2(), Vector2.ZERO, 0, -1)
	ViewLater.run()
	check_equal(band_world.count(), 2, "the dark's bands forgotten, the others kept")
