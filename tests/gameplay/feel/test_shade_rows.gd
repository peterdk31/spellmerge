extends "res://tests/support/suite.gd"
## The rooms' long shades as numbers (gameplay/feel/shade_rows.gd, body_shades.gd; the owner, 2026-12-26): the native
## twin (`LightKernel.shade_gather`, `shade_work`) does what the GDScript does, to the byte; a body throws what it is
## drawn as, however many there are; and nothing changes in one jump. How dark a place is, is asked of the numbers'
## own reader here (`ShadeWorld.dark_at`); the shader's is looked at by tests/screenshots/shot_long_shades.gd.

const ShadeWorld := preload("res://tests/support/shade_world.gd")
const RowsScript := preload("res://gameplay/feel/shade_rows.gd")
const BodyShadesScript := preload("res://gameplay/feel/body_shades.gd")
const NativeScript := preload("res://core/native/native.gd")
const FRAME: float = 1.0 / 60.0
const SOUTH := Vector2(0, 1)

var _w: ShadeWorld = null
var _rows: RowsScript = null
var _bodies: BodyShadesScript = null


func before_each() -> void:
	_w = ShadeWorld.new(root)
	_rows = RowsScript.new()
	_bodies = BodyShadesScript.new(_rows)


func after_each() -> void:
	_w.free_all()


func _step(frames: int = 1, delta: float = FRAME) -> void:
	for n in frames:
		_w.before(delta)
		_w.work(_rows, _bodies, delta)


## How much of the shade of body `id` has come.
func _come(id: int) -> float:
	return _rows.long_shown[id]


## The rows of body `id`.
func _rows_of(id: int) -> Array[int]:
	var found: Array[int] = []
	for row in range(_rows.things + 1, _rows.used + 1):
		if int(_rows.rows[row * RowsScript.WIDE + 16]) == id + 1:
			found.append(row)
	return found


## How high over its foot the topmost pixel of `art` that shows is (px).
static func _top_of(art: Texture2D) -> float:
	var image: Image = ArtPixels.image_of(art)
	return (float(image.get_height() - image.get_used_rect().position.y)) / float(ArtDetail.of(art))


## A crowd that walks, turns, changes pose, comes and dies among things, in two rooms and out of them.
func test_the_native_twin_is_the_script_to_the_byte() -> void:
	if NativeScript.light_kernel() == null:
		return
	var plain := RowsScript.new()
	plain.use_native(false)
	check(_rows.use_native(true), "the kernel knows the script")
	var plain_bodies := BodyShadesScript.new(plain)
	_w.lay(0, Vector2.ZERO, [Vector2(60, 20), Vector2(330, 40)] as Array[Vector2], 2.3)
	_w.lay(1, Vector2(400, 0), [] as Array[Vector2], 1.6, Vector2(1.5, 0.5), true)
	_w.lay(2, Vector2(0, 300), [] as Array[Vector2], 1.5, Vector2.DOWN, true, true)
	var candles: Array[Marker2D] = []
	# (As many as a room has: every place of its row is read.)
	for n in ShadeLight.MOST:
		candles.append(_w.flame(Vector2(25 + 23 * n, 330 + 40 * (n % 3)), 0.5 + 0.03 * n, 180.0 + 25.0 * n))
	for n in 14:
		_w.thing(Vector2(30 + 53 * n, 60 + 37 * (n % 6)), 20.0 + 3.0 * n, ShadeWorld.STONE if n % 2 == 0 else null, 0.3 if n % 4 == 0 else 0.0)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var foes: Array[Actor] = []
	var names: PackedStringArray = []
	for member: Dictionary in _rows.get_property_list():
		if member["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not String(member["name"]).begins_with("_"):
			names.append(member["name"])
	check(names.size() > 40, "every member is compared (%d)" % names.size())
	for frame in 70:
		if frame % 12 == 7:
			candles[frame / 12].free()
		if frame % 2 == 0 and foes.size() < 24:
			var foe: Actor = _w.body(Vector2(dice.randf_range(10, 620), dice.randf_range(20, 420)), ShadeWorld.STONE if frame % 3 == 0 else ShadeWorld.STAFF)
			var held: Sprite2D = _w.sprite(foe, ShadeWorld.STAFF)
			held.rotation = dice.randf_range(-2.0, 2.0)
			held.flip_h = frame % 4 == 0
			held.flip_v = frame % 8 == 0
			held.scale *= dice.randf_range(0.5, 1.3)
			if frame % 6 == 0:
				held.region_enabled = true
				# (Marked as a shared page's is: `TexturePage.MARK`.)
				held.region_rect = Rect2(4.0 + 2.0 * TexturePage.MARK, 6, 24, 40)
			elif frame % 10 == 0:
				held.hframes = 2
				held.vframes = 2
				held.frame = 3
			foes.append(foe)
		for k in foes.size():
			var foe: Actor = foes[k]
			if foe == null:
				continue
			foe.set_place(foe.position + Vector2(dice.randf_range(-3.0, 4.0), dice.randf_range(-3.0, 3.0)))
			(foe.get_child(foe.get_child_count() - 1) as Sprite2D).rotation += 0.05
			if frame == 30 and k % 5 == 0:
				(foe.get_child(foe.get_child_count() - 1) as Sprite2D).texture = ShadeWorld.STONE
			if frame > 35 and frame % 9 == k % 9 and k % 3 == 0:
				foe.free()
				foes[k] = null
		_w.before(FRAME, plain)
		_w.work(_rows, _bodies, FRAME)
		_w.work(plain, plain_bodies, FRAME)
		var other: PackedStringArray = []
		for name: String in names:
			var one: Variant = _rows.get(name)
			var two: Variant = plain.get(name)
			if var_to_bytes(one) != var_to_bytes(two):
				other.append(name)
		if not other.is_empty():
			check(false, "frame %d: %s" % [frame, ", ".join(other)])
			return
	check(_rows.used >= _rows.things + 20 and _rows.things >= 10, "both had much to do (%d things, %d rows)" % [_rows.things, _rows.used])
	check(_rows.drawn.count(255) > 200, "and shapes to draw")


func test_a_body_throws_what_it_is_drawn_as() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(100, 100), ShadeWorld.STONE)
	_step(60)
	check_equal(_come(foe.id), 1.0, "come whole")
	var high: float = _rows.rows[_rows_of(foe.id)[0] * RowsScript.WIDE + 15]
	check_equal(high, float(roundi(_top_of(ShadeWorld.STONE))), "as high as its art's topmost pixel")
	var long: float = _rows.rows[_rows_of(foe.id)[0] * RowsScript.WIDE + 10]
	# The ring's hole, and the stone round it: along the shade as far as it is up the stone.
	var lit: int = 0
	var dark: int = 0
	for along in range(12, int(long) - 2):
		var there: float = ShadeWorld.dark_at(_rows, Vector2(100, 100 + along), 0.0, SOUTH)
		lit += 1 if there == 0.0 else 0
		dark += 1 if there > 0.1 else 0
	check(lit > 4 and dark > 4, "with its hole (%d lit, %d dark)" % [lit, dark])
	var pose := foe.get_child(foe.get_child_count() - 1) as Sprite2D
	var left: float = _rows.rows[_rows_of(foe.id)[0] * RowsScript.WIDE + 8]
	pose.position.x += 14.0
	_step(3)
	check_equal(_rows.rows[_rows_of(foe.id)[0] * RowsScript.WIDE + 8], left + 14.0, "it leans over: its shade does too")
	foe.free()


## Under a clear moon a foe's shade is as dark as a statue's, to its end; under any other light a little paler.
## The darkest of body `id`'s shades: the way it falls, and how dark.
func _falls(id: int) -> Vector3:
	var most := Vector3.ZERO
	for row in _rows_of(id):
		var i: int = row * RowsScript.WIDE
		if _rows.rows[i + 12] > most.z:
			most = Vector3(_rows.rows[i + 2], _rows.rows[i + 3], _rows.rows[i + 12])
	return most


## The flames are the lights: a shade falls away from what burns, and turns as one goes out and is lit, never in one jump.
func test_a_shade_answers_to_the_flames_that_burn() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2], 1.5, Vector2.DOWN, true, true)
	var foe: Actor = _w.body(Vector2(150, 100), ShadeWorld.STONE)
	_step(60)
	check(_rows_of(foe.id).is_empty(), "nothing burns: no shade, not a sky's")
	var near: Marker2D = _w.flame(Vector2(80, 100))
	var far: Marker2D = _w.flame(Vector2(350, 100))
	_step(60)
	check(_falls(foe.id).x > 0.9 and _falls(foe.id).z > 0.6, "away from the nearer: %s" % _falls(foe.id))
	near.free()
	var most: float = 0.0
	var was: Dictionary[bool, float] = {true: _falls(foe.id).z, false: 0.0}
	for n in 60:
		_step()
		var now: Dictionary[bool, float] = {true: 0.0, false: 0.0}
		for row in _rows_of(foe.id):
			var i: int = row * RowsScript.WIDE
			now[_rows.rows[i + 2] > 0.0] = maxf(now[_rows.rows[i + 2] > 0.0], _rows.rows[i + 12])
		for side: bool in now:
			most = maxf(most, absf(now[side] - was[side]))
		was = now
	check(most < 0.12, "no jump as it goes out (%s)" % most)
	check(_falls(foe.id).x < -0.9 and _falls(foe.id).z > 0.6, "away from the one that burns yet: %s" % _falls(foe.id))
	near = _w.flame(Vector2(80, 100))
	_step(60)
	check(_falls(foe.id).x > 0.9, "lit again: %s" % _falls(foe.id))
	check_equal(_w.lit.rooms.rooms[0].points.size(), 2, "and no light more")
	LightSpot.set_strength(near, 0.4)
	far.free()
	_step(60)
	check(absf(_falls(foe.id).z - 0.4) < 0.02, "as strong as its flame: %s" % _falls(foe.id))


## A flame of the last world still on its way out is nothing to the next, whose rows are others.
func test_a_new_world_knows_nothing_of_the_last_ones_flames() -> void:
	var trial: Callable = func(number: int) -> void:
		_w.lay(number, Vector2(400 * number, 0), [] as Array[Vector2], 1.5, Vector2.DOWN, true, true)
	trial.call(0)
	trial.call(1)
	var old: Array[Marker2D] = [_w.flame(Vector2(100, 100)), _w.flame(Vector2(500, 100))]
	_step(60)
	for spot in old:
		spot.free()
	_step(3)
	_w.lit.clear()
	trial.call(0)
	_w.flame(Vector2(300, 200), 0.5)
	_step(60)
	var at: int = ShadeWorld.LitShadesScript.RoomsScript.R_POINTS
	check_equal(Array(_w.lit.rooms.rows.slice(at, at + 4)), [300.0, 200.0, 0.5, 400.0], "its own flame, where it burns")
	check_equal(_w.lit.rooms.rows.size(), ShadeWorld.LitShadesScript.RoomsScript.ROW, "one room")


## A cap that comes down over a flame draws its light in; and one place too many burns where one is out.
func test_a_flames_reach_and_place_are_as_they_are_now() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2], 1.5, Vector2.DOWN, true, true)
	var spots: Array[Marker2D] = []
	for n in ShadeLight.MOST:
		spots.append(_w.flame(Vector2(20 + 20 * n, 100), 1.0, 200.0))
	_step(60)
	LightSpot.cover(spots[0], 0.5)
	_step(2)
	var at: int = ShadeWorld.LitShadesScript.RoomsScript.R_POINTS
	check_equal(_w.lit.rooms.rows[at + 3], 100.0, "half its reach")
	LightSpot.cover(spots[0], 0.0)
	spots[3].free()
	_step(60)
	_w.flame(Vector2(200, 250), 1.0, 200.0)
	_step(60)
	check_equal(_w.lit.rooms.rooms[0].points[3], Vector2(200, 250), "in the place of the one that is out")
	check_equal(_w.lit.rooms.rooms[0].strengths[3], 1.0, "and burns")


func test_a_flame_throws_no_shade_past_its_light() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2], 1.5, Vector2.DOWN, true, true)
	_w.flame(Vector2(40, 100), 1.0, 160.0)
	var close: Actor = _w.body(Vector2(100, 100), ShadeWorld.STONE)
	var dim: Actor = _w.body(Vector2(160, 100), ShadeWorld.STONE)
	var out: Actor = _w.body(Vector2(210, 100), ShadeWorld.STONE)
	_step(60)
	check(_falls(close.id).z > 0.9, "whole by the flame: %s" % _falls(close.id))
	check(_falls(dim.id).z > 0.05 and _falls(dim.id).z < 0.6, "less where its light ends: %s" % _falls(dim.id))
	check(_rows_of(out.id).is_empty(), "none in the dark")


func test_a_body_is_as_dark_as_a_thing_where_its_light_says_so() -> void:
	for alike: bool in [false, true]:
		_w.lay(int(alike), Vector2(400 * int(alike), 0), [] as Array[Vector2], 1.6, Vector2(1.5, 0.5), alike)
		var foe: Actor = _w.body(Vector2(100 + 400 * int(alike), 100))
		_step(60)
		var row: int = _rows_of(foe.id)[0] * RowsScript.WIDE
		var due: Vector2 = Vector2(1.0, 0.0) if alike else Vector2(0.85, 0.4)
		check(Vector2(_rows.rows[row + 12], _rows.rows[row + 13]).is_equal_approx(due), "%s: how dark, and how much gone at its end" % alike)


func test_a_shade_is_thrown_whole_however_many_there_are() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var first: Actor = _w.body(Vector2(20, 40))
	_step(60)
	var alone: PackedFloat32Array = _rows.rows.slice(_rows_of(first.id)[0] * RowsScript.WIDE, (_rows_of(first.id)[0] + 1) * RowsScript.WIDE)
	for n in 45:
		_w.body(Vector2(60 + 34 * (n % 9), 40 + 50 * (n / 9)))
	_step(90)
	check_equal(_rows.used, 46, "one each")
	check_equal(_rows.lost + _bodies.lost, 0, "none left out")
	var row: int = _rows_of(first.id)[0] * RowsScript.WIDE
	for k: int in [8, 9, 10, 12, 13, 15]:
		check_equal(_rows.rows[row + k], alone[k], "its shade is as it was alone (%d)" % k)


func test_what_stands_in_a_shade_is_dark_up_to_where_it_reaches() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	_w.thing(Vector2(100, 100), 40.0)
	_step(60)
	# 40 px high and thrown 80 px: half way along it is 20 px high.
	check(ShadeWorld.dark_at(_rows, Vector2(100, 140), 0.0, SOUTH) > 0.2, "its foot is in it")
	check(ShadeWorld.dark_at(_rows, Vector2(100, 140), 14.0, SOUTH) > 0.2, "and it as high as the shade there")
	check_equal(ShadeWorld.dark_at(_rows, Vector2(100, 140), 23.0, SOUTH), 0.0, "over it, light")
	check_equal(ShadeWorld.dark_at(_rows, Vector2(100, 190), 0.0, SOUTH), 0.0, "past its end too")


## Under a light endlessly far a box's shade is its ground drawn along the light's way, so that a row's end is one
## straight line (the gardens' hedges), and it reaches as high as the light's edge passes there.
## What stands before a thing's foot, on the light's side, is not in the shade its plinth lays on the floor there.
func test_a_shape_shades_nothing_that_stands_before_its_foot() -> void:
	var fall := Vector2(1.5, 0.5)
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2], fall.length(), fall)
	_w.thing(Vector2(100, 100), 40.0, load("res://content/props/garden_statue/thrown@2x.png") as Texture2D, 0.3)
	_step(40)
	var way: Vector2 = fall.normalized()
	var before: float = 0.0
	var past: float = 0.0
	for along in range(1, 16):
		before = maxf(before, ShadeWorld.dark_at(_rows, Vector2(100, 100) - way * along, 2.0, way))
		past = maxf(past, ShadeWorld.dark_at(_rows, Vector2(100, 100) + way * along * 2.0, 2.0, way))
	check(before == 0.0 and past > 0.9, "none before it (%s), and past it as ever (%s)" % [before, past])


func test_a_box_under_the_moon_shades_what_its_ground_is_drawn_over() -> void:
	var fall := Vector2(1.5, 0.5)
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2], fall.length(), fall)
	# Two hedges in a row, 30 high.
	for x: float in [100.0, 124.0]:
		_w.thing(Vector2(x, 100), 30.0)
	_step(40)
	var way: Vector2 = fall.normalized()
	var wrong: PackedStringArray = []
	for y in range(80, 130, 3):
		for x in range(80, 200, 3):
			for height: float in [0.0, 12.0]:
				var at := Vector2(x + 0.4, y + 0.3)
				var due: bool = false
				for k in 601:
					var from: Vector2 = at - fall * (30.0 - height) * (k / 600.0)
					due = due or Rect2(88, 92, 48, 8).has_point(from)
				# (An edge is a px and a half soft: clear of it.)
				var dark: float = ShadeWorld.dark_at(_rows, at, height, way)
				var clear: bool = true
				for off: Vector2 in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
					var beside: bool = false
					for k in 601:
						beside = beside or Rect2(88, 92, 48, 8).has_point(at + off - fall * (30.0 - height) * (k / 600.0))
					clear = clear and beside == due
				if clear and (dark > 0.9) != due:
					wrong.append("%s, %s up: %.2f" % [at, height, dark])
	check(wrong.is_empty(), "the shade of the row is its ground drawn along the way: %s" % ", ".join(wrong.slice(0, 6)))


func test_a_body_never_stands_in_its_own_shade() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(100, 100))
	_step(60)
	var most: float = 0.0
	var others: float = 0.0
	for y in range(100, 160, 2):
		for x in range(80, 120, 2):
			most = maxf(most, ShadeWorld.dark_at(_rows, Vector2(x, y), 0.0, SOUTH, foe.id + 1))
			others = maxf(others, ShadeWorld.dark_at(_rows, Vector2(x, y), 0.0, SOUTH))
	check(most == 0.0 and others > 0.5, "none on itself (%s), its shade on others (%s)" % [most, others])


## A light that does not reach a body throws no shade of it: none shows inside a thing's shade.
func test_no_shade_shows_inside_another() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	_w.thing(Vector2(100, 60), 90.0)
	var foe: Actor = _w.body(Vector2(100, 90))
	_step(60)
	check_equal(_come(foe.id), 1.0, "it has come")
	var rows: Array[int] = _rows_of(foe.id)
	check(rows.is_empty() or _rows.rows[rows[0] * RowsScript.WIDE + 12] < 0.35, "but the stone's took most of its light")
	var last: float = 0.0
	var jump: float = 0.0
	for n in 60:
		foe.set_place(Vector2(100 + n, 90))
		_step()
		rows = _rows_of(foe.id)
		var dark: float = _rows.rows[rows[0] * RowsScript.WIDE + 12] if not rows.is_empty() else 0.0
		if n > 0:
			jump = maxf(jump, absf(dark - last))
		last = dark
	check(last > 0.8, "out in the light it throws its own (%s)" % last)
	check(jump < 0.12, "and it came softly (%s)" % jump)


func test_a_shade_comes_goes_and_changes_rooms_without_a_jump() -> void:
	_w.lay(0, Vector2.ZERO, [Vector2(200, 10)] as Array[Vector2])
	_w.lay(1, Vector2(400, 0), [Vector2(50, 280)] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(380, 120))
	var last: float = 0.0
	var least: float = 1.0
	for n in 120:
		if n > 40:
			foe.set_place(Vector2(minf(380.0 + n - 40, 430.0), 120))
		_step()
		check(absf(_come(foe.id) - last) < 0.1, "frame %d: no jump" % n)
		last = _come(foe.id)
		if n > 60:
			least = minf(least, last)
	check(least < 0.05 and last == 1.0, "gone from the one light before it came from the other")
	check(_rows.rows[_rows_of(foe.id)[0] * RowsScript.WIDE + 3] < 0.0, "thrown north now")
	var id: int = foe.id
	foe.free()
	_step()
	var row: int = _rows_of(id)[0]
	var dark: float = _rows.rows[row * RowsScript.WIDE + 12]
	check(dark > 0.7, "its body is gone: its shade not at once")
	check_equal(_rows.rows[row * RowsScript.WIDE], 430.0, "where it fell")
	var again: Actor = _w.body(Vector2(100, 200))
	_step(8)
	if again.id == id:
		check_equal(_rows_of(id).size(), 2, "another under its id has one of its own")
	_step(40)
	check_equal(_rows_of(id).size(), 1 if again.id == id else 0, "then no more")
	check_equal(_rows.slot_id.count(-1), RowsScript.BODIES - 1, "and its place is free")
	check_equal(_bodies._blocks.count(1), _rows.slot_tile[_rows.slot_id.find(again.id) * 4 + 2] * _rows.slot_tile[_rows.slot_id.find(again.id) * 4 + 3] / 1024, "its tile too")


func test_out_of_every_light_the_small_shadow_is_whole_again() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(380, 120))
	_step(60)
	foe.set_place(Vector2(430, 120))
	_step(90)
	check_equal(_come(foe.id), 0.0, "no long shade there, and none said to be")
	foe.set_place(Vector2(300, 120))
	_step(60)
	check_equal(_come(foe.id), 1.0, "and again in the light")


func test_a_body_that_hides_loses_its_shade_softly() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(100, 100))
	var drawn := foe.get_child(foe.get_child_count() - 1) as Sprite2D
	_step(60)
	var last: float = _rows.rows[_rows_of(foe.id)[0] * RowsScript.WIDE + 12]
	for n in 120:
		drawn.visible = n >= 60
		_step()
		var found: Array[int] = _rows_of(foe.id)
		var dark: float = _rows.rows[found[0] * RowsScript.WIDE + 12] if not found.is_empty() else 0.0
		check(absf(dark - last) < 0.1, "frame %d: from %.2f to %.2f" % [n, last, dark])
		last = dark
		if n == 59:
			check_equal(dark, 0.0, "gone")
	check(last > 0.7, "and there again")


func test_with_the_picture_full_a_body_keeps_the_shape_it_has() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(100, 100))
	_step(60)
	var free: PackedByteArray = _bodies._blocks.duplicate()
	_bodies._blocks.fill(1)
	var drawn := foe.get_child(foe.get_child_count() - 1) as Sprite2D
	drawn.scale *= 2.0
	drawn.position.y *= 2.0
	_step(10)
	check_equal(_rows_of(foe.id).size(), 1, "it throws what it did")
	check_equal(_come(foe.id), 1.0, "whole")
	var tall: float = _rows.rows[_rows_of(foe.id)[0] * RowsScript.WIDE + 7]
	_bodies._blocks = free
	_step(2)
	check(_rows.rows[_rows_of(foe.id)[0] * RowsScript.WIDE + 7] > tall * 1.8, "and what it is as there is room")


func test_a_shape_bigger_than_a_frames_share_does_not_stop_the_turns() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	for n in 6:
		var foe: Actor = _w.body(Vector2(60 + n * 50, 200))
		if n == 0:
			(foe.get_child(foe.get_child_count() - 1) as Sprite2D).scale *= 6.0
	_step(4)
	check(_rows.slot_tile[2] * _rows.slot_tile[3] > RowsScript.TEXELS_A_FRAME, "one is")
	var met: Dictionary[int, bool] = {}
	for n in 12:
		_step()
		for s in 6:
			if _rows.slot_draw[s] != 0:
				met[s] = true
	check_equal(met.size(), 6, "each has its turn")


func test_a_body_under_the_ground_or_a_ghost_throws_none() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(100, 100))
	_step(60)
	(foe.get_child(foe.get_child_count() - 1) as Sprite2D).visible = false
	_step(60)
	check(_rows_of(foe.id).is_empty(), "nothing of it is drawn")
	(foe.get_child(foe.get_child_count() - 1) as Sprite2D).visible = true
	foe.seen.is_ghost = true
	_step(60)
	check(_rows_of(foe.id).is_empty(), "a ghost")
	foe.seen.is_ghost = false
	_step(60)
	check_equal(_rows_of(foe.id).size(), 1, "and there again")


func test_with_no_small_shadows_none_throws_but_all_stand() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(100, 100))
	for n in 60:
		_w.before(FRAME)
		_bodies.step(_w.world.table.view, _w.near, _w.seen, _w.worn, null)
		_rows.rooms = _w.lit.rooms.rows
		_rows.work(FRAME)
	check_equal(_rows.used, 0, "none is thrown")
	var at: int = (foe.id + 1) * 4
	check_equal([_rows.stands[at], _rows.stands[at + 1]], [100.0, 101.0], "it stands in the others'")
	check(_rows.stands[at + 3] > 20.0, "as high as it is")


## A shape is drawn anew by turns, the ones that have none at once.
func test_many_shapes_are_drawn_by_turns() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	for n in 40:
		_w.body(Vector2(20 + 38 * (n % 10), 60 + 50 * (n / 10)), ShadeWorld.STONE)
	_step(2)
	var drawn: Dictionary[int, bool] = {}
	var most: int = 0
	for n in 24:
		_step()
		most = maxi(most, _rows.slot_draw.count(1))
		for s in RowsScript.BODIES:
			if _rows.slot_draw[s] != 0:
				drawn[s] = true
	check_equal(drawn.size(), 40, "each has its turn")
	check(most < 40, "never all in a frame (%d)" % most)


func test_a_shape_never_met_ahead_is_read_as_it_is_met() -> void:
	var image := Image.create_empty(10, 10, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(3, 2, 2, 5), Color.WHITE)
	var shown: PackedByteArray = TexturePage.shown_of(ImageTexture.create_from_image(image))
	var found: int = 0
	for y in 10:
		for x in 10:
			var on: bool = (shown[(y * 10 + x) >> 3] >> ((y * 10 + x) & 7)) & 1 != 0
			found += 1 if on == Rect2i(3, 2, 2, 5).has_point(Vector2i(x, y)) else 0
	check_equal(found, 100, "a bit a pixel, row by row")
