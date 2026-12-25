extends "res://tests/support/suite.gd"
## Tuned enemy aim (the owner, 2026-11-19; `AimTuning`, gameplay/ai/README.md "Aim"): a profile's
## lead (0: at the target, 1: where a shot meets it, as before), sloppier in a
## shallow room and sharper in a deep one and for an elite, scaled by the global knob. A test
## bot (a brain on the players' team) is never tuned.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)


func after_each() -> void:
	fx.free_all()


## A tuning that changes nothing with depth (as the aim was before the tuning).
static func _flat() -> AimTuning:
	var flat := AimTuning.new()
	flat.start_lead = 1.0
	return flat


func _profile(lead: float) -> AIProfile:
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.lead = lead
	return profile


## An enemy at the origin with a fire bolt, playing by `profile` under `tuning`, its wizard 200 px
## right walking down at 100 px/s.
func _enemy(profile: AIProfile, tuning: AimTuning) -> Actor:
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	fx.players[0].velocity = Vector2(0.0, 100.0)
	var body: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2.ZERO, profile)
	Fixture.ai(body).brain.aim_tuning = tuning
	return body


## Where the aim of a cast before the tuning pointed: ahead of the wizard by its flight, times `lead`.
func _old_aim(body: Actor, lead: float) -> Vector2:
	var brain: AIBrain = Fixture.ai(body).brain
	var wizard: Actor = fx.players[0]
	var point: Vector2 = wizard.global_position - body.global_position + wizard.body_offset - body.body_offset
	var sense: CastSense = body.caster.next_cast_sense(0)
	point += wizard.velocity * (point.length() / sense.speed) * lead
	check(brain != null, "it has a brain")
	return point.normalized()


## A tall body that casts from its head, far over its middle, aims from there: its shot goes through the target.
func test_a_tall_body_aims_from_its_hand() -> void:
	var body: Actor = _enemy(_profile(0.0), null)
	body.body_offset = Vector2(0.0, -34.0)
	body.hand_offset = Vector2(0.0, -126.0)
	var wizard: Actor = fx.players[0]
	Fixture.ai(body).brain.target = wizard
	var aim: Vector2 = Fixture.ai(body).brain._aim_for(body.caster.next_cast_sense(0), wizard.place() - body.place(), 0.0)
	var to: Vector2 = wizard.place() + wizard.body_offset - body.aim_pivot()
	check(absf(aim.cross(to)) < 0.5, "past its middle by %.1f px" % absf(aim.cross(to)))


## A move goes the way its body does, so its aim is from the body's middle, not from the hand.
func test_a_tall_bodys_dash_aims_from_its_middle() -> void:
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	var body: Actor = fx.staffed_enemy([["dash"]], Vector2.ZERO, _profile(0.0))
	body.body_offset = Vector2(0.0, -34.0)
	body.hand_offset = Vector2(0.0, -126.0)
	var wizard: Actor = fx.players[0]
	Fixture.ai(body).brain.target = wizard
	var sense: CastSense = body.caster.next_cast_sense(0)
	check(sense != null and sense.moves_caster, "a dash moves its caster")
	var aim: Vector2 = Fixture.ai(body).brain._aim_for(sense, wizard.place() - body.place(), 0.0)
	var to: Vector2 = wizard.place() + wizard.body_offset - body.place() - body.body_offset
	check(absf(aim.cross(to)) < 0.5, "off its way by %.1f px" % absf(aim.cross(to)))


func test_the_tuning_numbers() -> void:
	var tuning := AimTuning.new()
	check_equal(tuning.sharpness(1.0, false), 0.0, "the first room is the sloppiest")
	check_equal(tuning.sharpness(tuning.sharp_level, false), 1.0, "sharp at its level")
	check_equal(tuning.sharpness(9.0, false), 1.0, "and deeper")
	check_equal(tuning.sharpness(0.5, false), 0.0, "never below sloppy")
	check_equal(tuning.sharpness(NAN, false), 0.0, "a broken level is sloppy")
	var mid: float = tuning.sharpness(1.25, false)
	check(mid > 0.0 and mid < 1.0, "in between, between: %s" % mid)
	check(tuning.sharpness(1.25, true) > mid, "an elite is sharper")
	check_equal(tuning.sharpness(1.0, true), tuning.elite_sharpness, "an elite in the first room: its share of the way")
	check_equal(tuning.lead_for(0.5, 1.0), 0.5, "sharp, the profile's lead")
	check_equal(tuning.lead_for(0.5, 0.0), 0.5 * tuning.start_lead, "sloppy, its start share")
	tuning.lead_scale = 2.0
	check_equal(tuning.lead_for(0.25, 1.0), 0.5, "the global knob doubles the lead")
	check_equal(tuning.lead_for(0.8, 1.0), 1.0, "held to a full lead")


func test_the_shipped_tuning_starts_sloppier() -> void:
	var tuning: AimTuning = AIBrain.AIM_TUNING
	check_equal(tuning.problems("aim_tuning.tres"), PackedStringArray(), "the shipped numbers are in range")
	var bad := AimTuning.new()
	bad.sharp_level = 1.0
	check_equal(bad.problems("bad").size(), 1, "a sharp level of 1 is named")
	check(tuning.start_lead < 1.0, "early enemies lead less: %s" % tuning.start_lead)
	check_equal(tuning.lead_scale, 0.5, "the global lead knob ships at 0.5 (the owner, 2026-12-06)")


func test_lead_zero_aims_where_the_target_is() -> void:
	var body: Actor = _enemy(_profile(0.0), _flat())
	fx.run(body, 1)
	var wizard: Actor = fx.players[0]
	var at: Vector2 = (wizard.global_position + wizard.body_offset - body.global_position - body.body_offset).normalized()
	check(body.aim.distance_to(at) < 0.001, "no lead: at the wizard as it stands: %s, %s" % [body.aim, at])


func test_lead_one_aims_as_before() -> void:
	var body: Actor = _enemy(_profile(1.0), _flat())
	fx.run(body, 1)
	var before: Vector2 = _old_aim(body, 1.0)
	check(body.aim.distance_to(before) < 0.001, "a full lead, untuned: where the shot meets it, as before: %s, %s" % [body.aim, before])
	check(body.aim.y > 0.2, "ahead of a wizard walking down")
	fx.free_all()
	fx = Fixture.new(root)
	# The shipped tuning at its sharp level is the profile as it is.
	var deep: Actor = _enemy(_profile(1.0), AIBrain.AIM_TUNING)
	deep.room_level = AIBrain.AIM_TUNING.sharp_level
	fx.run(deep, 1)
	check(deep.aim.distance_to(_old_aim(deep, AIBrain.AIM_TUNING.lead_scale)) < 0.001, "deep, the shipped tuning leads its profile's lead times the global knob")


func test_a_shallow_room_leads_less() -> void:
	var body: Actor = _enemy(_profile(1.0), AIBrain.AIM_TUNING)
	fx.run(body, 1)
	var brain: AIBrain = Fixture.ai(body).brain
	check_equal(brain.aim_lead(), AIBrain.AIM_TUNING.start_lead * AIBrain.AIM_TUNING.lead_scale, "level 1: its start share of the lead, times the global knob")
	check(body.aim.distance_to(_old_aim(body, AIBrain.AIM_TUNING.start_lead * AIBrain.AIM_TUNING.lead_scale)) < 0.001, "and aims by it")
	check(body.aim.y < _old_aim(body, 1.0).y - 0.01, "less far ahead than a full lead")


func test_a_bot_is_not_tuned() -> void:
	var bot: Actor = fx.wizard(1, Vector2(0.0, 100.0))
	var brain := AIBrain.new()
	brain.profile = _profile(0.5)
	brain.actor = bot
	check(not brain.warns(), "a brain driving a wizard gives no warning")
	check_equal(brain.aim_sharpness(), 1.0, "and aims sharp")
	check_equal(brain.aim_lead(), 0.5, "by its profile's lead")


func test_the_global_knob_scales_the_lead() -> void:
	var none: AimTuning = _flat()
	none.lead_scale = 0.0
	var body: Actor = _enemy(_profile(1.0), none)
	fx.run(body, 1)
	check_equal(Fixture.ai(body).brain.aim_lead(), 0.0, "at 0, no enemy leads")


func test_depth_and_elites_sharpen_the_lead() -> void:
	var leads: Array[float] = []
	for row: Array in [[1.0, false], [1.25, false], [1.25, true], [2.0, false]]:
		var body: Actor = _enemy(_profile(1.0), AIBrain.AIM_TUNING)
		body.room_level = float(row[0])
		if bool(row[1]):
			body.elite_card = &"fire"
		leads.append(Fixture.ai(body).brain.aim_lead())
		fx.free_all()
		fx = Fixture.new(root)
	check(leads[0] < leads[1] and leads[1] < leads[3], "deeper, a longer lead: %s" % [leads])
	check(leads[2] > leads[1], "an elite leads further than its room's others: %s" % [leads])
	check_equal(leads[3], AIBrain.AIM_TUNING.lead_scale, "deep, the profile's own lead times the global knob")
