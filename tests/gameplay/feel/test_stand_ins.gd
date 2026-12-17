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


## The owner, 2026-12-17 ("Draw each extra weapon"): Plus Two's other thrusts are drawn as echoes of
## the staff, its own art with no hat (so never a second wizard), its spear on it, see-through, fading
## in and out over frames.
func test_the_other_thrusts_of_a_cast_show_see_through_echoes_of_the_staff() -> void:
	_arena.install_cards(0, 0, ["plus_two", "javelin"])
	check(_arena.cast(0, 0), "cast")
	var most: int = 0
	var node: Node2D = null
	var id: int = -1
	var alphas: Dictionary = {}
	var jump: float = 0.0
	var was: float = 0.0
	var speared: bool = false
	for _n in 120:
		_frame()
		most = maxi(most, _ins.shown())
		if node == null and _ins.view().count > 0:
			id = _ins.view().id[0]
			node = _ins.node_of(id)
			check(_ins.is_echo(id), "an echo")
		if node == null:
			continue
		if not node.visible:
			break
		var copy := node.get_node(^"Copy") as DecoyLook
		check(not copy.hat.visible, "with no hat")
		check_equal(float((copy.sprite.material as ShaderMaterial).get_shader_parameter(&"dissolve")), 0.0, "whole, not falling apart")
		var shown: StaffForm = (node.get_node(^"Forms") as StaffForms).shown()
		speared = speared or (shown is StaffSpear and shown.visible)
		var now: float = node.modulate.a
		check(now <= StandInsScript.ECHO_ALPHA + 0.001, "see-through (%f)" % now)
		jump = maxf(jump, absf(now - was))
		alphas[snappedf(now, 0.001)] = true
		was = now
	check_equal(most, 2, "an echo for each of the two other thrusts")
	check(node != null and not node.visible and _ins.shown() == 0, "gone once its thrust is over")
	check(speared, "its spear on it")
	check(alphas.size() >= 5, "fading in and out over frames (%d looks)" % alphas.size())
	check(jump < StandInsScript.ECHO_ALPHA * 0.6, "never most of the way in one frame (%f)" % jump)


func test_a_stand_in_taken_after_an_echo_is_a_copy_again() -> void:
	_arena.install_cards(0, 0, ["plus_two", "javelin"])
	check(_arena.cast(0, 0), "cast")
	for _n in 120:
		_frame()
	check_equal(_ins.shown(), 0, "the echoes are gone")
	_arena.free_all()
	_arena = ArenaScript.new(root)
	_arena.add_guard(0, Vector2.ZERO)
	_arena.install_cards(0, 0, ["penta", "slam"])
	check(_arena.cast(0, 0), "cast")
	var node: Node2D = null
	for _n in 30:
		_frame()
		if node == null and _ins.view().count > 0:
			node = _ins.node_of(_ins.view().id[0])
	check(node != null and not _ins.is_echo(_ins.view().id[0]), "a stand-in")
	check(node.modulate.a > 0.999, "drawn whole, as a decoy (%f)" % node.modulate.a)
	check(_dissolve(node) > 0.0, "falling apart as it comes, never an echo's look")


## A thrust a decoy holds (`timer · decoy · javelin`; the owner, 2026-12-17: the decoy did not
## animate) is played by a stand-in for the decoy: the decoy's own copy falls apart as the stand-in
## comes and comes back as it goes, step by step, never in one jump, so one copy of it is seen.
func test_a_decoys_own_copy_gives_way_to_its_stand_in_and_comes_back() -> void:
	_arena.add_entities()
	_arena.install_cards(0, 0, ["timer", "decoy", "javelin"])
	check(_arena.cast(0, 0), "cast")
	var look: DecoyLook = null
	var most: float = 0.0
	var last: float = DecoyLook.DISSOLVE
	var biggest_step: float = 0.0
	var shown: int = 0
	for _n in 240:
		_frame()
		shown = maxi(shown, _ins.shown())
		var decoy: Actor = _arena.entities.decoy_of(0)
		if look == null and decoy != null:
			look = DecoyLook.of(decoy)
		if look == null or not is_instance_valid(look):
			continue
		var apart: float = float((look.sprite.material as ShaderMaterial).get_shader_parameter(&"dissolve"))
		biggest_step = maxf(biggest_step, absf(apart - last))
		last = apart
		most = maxf(most, apart)
		if most > 0.99 and _ins.shown() == 0:
			break
	check(look != null, "a decoy stands, with its copy")
	check(shown > 0, "a stand-in plays its thrust")
	check(most > 0.99, "its copy gives way to the stand-in (%f)" % most)
	check(absf(last - DecoyLook.DISSOLVE) < 0.001, "and comes back as it goes (%f)" % last)
	check(biggest_step < 0.5, "over frames, never in one jump (%f)" % biggest_step)
