extends "res://tests/support/suite.gd"
## The mana in the glass of a staff's head (`StaffStore`; content/wizard/staffs/wellspring): as high as its pool, without a
## jump, level and in the glass whichever way the staff points; drops stream in while it fills; a staff with no glass
## shows none.
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const WELLSPRING := preload("res://content/wizard/staffs/wellspring/wellspring.tres")
const CURL := preload("res://content/wizard/staffs/curl/curl.tres")
const STEP: float = WizardFixture.STEP

var _world: WizardFixture


func before_each() -> void:
	_world = WizardFixture.new(root)


func after_each() -> void:
	_world.free_all()


func _wizard() -> Actor:
	return _world.wizard(0, Vector2(100.0, 100.0), [[&"bolt"], [&"bolt"], [], []], null, true, [WELLSPRING, CURL, CURL, CURL] as Array[StaffBase])


static func _store(body: Actor) -> StaffStore:
	return WizardFixture.look(body)._store


func _cast(button: StringName) -> void:
	_world.hold(0, button)
	_run(0.5)
	_world.release(0, button)


func _run(seconds: float) -> void:
	_world.run(ceili(seconds / STEP), false)


func test_its_sheet_is_as_the_look_reads_it() -> void:
	var size := Vector2i(WELLSPRING.store.get_size())
	check_equal(Vector2i(size.x % StaffStore.LEVELS, size.y % StaffStore.RIPPLES), Vector2i.ZERO, "whole frames")
	var image: Image = WELLSPRING.store.get_image()
	var side: int = size.y / StaffStore.RIPPLES
	var before: int = -1
	for level in StaffStore.LEVELS:
		var drawn: int = 0
		for y in side:
			for x in side:
				drawn += int(image.get_pixel(level * side + x, y).a > 0.0)
		check(drawn > before, "column %d holds more than the one before (%d, %d)" % [level, drawn, before])
		before = drawn


func test_it_is_as_full_as_the_pool_and_never_jumps() -> void:
	var body: Actor = _wizard()
	var store: StaffStore = _store(body)
	_run(0.5)
	check_equal(store.level, 1.0, "full as it comes")
	check_equal(store.frame_coords.x, StaffStore.LEVELS - 1, "the last column")
	check(store.is_still(1.0), "and still")
	body.caster.set_mana(0, 0.0)
	_run(STEP * 3.0)
	check(store.level < 0.5, "down with the mana (%.2f)" % store.level)
	_run(4.0)
	check_equal(store.level, 1.0, "and full again with it, at %s a second" % WELLSPRING.mana_regen)
	var last: float = 1.0
	for _frame in 30:
		store.step(1.0 / 60.0, 0.0, Vector2.RIGHT, Vector2.ZERO)
		check(store.level < last and last - store.level < 0.25, "a whole pool spent at once goes over some frames (%.2f to %.2f)" % [last, store.level])
		last = store.level
		if last == 0.0:
			break


func test_mana_streams_in_only_while_it_fills() -> void:
	var body: Actor = _wizard()
	var store: StaffStore = _store(body)
	_run(0.5)
	check(not store._stream.visible, "nothing to fill")
	body.caster.set_mana(0, 0.0)
	_run(0.5)
	check(store._stream.visible and store._streams == 1.0, "it streams in")
	_run(3.0)
	check(not store._stream.visible, "full: no more")


func test_it_lies_level_in_the_glass_whichever_way_the_staff_points() -> void:
	var body: Actor = _wizard()
	var store: StaffStore = _store(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	for column in 16:
		_world.input.send_virtual_aim(0, Vector2.from_angle(column * TAU / 16.0))
		_run(1.0)
		var middle: Vector2 = Vector2.from_angle(column * TAU / 16.0) * WELLSPRING.store_at
		check((store.position / 2.0).distance_to(middle) < 0.01, "aimed %d: in the middle of the glass (%s, %s)" % [column, store.position / 2.0, middle])
		check(absf(sprite.rotation + store.rotation) < 0.05, "aimed %d: level (%.2f)" % [column, sprite.rotation + store.rotation])


func test_another_staff_shows_none_and_a_hammer_hides_it() -> void:
	var body: Actor = _wizard()
	var store: StaffStore = _store(body)
	_run(0.2)
	check(store.visible and store._lamp.visible, "its glass and its light")
	_cast(&"staff_2")
	check(not store.visible and not store._lamp.visible, "the curl has no glass")
	_cast(&"staff_1")
	check(store.visible, "back with its staff")
	var sprite := body.get_node(^"Sprite") as Sprite2D
	sprite.self_modulate.a = 0.0
	store.step(STEP, 1.0, Vector2.RIGHT, Vector2.ZERO)
	check_equal(store.self_modulate.a, 0.0, "hidden with its head")
	check_equal(store._stream.modulate.a, 0.0, "and the drops on their way to it")


func test_no_drop_jumps_on_its_way() -> void:
	var step: float = 0.01
	for drop in StaffStore.DROPS:
		var trip: float = 0.0
		while trip < float(StaffStore.SIDES):
			var next: float = trip + step
			if int(next + float(drop) / StaffStore.DROPS) == int(trip + float(drop) / StaffStore.DROPS):
				var gone: float = StaffStore._drop_at(drop, trip).distance_to(StaffStore._drop_at(drop, fposmod(next, float(StaffStore.SIDES))))
				check(gone < 2.0, "drop %d, %.2f trips on: %.1f px" % [drop, trip, gone])
			trip = next


func test_a_picture_of_it_has_its_mana_in_it() -> void:
	var body: Actor = _wizard()
	_run(0.2)
	var copy := own(CopyLook.new()) as CopyLook
	copy._copy_look(body)
	check_equal(copy.sprite.texture, WELLSPRING.still, "a totem's or an echo's copy")
	var look: StaffLook = WizardFixture.look(body)
	look._apply_dash_look(true)
	look._pose_ghosts()
	check(not look.ghosts().is_empty() and look.ghosts().all(func(ghost: Sprite2D) -> bool: return ghost.texture == WELLSPRING.still), "its dash's afterimages")
	_cast(&"staff_2")
	copy._copy_look(body)
	check(copy.sprite.texture != WELLSPRING.still, "the curl's copy is the curl")
