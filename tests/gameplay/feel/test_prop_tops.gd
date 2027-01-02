extends "res://tests/support/suite.gd"
## What flies behind a tall prop is hidden by its drawing (the owner, 2026-12-24: "The shots should go
## behind the top of the pillar"; `PropTops`, prop_tops.gdshaderinc), and nothing else is.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const FlownPointsScript := preload("res://gameplay/feel/flown_points.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const PILLAR: PropBase = preload("res://content/props/crypt_pillar/crypt_pillar.tres")
const TREE: PropBase = preload("res://content/props/bare_tree/bare_tree.tres")
const CRATE: PropBase = preload("res://content/props/crate/crate.tres")
const SLING: PropBase = preload("res://content/props/sendoff_sling/sendoff_sling.tres")
const INCLUDE: String = "res://core/projectiles/prop_tops.gdshaderinc"
const FEET := Vector2(200.0, 300.0)
## How high over its ground a shot flies (`Actor.hand_offset`).
const HAND: float = 12.0
## The shaders of what does not fly, by why; every other one must go behind a tall prop.
const BESIDE: Dictionary[String, Array] = {
	"a body, or a staff in a hand (it stands among the props, by its feet)": [
		"shot_sprite", "dash_ghost", "staff_spear", "staff_claws", "staff_flail", "staff_morph", "staff_bazooka", "staff_chakram", "staff_hammer", "staff_scythe",
		"staff_katana", "staff_ghost", "canopy", "ground_cut", "sheep_cut", "body_dissolve", "lit_body", "lit_body_numbered", "hit_flash", "body_drained", "bristles", "shed_feather", "shroud", "flat", "ghost", "ghost_eyes", "night", "staff_light", "prop_fire",
	],
	"on the floor, under the props": [
		"telegraph", "telegraph_ring", "wet_sand", "surf", "body_shadow", "floor_stroke", "tide", "mark", "magic_field", "gate_dark", "cover", "cover_flat", "ground_fire",
		"fountain_pool", "floor_bake", "lit_floor", "on_floor", "rune", "pool", "storm_roof", "storm_light", "storm_halo",
		"chill_floor", "freeze_floor", "gust_floor", "hex_floor", "soak_floor",
		"window_watcher", "watch_face",
		"passer", "strike_floor", "light_mark", "parasol_mark", "shoal_mark", "curl_mark", "vane_charge", "strike_scar", "floor_break", "swept_rows",
	],
	"all that comes out of a boss as it dies, over the whole room and all that stands in it": ["soul_storm_eyes", "soul_storm_tails", "soul_storm_light"],
	"the wizard's hand and the dark round the ending, over a room that stands still: nothing flies in it": ["hand_shadow", "iris"],
	"the glow in the air round a flame, which lies over the lamp it is on and what stands by it": ["lamp_halo"],
	"the dark over the whole hub and all that stands in it, until the reveal": ["hub_veil"],
	"of the whole picture, or drawn into a buffer": ["light_apply", "light_factor", "split_cell", "mist", "mist_density", "warp_lens", "storm_rain"],
}

var _world: Fixture
var _tops: PropTops
var _near: NearBodiesScript


func before_each() -> void:
	_world = Fixture.new(root)
	_tops = PropTops.new()
	_near = NearBodiesScript.new()


func after_each() -> void:
	_world.free_all()


func _stand(prop: PropBase, feet: Vector2) -> Actor:
	return _world.add(PropBody.make(prop), feet)


func _see(bodies: Array[Actor]) -> void:
	_near.count = bodies.size()
	_near.ids = PackedInt32Array()
	for body in bodies:
		_near.ids.append(body.id)
	_near.changes += 1
	_tops.update(_world.table.view, _near)


## Whether the drawing at `off` from the feet hides a shot of who stands `down` px under them.
func _hides(off: Vector2, down: float, feet: Vector2 = FEET) -> bool:
	return _tops.hides(feet + off, feet.y + down - HAND)


func test_a_pillar_hides_what_passes_behind_it_and_nothing_before_it() -> void:
	_see([_stand(PILLAR, FEET)])
	check(_tops.count >= 1, "its drawing is held")
	check(_hides(Vector2(0.0, -40.0), -30.0), "a shot behind its shaft")
	check(not _hides(Vector2(0.0, -40.0), 24.0), "the glow of one before it")
	check(not _hides(Vector2(0.0, -12.0), 0.0), "one level with its foot, that hits it")
	check(not _hides(Vector2(40.0, -40.0), -30.0), "one behind, beside its shaft")
	check(not _hides(Vector2(0.0, -100.0), -90.0), "one farther up than it reaches")


func test_a_shot_that_meets_the_prop_is_never_hidden() -> void:
	for prop: PropBase in [PILLAR, TREE]:
		var top: float = prop.hurt_rect().position.y
		_see([_stand(prop, FEET)])
		for down: float in [0.0, 4.0, 10.0]:
			for x in range(-30, 31, 3):
				for y in range(-70, 1, 3):
					if _tops.hides(FEET + Vector2(x, y), FEET.y + top + down):
						check(false, "%s hides a shot at %s that meets it" % [prop.id, down])
						return
		_world.free_all()
		before_each()


func test_a_shot_behind_a_tree_shows_between_its_branches() -> void:
	_see([_stand(TREE, FEET)])
	var hidden: int = 0
	var shown: int = 0
	for x in range(-36, 37):
		if _hides(Vector2(x, -70.0), -58.0):
			hidden += 1
		else:
			shown += 1
	check(hidden > 4 and shown > 20, "branches hide it (%d px), the air between them does not (%d px)" % [hidden, shown])


func test_the_roots_on_a_pillar_hide_no_more_than_they_cover() -> void:
	# (A part of a drawing is a child of the drawing: its size is the drawing's. The place picks its roots.)
	var parts: Dictionary[int, bool] = {}
	for n in 12:
		var feet: Vector2 = FEET + Vector2(n * 32.0, (n % 5) * 32.0)
		_see([_stand(PILLAR, feet)])
		parts[_tops.count] = true
		for y in range(-60, -44):
			check(not _hides(Vector2(26.0, y), -40.0, feet), "beside the shaft at %d (%s)" % [y, feet])
		_world.free_all()
		before_each()
	check(parts.has(2), "some of them have roots")


func _standing_of(look: PropLook) -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	found.resize(8)
	found.resize(look.stand_into(found, 0))
	return found


func test_a_drawing_that_plays_on_writes_its_frame_alone() -> void:
	var lantern: Actor = _stand(load("res://content/props/iron_lantern/iron_lantern.tres") as PropBase, FEET)
	_see([lantern])
	var writes: int = _tops.writes
	var sprite: Sprite2D = null
	for look: Node in lantern.get_children():
		if look is PropLook:
			for each in _standing_of(look as PropLook):
				if each.hframes > 1:
					sprite = each
	if sprite == null:
		check(false, "a lantern has a drawing of several frames")
		return
	sprite.frame = (sprite.frame + 1) % sprite.hframes
	_tops.update(_world.table.view, _near)
	check_equal(_tops.writes, writes, "the cells stay as they are")
	var told: Color = _tops._rows.get_pixel(_tops._columns[_tops._sprites.find(sprite)], 1)
	check_equal(int(told.r), _tops._places[PropTops._key_of(sprite.texture)].x + sprite.frame * int(told.b), "its new frame is told")


func _frames_of(prop: PropBase, picture: Texture2D) -> int:
	for look in prop.looks:
		for layer in look.layers:
			if layer != null and layer.texture == picture:
				return layer.frames
	return 1


## A strip too wide for the art lies in it in rows, and each frame hides what is drawn in that frame.
func test_a_long_strip_hides_by_the_frame_it_shows() -> void:
	var frames: int = PropTops.ART_SIZE / 40 + 5
	var strip: Image = Image.create_empty(frames * 40, 60, false, Image.FORMAT_RGBA8)
	for i in frames:
		strip.fill_rect(Rect2i(i * 40, i % 50, 40, 1), Color.WHITE)
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(strip)
	sprite.hframes = frames
	var lies: Vector2i = _tops._place_of(sprite)
	check(lies.x >= 0, "it has room")
	for i: int in [0, 1, PropTops.ART_SIZE / 40, frames - 1] as Array[int]:
		sprite.frame = i
		var at: Vector2i = lies + PropTops._laid(sprite) * Vector2i(40, 60)
		check(_tops._art.get_pixel(at.x + 20, at.y + i % 50).r > 0.5 and _tops._art.get_pixel(at.x + 20, at.y + i % 50 + 1).r < 0.5, "frame %d" % i)
	sprite.free()


func test_every_tall_props_pictures_have_room() -> void:
	for resource: Resource in _world.registry.get_all(&"props"):
		var prop := resource as PropBase
		if prop == null or not prop.is_tall():
			continue
		# (Every picture of its states, on one sprite after another.)
		for path in ResourceLoader.list_directory(prop.resource_path.get_base_dir()):
			if not (path.ends_with(".png") or path.ends_with(".svg")):
				continue
			var sprite := Sprite2D.new()
			sprite.texture = load(prop.resource_path.get_base_dir().path_join(path)) as Texture2D
			sprite.hframes = _frames_of(prop, sprite.texture)
			check(_tops._place_of(sprite).x >= 0, "%s of %s" % [path, prop.id])
			sprite.free()
	check(_tops._places.size() > 20, "all their pictures (%d)" % _tops._places.size())
	check_equal(_tops.not_packed, 0, "none is left out")
	var least: int = 0
	for at: Vector2i in _tops._places.values():
		least = maxi(least, at.y)
	check(least < PropTops.ART_MOST * 7 / 8, "with room for more: the lowest starts at row %d of %d" % [least, PropTops.ART_MOST])


func test_no_room_has_more_tall_props_in_a_cell_than_it_holds() -> void:
	var rooms: Array[String] = []
	_files_in("res://content/rooms", ".tscn", rooms)
	var seen: int = 0
	for path in rooms:
		var state: SceneState = (load(path) as PackedScene).get_state()
		var bodies: Array[Actor] = []
		for node in state.get_node_count():
			var prop: PropBase = null
			var at := Vector2.ZERO
			for n in state.get_node_property_count(node):
				if state.get_node_property_name(node, n) == &"prop":
					prop = state.get_node_property_value(node, n) as PropBase
				elif state.get_node_property_name(node, n) == &"position":
					at = state.get_node_property_value(node, n)
			if prop != null and prop.is_tall():
				bodies.append(_stand(prop, at))
		if bodies.is_empty():
			continue
		seen += 1
		_see(bodies)
		check_equal(_tops.left_out, 0, "%s: sprites a cell had no room for" % path)
		_world.free_all()
		before_each()
	check(seen > 10, "rooms with tall props (%d)" % seen)


func test_a_low_prop_hides_nothing_and_an_empty_place_costs_nothing() -> void:
	_see([_stand(CRATE, FEET)])
	check_equal(_tops.count, 0, "a crate is met whole: nothing passes behind it")
	check_equal(_tops.writes, 0, "and nothing is written")


func test_the_tables_are_written_only_as_a_prop_changes() -> void:
	var pillar: Actor = _stand(PILLAR, FEET)
	_see([pillar])
	var writes: int = _tops.writes
	for n in 5:
		_tops.update(_world.table.view, _near)
	check_equal(_tops.writes, writes, "a room at rest")
	_near.count = 0
	_near.changes += 1
	_tops.update(_world.table.view, _near)
	check_equal([_tops.count, _tops.writes], [0, writes + 1], "it went")
	check(not _hides(Vector2(0.0, -40.0), -30.0), "and hides nothing any more")


func test_two_places_of_one_cell_are_told_apart() -> void:
	# The cells go round every CELLS * CELL px.
	_see([_stand(PILLAR, FEET)])
	check(not _hides(Vector2(0.0, -40.0), -30.0, FEET + Vector2(PropTops.CELL * PropTops.CELLS, 0.0)), "a world's width away")


func test_what_a_prop_gives_off_itself_is_on_its_own_line() -> void:
	var pillar: Actor = _stand(PILLAR, FEET)
	_see([pillar])
	var at: Vector2 = FEET + Vector2(0.0, -54.0)
	var height: float = PropTops.height_on(pillar, at)
	check(absf(height - 54.0) < 0.01, "its dust's height")
	check(not _tops.hides(at, at.y + height - minf(height, FlownPointsScript.LINE_UP)), "its own dust is seen")
	check_equal(PropTops.height_on(_stand(CRATE, FEET), at), -1.0, "a low one's is each kind's own")
	check_equal(PropTops.height_on(null, at), -1.0, "nor has nothing")
	check(absf(PropTops.height_at(pillar, at) - 54.0) < 0.01, "its hit cue, at its top")
	check_equal(PropTops.height_at(pillar, FEET + Vector2(0.0, -150.0)), -1.0, "a cue of its spell far from it is on its own ground")


func test_every_shader_of_what_flies_reads_the_tops_and_no_other_does() -> void:
	var beside: Array = []
	for why: String in BESIDE:
		beside.append_array(BESIDE[why])
	var found: Array[String] = []
	for folder: String in ["res://core", "res://gameplay", "res://content"]:
		_files_in(folder, ".gdshader", found)
	check(found.size() > 50, "the game's shaders")
	for path in found:
		var id: String = path.get_file().get_basename()
		if id in beside:
			check(not _reads_tops(path), "%s does not fly" % path)
		else:
			check(_reads_tops(path), "%s flies over the bodies, so it goes behind a tall prop (prop_tops.gdshaderinc), or is named in BESIDE" % path)


func _files_in(folder: String, ending: String, found: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(ending):
			found.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		_files_in(folder.path_join(inner), ending, found)


## Whether the shader of `path` says where it is and is hidden there (in itself or in what it includes).
func _reads_tops(path: String) -> bool:
	var code: String = _code_of(path, {})
	# A macro of its own that places it counts where it is used, not where it is written.
	var used: String = ""
	var placing: PackedStringArray = PackedStringArray(["TOPS_PLACE("])
	for line in code.split("\n"):
		if line.begins_with("#define ") and line.contains("TOPS_PLACE("):
			placing.append(line.get_slice(" ", 1))
		else:
			used += line.get_slice("//", 0) + "\n"
	var places: bool = false
	for one in placing:
		places = places or used.contains(one)
	return code.contains("tops_shown_at(") or (places and code.contains("*= tops_shown()"))


## The code of `path` with what it includes, but for the tops' own.
func _code_of(path: String, seen: Dictionary) -> String:
	if path == INCLUDE or seen.has(path):
		return ""
	seen[path] = true
	var code: String = FileAccess.get_file_as_string(path)
	var all: String = code
	for line in code.split("\n"):
		if line.begins_with("#include"):
			all += _code_of(line.get_slice("\"", 1), seen)
	return all


func test_a_body_before_a_pillar_stands_over_its_top() -> void:
	var pillar: Actor = _stand(PILLAR, FEET)
	var wizard: Actor = _world.actor(FEET + Vector2(0.0, 10.0), [])
	_see([pillar])
	for look: Node in pillar.get_children():
		if look is PropLook:
			for sprite: Sprite2D in _standing_of(look as PropLook):
				check_equal(sprite.z_index, wizard.z_index, "in one layer, sorted by their feet: %s" % sprite.name)


func test_the_shader_and_the_script_agree() -> void:
	var code: String = FileAccess.get_file_as_string(INCLUDE)
	check(code.contains("TOPS_CELL = %.1f;" % PropTops.CELL) and code.contains("TOPS_CELLS = %.1f;" % PropTops.CELLS), "the cells")
	check(code.contains("TOPS_HIDDEN = %.1f;" % PropTops.HIDDEN) and code.contains("TOPS_SEEN = %.1f;" % PropTops.SEEN), "how far over the box")
	check(FileAccess.get_file_as_string("res://core/projectiles/shot_status.gdshader").contains("+ %.1f - TOPS_LINE_UP" % FeelScript.STATUS_RISE), "a status's rise")
	check(code.contains("TOPS_LINE_UP = %.1f;" % FlownPointsScript.LINE_UP), "the line")
	var points: String = FileAccess.get_file_as_string("res://gameplay/feel/flown_points.gdshaderinc")
	check(points.contains("POINTS_MOST = %d;" % FlownPointsScript.MOST) and points.contains("points[%d]" % FlownPointsScript.MOST), "the points")


## A wizard nobody can see behind a tall prop is found by the ring at its feet (`PartyRings`), and has none beside it or
## before it.
func test_a_wizard_behind_a_tall_prop_has_a_ring() -> void:
	for prop: PropBase in [PILLAR, TREE, SLING]:
		var body: Actor = _world.add(Actor.new(), FEET + Vector2(0.0, -24.0))
		_world.table.set_driver(body.id, 0, 0)
		_world.table.set_home(body.id, 0)
		_see([_stand(prop, FEET), body])
		var rings := own(PartyRings.new()) as PartyRings
		root.add_child(rings)
		rings.step(_world.table.view, 0.0, 0.1, _tops)
		check(rings.strength_of(0) > 0.0 and rings.strength_of(0) < PartyRings.DAY, "behind the %s it comes up, eased" % prop.id)
		rings.step(_world.table.view, 0.0, 1.0, _tops)
		check(is_equal_approx(rings.strength_of(0), PartyRings.DAY), "and stays")
		for off: Vector2 in [Vector2(0.0, 16.0), Vector2(90.0, -24.0)]:
			body.set_place(FEET + off)
			rings.step(_world.table.view, 0.0, 1.0, _tops)
			check_equal(rings.strength_of(0), 0.0, "none at %s" % off)
		_world.free_all()
		before_each()
