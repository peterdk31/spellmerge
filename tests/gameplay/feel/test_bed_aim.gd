extends "res://tests/support/suite.gd"
## A seat's aim line over the flower beds (CG2, docs/milestones/castle-gardens.md, "How you see it before you
## cast"; gameplay/feel/bed_aim.gd, cover_beds.gd): the beds as shown lend what the simulation's do; a line
## across open flowers shows its elements beyond the aim mark, nearest first, and hands the beds' batches the
## line; closed flowers, a wall before them, an aim past them and a wizard down show none.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const CoverKit := preload("res://tests/gameplay/cover/cover_kit.gd")
const BedAimScript := preload("res://gameplay/feel/bed_aim.gd")
const CoverBedsScript := preload("res://gameplay/feel/cover_beds.gd")
const FIRE: CoverKind = preload("res://content/cover/fire_bed/fire_bed.tres")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const HEDGE: PropBase = preload("res://content/props/hedge/hedge.tres")
const FRAME: float = 1.0 / 60.0
## Frames a line or an icon takes to come or go, and a few more.
const FADED: int = 12

var _world: Fixture
var _aim: BedAimScript
var _beds: Array[FloorLends] = []
var _near: NearBodiesScript


func before_each() -> void:
	_world = Fixture.new(root)
	_aim = own(BedAimScript.new()) as BedAimScript
	root.add_child(_aim)
	_beds = []
	_near = NearBodiesScript.new()


func after_each() -> void:
	_world.free_all()


## A bed of `element` over `cells` columns of a map whose first cell is at `at`, three cells tall.
func _bed(element: StringName, at: Vector2, cells: int = 2) -> FloorLends:
	var made := FloorLends.new()
	made.origin = at
	made.columns = cells
	made.rows = 3
	made.elements = [element] as Array[StringName]
	made.cells.resize(cells * 3)
	made.bounds = Rect2(at, Vector2(cells, 3) * float(CoverLayout.CELL))
	for cell in cells * 3:
		made.put(cell, 1)
	_beds.append(made)
	return made


func _wizard(aim: Vector2) -> Actor:
	var wizard: Actor = _world.wizard(0, Vector2(100.0, 100.0))
	wizard.aim = aim
	return wizard


func _frames(count: int = FADED, grid: RoomGrid = null) -> void:
	for i in count:
		_near.gather(_world.table.view, null)
		_aim.step(FRAME, _world.table.view, _beds, grid, _near)


func test_the_elements_on_the_line_show_nearest_first() -> void:
	_wizard(Vector2.RIGHT)
	_bed(&"frost", Vector2(300.0, 70.0))
	_bed(&"fire", Vector2(200.0, 70.0))
	_frames(1)
	check(_aim.strengths[0] > 0.0 and _aim.strengths[0] < 1.0, "it comes over a few frames")
	_frames()
	check_equal(_aim.shown_of(0), [&"fire", &"frost"] as Array[StringName], "fire is met first")
	check_equal(_aim.strengths[0], 1.0, "the line shows whole")
	check_equal(_aim.shown_of(1), [] as Array[StringName], "no other seat's")


func test_the_same_element_twice_shows_once() -> void:
	_wizard(Vector2.RIGHT)
	_bed(&"fire", Vector2(300.0, 70.0))
	_bed(&"fire", Vector2(200.0, 70.0))
	_frames()
	check_equal(_aim.shown_of(0), [&"fire"] as Array[StringName], "one icon")


func test_no_open_flower_on_the_line_shows_nothing() -> void:
	var wizard: Actor = _wizard(Vector2.LEFT)
	var bed: FloorLends = _bed(&"fire", Vector2(200.0, 70.0))
	_frames()
	check_equal(_aim.shown_of(0), [] as Array[StringName], "aimed away")
	wizard.aim = Vector2.RIGHT
	_frames()
	check_equal(_aim.shown_of(0).size(), 1, "aimed across")
	for cell in bed.cells.size():
		bed.put(cell, 0)
	_frames(1)
	check(_aim.strengths[0] > 0.0, "it goes over a few frames too")
	_frames()
	check_equal([_aim.shown_of(0), _aim.strengths[0]], [[] as Array[StringName], 0.0], "the flowers closed")


func test_a_wall_ends_the_line() -> void:
	_wizard(Vector2.RIGHT)
	_bed(&"fire", Vector2(200.0, 70.0))
	_frames()
	check_equal(_aim.shown_of(0).size(), 1, "with none before it, it shows")
	_world.projectiles.set_walls([Rect2(150.0, 60.0, 16.0, 80.0)] as Array[Rect2])
	_frames(FADED, _world.projectiles.grid())
	check_equal(_aim.shown_of(0), [] as Array[StringName], "the bed is behind a wall")


## A shot ends in a doorway, which is no wall to the frame (the full suite's, 2026-12-25).
func test_the_line_ends_at_its_rooms_edge() -> void:
	_wizard(Vector2.RIGHT)
	_bed(&"fire", Vector2(200.0, 70.0))
	var grid: RoomGrid = _world.projectiles.grid()
	grid.add_place(Rect2(0.0, 0.0, 180.0, 300.0))
	grid.add_place(Rect2(180.0, 0.0, 300.0, 300.0))
	_frames(FADED, grid)
	check_equal(_aim.shown_of(0), [] as Array[StringName], "the bed is in the next room")
	_wizard(Vector2.RIGHT).set_local_place(Vector2(190.0, 100.0))
	_frames(FADED, grid)
	check_equal(_aim.shown_of(0), [&"fire"] as Array[StringName], "in its own room it shows")


## The review's, 2026-12-24: a hedge is no wall of the grid's, so the line went through it.
func test_a_tall_hedge_ends_the_line_and_a_cut_one_does_not() -> void:
	_wizard(Vector2.RIGHT)
	_bed(&"fire", Vector2(200.0, 70.0))
	_frames()
	check_equal(_aim.shown_of(0).size(), 1, "with none before it, it shows")
	var hedge: Actor = PropBody.make(HEDGE)
	hedge.position = Vector2(160.0, 110.0)
	_world.add(hedge)
	_frames()
	check_equal(_aim.shown_of(0), [] as Array[StringName], "the bed is behind the hedge")
	_world.bus.prop_state_requested.emit(hedge.id, &"cut")
	_frames()
	check_equal(_aim.shown_of(0), [&"fire"] as Array[StringName], "shots fly over it cut")


func test_a_wizard_down_shows_none_and_the_last_line_fades() -> void:
	var wizard: Actor = _wizard(Vector2.RIGHT)
	_bed(&"fire", Vector2(200.0, 70.0))
	_frames()
	_world.hurt(wizard, 100000)
	_frames()
	check_equal(_aim.strengths[0], 0.0, "gone")
	var version: int = _aim.version
	_beds = []
	_frames()
	check_equal(_aim.version, version, "and with nothing to show it changes no more")


func test_the_icon_stands_beyond_the_aim_mark() -> void:
	check(BedAimScript.ICONS_AT - BedAimScript.ICON_SIZE * 0.5 >= StaffLook.RETICLE_DISTANCE + StaffLook.RETICLE_SIZE, "clear of it")


func test_the_beds_shown_are_the_beds_that_lend() -> void:
	var kit := CoverKit.new(root, FIRE)
	kit.steps(1)
	var simulated: FloorLends = kit.cover._rooms[0].lends
	check_equal([kit.look.beds.lends.cells, kit.look.beds.lends.open], [simulated.cells, simulated.open], "as laid")
	kit.touch(&"frost", kit.middle(kit.cell(5, 4)), 30.0)
	kit.steps(2)
	check(simulated.open < simulated.cells.size() and simulated.open > 0, "some froze")
	check_equal(kit.look.beds.lends.cells, simulated.cells, "as they freeze")
	kit.wait(8.0)
	check_equal(kit.look.beds.lends.cells, simulated.cells, "and as they thaw")
	kit.free_all()


func test_the_line_reaches_the_beds_batch() -> void:
	var kit := CoverKit.new(root, FIRE)
	var wizard: Actor = _wizard(Vector2.RIGHT)
	_beds = [kit.look.beds.lends] as Array[FloorLends]
	_frames()
	kit.look.hand_aim(_aim)
	var material := kit.look.batch_of(&"fire_bed").material as ShaderMaterial
	check_equal(material.get_shader_parameter(&"aim_lines"), _aim.lines, "the lines")
	check_equal(material.get_shader_parameter(&"aim_strengths"), _aim.strengths, "and how strongly")
	var held: PackedVector4Array = material.get_shader_parameter(&"aim_lines")
	var before: PackedVector4Array = held.duplicate()
	wizard.aim = Vector2.RIGHT.rotated(0.1)
	_frames(1)
	check(_aim.lines != before, "it aims elsewhere")
	check_equal(held, before, "what the material holds is not written")
	kit.look.hand_aim(_aim)
	check_equal(material.get_shader_parameter(&"aim_lines"), _aim.lines, "until the next is handed over")
	kit.free_all()


func test_a_flowers_glow_turns_with_its_state() -> void:
	var open := CoverState.new()
	open.lends = &"fire"
	var also := CoverState.new()
	also.lends = &"fire"
	var closed := CoverState.new()
	check_equal(CoverBedsScript.code(null, open), CoverBedsScript.LENDS, "laid open")
	check_equal(CoverBedsScript.code(open, also), CoverBedsScript.LENDS, "open to open: no fade")
	check_equal(CoverBedsScript.code(closed, open), CoverBedsScript.OPENED, "it opens")
	check_equal(CoverBedsScript.code(open, closed), CoverBedsScript.CLOSED, "it closes")
	check_equal(CoverBedsScript.code(closed, closed), CoverBedsScript.PLAIN, "closed")
	check_equal(CoverBedsScript.code(null, closed), CoverBedsScript.PLAIN, "laid closed")
