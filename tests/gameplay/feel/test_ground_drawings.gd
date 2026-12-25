extends "res://tests/support/suite.gd"
## The ground drawings kept and drawn ahead (gameplay/feel/ground/ground_drawings.gd; the crossing
## task of 2026-12-11): a drawing drawn ahead on a worker thread is the drawing drawn as the piece is
## laid, pixel for pixel; a piece laid while its drawing is under way waits for it and draws nothing
## more; the least used drawing is let go first; and `GroundShape.imaged` puts on the same pixels as
## the bytes do.
const DrawingsScript := preload("res://gameplay/feel/ground/ground_drawings.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const NativeScript := preload("res://core/native/native.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const ROOMS: StringName = &"rooms"
## A walkway (small, so the test is quick) and its mirroring.
const ROOM: StringName = &"crypt_bridge_64"
const MIRROR := Vector2i(1, 0)
## The frames a drawing drawn ahead may take before the test gives up.
const MOST_FRAMES: int = 600


func _spec(mirror: Vector2i = MIRROR) -> Dictionary:
	var registry := root.get_node("/root/Registry") as RegistryScript
	var room := registry.get_resource(ROOMS, ROOM) as RoomBase
	return ShapeScript.spec(room.ground_shape.data, room.scene, registry, mirror)


func _can_draw_ahead() -> bool:
	return NativeScript.loaded() and NativeScript.ground_kernel() != null and FeelJobsScript.default_threaded()


func test_a_drawing_drawn_ahead_is_the_drawing_drawn_when_laid() -> void:
	if not _can_draw_ahead():
		print("SKIP: no native module or no worker threads here; nothing is drawn ahead")
		return
	var spec: Dictionary = _spec()
	var plain: DrawingsScript = DrawingsScript.new()
	plain.ahead = false
	var now: Dictionary = plain.take("k", spec, true)
	check(not plain.prepare("other", spec), "with drawing ahead off nothing is started")
	var drawings: DrawingsScript = DrawingsScript.new()
	check(drawings.prepare("k", spec), "started on a worker thread")
	check(not drawings.prepare("k", spec), "started once")
	check(drawings.is_known("k") and not drawings.is_kept("k"), "under way, not kept yet")
	var frames: int = 0
	while not drawings.is_kept("k") and frames < MOST_FRAMES:
		await process_frame
		drawings.step()
		frames += 1
	check(drawings.is_kept("k"), "kept once done (%d frames)" % frames)
	check_equal(drawings.drawn_ahead, 1, "drawn ahead once")
	var ahead: Dictionary = drawings.take("k", spec, true)
	check_equal(drawings.drawn, 1, "taking it draws nothing more")
	_check_same_art(now, ahead, "drawn ahead")


func test_a_piece_laid_while_its_drawing_is_under_way_waits_for_it() -> void:
	if not _can_draw_ahead():
		print("SKIP: no native module or no worker threads here; nothing is drawn ahead")
		return
	var spec: Dictionary = _spec(Vector2i(1, 1))
	var plain: DrawingsScript = DrawingsScript.new()
	plain.ahead = false
	var now: Dictionary = plain.take("k", spec, true)
	var drawings: DrawingsScript = DrawingsScript.new()
	drawings.prepare("k", spec)
	var art: Dictionary = drawings.take("k", spec, true)
	check_equal(drawings.drawn, 1, "one drawing in all: the one under way")
	check_equal(drawings.waited, 1, "waited for")
	check_equal(drawings.pending(), 0, "nothing left under way")
	check(drawings.is_kept("k"), "and kept")
	_check_same_art(now, art, "waited for")


func test_the_least_used_drawing_is_let_go_first() -> void:
	var drawings: DrawingsScript = DrawingsScript.new()
	drawings.ahead = false
	var third: int = DrawingsScript.KEEP_BYTES / 3
	var bytes := PackedByteArray()
	bytes.resize(third)
	for key: String in ["a", "b", "c"]:
		drawings._keep(key, {"floor": bytes})
	check(drawings.is_kept("a") and drawings.is_kept("b") and drawings.is_kept("c"), "three thirds fit")
	drawings.touch("a")
	drawings._keep("d", {"floor": bytes})
	check(drawings.is_kept("a"), "the one used again stays")
	check(not drawings.is_kept("b"), "the least used goes")
	check(drawings.is_kept("c") and drawings.is_kept("d"), "the others stay")
	check(drawings.kept_bytes() <= DrawingsScript.KEEP_BYTES, "within the limit")
	var big := PackedByteArray()
	big.resize(DrawingsScript.KEEP_BYTES / 2 + 1)
	drawings._keep("big", {"floor": big})
	check(not drawings.is_kept("big"), "one bigger than half of it is not kept")
	drawings.forget()
	check_equal(drawings.kept_bytes(), 0, "forgotten")


## Ranked (`rank_of`: its pieces' distance from the wizards), the kept drawing ranked farthest is let
## go first, however recently used (the frame-dips task of 2026-12-13: the look-ahead's ring holds
## more than KEEP_BYTES, and letting the oldest go dropped the near drawings done first).
func test_ranked_the_farthest_drawing_is_let_go_first() -> void:
	var drawings: DrawingsScript = DrawingsScript.new()
	drawings.ahead = false
	var ranks: Dictionary = {"a": 100.0, "b": 900.0, "c": 400.0, "d": 50.0}
	drawings.rank_of = func(key: String) -> float: return float(ranks.get(key, INF))
	var third := PackedByteArray()
	third.resize(DrawingsScript.KEEP_BYTES / 3)
	for key: String in ["a", "b", "c"]:
		drawings._keep(key, {"floor": third})
	drawings.touch("b")
	drawings._keep("d", {"floor": third})
	check(not drawings.is_kept("b"), "the farthest goes, used last or not")
	check(drawings.is_kept("a") and drawings.is_kept("c") and drawings.is_kept("d"), "the nearer stay")


## Ranked, the waiting drawing that starts next is the one ranked nearest now, whenever it was asked
## (the frame-dips task of 2026-12-13: in the order asked, a run's start queued a ring of far pieces
## ahead of the one a wizard reached a second later, drawn then on the game's thread).
func test_ranked_the_nearest_waiting_drawing_starts_first() -> void:
	if not _can_draw_ahead():
		print("SKIP: no native module or no worker threads here; nothing is drawn ahead")
		return
	var spec: Dictionary = _spec()
	var drawings: DrawingsScript = DrawingsScript.new()
	var ranks: Dictionary = {}
	drawings.rank_of = func(key: String) -> float: return float(ranks.get(key, 0.0))
	# The first ones take every worker; the rest wait.
	var most: int = DrawingsScript.AHEAD_MOST_WEB if OS.has_feature("web") else DrawingsScript.AHEAD_MOST
	for at in most:
		drawings.prepare("busy%d" % at, spec)
	ranks["far"] = 900.0
	ranks["near"] = 400.0
	drawings.prepare("far", spec)
	drawings.prepare("near", spec)
	check_equal(drawings.next_queued(), "near", "the nearest first, though asked last")
	ranks["far"] = 100.0
	check_equal(drawings.next_queued(), "far", "ranked as it stands when a worker frees")
	ranks["near"] = 100.0
	check_equal(drawings.next_queued(), "far", "equals: in the order asked")
	drawings.forget()


func test_a_drawing_drawn_ahead_too_big_to_keep_is_not_drawn_ahead_again() -> void:
	var drawings: DrawingsScript = DrawingsScript.new()
	var half := PackedByteArray()
	half.resize(DrawingsScript.KEEP_BYTES / 2)
	drawings._keep("ahead", {"floor": half}, true)
	drawings._keep("nearer", {"floor": half}, true)
	drawings._keep("newest", {"floor": half}, true)
	check(not drawings.is_kept("ahead"), "let go for newer ones")
	check(not drawings.was_dropped("ahead"), "one let go may be drawn ahead again (its piece asks)")
	var big := PackedByteArray()
	big.resize(DrawingsScript.KEEP_BYTES / 2 + 1)
	drawings._keep("big", {"floor": big}, true)
	check(not drawings.is_kept("big"), "too big to keep")
	check(drawings.was_dropped("big"), "drawn ahead too big to keep: not drawn ahead again")
	check(not drawings.prepare("big", _spec()), "prepare says no")
	drawings.take("big", _spec(), NativeScript.loaded())
	check(not drawings.was_dropped("big"), "taken: it may be drawn ahead again")


func test_apply_puts_on_the_same_pixels_from_bytes_or_images() -> void:
	var registry := root.get_node("/root/Registry") as RegistryScript
	for room_id: StringName in [ROOM, &"arena_04"]:
		var room := registry.get_resource(ROOMS, room_id) as RoomBase
		var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, registry, Vector2i(1, 1))
		var art: Dictionary = ShapeScript.draw(spec, NativeScript.loaded())
		var a: Node = room.build()
		var b: Node = room.build()
		ShapeScript.apply(a.get_node("Floor") as Sprite2D, art, spec)
		ShapeScript.apply(b.get_node("Floor") as Sprite2D, ShapeScript.imaged(art), spec)
		for part: String in ["Floor", "Detail", "Glow", "Underside", "WallArt"]:
			var sa := (a.find_child(part, true, false) if part != "Floor" else a.get_node("Floor")) as Sprite2D
			var sb := (b.find_child(part, true, false) if part != "Floor" else b.get_node("Floor")) as Sprite2D
			if sa == null or sb == null:
				check(sa == null and sb == null, "%s %s: in both or neither" % [room_id, part])
				continue
			check_equal(sa.visible, sb.visible, "%s %s: shown alike" % [room_id, part])
			if sa.texture == null or sb.texture == null:
				check(sa.texture == null and sb.texture == null, "%s %s: a picture in both or neither" % [room_id, part])
				continue
			check(sa.texture.get_image().get_data() == sb.texture.get_image().get_data(), "%s %s: the same pixels" % [room_id, part])
		a.free()
		b.free()
	check(ShapeScript.imaged({}).is_empty(), "an empty drawing stays empty")


func test_images_made_ahead_put_on_the_same_pixels() -> void:
	var spec: Dictionary = _spec()
	var art: Dictionary = ShapeScript.draw(spec, NativeScript.loaded())
	var imaged: Dictionary = ShapeScript.imaged(art)
	for key: String in ShapeScript.PICTURES:
		var bytes: PackedByteArray = art[key]
		if bytes.is_empty():
			check(imaged[key] is PackedByteArray, "%s: an empty picture stays empty" % key)
			continue
		check(imaged[key] is Image, "%s: made an Image" % key)
		if key != "glow":
			check((imaged[key] as Image).get_data() == bytes, "%s: its pixels as drawn" % key)
	check_equal(DrawingsScript.bytes_of(imaged), DrawingsScript.bytes_of(art), "the same bytes kept")


## Every picture of `a` and `b` the same, byte for byte (bytes or Images alike).
func _check_same_art(a: Dictionary, b: Dictionary, name: String) -> void:
	for key: String in ShapeScript.PICTURES:
		check(_pixels(a[key]) == _pixels(b[key]), "%s: %s the same" % [name, key])
	check(a["rims"] == b["rims"] and a["drips"] == b["drips"], "%s: the same rims and drips" % name)


func _pixels(value: Variant) -> PackedByteArray:
	return (value as Image).get_data() if value is Image else value as PackedByteArray
