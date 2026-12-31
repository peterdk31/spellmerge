extends "res://tests/support/suite.gd"
## Feel's drawer of every actor's damage numbers (props W5, docs/milestones/props.md;
## gameplay/feel/damage_number_drawer.gd): each `damage_number_shown` is a number in one shared
## pool, written at the next step and gone after its seconds; when every slot shows one the oldest
## gives way. Its colour is its element's (`ElementBase.tint`), white for a plain hit, the heal
## colour for a heal; a hit that took nothing is struck through. The "Damage numbers" setting
## hides them all. A storm of hits on 200 actors makes no object and no node per frame. The actors'
## side is tests/gameplay/actor/test_damage_numbers.gd.
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const DrawerScript := preload("res://gameplay/feel/damage_number_drawer.gd")
const NumberGlyphsScript := preload("res://gameplay/feel/number_glyphs.gd")
const NumberPageScript := preload("res://gameplay/feel/number_page.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const SECONDS: float = 0.8

var _bus: EventsScript
var _registry: RegistryScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


## A drawer on its own, hearing the test's bus.
func _drawer() -> DrawerScript:
	var drawer: DrawerScript = own(DrawerScript.new()) as DrawerScript
	drawer.events = _bus
	drawer.registry = _registry
	root.add_child(drawer)
	return drawer


func _show(amount: float, element: StringName = &"", kind: StringName = EventsScript.NUMBER_HIT) -> void:
	_bus.damage_number_shown.emit(0, Vector2(50.0, 50.0), amount, element, kind, 16.0, SECONDS, 1.0)


func test_a_number_per_hit_that_fades_out() -> void:
	var drawer: DrawerScript = _drawer()
	_show(12.0)
	_show(0.3)
	drawer.step(0.0)
	check_equal(drawer.shown_texts(), PackedStringArray(["12", "0.3"]), "a number per hit, to a tenth")
	drawer.step(SECONDS + 0.05)
	check_equal(drawer.live(), 0, "gone after its seconds")


## The Katana's storm (2026-12-31) lands ten hits a second of less than 1: on one body they are one number that
## counts up, then a new one, never a heap of 0.4s; another body's, another element's and a hit of 1 are their own.
func test_a_bodys_small_hits_count_up_in_one_number() -> void:
	var drawer: DrawerScript = _drawer()
	for n in 3:
		_show(0.5)
		drawer.step(0.1)
	check_equal(drawer.shown_texts(), PackedStringArray(["1.5"]), "one number of the three")
	_show(0.5)
	_show(0.5, &"fire")
	_bus.damage_number_shown.emit(1, Vector2(90.0, 50.0), 0.5, &"", EventsScript.NUMBER_HIT, 16.0, SECONDS, 1.0)
	_show(1.0)
	drawer.step(0.0)
	check_equal(drawer.shown_texts(), PackedStringArray(["1.5", "0.5", "0.5", "0.5", "1"]), "then a new one, and each other its own")


## The performance pass (2026-11-23): every glyph, outline and line of a number is a region of its
## font size's one sheet (`number_glyphs.gd`), so numbers of the usual sizes are one draw call however
## they overlap; a sheet is made the first time its size is shown and kept.
func test_numbers_of_one_size_share_a_sheet_however_they_overlap() -> void:
	var drawer: DrawerScript = _drawer()
	var ready: int = drawer.sheets_made()
	check_equal(ready, 3, "the plain size's sheet is made before the first hit, and a weak spot's and a resisted hit's")
	for n in 5:
		_bus.damage_number_shown.emit(0, Vector2(40.0 + 60.0 * n, 50.0), 12.0, &"", EventsScript.NUMBER_HIT, 16.0, SECONDS, 1.0)
	_bus.damage_number_shown.emit(0, Vector2(42.0, 52.0), 7.0, &"", EventsScript.NUMBER_SPARED, 16.0, SECONDS, 1.0)
	drawer.step(0.0)
	check_equal([drawer.pages_drawn_now(), drawer.sheets_made()], [1, ready], "six numbers, one over another and one struck through: one page, one draw call")
	_show(9.0, &"fire", EventsScript.NUMBER_WEAK)
	_show(2.0, &"fire", EventsScript.NUMBER_RESISTED)
	drawer.step(0.0)
	check_equal([drawer.pages_drawn_now(), drawer.sheets_made()], [1, ready], "a weak spot's and a resisted one with them: the same page")
	_bus.damage_number_shown.emit(0, Vector2(300.0, 52.0), 7.0, &"", EventsScript.NUMBER_HIT, 16.0, SECONDS, 2.0)
	_bus.damage_number_shown.emit(0, Vector2(340.0, 52.0), 8.0, &"", EventsScript.NUMBER_HIT, 16.0, SECONDS, 2.0)
	drawer.step(0.0)
	check_equal([drawer.pages_drawn_now(), drawer.sheets_made()], [2, ready + 1], "numbers twice the size: a second page, made once")
	var nodes: int = drawer.get_child_count()
	for n in 40:
		_bus.damage_number_shown.emit(0, Vector2(40.0 + 3.0 * n, 80.0), 3.0, &"", EventsScript.NUMBER_HIT, 16.0, SECONDS, 1.0 + float(n % 2))
	drawer.step(0.0)
	check_equal([drawer.sheets_made(), drawer.get_child_count()], [ready + 1, nodes], "a storm of both sizes makes no sheet and no node")
	check_equal(drawer.pages_drawn_now(), 2, "and is drawn a page at a time, however they alternate")


## A sheet holds each character's glyph and its outline in cells with the outline's room round
## them, and a cell is placed so the glyph's baseline starts where the font would draw it.
func test_a_sheet_places_each_glyph_where_the_font_draws_it() -> void:
	var sheet: NumberGlyphsScript = NumberGlyphsScript.new(ThemeDB.fallback_font, 8, DrawerScript.OUTLINE, DrawerScript.GLYPHS)
	var right: float = 0.0
	for glyph in DrawerScript.GLYPHS:
		var code: int = glyph.unicode_at(0)
		var region: Rect2 = sheet.region_of(code, false)
		var outline: Rect2 = sheet.region_of(code, true)
		check(region.position.x >= right and not region.intersects(outline), "%s: a cell of its own, its outline's below" % glyph)
		check(Rect2(Vector2.ZERO, Vector2(sheet.size)).encloses(outline), "%s: inside the sheet" % glyph)
		right = region.end.x
		var place: Rect2 = sheet.place_of(code, Vector2(100.0, 50.0))
		check_equal([place.size * float(NumberGlyphsScript.DETAIL), place.position + Vector2(float(sheet.pad), float(sheet.baseline))], [region.size, Vector2(100.0, 50.0)], "%s: drawn DETAIL texels a pixel (the font's art pixels), its baseline at the asked place" % glyph)
		check(sheet.pad > DrawerScript.OUTLINE and is_equal_approx(sheet.advance_of(code), ThemeDB.fallback_font.get_char_size(code, 8).x), "%s: room for its outline, the font's advance" % glyph)
	check(sheet.white_region().position.x >= right and not sheet.has("x".unicode_at(0)), "the white square after the glyphs; no other character")


## The sizes of one page stand clear of each other on it.
func test_the_sheets_of_a_page_stand_one_under_the_other() -> void:
	var page := own(NumberPageScript.new(ThemeDB.fallback_font, PackedInt32Array([6, 8, 12]), DrawerScript.OUTLINE, DrawerScript.GLYPHS)) as NumberPageScript
	var below: float = 0.0
	for sheet: NumberGlyphsScript in page.sets:
		for glyph in DrawerScript.GLYPHS:
			var region: Rect2 = sheet.region_of(glyph.unicode_at(0), false)
			check(region.position.y >= below and Rect2(Vector2.ZERO, Vector2(page.size)).encloses(sheet.region_of(glyph.unicode_at(0), true)), "%d, %s: on the page, under the last size" % [sheet.font_size, glyph])
		check(sheet.white_region().position.y >= below, "%d: its white square too" % sheet.font_size)
		below = sheet.region_of("0".unicode_at(0), true).end.y


func test_the_oldest_gives_way_when_every_slot_shows_one() -> void:
	var drawer: DrawerScript = _drawer()
	for i in DrawerScript.SLOTS + 2:
		_show(10.0 + i)
	drawer.step(0.0)
	check_equal(drawer.live(), DrawerScript.SLOTS, "every slot shows one")
	var texts: PackedStringArray = drawer.shown_texts()
	check_equal(texts[0], DrawerScript.text_of(10.0 + DrawerScript.SLOTS), "the first slot shows the newest but one")
	check_equal(texts[1], DrawerScript.text_of(11.0 + DrawerScript.SLOTS), "the second the newest")
	check_equal(texts[2], "12", "the third the oldest left")


func test_the_colour_says_what_kind_of_hit() -> void:
	var drawer: DrawerScript = _drawer()
	var fire := _registry.get_resource(&"spells", &"fire") as ElementBase
	var at: int = drawer.next_slot()
	_show(5.0, &"fire")
	_show(5.0)
	_show(5.0, &"", EventsScript.NUMBER_HEAL)
	_show(5.0, &"", EventsScript.NUMBER_SPARED)
	check_equal(drawer.colour_of_slot(at), Color(fire.tint, 1.0), "fire's tint")
	check_equal(drawer.colour_of_slot(at + 1), DrawerScript.PLAIN_COLOR, "a plain hit white")
	check_equal(drawer.colour_of_slot(at + 2), DrawerScript.HEAL_COLOR, "a heal green")
	check(drawer.is_spared(at + 3) and not drawer.is_spared(at), "a hit that took nothing is struck through")


func test_the_setting_hides_them_all() -> void:
	var drawer: DrawerScript = _drawer()
	_show(5.0)
	drawer.step(0.0)
	_bus.damage_numbers_changed.emit(false)
	check_equal(drawer.live(), 0, "the numbers showing go")
	_show(5.0)
	drawer.step(0.0)
	check_equal(drawer.live(), 0, "and no new one shows")
	_bus.damage_numbers_changed.emit(true)
	_show(5.0)
	drawer.step(0.0)
	check_equal(drawer.live(), 1, "on again, they show")


## Feel makes the drawer and steps it on its own clock.
func test_feel_draws_the_bus_numbers() -> void:
	var feel: FeelScript = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = _bus
	feel.registry = _registry
	feel.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	feel.drive_engine = false
	feel.preset = preset
	root.add_child(feel)
	_show(7.0)
	feel.step(0.016)
	check_equal(feel.damage_numbers().shown_texts(), PackedStringArray(["7"]), "Feel's drawer shows it")
	feel.step(SECONDS)
	check_equal(feel.damage_numbers().live(), 0, "and lets it go on Feel's clock")


## A storm of hits on 200 actors: every hit is told, and no object or node is made per frame (the
## numbers' texts are strings, not objects; the pool is made once).
func test_a_storm_on_200_actors_makes_nothing_per_frame() -> void:
	var world := Fixture.new(root)
	var drawer: DrawerScript = _drawer()
	drawer.events = null
	world.bus.damage_number_shown.connect(drawer.show_number)
	var bodies: Array[Actor] = []
	for i in 200:
		bodies.append(world.actor(Vector2(float(i % 20) * 24.0, float(i / 20) * 24.0), [&"health", &"hurtbox"]))
	for body in bodies:
		body.health.max_health = 1.0e9
		body.health.reset(1.0e9)
	# Two frames first, so whatever is made once (the font's cache of each glyph: every digit and
	# the point) is made; then the storm's frames are measured.
	for warm in 2:
		for body in bodies:
			world.combat.hit(0, body, 1234.5 if body.id % 2 == warm else 6789.0)
		world.combat.hit(0, bodies[0], 0.3)
		drawer.step(0.016)
		await process_frame
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for frame in 10:
		for body in bodies:
			world.combat.hit(0, body, 3.0 + float(frame))
		drawer.step(0.016)
		await process_frame
	check_equal(Performance.get_monitor(Performance.OBJECT_COUNT), objects, "no object made in the storm")
	check_equal(Performance.get_monitor(Performance.OBJECT_NODE_COUNT), nodes, "no node made")
	check_equal(drawer.live(), DrawerScript.SLOTS, "the pool full, the oldest giving way")
	world.free_all()


## Run loop RL7b: a hit a ward took whole (a hit of 0, `NUMBER_WARDED`) shows the ward's sign in its
## element's colour in place of a number, and rises and ends as a number does; a plain hit of 0 none.
func test_a_warded_hit_shows_the_ward_s_sign() -> void:
	var drawer: DrawerScript = _drawer()
	var fire := _registry.get_resource(&"spells", &"fire") as ElementBase
	var at: int = drawer.next_slot()
	_show(0.0, &"fire", EventsScript.NUMBER_WARDED)
	_show(0.0)
	drawer.step(0.0)
	check_equal(drawer.shown_texts(), PackedStringArray(["ward"]), "the sign, and no number for a plain 0")
	check(drawer.is_warded(at), "its slot is a sign")
	check_equal(drawer.colour_of_slot(at), Color(fire.tint, 1.0), "in fire's tint")
	drawer.step(SECONDS + 0.05)
	check_equal(drawer.live(), 0, "gone after its seconds")


## What a body is weak to and resists (docs/milestones/resistances.md): a weak spot's number is bigger with
## its element's sign beside it; a resisted one's smaller and dull, with nothing added.
func test_a_weak_spots_number_is_big_with_a_sign_and_a_resisted_ones_small_and_dull() -> void:
	var drawer: DrawerScript = _drawer()
	var tint := Color((_registry.get_resource(&"spells", &"fire") as ElementBase).tint, 1.0)
	var at: int = drawer.next_slot()
	_show(10.0, &"fire")
	_show(10.0, &"fire", EventsScript.NUMBER_WEAK)
	_show(10.0, &"fire", EventsScript.NUMBER_RESISTED)
	drawer.step(0.0)
	check_equal([drawer.has_sign(at), drawer.has_sign(at + 1), drawer.has_sign(at + 2)], [false, true, false], "a sign on the weak spot's only")
	var plain: Vector2 = drawer.room_of(at).size
	check(drawer.room_of(at + 1).size.y > plain.y * 1.3 and drawer.room_of(at + 2).size.y < plain.y * 0.9, "bigger, and smaller")
	check_equal(drawer.colour_of_slot(at + 1), tint, "in its element's colour")
	check(drawer.colour_of_slot(at + 2).s < tint.s * 0.7, "a resisted one's dull")


func test_a_sheet_has_a_sign_for_each_element() -> void:
	var sheet: NumberGlyphsScript = NumberGlyphsScript.new(ThemeDB.fallback_font, 12, DrawerScript.OUTLINE, DrawerScript.GLYPHS)
	for element: StringName in ActorStats.ELEMENTS:
		var picture: PackedStringArray = ElementSigns.picture_of(element)
		check_equal([picture.size(), picture[0].length()], [ElementSigns.SIZE, ElementSigns.SIZE], "%s: drawn" % element)
		for light: bool in [false, true]:
			var region: Rect2 = sheet.region_of(NumberGlyphsScript.sign_code(element, light), true)
			check(Rect2(Vector2.ZERO, Vector2(sheet.size)).encloses(region) and not region.intersects(sheet.white_region()), "%s: in the sheet, in a cell of its own" % element)
	check_equal(NumberGlyphsScript.sign_code(&"storm", false), 0, "none for an element nobody resists")


## A crowd hit on its weak spot at once: the big numbers give each other room.
func test_a_crowds_big_numbers_make_room() -> void:
	var drawer: DrawerScript = _drawer()
	var at: int = drawer.next_slot()
	for n in 4:
		_bus.damage_number_shown.emit(n, Vector2(50.0 + 6.0 * n, 50.0), 10.0, &"frost", EventsScript.NUMBER_WEAK, 16.0, SECONDS, 1.0)
	drawer.step(0.0)
	for n in 4:
		for other in n:
			check(not drawer.room_of(at + n).intersects(drawer.room_of(at + other)), "%d and %d are apart" % [other, n])
