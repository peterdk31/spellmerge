extends "res://tests/support/suite.gd"
## Feel's stand-ins (gameplay/feel/stand_ins.gd; the owner, 2026-11-30): a swing or a slam no staff
## holds (a Penta copy, a payload) is played by a copy of its caster's body where it is held, which
## comes and goes pixel by pixel, never in one jump.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const StandInsScript := preload("res://gameplay/feel/stand_ins.gd")
const STEP: float = 1.0 / 60.0

var _arena: ArenaScript = null
var _ins: StandInsScript = null


func before_each() -> void:
	_arena = ArenaScript.new(root)
	# The caster's body: a staff's head sheet, as a wizard's.
	var body: Node2D = _arena.add_guard(0, Vector2.ZERO)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = ImageTexture.create_from_image(Image.create(StaffLook.FRAME_SIZE * StaffLook.DIRECTIONS, StaffLook.FRAME_SIZE * StaffLook.RAMPS, false, Image.FORMAT_RGBA8))
	sprite.hframes = StaffLook.DIRECTIONS
	sprite.vframes = StaffLook.RAMPS
	body.add_child(sprite)
	_ins = StandInsScript.new(18)
	root.add_child(_ins)


func after_each() -> void:
	_ins.free()
	_arena.free_all()
	_arena = null


## One frame: the game's step, then the stand-ins drawn.
func _frame() -> void:
	_arena.run(STEP)
	_ins.step(_arena.spells.view.stand_ins(), _arena.projectiles.actors, STEP)


## How far the copy of the stand-in `node` has fallen apart.
func _dissolve(node: Node2D) -> float:
	var copy := node.get_node(^"Copy") as DecoyLook
	return float((copy.sprite.material as ShaderMaterial).get_shader_parameter(&"dissolve"))


func test_a_ring_of_slams_shows_a_copy_of_the_caster_at_each() -> void:
	_arena.install_cards(0, 0, ["penta", "slam"])
	check(_arena.cast(0, 0), "cast")
	var most: int = 0
	for _n in 60:
		_frame()
		most = maxi(most, _ins.shown())
	check_equal(most, 5, "five stand-ins")


func test_a_staffs_own_slam_shows_none() -> void:
	_arena.install_cards(0, 0, ["slam"])
	check(_arena.cast(0, 0), "cast")
	var most: int = 0
	for _n in 60:
		_frame()
		most = maxi(most, _ins.shown())
	check_equal(most, 0, "the body itself plays it")


func test_a_stand_in_turns_its_staff_and_shows_the_hammer() -> void:
	_arena.install_cards(0, 0, ["penta", "slam"])
	check(_arena.cast(0, 0), "cast")
	var columns: Dictionary = {}
	var hammered: bool = false
	var node: Node2D = null
	for _n in 60:
		_frame()
		if node == null and _ins.view().count > 0:
			node = _ins.node_of(_ins.view().id[0])
		if node != null and node.visible:
			columns[((node.get_node(^"Copy") as DecoyLook).sprite).frame_coords.x] = true
			var shown: StaffForm = (node.get_node(^"Forms") as StaffForms).shown()
			hammered = hammered or (shown is StaffHammer and shown.visible)
	check(node != null, "a stand-in shows")
	check(columns.size() >= 3, "its staff turns through its animation (%d columns)" % columns.size())
	check(hammered, "with the slam's hammer on it")


func test_a_stand_in_comes_and_goes_over_frames() -> void:
	_arena.install_cards(0, 0, ["penta", "slam"])
	check(_arena.cast(0, 0), "cast")
	var node: Node2D = null
	var was: float = 1.0
	var steps: Dictionary = {}
	var jump: float = 0.0
	for _n in 120:
		_frame()
		if node == null and _ins.view().count > 0:
			node = _ins.node_of(_ins.view().id[0])
		if node == null:
			continue
		if not node.visible:
			break
		var now: float = _dissolve(node)
		jump = maxf(jump, absf(now - was))
		steps[snappedf(now, 0.001)] = true
		was = now
	check(node != null, "a stand-in shows")
	check(not node.visible and _ins.shown() == 0, "and is gone once its slam is over")
	check(is_equal_approx(was, 1.0) or was > 0.9, "fallen apart to nothing (%f)" % was)
	check(steps.size() >= 7, "through looks between: at least 3 coming and 3 going (%d)" % steps.size())
	check(jump < 0.45, "never most of the way in one frame (%f)" % jump)
