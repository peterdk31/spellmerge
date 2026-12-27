extends "res://tests/support/suite.gd"
## What hands the rooms' long shades to the shaders (gameplay/feel/shade_field.gd; the owner, 2026-12-26): only while a
## room with a low light is near a view, on the floor once it is baked, on bodies as the effects' quality says, and the
## small shadow under a foot draws in as the long one comes. How it looks is tests/screenshots/shot_room_shade.gd's.

const ShadeWorld := preload("res://tests/support/shade_world.gd")
const FieldScript := preload("res://gameplay/feel/shade_field.gd")
const LitBodiesScript := preload("res://gameplay/feel/lit_bodies.gd")
const RowsScript := preload("res://gameplay/feel/shade_rows.gd")
const RoomsScript := preload("res://gameplay/feel/shade_rooms.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const FRAME: float = 1.0 / 60.0

var _w: ShadeWorld = null
var _field: FieldScript = null


func before_each() -> void:
	_w = ShadeWorld.new(root)
	_field = FieldScript.new()


func after_each() -> void:
	_field.let_go()
	_w.free_all()


func _step(frames: int = 1, on_bodies: bool = true, jobs: FeelJobsScript = null) -> void:
	for n in frames:
		_field.finish()
		_w.before(FRAME, _field.rows if _field.shown else null)
		_field.step(FRAME, _w.lit, _w.world.table.view, _w.near, _w.seen, _w.worn, _w.shadows, on_bodies, jobs)
		_field.finish()


func test_nothing_is_read_where_no_room_has_a_low_light() -> void:
	_w.body(Vector2(100, 100))
	_step(3)
	check(not _field.shown and _field._told == 0.0, "no room: off")
	_w.lay(0, Vector2(2000, 0), [] as Array[Vector2])
	_step(3)
	check(not _field.shown and _field.rows.used == 0, "one far from every view: off")
	_w.lay(1, Vector2.ZERO, [] as Array[Vector2])
	_step(60)
	check(_field.shown and _field._told == 2.0, "one in view: on, on floor and bodies")
	check_equal(_field.rows.used, 1, "and the body throws its own")
	_w.seen.set_one(Rect2(0, 3000, 640, 360))
	_step(1)
	check(not _field.shown and _field._told == 0.0, "out of view: off")
	check_equal(_field.rows.slot_id.count(-1), RowsScript.BODIES, "every place given back")


func test_low_effects_keep_the_shades_on_the_floor_and_the_change_is_soft() -> void:
	check(not EffectsQualityScript.new(EffectsQualityScript.Level.LOW).shade_bodies, "Low: the floor alone")
	check(EffectsQualityScript.new(EffectsQualityScript.Level.MEDIUM).shade_bodies, "Medium: bodies too")
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	_w.body(Vector2(100, 100))
	_step(2, false)
	check_equal(_field._told, 1.0, "the floor alone from the first")
	var last: float = 1.0
	for n in 60:
		_step(1, true)
		check(_field._told - last < 0.1, "no jump")
		last = _field._told
	check_equal(last, 2.0, "on bodies whole")
	_step(60, false)
	check_equal(_field._told, 1.0, "and off them")


func test_a_floor_shows_its_shades_as_it_is_baked() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var shown: Node = _w.layouts[0].get_child(0).get_child(0)
	shown.name = "NotYet"
	_step(30)
	var at: int = RoomsScript.R_SHOWN
	check_equal(_w.lit.rooms.rows[at], 0.0, "no bake: none")
	shown.name = ShadeWorld.FloorBakeScript.SHOWN
	var last: float = 0.0
	for n in 40:
		_step()
		check(_w.lit.rooms.rows[at] - last < 0.1, "they come softly")
		last = _w.lit.rooms.rows[at]
	check_equal(last, 1.0, "whole")
	# Far off it is freed, and laid again as the players come back.
	_w.layouts.pop_front().free()
	_step(2)
	check_equal(_w.lit.rooms.rows[at], 0.0, "freed: none")
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	_step(40)
	check_equal(_w.lit.rooms.rows[at], 1.0, "laid again: whole again")
	check_equal(_w.lit.rooms.rooms.size(), 1, "and one room still")


func test_the_small_shadow_draws_in_as_the_long_one_comes() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(100, 100))
	var spots := PackedFloat32Array()
	spots.resize(ShadeWorld.BodyShadowsScript.STRIDE)
	ShadeWorld.BodyShadowsScript.SpellLightScript.write_spot_row(spots, 0, Vector2(60, 100), 200.0, Color.WHITE, 1.0, 0.0, 0.0)
	var first: float = -1.0
	for n in 80:
		_w.shadows.begin_lights()
		_w.shadows.add_lights(spots, 1, ShadeWorld.BodyShadowsScript.SpellLightScript.SPOT_ROW_STRENGTH, PackedInt32Array())
		_step()
		if n == 0:
			first = _w.shadows._rows[12]
	check(first > 1.0, "cast aside before the long one has come (%s)" % first)
	check_equal(_field.rows.long_shown[foe.id], 1.0, "come")
	check_equal([_w.shadows._rows[12], _w.shadows._rows[13]], [0.0, 0.0], "then it lies under the foot")
	check(_w.shadows._rows[14] > ShadeWorld.BodyShadowsScript.SMALLEST, "and is still there")


func test_beside_the_frame_it_is_the_same() -> void:
	_w.lay(0, Vector2.ZERO, [Vector2(60, 20)] as Array[Vector2])
	for n in 6:
		_w.body(Vector2(50 + 40 * n, 100))
	var alone := FieldScript.new()
	var jobs := FeelJobsScript.new()
	jobs.threaded = true
	for n in 30:
		_w.before(FRAME)
		_field.step(FRAME, _w.lit, _w.world.table.view, _w.near, _w.seen, _w.worn, _w.shadows, true, jobs)
		_field.finish()
		alone.step(FRAME, _w.lit, _w.world.table.view, _w.near, _w.seen, _w.worn, _w.shadows, true)
		alone.finish()
	check(_field.rows.rows == alone.rows.rows and _field.rows.cells == alone.rows.cells and _field.rows.drawn == alone.rows.drawn, "the same numbers")
	check(_field.rows.used >= 6, "of all six")


func test_a_new_world_forgets_the_last() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	_w.body(Vector2(100, 100))
	_step(60)
	check_equal(_field.rows.used, 1, "there")
	_w.lit.clear()
	_w.lay(0, Vector2(50, 0), [] as Array[Vector2])
	_step(1)
	check_equal(_field.rows.used, 0, "another world: its shade is not carried over")
	_step(60)
	check_equal(_field.rows.used, 1, "it comes anew")


## A body's sprites carry its number whole or not at all, and no more than the renderer has room for.
func test_bodies_carry_their_number_while_there_is_room() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	_w.worn.numbers_most = 5
	var foes: Array[Actor] = []
	for n in 3:
		foes.append(_w.body(Vector2(100 + 50 * n, 100)))
		_w.sprite(foes[n], ShadeWorld.STONE)
	_step(4)
	var worn: Array = []
	for foe: Actor in foes:
		var paints: Dictionary = {}
		for child: Node in foe.get_children():
			if child is Sprite2D:
				paints[child.get_meta(LitArt.META, -1)] = true
		check_equal(paints.size(), 1, "one paint for all of a body")
		worn.append(paints.keys()[0])
	check_equal(worn.count(LitBodiesScript.NUMBERED), 2, "two bodies of two fit into five")
	check_equal(worn.count(LitBodiesScript.CREATURE), 1, "the third looks for itself")
	foes[worn.find(LitBodiesScript.NUMBERED)].free()
	_step(20)
	var last: Actor = foes[worn.find(LitBodiesScript.CREATURE)]
	check_equal((last.get_child(last.get_child_count() - 1) as Node).get_meta(LitArt.META), LitBodiesScript.NUMBERED, "one is gone: its place is the third's")


## On the web a number costs draw calls: bodies have one there only where a room's light says so.
func test_a_light_says_whether_the_web_tells_bodies_apart() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	check(_w.lit.rooms.wants_numbers(true) and _w.lit.rooms.wants_numbers(false), "by default on both")
	_w.lit.rooms.clear()
	check(not _w.lit.rooms.wants_numbers(true) and not _w.lit.rooms.wants_numbers(false), "no light: on neither")
	for path: String in ["castle/castle_candles", "castle/castle_roof/roof_moon", "gardens/gardens_moon"]:
		check(not (load("res://content/rooms/%s.tres" % path) as ShadeLight).numbers_on_web, "%s saves them" % path)
	for path: String in ["crypt/crypt_shades", "graveyard/graveyard_shade"]:
		check((load("res://content/rooms/%s.tres" % path) as ShadeLight).numbers_on_web, "%s has them" % path)


## A limb drawn with its parent's paint takes a place in the renderer's table too.
func test_a_limb_with_its_parents_paint_counts_and_has_the_number() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	_w.worn.numbers_most = 3
	var foes: Array[Actor] = []
	var limbs: Array[Sprite2D] = []
	for n in 2:
		foes.append(_w.body(Vector2(100 + 50 * n, 100)))
		limbs.append(_w.sprite(foes[n].get_child(foes[n].get_child_count() - 1) as Node2D, ShadeWorld.STONE))
		limbs[n].use_parent_material = true
	_step(4)
	var numbered: int = 0
	for n in 2:
		var is_numbered: bool = limbs[n].get_parent().get_meta(LitArt.META) == LitBodiesScript.NUMBERED
		numbered += 1 if is_numbered else 0
		if is_numbered:
			check_equal(RenderingServer.canvas_item_get_instance_shader_parameter(limbs[n].get_canvas_item(), &"shade_body"), foes[n].id + 1, "its limb has its number")
	check_equal(numbered, 1, "two sprites a body: one body fits into three")


func test_a_body_is_listed_without_its_face_and_its_light() -> void:
	_w.lay(0, Vector2.ZERO, [] as Array[Vector2])
	var foe: Actor = _w.body(Vector2(100, 100))
	var face := Face.new()
	foe.add_child(face)
	_w.sprite(face, ShadeWorld.STONE)
	var halo: Sprite2D = _w.sprite(foe, ShadeWorld.STONE)
	halo.add_to_group(LightSpot.PAINTED)
	var staff: Sprite2D = foe.get_child(foe.get_child_count() - 3) as Sprite2D
	_step(4)
	check_equal(_w.worn.parts_of(foe.id), PackedInt64Array([staff.get_instance_id()]), "its staff alone")
	var hat: Sprite2D = _w.sprite(staff, ShadeWorld.STONE)
	var changes: int = _w.worn.parts_changes[foe.id]
	_step(4)
	check(_w.worn.parts_of(foe.id).has(hat.get_instance_id()) and _w.worn.parts_changes[foe.id] > changes, "a hat it takes up is found")


## Godot's Vulkan compiler reads a local of an included function as the shader's own uniform or varying of the same
## name, and the shader fails there alone (`stands`, `top` and `drawn` did, 2026-12-26): no local may share one.
func test_no_shader_that_asks_the_shades_has_a_name_of_theirs() -> void:
	var comments := RegEx.create_from_string("//[^\n]*")
	var locals := RegEx.create_from_string("\\b(?:float|int|bool|i?vec[234])\\s+(\\w+)\\s*[=,);]")
	var own_names := RegEx.create_from_string("(?m)^(?:global |instance )?(?:uniform|varying)\\s+(?:flat\\s+)?\\w+\\s+(\\w+)")
	var theirs: Dictionary[String, bool] = {}
	var given: Dictionary[String, bool] = {}
	for path: String in ["res://core/display/room_shade.gdshaderinc", "res://core/display/body_shade.gdshaderinc"]:
		var text: String = comments.sub(FileAccess.get_file_as_string(path), "", true)
		for found: RegExMatch in own_names.search_all(text):
			given[found.get_string(1)] = true
		for found: RegExMatch in locals.search_all(text):
			theirs[found.get_string(1)] = true
	check(theirs.size() > 20, "the locals are read (%d)" % theirs.size())
	var asked: int = 0
	var asks: Dictionary[String, bool] = {}
	for name: String in ["lit_floor", "storm_roof", "lit_body", "lit_body_numbered", "body_drained", "body_dissolve", "shot_sprite", "bristles", "canopy", "ground_cut",
			"staff_spear", "staff_claws", "staff_flail", "staff_morph", "staff_bazooka", "staff_chakram", "staff_hammer", "staff_scythe", "staff_katana"]:
		asks[name] = true
	for path: String in _shaders("res://core") + _shaders("res://gameplay") + _shaders("res://content"):
		var text: String = _whole(path, {})
		if not text.contains("ROOM_SHADE_INC"):
			continue
		asked += 1
		asks.erase(path.get_file().get_basename())
		for found: RegExMatch in own_names.search_all(comments.sub(text, "", true)):
			var name: String = found.get_string(1)
			check(given.has(name) or not theirs.has(name), "%s has a `%s` of its own, a local's name in the shades' functions" % [path, name])
	check(asked > 12 and asks.is_empty(), "every shader of what stands in a room and of its floor asks (not: %s)" % ", ".join(asks.keys()))


## The shader at `path` with what it includes.
func _whole(path: String, read: Dictionary) -> String:
	if read.has(path):
		return ""
	read[path] = true
	var text: String = FileAccess.get_file_as_string(path)
	for part: String in text.split("#include \"").slice(1):
		text += _whole(part.get_slice("\"", 0), read)
	return text


func _shaders(under: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(under):
		if file.ends_with(".gdshader"):
			found.append(under.path_join(file))
	for folder: String in DirAccess.get_directories_at(under):
		found.append_array(_shaders(under.path_join(folder)))
	return found
