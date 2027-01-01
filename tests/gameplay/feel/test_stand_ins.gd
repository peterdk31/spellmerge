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




func test_a_ring_of_slams_shows_a_copy_of_the_caster_at_each() -> void:
	_arena.install_cards(0, 0, ["penta", "hammer"])
	check(_arena.cast(0, 0), "cast")
	var most: int = 0
	for _n in 60:
		_frame()
		most = maxi(most, _ins.shown())
	check_equal(most, 5, "five stand-ins")


func test_a_staffs_own_slam_shows_none() -> void:
	_arena.install_cards(0, 0, ["hammer"])
	check(_arena.cast(0, 0), "cast")
	var most: int = 0
	for _n in 60:
		_frame()
		most = maxi(most, _ins.shown())
	check_equal(most, 0, "the body itself plays it")


func test_a_stand_in_turns_its_staff_and_shows_the_hammer() -> void:
	_arena.install_cards(0, 0, ["penta", "hammer"])
	check(_arena.cast(0, 0), "cast")
	var columns: Dictionary = {}
	var hammered: bool = false
	var id: int = -1
	var batched: bool = false
	for _n in 60:
		_frame()
		if id < 0 and _ins.view().count > 0:
			id = _ins.view().id[0]
		if id >= 0 and _ins.is_drawn(id):
			columns[_ins.copy_of(id).sprite.frame_coords.x] = true
			hammered = hammered or _ins.form_of(id) == &"hammer"
			# Drawn as a batch: one draw for the copies' sheet and their hammers, however many.
			var drawn: Vector3i = _ins.ghosts().drawn()
			batched = batched or (drawn.x >= 5 and drawn.y >= 5 and drawn.z == 1)
	check(id >= 0, "a stand-in shows")
	check(batched, "every copy and hammer in one batch")
	check(columns.size() >= 3, "its staff turns through its animation (%d columns)" % columns.size())
	check(hammered, "with the slam's hammer on it")


func test_a_stand_in_comes_and_goes_over_frames() -> void:
	_arena.install_cards(0, 0, ["penta", "hammer"])
	check(_arena.cast(0, 0), "cast")
	var id: int = -1
	var was: float = 1.0
	var steps: Dictionary = {}
	var jump: float = 0.0
	for _n in 120:
		_frame()
		if id < 0 and _ins.view().count > 0:
			id = _ins.view().id[0]
		if id < 0:
			continue
		if not _ins.is_drawn(id):
			break
		var now: float = _ins.dissolve_of(id)
		jump = maxf(jump, absf(now - was))
		steps[snappedf(now, 0.001)] = true
		was = now
	check(id >= 0, "a stand-in shows")
	check(not _ins.is_drawn(id) and _ins.shown() == 0, "and is gone once its slam is over")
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
	var id: int = -1
	var alphas: Dictionary = {}
	var jump: float = 0.0
	var was: float = 0.0
	var speared: bool = false
	var copies_most: int = 0
	for _n in 120:
		_frame()
		most = maxi(most, _ins.shown())
		if id < 0 and _ins.view().count > 0:
			id = _ins.view().id[0]
			check(_ins.is_echo(id), "an echo")
		if id < 0:
			continue
		if not _ins.is_drawn(id):
			break
		check_equal(_ins.dissolve_of(id), 0.0, "whole, not falling apart")
		# An echo's copy is its staff alone: one instance an echo, no hat.
		copies_most = maxi(copies_most, _ins.ghosts().drawn().x)
		speared = speared or _ins.form_of(id) == &"spear"
		var now: float = _ins.alpha_of(id)
		check(now <= StandInsScript.ECHO_ALPHA + 0.001, "see-through (%f)" % now)
		jump = maxf(jump, absf(now - was))
		alphas[snappedf(now, 0.001)] = true
		was = now
	check_equal(most, 2, "an echo for each of the two other thrusts")
	check_equal(copies_most, 2, "each drawn as its staff alone, with no hat")
	check(id >= 0 and not _ins.is_drawn(id) and _ins.shown() == 0, "gone once its thrust is over")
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
	_arena.install_cards(0, 0, ["penta", "hammer"])
	check(_arena.cast(0, 0), "cast")
	var id: int = -1
	for _n in 30:
		_frame()
		if id < 0 and _ins.view().count > 0:
			id = _ins.view().id[0]
	check(id >= 0 and not _ins.is_echo(id), "a stand-in")
	check(_ins.alpha_of(id) > 0.999, "drawn whole, as a body's copy (%f)" % _ins.alpha_of(id))
	check(_ins.dissolve_of(id) > 0.0, "falling apart as it comes, never an echo's look")


## A thrust a totem casts (`totem · javelin`; the owner, 2026-12-17: a body's thrust did not
## animate) is played by a stand-in for the totem's staff: its own copy falls apart as the stand-in
## comes and comes back as it goes, step by step, never in one jump, so one copy of it is seen.
func test_a_totems_own_copy_gives_way_to_its_stand_in_and_comes_back() -> void:
	_arena.add_entities()
	_arena.install_cards(0, 0, ["totem", "javelin"])
	check(_arena.cast(0, 0), "cast")
	var look: CopyLook = null
	var most: float = 0.0
	var last: float = 0.0
	var biggest_step: float = 0.0
	var shown: int = 0
	for _n in 240:
		_frame()
		shown = maxi(shown, _ins.shown())
		var totem: Actor = _arena.entities.body_of_kind(&"totem", 0)
		if look == null and totem != null:
			look = CopyLook.of(totem)
		# Counted from the stand-in's coming (the totem rises out of its pieces as it is planted).
		if look == null or not is_instance_valid(look) or shown == 0:
			continue
		var apart: float = float((look.sprite.material as ShaderMaterial).get_shader_parameter(&"dissolve"))
		biggest_step = maxf(biggest_step, absf(apart - last))
		last = apart
		most = maxf(most, apart)
		if most > 0.99 and _ins.shown() == 0:
			break
	check(look != null, "a totem stands, with its copy")
	check(shown > 0, "a stand-in plays its thrust")
	check(most > 0.99, "its copy gives way to the stand-in (%f)" % most)
	check(last < 0.001, "and comes back whole as it goes (%f)" % last)
	check(biggest_step < 0.5, "over frames, never in one jump (%f)" % biggest_step)


## Batched (the owner, 2026-12-17: "Batch those next (one shared ghost shader)"): no stand-in is a
## node; a whip's echoes are their staffs' copies in their sheet's batch and each lash one instance
## over its copy in the same batch, its laid points its row (as the lash's own node lays them).
func test_the_echoes_of_lashes_are_one_instance_each_in_their_sheets_batch() -> void:
	_arena.install_cards(0, 0, ["plus_two", "whip"])
	check(_arena.cast(0, 0), "cast")
	var lashed: int = 0
	var drawn_most: Vector3i = Vector3i.ZERO
	for _n in 120:
		_frame()
		var lashes: int = 0
		for n in _ins.view().count:
			lashes += 1 if _ins.form_of(_ins.view().id[n]) == &"whip" else 0
		if lashes == 0:
			continue
		lashed = maxi(lashed, lashes)
		drawn_most = drawn_most.max(_ins.ghosts().drawn())
	check_equal(lashed, 2, "a lash on each of the two echoes")
	check_equal(drawn_most, Vector3i(2, 4, 1), "two copies, each reshaping into its handle (a form) with its lash, in one batch")
	check_equal(_ins.get_child_count(), 2, "no node a stand-in: only the ghosts and the loose rings' batch")


## Every staff form a card can name is drawn by the stand-ins' batch (the owner, 2026-12-17: a
## rocket's bazooka came after the batch): a shader form is one of its kinds, the whip's lash its own.
func test_every_staff_form_has_a_ghost() -> void:
	for form: StringName in CarrierCard.STAFF_FORMS:
		if form == &"" or form == &"whip":
			continue
		check(StandInsScript.GhostsScript.GHOST_KINDS.has(form), "%s is drawn by the ghost batch" % form)
		check(StaffForms.square(form, Vector2(1.0, 1.0), Vector2.INF) > 0.0, "%s has a square to draw in" % form)


func test_a_staff_left_behind_stands_there_then_fades() -> void:
	var at := Vector2(40.0, -12.0)
	_ins.leave(0, null, at, Vector2.RIGHT, 0.5, _arena.projectiles.actors)
	var most: float = 0.0
	var last: float = 0.0
	var jump: float = 0.0
	var stood: float = 0.0
	for _n in 60:
		_frame()
		var alpha: float = _ins.alpha_of(StandInsScript.LEFT_IDS)
		jump = maxf(jump, absf(alpha - last))
		last = alpha
		most = maxf(most, alpha)
		if alpha >= StandInsScript.ECHO_ALPHA * 0.99:
			stood += STEP
			check(_ins.place_of(StandInsScript.LEFT_IDS).distance_to(at) < 1.0, "where it was left")
	check(is_equal_approx(most, StandInsScript.ECHO_ALPHA), "a ghost (%s)" % most)
	check(stood > 0.35 and stood < 0.6, "for as long as it casts (%s s)" % stood)
	check(jump < 0.2, "never in one jump (%s)" % jump)
	check_equal(_ins.shown(), 0, "then gone")
