extends "res://tests/support/card_rig.gd"
## Each attack of the Spade, over and over as fast as it goes, leaves a way through for a wizard who only walks
## (`WayThrough`), and reaches one who keeps far away. Not its rows, which stand at the lawn's two sides, nor
## its layers over each other: tests/bots/spade_perfect.gd, run by hand, searches those for a way in its own room.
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
