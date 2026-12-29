extends "res://tests/support/suite.gd"
## The puzzle rooms' looks (gameplay/feel/puzzle_looks.gd, open-world OW6): a board told
## (`puzzle_shown`) is drawn as it stands; then a mirror turns a quarter, a target and a rune light, the
## beam re-routes and a solved room glows over their seconds, eased, never in one jump; a reset ripples;
## -1 forgets every board. On a bus of its own.

const LooksScript := preload("res://gameplay/feel/puzzle_looks.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const BOARD: Rect2 = Rect2(0, 0, 96, 32)

var bus: EventBus
var looks: LooksScript


func before_each() -> void:
	super.before_each()
	bus = own(EventBus.new()) as EventBus
	looks = own(LooksScript.new()) as LooksScript
	looks.bind(bus)


func _beam(cells: PackedByteArray, path: PackedVector2Array, solved: bool, cause: int) -> void:
	bus.puzzle_shown.emit(0, PuzzleLook.BEAM, 3, BOARD, 3, cells, path, 0, PackedByteArray(), PackedVector2Array([Vector2.INF, Vector2.INF, Vector2(140, 16)]), solved, cause)
	ViewLater.run()


func test_a_mirror_turns_a_quarter_a_target_lights_and_the_beam_reroutes_smoothly() -> void:
	var straight := PackedVector2Array([Vector2(16, 16), Vector2(96, 16)])
	_beam(PackedByteArray([PuzzleLook.CRYSTAL, PuzzleLook.MIRROR, PuzzleLook.TARGET]), straight, false, PuzzleLook.CAUSE_NONE)
	check_equal(looks.count(), 1, "one board drawn")
	check_equal(looks.angle_of(0, 1), 0.0, "the mirror as told, leaning like /")
	check(not looks.is_moving(), "first told: drawn as it stands")
	var turned := PackedVector2Array([Vector2(16, 16), Vector2(48, 16), Vector2(48, 0)])
	_beam(PackedByteArray([PuzzleLook.CRYSTAL, PuzzleLook.MIRROR | PuzzleLook.LEANS_BACK, PuzzleLook.TARGET | PuzzleLook.LIT]), turned, false, 1)
	looks.advance(LooksScript.TURN_SECONDS * 0.5)
	check(looks.angle_of(0, 1) > 0.0 and looks.angle_of(0, 1) < PI * 0.5, "half turned, never in one jump: %s" % looks.angle_of(0, 1))
	check(looks.light_of(0, 2) > 0.0 and looks.light_of(0, 2) < 1.0, "the target lighting: %s" % looks.light_of(0, 2))
	check(looks.routed_of(0) > 0.0 and looks.routed_of(0) < 1.0, "the beam re-routing: %s" % looks.routed_of(0))
	looks.advance(1.0)
	check(is_equal_approx(looks.angle_of(0, 1), PI * 0.5), "a quarter turned")
	check_equal(looks.light_of(0, 2), 1.0, "lit")
	check_equal(looks.routed_of(0), 1.0, "re-routed")
	_beam(PackedByteArray([PuzzleLook.CRYSTAL, PuzzleLook.MIRROR, PuzzleLook.TARGET]), straight, false, 1)
	looks.advance(1.0)
	check(is_equal_approx(looks.angle_of(0, 1), PI), "turned on the same way, another quarter (/ again)")
	_beam(PackedByteArray([PuzzleLook.CRYSTAL, PuzzleLook.MIRROR, PuzzleLook.TARGET | PuzzleLook.LIT]), turned, true, 1)
	looks.advance(LooksScript.GLOW_SECONDS * 0.5)
	check(looks.glow_of(0) > 0.0 and looks.glow_of(0) < 1.0, "a solved room glowing up: %s" % looks.glow_of(0))
	looks.advance(LooksScript.GLOW_SECONDS)
	check_equal(looks.glow_of(0), 1.0, "glowing")
	check(not looks.is_moving(), "at rest")
	looks.advance(0.1)
	check_equal(looks._still[0], 1, "and stepped no more")
	_beam(PackedByteArray([PuzzleLook.CRYSTAL, PuzzleLook.MIRROR, PuzzleLook.TARGET]), straight, true, 1)
	check_equal(looks._still[0], 0, "until it is told of again")
	bus.puzzle_shown.emit(-1, &"", -1, Rect2(), 0, PackedByteArray(), PackedVector2Array(), 0, PackedByteArray(), PackedVector2Array(), false, PuzzleLook.CAUSE_NONE)
	ViewLater.run()
	check_equal(looks.count(), 0, "-1: every board forgotten")


## A board draws its pictures by turns, so all of them are on one page, each its own pixels (a picture in a file
## of its own was a draw call each: 25 beside the web's start room, 2026-12-26).
func test_a_board_draws_from_one_page() -> void:
	_beam(PackedByteArray([PuzzleLook.CRYSTAL, PuzzleLook.MIRROR, PuzzleLook.TARGET]), PackedVector2Array(), false, PuzzleLook.CAUSE_NONE)
	var pages: Dictionary[Texture2D, bool] = {}
	for art: Texture2D in LooksScript.BOARD_ART:
		var drawn := looks._paged[art] as AtlasTexture
		check(drawn != null, "%s is drawn from a page" % art.resource_path)
		if drawn == null:
			continue
		pages[drawn.atlas] = true
		check(TexturePage.source_of(drawn) == art and drawn.get_size() == art.get_size(), "%s: a copy of itself" % art.resource_path)
	check_equal(pages.size(), 1, "one page for them all")
	for line: String in FileAccess.get_file_as_string("res://gameplay/feel/puzzle_looks.gd").split("\n"):
		if line.contains("_art.draw_texture"):
			check(line.contains("(_paged["), "drawn from the page: %s" % line.strip_edges())


func test_a_rune_flips_with_light_and_a_reset_ripples() -> void:
	var goal := PackedByteArray([1, 0, 1])
	var spots := PackedVector2Array([Vector2(48, -40), Vector2(48, 60), Vector2(140, 16)])
	bus.puzzle_shown.emit(0, PuzzleLook.RUNES, 3, BOARD, 3, PackedByteArray([0, 0, 0]), PackedVector2Array(), 0, goal, spots, false, PuzzleLook.CAUSE_NONE)
	ViewLater.run()
	check_equal(looks.type_of(0), PuzzleLook.RUNES, "a rune grid drawn")
	bus.puzzle_shown.emit(0, PuzzleLook.RUNES, 3, BOARD, 3, PackedByteArray([PuzzleLook.LIT, PuzzleLook.LIT, 0]), PackedVector2Array(), 0, goal, spots, false, 0)
	ViewLater.run()
	check(looks.is_moving(), "a step: the runes flip, a ripple runs")
	looks.advance(LooksScript.LIGHT_SECONDS * 0.5)
	check(looks.light_of(0, 0) > 0.0 and looks.light_of(0, 0) < 1.0, "lighting, never in one jump: %s" % looks.light_of(0, 0))
	looks.advance(LooksScript.RESET_RIPPLE_SECONDS)
	check(not looks.is_moving(), "at rest")
	bus.puzzle_shown.emit(0, PuzzleLook.RUNES, 3, BOARD, 3, PackedByteArray([0, 0, 0]), PackedVector2Array(), 0, goal, spots, false, PuzzleLook.CAUSE_RESET)
	ViewLater.run()
	looks.advance(LooksScript.LIGHT_SECONDS * 0.5)
	check(looks.light_of(0, 0) > 0.0 and looks.light_of(0, 0) < 1.0, "the reset: the runes fade back")
	check(looks.is_moving(), "and its ripple runs")
	looks.advance(LooksScript.RESET_RIPPLE_SECONDS)
	check(not looks.is_moving(), "at rest again")


## Every view drew every board of the biome, wherever it looked (300 draw calls a frame of 615 with four
## views): in one item for all, whose box spans the world, none is ever culled.
func test_each_board_is_an_item_of_its_own_drawn_again_only_near_a_view() -> void:
	var path := PackedVector2Array([Vector2(16, 16), Vector2(96, 16)])
	var cells := PackedByteArray([PuzzleLook.CRYSTAL, PuzzleLook.MIRROR, PuzzleLook.TARGET])
	for puzzle in 2:
		var at := Vector2(9000.0 * puzzle, 0.0)
		bus.puzzle_shown.emit(puzzle, PuzzleLook.BEAM, 3 + puzzle, Rect2(at, BOARD.size), 3, cells, path, 0, PackedByteArray(), PackedVector2Array([Vector2.INF, Vector2.INF, at + Vector2(140, 16)]), false, PuzzleLook.CAUSE_NONE)
	ViewLater.run()
	check_equal(looks.get_child_count(), 2, "an item a board")
	var drawn: Array[int] = [0, 0]
	var lit: Array[int] = [0, 0]
	for puzzle in 2:
		(looks.get_child(puzzle) as Node2D).draw.connect(func() -> void: drawn[puzzle] += 1)
		(looks.get_child(puzzle).get_node("Light") as Node2D).draw.connect(func() -> void: lit[puzzle] += 1)
	var seen := ViewBoxesScript.new()
	seen.set_one(Rect2(-100, -100, 640, 360))
	looks.view_boxes = seen
	root.add_child(looks)
	check(looks.is_near(0) and not looks.is_near(1), "one board near the view, one far")
	await _frames(2)
	drawn.fill(0)
	lit.fill(0)
	await _frames(3)
	check(lit[0] >= 2, "the near board's beam shimmers: %d" % lit[0])
	check_equal(drawn[0], 0, "its board at rest under the beam is not drawn again")
	check(lit[1] == 0 and drawn[1] == 0, "the far one is not drawn again")
	bus.puzzle_shown.emit(1, PuzzleLook.BEAM, 4, Rect2(Vector2(9000, 0), BOARD.size), 3, cells, path, 0, PackedByteArray(), PackedVector2Array([Vector2.INF, Vector2.INF, Vector2(9140, 16)]), true, 0)
	ViewLater.run()
	await _frames(2)
	check(drawn[1] > 0, "the far one solved: drawn again as it glows up")
	looks.advance(LooksScript.GLOW_SECONDS)
	await _frames(3)
	drawn.fill(0)
	lit.fill(0)
	await _frames(3)
	check(lit[1] == 0 and drawn[1] == 0, "at rest and far again")
	seen.set_one(Rect2(8900, -100, 640, 360))
	await _frames(3)
	check(lit[1] >= 2, "come near a view: its beam shimmers: %d" % lit[1])
	bus.piece_unlaid.emit(4)
	ViewLater.run()
	await _frames(3)
	drawn.fill(0)
	lit.fill(0)
	await _frames(3)
	check(not looks.is_shown(1) and drawn[1] == 0 and lit[1] == 0, "its room freed: not drawn")
	bus.piece_laid.emit(&"", 4, null)
	ViewLater.run()
	await _frames(2)
	check(looks.is_shown(1) and drawn[1] > 0 and lit[1] > 0, "laid again: drawn again")
	bus.puzzle_shown.emit(-1, &"", -1, Rect2(), 0, PackedByteArray(), PackedVector2Array(), 0, PackedByteArray(), PackedVector2Array(), false, 0)
	ViewLater.run()
	check_equal(looks.get_child_count(), 0, "forgotten, its items too")
	root.remove_child(looks)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame
