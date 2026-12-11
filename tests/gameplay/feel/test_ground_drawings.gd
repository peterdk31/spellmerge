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
