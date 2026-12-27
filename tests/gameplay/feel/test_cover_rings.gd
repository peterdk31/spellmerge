extends "res://tests/support/suite.gd"
## The rings on the floor's water (gameplay/feel/cover_rings.gd): one a step, at most two of a body's at once, none for
## one that stands, walks on dry floor or is another body in the same place of the list; touches' in every room.

const CoverRingsScript := preload("res://gameplay/feel/cover_rings.gd")
const CoverFlatScript := preload("res://gameplay/feel/cover_flat.gd")
const CoverScript := preload("res://gameplay/feel/cover.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")
const WET: int = 2


func test_a_walker_has_two_rings_at_most() -> void:
	var rings := CoverRingsScript.new(4)
	var most: int = 0
	for frame in 300:
		var now: float = frame / 60.0
		rings.walk(0, Vector2(frame * 1.5, 0.0), true, now)
		most = maxi(most, rings.running(now))
	check_equal(most, 2, "two at once")


func test_who_stands_or_walks_dry_makes_none() -> void:
	var rings := CoverRingsScript.new(4)
	for frame in 120:
		rings.walk(0, Vector2(5.0, 5.0), true, frame / 60.0)
		rings.walk(1, Vector2(frame * 1.5, 50.0), false, frame / 60.0)
		# Another body each frame, in the same place of the list.
		rings.walk(2, Vector2(200.0 * (frame % 2), 90.0), true, frame / 60.0)
	check_equal(rings.running(2.0), 0, "none")


func test_a_touch_rings_as_wide_as_it_is_and_ends() -> void:
	var rings := CoverRingsScript.new(1)
	var made := ShaderMaterial.new()
	made.shader = CoverFlatScript.SHADER
	rings.touch(Vector2(8.0, 9.0), 0.0, 1.0)
	rings.touch(Vector2(40.0, 9.0), 500.0, 1.0)
	rings.hand(made, 1.0)
	var rows: PackedVector4Array = made.get_shader_parameter(&"rings")
	check_equal(rows[0], Vector4(8.0, 9.0, 1.0, CoverRingsScript.TOUCH_LEAST), "a shot's")
	check_equal(rows[1].w, CoverRingsScript.TOUCH_MOST, "a blast's")
	check(rings.is_running(), "running")
	rings.hand(made, 1.0 + CoverRingsScript.SECONDS)
	check_equal(made.get_shader_parameter(&"ring_count"), 0, "over: no pixel asks for them")
	check(not rings.is_running(), "and settled")


func test_only_water_is_asked_and_low_effects_have_none() -> void:
	var laid := CoverLayout.new()
	laid.columns = 4
	laid.rows = 4
	laid.size = Vector2(64.0, 64.0)
	laid.kinds = [FLOOR] as Array[CoverKind]
	laid.cells = PackedByteArray()
	laid.cells.resize(16)
	laid.cells.fill(1)
	var flat := own(CoverFlatScript.new()) as CoverFlatScript
	flat.lay(laid, 0, 0.0)
	check(flat.rings_wanted() == null, "dry: none")
	flat.show_cell(5, 4, WET, 1.0)
	check(flat.rings_wanted() != null, "wet: rings")
	flat.set_shimmer(false)
	check(flat.rings_wanted() == null, "held still: none")
	flat.set_shimmer(true)
	flat.show_cell(5, 4, 0, 2.0)
	check(not flat.has_water(), "dried")


func test_a_ring_lands_in_the_room_it_is_in() -> void:
	var view := own(CoverScript.new(0)) as CoverScript
	root.add_child(view)
	var laid := CoverLayout.new()
	laid.origin = Vector2(1000.0, 600.0)
	laid.columns = 4
	laid.rows = 4
	laid.size = Vector2(64.0, 64.0)
	laid.kinds = [FLOOR] as Array[CoverKind]
	laid.cells = PackedByteArray()
	laid.cells.resize(16)
	laid.cells.fill(1)
	view.lay(laid)
	view.show_state(5, WET)
	view.ring_at(Vector2(1056.0, 656.0), 6.0)
	check(not view.flat_of(&"floor").rings.is_running(), "on dry floor: none")
	view.ring_at(Vector2(1024.0, 624.0), 6.0)
	check(view.flat_of(&"floor").rings.is_running(), "on its water: one, wherever the room lies")
