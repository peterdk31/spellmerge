extends "res://tests/support/suite.gd"
## The Shears's body and data (docs/milestones/castle-gardens.md, "The Shears"), apart from its fight
## (`test_shears_fight.gd`): its data is sound, its two halves are cut from one body, the right half is drawn on one of
## them alone, and only it cuts hedges.
##
## This test is the Shears' own: deleting its folder deletes it (decision 28).
const StaffKit := preload("res://tests/support/staff_kit.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const SHEARS: EnemyBase = preload("res://content/bosses/shears/shears.tres")
const HALF: EnemyBase = preload("res://content/bosses/shears/right_half/shears_right.tres")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const TWO: int = 0
const LAST: int = 1


func _parts(data: EnemyBase) -> Dictionary[String, BodyPart]:
	var parts: Array[BodyPart] = []
	BodyPart.parts_of((own(data.scene.instantiate()) as Node).get_node(^"Sprite"), parts)
	var named: Dictionary[String, BodyPart] = {}
	for part in parts:
		named[String(part.name)] = part
	return named


func test_its_data_is_sound() -> void:
	check_equal(SHEARS.problems(), PackedStringArray(), "the Shears")
	check_equal(HALF.problems(), PackedStringArray(), "its right half")
	check_equal(HALF.max_health, SHEARS.max_health, "one body's health")
	check_equal(HALF.move_speed, SHEARS.move_speed, "and one body's step")


func test_its_right_half_is_cut_from_it() -> void:
	var whole: Dictionary[String, BodyPart] = _parts(SHEARS)
	for part: BodyPart in _parts(HALF).values():
		if part.name == &"Stand":
			continue
		check(whole.has(part.name), "'%s' is a part of the whole" % part.name)
		check_equal(part.texture, whole[part.name].texture, "'%s' looks the same" % part.name)
		check(part.taken_up, "'%s' leaves no piece: it is brought back" % part.name)
	check(whole["HalfRight"].comes_off and whole["Pin"] is PinPart, "the half comes off, and the pin out")
	check(SHEARS.phases[LAST].look.brought == &"HalfRight", "and are brought back")


## A cut throws its edge on across the hall, and that cuts what the blade would; the rest it throws cuts nothing.
func test_every_blade_of_it_and_its_edge_cuts_and_nothing_else_does() -> void:
	for data: EnemyBase in [SHEARS, HALF]:
		var sets: Array = [data.staffs]
		for phase in data.phases:
			sets.append(phase.staffs)
		for staffs: Array in sets:
			for entry: StaffCards in staffs:
				var blade: bool = [&"katana", &"scythe"].has(entry.cards[-1]) or ["Edge", "Throw"].has(entry.staff.display_name)
				check_equal(entry.staff.cuts, blade, "%s: %s" % [data.id, entry.staff.display_name])


func test_every_cast_and_change_has_a_gesture() -> void:
	for data: EnemyBase in [SHEARS, HALF]:
		var cues: Array[StringName] = []
		for one: BodyGesture in ((own(data.scene.instantiate()) as Node).get_node(^"CreatureLook") as CreatureLook).gestures:
			cues.append(one.cue)
		var staffs: Array[StaffCards] = data.staffs.duplicate()
		for phase in data.phases:
			staffs.append_array(phase.staffs)
			check(cues.has(phase.look.change), "%s: its change %s" % [data.id, phase.look.change])
		for entry in staffs:
			# (An edge comes off the blade that swings before it.)
			check(cues.has(entry.staff.wind_cue) or entry.staff.display_name == "Edge", "%s: %s" % [data.id, entry.staff.wind_cue])


## In two, both halves play the same attacks by one profile, each from its own end of the hall.
func test_its_halves_fight_alike() -> void:
	check_equal(HALF.staffs, SHEARS.phases[TWO].staffs, "the same staffs")
	check(HALF.profile == SHEARS.phases[TWO].profile, "by the same profile")
	check(HALF.profile.rests and HALF.profile.rest_at.x < 0.5, "from a place at one end")


## No attack of it leaves a far wizard alone: each throws something, and that flies far.
func test_every_attack_reaches_across_the_hall() -> void:
	var fx := Fixture.new(root)
	var sets: Array = [[SHEARS.profile, SHEARS.staffs]]
	for phase in SHEARS.phases:
		sets.append([phase.profile, phase.staffs])
	for one: Array in sets:
		for plan: AttackPlan in (one[0] as AIProfile).attack_plans:
			var farthest: float = 0.0
			for at: int in plan.staffs:
				var entry: StaffCards = (one[1] as Array)[at]
				if [&"bolt", &"chakram"].has(entry.cards[-1]):
					var sense: CastSense = StaffKit.foes_staff(fx.spells, entry.cards, entry.staff, SHEARS.stats.spell_scale).casts[0].sense
					farthest = maxf(farthest, maxf(sense.reach, sense.close_reach))
			check(farthest > 300.0, "%s reaches %.0f px" % [plan.staffs, farthest])
	fx.free_all()


func test_the_half_is_not_drawn_while_it_stands_beside_it() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(400.0, 0.0))
	var whole: Actor = fx.enemy(SHEARS.scene, _calm())
	var half: Actor = fx.enemy(HALF.scene, _calm())
	var parts: Array[BodyPart] = (whole.get_node(^"CreatureLook") as CreatureLook).parts()
	fx.run(whole, 3)
	check(_shown(parts), "whole at first")
	half.become_half(whole)
	fx.run(whole, 3)
	check(not _shown(parts), "without it while it stands")
	whole.partners.clear()
	fx.run(whole, 3)
	check(_shown(parts), "and whole again")
	fx.free_all()


func _calm() -> EnemyBase:
	var data: EnemyBase = Fixture.staffed([["bolt"]])
	data.max_health = 1000.0
	return data


## Whether what comes off is drawn.
func _shown(parts: Array[BodyPart]) -> bool:
	var shown: bool = true
	for part in parts:
		if part.comes_off:
			shown = shown and part.visible
	return shown


## A leaf is drawn as wide as it hits: its narrow way, the dark rim counted, reaches past its hit circle and little more
## (the shader's body and LEAF_SPAN, shot_head.gdshaderinc and shot_orb.gdshaderinc: art pixels, two to a world unit).
func test_a_leaf_hits_no_wider_than_it_is_drawn() -> void:
	var code: String = (load("res://core/projectiles/shot_orb.gdshaderinc") as ShaderInclude).code
	var at: int = code.find("const vec2 LEAF_SPAN = vec2(")
	check(at >= 0, "the shader says how wide a leaf is")
	var wide: float = code.substr(at + 28, code.find(")", at + 28) - at - 28).split_floats(",")[1]
	var fx := Fixture.new(root)
	for entry: StaffCards in [SHEARS.staffs[1], SHEARS.staffs[3], HALF.staffs[0], HALF.staffs[1], SHEARS.phases[LAST].staffs[0], SHEARS.phases[LAST].staffs[3], SHEARS.phases[LAST].staffs[6]]:
		check(entry.staff.throws_leaves, "%s throws leaves" % entry.staff.display_name)
		var leaf: CompiledSpell = StaffKit.foes_staff(fx.spells, entry.cards, entry.staff, SHEARS.stats.spell_scale).casts[0].group.spells[0]
		var body: float = maxf(8.5, 8.0 * ProjectilesScript.look_zoom(leaf.radius) + 1.5)
		var narrow: float = (body * wide + 2.0) / 2.0
		check(leaf.radius <= narrow and leaf.radius > narrow * 0.7, "%s hits %.1f px wide, drawn %.1f" % [entry.staff.display_name, leaf.radius, narrow])
	fx.free_all()
