extends "res://tests/support/card_rig.gd"
## Each attack of the Spade, over and over as fast as it goes, leaves a way through for a wizard who only walks
## (`WayThrough`), and reaches one who keeps far away. Its layers over each other are searched for a way in its own room
## by tests/bots/spade_perfect.gd, run by hand.
##
## This test is the Spade's own: deleting its folder deletes it.

const WayThrough := preload("res://tests/support/way_through.gd")
const SPADE: EnemyBase = preload("res://content/bosses/spade/spade.tres")
## Where they stand as it begins, near and far.
const FROM: PackedFloat32Array = [90.0, 200.0]
## How far off a strong staff is cast from: what reaches no farther leaves its caster in peace.
const FAR: float = 300.0


func _entries(profile: AIProfile) -> Array[StaffCards]:
	return SPADE.staffs if profile == SPADE.profile else SPADE.phases[0].staffs


func test_every_attack_leaves_a_way_through() -> void:
	for profile: AIProfile in SPADE.profiles():
		for plan: AttackPlan in profile.attack_plans:
			# (Its smack is a single blow, off whose lane is the way.)
			if plan.within > 0.0 or plan.plants != null:
				continue
			var staffs: Array[CompiledStaff] = []
			var waits := PackedFloat32Array()
			var names := PackedStringArray()
			for at: int in plan.staffs:
				var entry: StaffCards = _entries(profile)[at]
				staffs.append(_spells.compile_staff(entry.cards, entry.staff, 1.0))
				waits.append(entry.staff.wind_up + entry.staff.cooldown)
				names.append(entry.staff.display_name)
			var called: String = "%s, %s" % [profile.name, " and ".join(names)]
			_mgr.set_cap(2048)
			var way := WayThrough.new(_spells, _mgr)
			way.ranges = FROM
			way.play(staffs, waits, plan.seconds + 4.0, plan.gap)
			check(way.struck, "%s comes near somebody" % called)
			check(way.lost().is_empty(), "%s leaves no way out from %s" % [called, way.lost()])
			after_each()
			before_each()


## What its open graves give back, one after another in the order they were dug, leaves a way through wherever they lie:
## with one of them, and with as many as it ever has open.
func test_what_its_graves_give_back_leaves_a_way_through() -> void:
	var graves: PackedVector2Array = [Vector2(20.0, 30.0), Vector2(-90.0, -40.0), Vector2(60.0, -70.0), Vector2(-60.0, 80.0)]
	for profile: AIProfile in SPADE.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan.plants == null:
				continue
			for many in [1, 2, graves.size()]:
				var staffs: Array[CompiledStaff] = []
				var waits := PackedFloat32Array()
				for at: int in plan.staffs:
					var entry: StaffCards = _entries(profile)[at]
					staffs.append(_spells.compile_staff(entry.cards, entry.staff, 1.0))
					waits.append(entry.staff.wind_up + entry.staff.cooldown)
				_mgr.set_cap(4096)
				var way := WayThrough.new(_spells, _mgr)
				way.ranges = FROM
				var goes: LightRound = plan.plants.rounds
				way.goes = func(hand: int, cast: int) -> Vector3:
					var from: Vector2 = graves[posmod(goes.light_of(hand, cast), many)]
					return Vector3(from.x, from.y, 0.0)
				way.play(staffs, waits, 8.0, plan.gap)
				var called: String = "%s, %d graves" % [profile.name, many]
				check(way.struck, "%s: it comes near somebody" % called)
				check(way.lost().is_empty(), "%s leave no way out from %s" % [called, way.lost()])
				after_each()
				before_each()


## All but its smack, for whoever comes close, does something to a wizard far away.
func test_nearly_all_it_does_reaches_far() -> void:
	for profile: AIProfile in SPADE.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan.within > 0.0:
				continue
			var most: float = 0.0
			for at: int in plan.staffs:
				var entry: StaffCards = _entries(profile)[at]
				for node: CompiledSpell in _spells.compile_staff(entry.cards, entry.staff, 1.0).nodes:
					most = maxf(most, node.speed * node.lifetime)
			check(most > FAR, "%s, attack with %s: %.0f px" % [profile.name, plan.staffs, most])
