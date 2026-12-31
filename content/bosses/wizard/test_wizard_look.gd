extends "res://tests/support/suite.gd"
## How the wizard is drawn (`StaffBearer`, `SoulStorm`; docs/milestones/wizard-boss.md): the staff strikes the floor where his
## blows land, he comes in with empty hands and takes the staff that lies there, its eyes shut in his grip, and in his end it
## slips out, falls and looks at you, while the storm he held comes out of him and is gone.
##
## This test is the wizard's own: deleting its folder deletes it.

const WIZARD: EnemyBase = preload("res://content/bosses/wizard/wizard.tres")
const StaffKit := preload("res://tests/support/staff_kit.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const STEP: float = 1.0 / 60.0
const Hammer := preload("res://core/spells/carriers/hammer.gd")
## A wizard's hurt circle (content/wizard/base/wizard.tscn): how wide, and how high over its feet.
const WIZARD_WIDE: float = 8.0
const WIZARD_HIGH: float = 12.0

var _bearer: StaffBearer
var _storm: SoulStorm
var _pose: BodyPose


func before_each() -> void:
	var body := own(WIZARD.scene.instantiate()) as Actor
	for child in body.get_node("Sprite").get_children():
		if child is StaffBearer:
			_bearer = child as StaffBearer
		elif child is SoulStorm:
			_storm = child as SoulStorm
	for part: Node2D in [_bearer, _storm]:
		if part != null:
			part.owner = null
			part.get_parent().remove_child(part)
			root.add_child(own(part))
	_pose = BodyPose.new()


## Drawn on, `into` seconds into `passage` (null: none).
func _show(passage: GroundPassage, into: float) -> void:
	_pose.time += STEP
	_pose.passage = passage
	_pose.into = into
	for part: BodyPart in [_bearer, _storm]:
		part.take_rest()
		part.show_pose(_pose)


func _staff() -> Sprite2D:
	return _bearer.get_node("Staff") as Sprite2D


func test_what_is_seen_to_strike_is_what_hurts() -> void:
	# (Straight up the staff would be shorter than it can be drawn: its head stands higher there.)
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2(1.0, 1.0).normalized()]:
		for reach: float in [77.0, 82.0]:
			var held: Vector4 = StaffBearer.struck_at(way, reach)
			var hand := Vector2(held.x, held.y)
			var head: Vector2 = hand + Vector2.UP.rotated(held.z) * StaffBearer.HEAD_FAR * held.w
			check(head.distance_to(StaffBearer.FEET + way * reach) < 1.0, "%s at %d px: the curl lands at %s" % [way, reach, head])


func test_he_comes_in_empty_handed_and_takes_it_up() -> void:
	var entrance: BossEntrance = WIZARD.entrance
	_show(entrance, 0.0)
	check(_bearer.risen < 0.01 and _bearer.laid > 0.99, "not there yet, and it lies on the floor")
	var was: float = 0.0
	for tick in roundi(entrance.seconds / STEP):
		_show(entrance, float(tick) * STEP)
		check(_bearer.risen - was < 0.03, "he rises, and never jumps")
		was = _bearer.risen
	check(_bearer.risen > 0.99 and _bearer.laid < 0.01 and _bearer.grip_r > 0.99, "he stands with it in his hand")
	check_equal(_staff().frame, 0, "its eyes are shut")


func test_it_is_let_go_and_looks_at_you() -> void:
	var burial: BossBurial = WIZARD.burial
	for tick in 30:
		_show(null, 0.0)
	var frames: Array[int] = []
	var souls: float = 0.0
	for tick in roundi(burial.seconds / STEP):
		_show(burial, float(tick) * STEP)
		if frames.is_empty() or frames.back() != _staff().frame:
			frames.append(_staff().frame)
		souls = maxf(souls, _bearer.bursting)
	check_equal(frames, [0, 1, 2] as Array[int], "shut, then on the place where he stood, then at you")
	check(_bearer.laid > 0.99 and _bearer.lifted < 0.01, "it lies on the floor")
	check(souls >= 1.0 and _bearer.black > 0.99, "and nothing is left of him")


func test_the_storm_is_out_only_in_his_end() -> void:
	_show(null, 0.0)
	var drawn: Callable = func() -> int:
		return _storm.get_children().filter(func(child: Node) -> bool: return child is CanvasItem and (child as CanvasItem).visible).size()
	check_equal(drawn.call(), 0, "nothing of it as he fights")
	_show(WIZARD.burial, 3.2)
	check(int(drawn.call()) >= 3, "eyes, tails and light as he bursts")


## The light on the floor is a promise: it shows where each blow hurts, from his feet, no more and no less.
func test_the_light_on_the_floor_is_where_it_hurts() -> void:
	var spells := own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	var look := own(WIZARD.scene.instantiate()) as Actor
	var gestures: Array[BodyGesture] = (look.get_node("CreatureLook") as CreatureLook).gestures
	var bearer := look.get_node("Sprite/Shroud") as StaffBearer
	check_equal(bearer.floor_at, StaffBearer.FEET + look.hand_offset + Vector2(0.0, WIZARD_HIGH), "round his hand, for one on the floor")
	var seen: int = 0
	for phase in WIZARD.phases:
		for entry in phase.staffs:
			var one: BearerGesture = null
			for gesture in gestures:
				if gesture.cue == entry.staff.wind_cue:
					one = gesture as BearerGesture
			if one == null or one.hurts.y <= 0.0:
				continue
			seen += 1
			var nodes: Array[CompiledSpell] = StaffKit.foes_staff(spells, entry.cards, entry.staff).nodes
			var spell: CompiledSpell = nodes[0]
			# From his hand, and a wizard's hurt circle is as far from it as it is wide.
			var least: float = 0.0
			var most: float = spell.ray_length + WIZARD_WIDE
			if one.how == BearerGesture.How.FOOT:
				check_equal(spell.carrier, &"javelin", "a thrust")
				check(absf(one.hurts_wide - (maxf(spell.radius, CarrierJavelin.LINE_HALF_MIN) + WIZARD_WIDE)) < 1.0, "%s: a lane of %.1f either side, and it hurts %.1f" % [one.cue, one.hurts_wide, maxf(spell.radius, CarrierJavelin.LINE_HALF_MIN) + WIZARD_WIDE])
				check(absf(one.hurts.y - most) < 1.0, "%s: %.1f long, and it hurts to %.1f" % [one.cue, one.hurts.y, most])
				continue
			if spell.arc <= 0.0:
				# Its shock goes round the place it lands, farther than its own face.
				var shock: CompiledSpell = nodes[1] if nodes.size() > 1 else null
				check(shock != null and shock.carrier == &"pulse", "%s sends a shock out" % one.cue)
				var head: float = maxf(Hammer.face_reach(spell), shock.speed * shock.lifetime + shock.radius if shock != null else 0.0) + WIZARD_WIDE
				least = spell.ray_length - head
				most = spell.ray_length + head
			check(absf(one.hurts.x - least) < 1.0 and absf(one.hurts.y - most) < 1.0, "%s: %s, and it hurts from %.1f to %.1f" % [one.cue, one.hurts, least, most])
			check(absf(one.stops_at_walls - (spell.ray_length if spell.arc <= 0.0 else 0.0)) < 0.1, "%s: one on a spot lands short of a wall, and so does its light" % one.cue)
			check_equal(one.hurts_arc, spell.arc, "%s: as wide as it goes" % one.cue)
	check(seen >= 5, "the blade, the hammer and the scythe, in every phase that has them")


func test_the_floor_is_lit_until_the_blow_and_then_goes_out() -> void:
	_show(null, 0.0)
	var floor_light := _bearer.get_node("Floor") as Sprite2D
	check(not floor_light.visible, "dark at rest")
	var blow := BearerGesture.new()
	blow.hurts = Vector2(0.0, 85.0)
	_pose.acting = blow
	_pose.aim = Vector2.RIGHT
	for tick in 30:
		_pose.acted = float(tick) / 30.0
		_show(null, 0.0)
	check(floor_light.visible, "lit as he winds up")
	_pose.acted = 0.0
	for tick in 12:
		_show(null, 0.0)
	check(not floor_light.visible, "out once it has struck")
	_pose.acted = 0.7
	_show(null, 0.0)
	check(floor_light.visible, "lit again")
	for tick in 12:
		_show(WIZARD.burial, float(tick) * STEP)
	check(not floor_light.visible, "out where he dies in the middle of one")


## Where a wall is in its way the blow lands nearer (`Carrier.stops_at`), and so do the light and the staff.
func test_the_light_and_the_staff_land_short_with_the_blow() -> void:
	_show(null, 0.0)
	var blow := BearerGesture.new()
	blow.hurts = Vector2(65.0, 99.0)
	blow.reach = 82.0
	blow.blow = 0.2
	blow.stops_at_walls = 82.0
	_pose.acting = blow
	_pose.aim = Vector2.RIGHT
	_pose.acted = 1.0
	_pose.land(Vector2.RIGHT * 52.0)
	_show(null, 0.0)
	for called: String in ["Floor", "Rim"]:
		check_equal(((_bearer.get_node(called) as Sprite2D).material as ShaderMaterial).get_shader_parameter(&"lands"), Vector2(35.0, 69.0), "%s: nearer by as much" % called)
	var held: Vector4 = StaffBearer.struck_at(Vector2.RIGHT, 52.0)
	check(_bearer.hand.distance_to(Vector2(held.x, held.y)) < 1.0, "and so is the staff: %s" % _bearer.hand)


## His robe opens a step with each phase, so each says so.
func test_every_phase_opens_his_robe_further() -> void:
	var was: float = _bearer.opens[0]
	check_equal(_bearer.opens.size(), WIZARD.phases.size() + 1, "one for each, and the start")
	for phase in WIZARD.phases:
		check(phase.look != null, "told to his parts")
		_bearer.take_phase(phase.look, true)
		check(_bearer.opened > was, "opener: %s" % _bearer.opened)
		was = _bearer.opened
	check_equal(was, 1.0, "wide open at the end")


func test_whoever_is_behind_him_is_seen_through_his_robe() -> void:
	_show(null, 0.0)
	var feet: Vector2 = _bearer.to_global(StaffBearer.FEET * 2.0)
	_bearer.lets_see(0, feet + Vector2(10.0, -40.0))
	_bearer.lets_see(1, feet + Vector2(10.0, 20.0))
	_bearer.lets_see(2, Vector2.INF)
	for tick in 20:
		_show(null, 0.0)
	var told: PackedVector3Array = _bearer._behind
	check(told[0].z == 1.0 and told[1].z == 0.0 and told[2].z == 0.0, "the one behind him, not the one before him: %s" % told)
	check(Vector2(told[0].x, told[0].y).distance_to(StaffBearer.FEET + Vector2(10.0, -40.0)) < 0.5, "where it stands")


## What is laid over a body keeps clear of its eyes: `eyes` is where night.gdshader draws them, under the brim.
func test_his_eyes_are_where_he_has_them() -> void:
	var high: float = float(_bearer.texture.get_height()) * 0.5
	var from: float = (_bearer.eyes.position.y - 0.5) * high
	var to: float = (_bearer.eyes.end.y - 0.5) * high
	check(from < -38.0 and from > -45.0 and to > -34.5 and to < -28.0, "round 36.4 px over his middle: %.1f to %.1f" % [from, to])
