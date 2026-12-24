extends "res://tests/support/suite.gd"
## A body's view row (perf plan T4-10d, gameplay/actor/body_view.gd): what its looks, Feel's passes
## and the HUD read of it in the drawn frame.
##
## Attached (today) every answer is the body's own, at once. Detached (as it will be with the tick
## on a thread of its own) every answer is the last hand-over's: the bodies here are changed with
## none (aim, velocity, health, a down, a dash, a jump, a fall, a spawn, a telegraph, a possession,
## the staff on show) and their looks and Feel's passes still show the first state, then the second
## once it is handed over. A reader pointed back at the body shows the second state too early here.
## (What a look draws in `_draw` is not seen here: tests/core/test_view_reads_bodies.gd's scan
## holds those reads.)

const ActorFixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FallLookScript := preload("res://gameplay/feel/fall_look.gd")
const LeapLookScript := preload("res://gameplay/feel/leap_look.gd")
const SpawnLookScript := preload("res://gameplay/feel/spawn_look.gd")
const BodyShadowsScript := preload("res://gameplay/feel/body_shadows.gd")
const AwayBarsScript := preload("res://gameplay/feel/away_bars.gd")
const CarriedLightsScript := preload("res://gameplay/feel/carried_lights.gd")
const BodySoundsScript := preload("res://gameplay/feel/body_sounds.gd")
const HEADS: Array[StaffBase] = [
	preload("res://content/wizard/staffs/curl/curl.tres"),
	preload("res://content/wizard/staffs/star/star.tres"),
	preload("res://content/wizard/staffs/moon/moon.tres"),
	preload("res://content/wizard/staffs/crystal/crystal.tres"),
]
const BOLTS: Array = [[&"bolt"], [&"bolt"], [&"bolt"], [&"bolt"]]
const LightBlockersScript := preload("res://gameplay/feel/light_blockers.gd")
const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
const CRACKED_PILLAR: PropBase = preload("res://content/props/cracked_pillar/cracked_pillar.tres")
const FRAME: float = 1.0 / 60.0


## A scripted controller that telegraphs and stands through a phase change as a test says.
class Winding:
	extends ActorFixture.Scripted
	var winding: bool = false
	var progress: float = 0.0
	var transition: bool = false

	func is_telegraphing() -> bool:
		return winding

	func telegraph_progress() -> float:
		return progress if winding else 0.0

	func is_transitioning() -> bool:
		return transition

	func is_lying() -> bool:
		return transition

	func lent() -> StringName:
		return &"fire" if winding else &""


var _world: ActorFixture
var _wizards: WizardFixture
var _ids: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	_world = ActorFixture.new(root)
	_wizards = null


func after_each() -> void:
	_world.free_all()
	if _wizards != null:
		_wizards.free_all()


func _strip(frames: int) -> Texture2D:
	var image := Image.create(16 * frames, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color("f4f1ea"))
	return ImageTexture.create_from_image(image)


## A creature: Health, Mover, a Caster with a bolt, a footprint, a sprite, a face and a
## CreatureLook with a wind-up strip, driven by a `Winding`; `elite` adds an elite's ring.
func _creature(at: Vector2, elite: bool = false) -> Actor:
	var body := Actor.new()
	var health := Health.new()
	health.max_health = 50
	body.add_child(health)
	body.add_child(Mover.new())
	var caster := Caster.new()
	caster.start_cards = [[&"bolt"]]
	body.add_child(caster)
	var footprint := Footprint.new()
	footprint.radius = 6.0
	body.add_child(footprint)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = _strip(1)
	body.add_child(sprite)
	body.add_child(Winding.new())
	var face := Face.new()
	face.name = "Face"
	body.add_child(face)
	var look := CreatureLook.new()
	look.name = "CreatureLook"
	look.windup_texture = _strip(4)
	body.add_child(look)
	if elite:
		var ring := EliteLook.new()
		ring.name = "EliteLook"
		body.add_child(ring)
	return _world.add(body, at)


func _driver(body: Actor) -> Winding:
	return body.home_controller as Winding


## Every answer of `seen`, in one list.
func _answers(seen: BodyView) -> Array:
	return [
		seen.aim, seen.velocity, seen.intent_move, seen.size, seen.spawn_style, seen.health, seen.max_health,
		seen.staff_current, seen.staff, seen.mana, seen.max_mana, seen.phase, seen.has_phases,
		seen.is_down(), seen.is_downed(), seen.is_dying(), seen.is_spawning(), seen.spawn_share(), seen.is_falling(),
		seen.fall_share(), seen.is_airborne(), seen.air_height(), seen.has_mover, seen.is_moving(), seen.is_dashing(),
		seen.move_direction(), seen.foot_radius(), seen.wall_radius(), seen.is_protected(), seen.protect_left(),
		seen.reach(), seen.aim_pivot(), seen.muzzle_position(), seen.is_telegraphing(),
		seen.telegraph_progress(), seen.is_transitioning(), seen.is_possessed(), seen.possess_left(),
		seen.possess_seconds(), seen.possess_bars(),
		seen.has_footprint, seen.foot_solid(), seen.foot_box_at(Vector2(3.0, 4.0)), seen.hurt_radius(), seen.hurt_top(),
		seen.state_id(), seen.revive_progress(), seen.possess_ramp(), seen.stagger_kind(), seen.is_lying(), seen.lent(),
	]


## The hand-over, as the Tick makes it at a tick's end: the bodies' rows, then the table's.
func _hand_over(table: ActorsScript) -> void:
	Actor.write_views(table, _ids, table.open_ids(_ids))
	table.hand_view()


## The answers a test changes (by their place in `_answers`), each named.
const CHANGED: Dictionary[int, String] = {
	0: "aim", 1: "velocity", 2: "intent_move", 3: "size", 5: "health", 7: "staff_current", 9: "mana",
	13: "is_down", 14: "is_downed", 22: "has_mover (kept)", 23: "is_moving", 24: "is_dashing", 25: "move_direction",
	26: "foot_radius", 27: "wall_radius", 28: "is_protected", 29: "protect_left", 31: "aim_pivot", 32: "muzzle_position",
	33: "is_telegraphing", 34: "telegraph_progress", 35: "is_transitioning", 36: "is_possessed", 37: "possess_left",
	38: "possess_seconds", 39: "possess_bars", 42: "foot_box_at", 47: "possess_ramp",
	49: "is_lying", 50: "lent",
}


## A body's second state: every answer of CHANGED but `has_mover` is another than it was.
func _change(body: Actor, possessor: Actor) -> void:
	if possessor != null:
		Possession.begin(possessor, body, 4.0)
	body.aim = Vector2.LEFT
	body.intent.move = Vector2(0.0, 1.0)
	body.set_size(2.0)
	body.health.health = 20.0
	body.health.protect(0.75)
	body.caster.staff_count = 2
	body.caster.current = 1
	body.caster.set_mana(1, 3.0)
	body.footprint.radius = 9.0
	_world.bus.caster_move_requested.emit(body.caster_number(), &"dash", Vector2(55.0, 0.0), 0.25, _world.tag_of(body))
	body.mover.step(FRAME)
	body.velocity = Vector2(40.0, 0.0)
	body.set_down(true)
	body.set_local_place(body.position + Vector2(30.0, 0.0))
	var driver: Winding = body.controller as Winding
	if driver != null:
		driver.winding = true
		driver.progress = 0.5
		driver.transition = true


func test_attached_a_row_answers_as_its_body_at_once() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var seen: BodyView = body.seen
	check(not seen.is_detached(), "a row is attached while its table's view is")
	check_equal(seen.aim, body.aim, "its aim is the body's")
	check_equal(seen.max_health, 50.0, "its health's most")
	check_equal(seen.muzzle_position(), body.muzzle_position(), "the staff's tip")
	check(seen.has_mover and seen.has_health and not seen.has_phases, "what it is made of")
	var before: Array = _answers(seen)
	_change(body, null)
	var after: Array = _answers(seen)
	check_equal(seen.aim, Vector2.LEFT, "a new aim shows at once")
	check_equal(seen.health, 20.0, "and its health")
	check(seen.is_downed() and seen.is_down(), "and a down")
	check(seen.is_dashing() and seen.is_moving(), "and a dash")
	check(seen.is_telegraphing() and seen.is_transitioning(), "and its controller's wind-up")
	check_equal(seen.telegraph_progress(), 0.5, "and how far it is")
	check_equal(seen.staff_current, 1, "and the staff on show")
	check_equal(seen.muzzle_position(), body.muzzle_position(), "and the staff's tip where it stands now")
	for at: int in CHANGED:
		if at >= 36 or at == 22:
			continue
		check(before[at] != after[at], "%s changed with the body (%s)" % [CHANGED[at], after[at]])


func test_detached_a_row_holds_the_last_hand_over() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var possessor: Actor = _world.actor(Vector2(40.0, 40.0), [&"health"], Winding.new())
	(possessor.home_controller as Winding).seat = 0
	var seen: BodyView = body.seen
	var first: Array = _answers(seen)
	_world.table.detach_view()
	check(seen.is_detached(), "a row follows its table's view")
	_hand_over(_world.table)
	check_equal(_answers(seen), first, "a hand-over copies every answer as the body gave it")
	_change(body, possessor)
	check(body.possessed_by != null, "the possession began")
	check_equal(_answers(seen), first, "the body changed with no hand-over: the row still holds the first state")
	_world.table.view.attach()
	var second: Array = _answers(seen)
	for at: int in CHANGED:
		if at == 22:
			continue
		check(first[at] != second[at], "%s is another in the second state (%s, %s)" % [CHANGED[at], first[at], second[at]])
	_world.table.detach_view()
	check_equal(_answers(seen), first, "detached again, it answers from its copy")
	_hand_over(_world.table)
	check_equal(_answers(seen), second, "the hand-over copies every answer of the second state")


func test_a_body_its_player_left_is_empty_attached_and_detached() -> void:
	var held: Actor = _creature(Vector2(100.0, 100.0))
	var possessor: Actor = _world.actor(Vector2(40.0, 40.0), [&"health"], ActorFixture.Scripted.new())
	(possessor.home_controller as ActorFixture.Scripted).seat = 0
	_world.table.detach_view()
	_hand_over(_world.table)
	check(not possessor.seen.is_empty() and not held.seen.is_empty(), "each is driven")
	Possession.begin(possessor, held, 4.0)
	check(not possessor.seen.is_empty(), "the row holds the last hand-over")
	_hand_over(_world.table)
	check(possessor.seen.is_empty(), "nobody drives the body it left")
	check(not held.seen.is_empty(), "somebody drives the one it took")
	held.possessed_by.end()
	_hand_over(_world.table)
	check(not possessor.seen.is_empty(), "and home again it is not empty")


func test_a_rows_stagger_kind_is_its_bodys_attached_and_detached() -> void:
	# A boss's telegraph lane is told by it (feel_casts.gd `_play_lane`), read from the row.
	var body: Actor = _creature(Vector2(100.0, 100.0))
	check(body.stagger_kind() != &"", "a creature has a meter's kind (%s)" % body.stagger_kind())
	check_equal(body.seen.stagger_kind(), body.stagger_kind(), "attached, the row's kind is the body's")
	_world.table.detach_view()
	_hand_over(_world.table)
	check_equal(body.seen.stagger_kind(), body.stagger_kind(), "detached, the hand-over copied it")


func test_a_body_opened_while_detached_writes_its_row_at_once() -> void:
	_world.table.detach_view()
	var body: Actor = _creature(Vector2(60.0, 80.0))
	check(body.seen.is_detached(), "its row is a copy from the start")
	check_equal(body.seen.max_health, 50.0, "written as its id opened")
	check_equal(body.seen.aim, Vector2.DOWN, "with its aim")
	body.aim = Vector2.UP
	check_equal(body.seen.aim, Vector2.DOWN, "and not again until a hand-over")
	body.rebuild_derived()
	check_equal(body.seen.aim, Vector2.UP, "a snapshot restored hands it over")


func test_detached_the_looks_show_the_last_hand_over() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0), true)
	var held: Actor = _creature(Vector2(160.0, 100.0))
	var possessor: Actor = _world.actor(Vector2(40.0, 40.0), [&"health"], ActorFixture.Scripted.new())
	(possessor.home_controller as ActorFixture.Scripted).seat = 0
	var face := body.get_node(^"Face") as Face
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var ring := body.get_node(^"EliteLook") as EliteLook
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var pose := BodyPose.new()
	Possession.begin(possessor, held, 4.0)
	check(held.possessed_by != null, "the possession began")
	var timer: PossessedLook = held.possessed_by._look
	_world.table.detach_view()
	_hand_over(_world.table)
	var shown: Callable = func() -> Array:
		for i in 40:
			look.step(FRAME)
			face.step(FRAME)
			ring.step(FRAME)
			timer.step(FRAME)
			pose.step(body, FRAME, 120.0, false, false, false, Vector2.ZERO)
		return [
			face.mood(), face.look(), face.is_shut(), sprite.texture == look.windup_texture, ring.stage() > 0,
			timer.arc_steps(), timer.health_pixels(), timer.mana_pixels(), pose.pose, pose.going > 0.0,
			face.eyes_frame().x, face.brows_frame().x,
		]
	var names: PackedStringArray = ["the face's mood", "where its eyes look", "its eyes shut", "the wind-up strip", "the elite's ring", "the possession's arc", "its health bar", "its mana bar", "its pose", "its going", "its eyes' frame", "its brows' frame"]
	var first: Array = shown.call()
	check(first[4], "the elite's ring is drawn in")
	# The second state, with no hand-over.
	body.aim = Vector2.LEFT
	_world.bus.caster_move_requested.emit(body.caster_number(), &"dash", Vector2(55.0, 0.0), 5.0, _world.tag_of(body))
	body.mover.step(FRAME)
	body.velocity = Vector2(80.0, 0.0)
	_driver(body).winding = true
	_driver(body).progress = 0.5
	held.health.health = 10.0
	held.caster.set_mana(0, held.caster.max_mana_of(0) * 0.25)
	held.possessed_by.left = 1.0
	check_equal(shown.call(), first, "the bodies changed with no hand-over: their looks show the first state")
	_hand_over(_world.table)
	var second: Array = shown.call()
	for at in names.size():
		if at == 2 or at == 4:
			continue
		check(first[at] != second[at], "after the hand-over %s shows the second state (%s, was %s)" % [names[at], second[at], first[at]])
	# A third: down, and spawning in again.
	body.spawn_left = 0.5
	body.spawn_seconds = 1.0
	body.set_down(true)
	check_equal(shown.call(), second, "a down and a spawn with no hand-over: its eyes stay open, its ring whole")
	_hand_over(_world.table)
	var third: Array = shown.call()
	check(third[2] and third[0] == Face.Mood.WORRIED, "a down handed over shuts its eyes")
	check_equal(third[10], Face.BLINK_COLUMN, "in its eyes' frame")
	check_equal(third[11], int(Face.Mood.WORRIED), "under worried brows")
	check(not third[4], "and a spawn handed over starts the elite's ring again")


func test_detached_feels_passes_show_the_last_hand_over() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	var falls := FallLookScript.new()
	var leaps := LeapLookScript.new()
	var spawns := own(SpawnLookScript.new()) as SpawnLookScript
	root.add_child(spawns)
	var shadows := own(BodyShadowsScript.new(0)) as BodyShadowsScript
	root.add_child(shadows)
	var table: ActorsScript = _world.table
	table.detach_view()
	_hand_over(table)
	var clock: Array[float] = [0.0]
	var shown: Callable = func() -> Array:
		clock[0] += FRAME
		falls.step(table, FRAME)
		leaps.step(table)
		spawns.step(table, FRAME)
		shadows.begin_lights()
		shadows.step(table, clock[0], Rect2(), null)
		return [falls.drawn(), body.scale, leaps.drawn(), leaps.height_of(body), spawns.marks(), shadows.count, shadows._last_radius[body.id], AwayBarsScript.health_pixels(body), BodySoundsScript.intensity_of(body)]
	var first: Array = shown.call()
	check_equal(first[0], 0, "it stands: no fall drawn")
	check_equal(first[5], 1, "on its shadow")
	# A fall, with no hand-over.
	body.fall_left = HoleRules.FALL_SECONDS * 0.5
	body.write_row()
	body.health.health = 5.0
	check_equal(shown.call(), first, "it falls and is hurt with no hand-over: the passes show it standing")
	_hand_over(table)
	var fallen: Array = shown.call()
	check_equal(fallen[0], 1, "after the hand-over it is drawn falling")
	check(fallen[1] != first[1], "smaller")
	check(fallen[6] < first[6], "on a smaller shadow")
	check(fallen[7] < first[7], "with a shorter bar")
	# Back on the floor, then a jump and a spawn, each with no hand-over first.
	body.fall_left = 0.0
	body.write_row()
	check_equal(shown.call(), fallen, "it stands again with no hand-over: still drawn falling")
	_hand_over(table)
	var stood: Array = shown.call()
	check_equal(stood[0], 0, "and standing once handed over")
	_world.bus.caster_move_requested.emit(body.caster_number(), &"leap", Vector2(60.0, 0.0), 0.5, _world.tag_of(body))
	for i in 8:
		body.mover.step(FRAME)
	check(body.is_airborne() and body.air_height() > 1.0, "it jumps")
	check_equal(shown.call(), stood, "a jump with no hand-over: drawn on the floor")
	_hand_over(table)
	var up: Array = shown.call()
	check_equal(up[2], 1, "after the hand-over it is drawn in the air")
	check(up[3] > 0.0, "as high as its row says")
	check(up[6] < stood[6], "over a smaller shadow")
	body.mover.drop()
	body.spawn(1.0, &"")
	body.spawn_left = 0.5
	body.write_row()
	check_equal(shown.call(), up, "a spawn with no hand-over: still drawn in the air, no mark")
	_hand_over(table)
	var rising: Array = shown.call()
	check_equal(rising[2], 0, "after the hand-over it is in the air no more")
	check(rising[4] == 1, "and its spawn's mark is laid")


func test_detached_a_wizards_staff_look_shows_the_last_hand_over() -> void:
	_wizards = WizardFixture.new(root, true)
	var staffs: Array[StaffBase] = []
	staffs.assign(HEADS)
	var body: Actor = _wizards.wizard(0, Vector2(100.0, 100.0), BOLTS, null, true, staffs)
	var look: StaffLook = WizardFixture.look(body)
	var face := body.get_node(^"Face") as Face
	var lights := CarriedLightsScript.new()
	_wizards.run(1, false)
	var table: ActorsScript = _wizards.table
	table.detach_view()
	_hand_over(table)
	var clock: Array[float] = [0.0]
	var shown: Callable = func() -> Array:
		for i in roundi(StaffLook.POOF_TIME / FRAME) + 2:
			look.step(FRAME)
			face.step(FRAME)
			clock[0] += FRAME
			lights.step(table, clock[0])
		return [look.direction(), look.shown_staff(), look.is_invulnerable_look(), look.is_dash_look(), look.reticle_position(), face.is_shut(), face.look(), lights._at[0], is_equal_approx(lights.strength[0], CarriedLightsScript.CARRIED_STRENGTH)]
	var names: PackedStringArray = ["the staff's column", "the staff on show", "the protected look", "the dash's look", "the reticle", "its eyes shut", "where its eyes look", "its carried light's place", "its carried light whole"]
	var first: Array = shown.call()
	body.aim = Vector2.LEFT
	body.caster.current = 2
	body.health.protect(5.0)
	_wizards.bus.caster_move_requested.emit(body.id, &"dash", Vector2(55.0, 0.0), 5.0, SpellTag.make(body.id, 0, 0, 0))
	body.mover.step(FRAME)
	check(body.mover.is_moving(), "it dashes")
	check_equal(shown.call(), first, "the wizard changed with no hand-over: its looks show the first state")
	_hand_over(table)
	var second: Array = shown.call()
	for at in names.size():
		if at == 5 or at == 8:
			continue
		check(first[at] != second[at], "after the hand-over %s shows the second state (%s, was %s)" % [names[at], second[at], first[at]])
	body.set_down(true)
	check_equal(shown.call(), second, "a down with no hand-over: it still stands")
	_hand_over(table)
	var third: Array = shown.call()
	check(third[5], "after the hand-over it lies with its eyes shut")
	check(not third[8], "and its carried light is dimmed")


## The looks' last reads of the body (perf plan T4-10f, third part): a prop's state, its hurt
## shape's reach and top and its footprint's box and whether it is solid, as its look, a spawn's
## motion and the light's blockers read them.
func test_detached_a_props_look_its_top_and_its_shade_show_the_last_hand_over() -> void:
	var pillar: Actor = _world.add(PropBody.make(CRACKED_PILLAR), Vector2(200.0, 200.0))
	var look := pillar.get_node("PropLook") as PropLook
	var seen: BodyView = pillar.seen
	var blockers := LightBlockersScript.new()
	var table: ActorsScript = _world.table
	check_equal(seen.state_id(), pillar.state_triggers.state_id(), "attached, its state is the body's")
	check_equal(seen.foot_box_at(Vector2(7.0, 9.0)), pillar.footprint.rect_at(Vector2(7.0, 9.0)), "and its footprint's box")
	check_equal(seen.hurt_radius(), pillar.hurtbox.outer_radius(), "and its hurt shape's reach")
	check(seen.has_footprint and seen.foot_solid(), "a solid footprint")
	table.detach_view()
	_hand_over(table)
	var clock: Array[float] = [0.0]
	var shown: Callable = func() -> Array:
		look.sync()
		clock[0] += 10.0
		blockers.step(table, clock[0])
		return [seen.state_id(), look.shown, seen.hurt_radius(), seen.hurt_top(), seen.foot_solid(), seen.foot_box_at(Vector2(7.0, 9.0)), blockers.strength[pillar.id], blockers._base[pillar.id]]
	var names: PackedStringArray = ["its state", "its look", "its hurt shape's reach", "its top", "its footprint solid", "its footprint's box", "its shade's strength", "its shade's box"]
	var first: Array = shown.call()
	check_equal(first[5], pillar.footprint.rect_at(Vector2(7.0, 9.0)), "a copied box is the footprint's own to the bit")
	check_equal(first[3], -pillar.hurtbox.offset.y + pillar.hurtbox.outer_radius(), "and its top the hurt shape's")
	check_equal(SpawnMotionScript.size_top(pillar), -pillar.prop.body_rect().position.y, "which a spawn's motion measures by")
	check(pillar.state_triggers.enter(&"rubble"), "the pillar falls to rubble")
	pillar.footprint.set_solid(false)
	pillar.set_size(2.0)
	check_equal(shown.call(), first, "the prop changed with no hand-over: every view shows the first state")
	_hand_over(table)
	var second: Array = shown.call()
	for at in names.size():
		check(first[at] != second[at], "after the hand-over %s shows the second state (%s, was %s)" % [names[at], second[at], first[at]])
	check_equal(second[5], pillar.footprint.rect_at(Vector2(7.0, 9.0)), "the second box is the footprint's own too")


## A downed wizard's revive ring and a possession's ring in its driver's colour, the two a look
## asked a part of the body it kept for itself (perf plan T4-10f, third part).
func test_detached_the_revive_ring_and_the_possession_ring_show_the_last_hand_over() -> void:
	_wizards = WizardFixture.new(root, true)
	var staffs: Array[StaffBase] = []
	staffs.assign(HEADS)
	var body: Actor = _wizards.wizard(0, Vector2(100.0, 100.0), BOLTS, null, true, staffs)
	var other: Actor = _wizards.wizard(1, Vector2(140.0, 100.0), BOLTS, null, true, staffs)
	var look: StaffLook = WizardFixture.look(body)
	_wizards.run(1, false)
	var table: ActorsScript = _wizards.table
	check_equal(body.seen.revive_progress(), 0.0, "attached, no revive yet")
	check_equal(other.seen.possess_ramp(), ActorsScript.RAMP_ENEMY, "and nobody's ramp on a body nobody possesses")
	table.detach_view()
	_hand_over(table)
	look.step(FRAME)
	_wizards.bus.revive_progress.emit(0, 0.5)
	var held: Possession = Possession.begin(body, other, 4.0)
	check(held != null and other.possessed_by == held, "the wizard's possession of the other began")
	var ring: PossessedLook = null
	for child in other.get_children():
		if child is PossessedLook:
			ring = child as PossessedLook
	check(ring != null, "with its ring")
	look.step(FRAME)
	ring.step(FRAME)
	check_equal(body.seen.revive_progress(), 0.0, "a revive with no hand-over: the row holds none")
	check_equal(look._drawn_held, 0.0, "and the ring draws none")
	check_equal(other.seen.possess_ramp(), ActorsScript.RAMP_ENEMY, "the possession with no hand-over: no driver's ramp")
	_hand_over(table)
	look.step(FRAME)
	ring.step(FRAME)
	check_equal(body.seen.revive_progress(), 0.5, "after the hand-over the row holds the revive")
	check_equal(look._drawn_held, 0.5, "and the ring draws it")
	check_equal(other.seen.possess_ramp(), held.driver_ramp(), "and the ring's colour is its driver's ramp")
	check_equal(ring._drawn_ramp, held.driver_ramp(), "which the ring draws")
	check(held.driver_ramp() != ActorsScript.RAMP_ENEMY, "a seat's ramp, not the enemies'")


func test_the_tick_hands_the_rows_over_at_its_end() -> void:
	var body: Actor = _creature(Vector2(100.0, 100.0))
	body.ticking = true
	var tick := own(TickScript.new()) as TickScript
	tick.actors = _world.table
	root.add_child(tick)
	tick.set_physics_process(false)
	tick.set_process(false)
	# Attached: a step leaves its seconds for the frame at once, and the row reads the body.
	tick.run(TickScript.DT)
	check_equal(body._look_time, TickScript.DT, "attached, a tick's seconds are the looks' at once")
	check_equal(body._look_ticked, 0.0, "none waiting")
	body._look_time = 0.0
	_world.table.detach_view()
	_hand_over(_world.table)
	(body.controller as ActorFixture.Scripted).aim = Vector2.LEFT
	tick.run(TickScript.DT)
	check_equal(body.seen.aim, Vector2.LEFT, "detached, the tick's end hands the row over")
	check_equal(body._look_time, TickScript.DT, "and the tick's seconds to the frame")
	check_equal(body._look_ticked, 0.0, "none left with the tick")
	tick.run(TickScript.DT)
	check_equal(body._look_time, TickScript.DT + TickScript.DT, "a second tick's are added as they were")
	# A step outside a Tick writes only the tick's own count: the frame's is not touched.
	(body.controller as ActorFixture.Scripted).aim = Vector2.UP
	body.tick_step(TickScript.DT, true)
	check_equal(body._look_time, TickScript.DT + TickScript.DT, "a step alone leaves the frame's seconds be")
	check_equal(body._look_ticked, TickScript.DT, "its seconds wait with the tick")
	check_equal(body.seen.aim, Vector2.LEFT, "and its row for the hand-over")
