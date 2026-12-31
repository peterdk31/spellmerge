extends "res://tests/support/card_rig.gd"
## Each attack of the Rake, over and over as fast as it goes, leaves a way through for a wizard who only walks
## (`WayThrough`), and reaches one who keeps far away. All its layers over each other are played on the lawn
## itself: tests/bots/rake_perfect.gd, run by hand.
##
## This test is the Rake's own: deleting its folder deletes it.

const WayThrough := preload("res://tests/support/way_through.gd")
const RAKE: EnemyBase = preload("res://content/bosses/rake/rake.tres")
## Where they stand as it begins, near and far.
const FROM: PackedFloat32Array = [90.0, 200.0]
## How far off a strong staff is cast from: what reaches no farther leaves its caster in peace.
const FAR: float = 300.0


func test_every_attack_leaves_a_way_through() -> void:
	_check_plans(RAKE.profile, RAKE.staffs)
	_check_plans(RAKE.phases[0].profile, RAKE.phases[0].staffs)


func _check_plans(profile: AIProfile, entries: Array[StaffCards]) -> void:
	for plan: AttackPlan in profile.attack_plans:
		var staffs: Array[CompiledStaff] = []
		var waits := PackedFloat32Array()
		var names := PackedStringArray()
		for at: int in plan.staffs:
			var staff: StaffBase = entries[at].staff
			# (Its Smack and its Scratch are single blows: out of their short reach is the way.)
			if staff.throws_orbs:
				staffs.append(StaffKit.foes_staff(_spells, entries[at].cards, staff, 1.0))
				waits.append(staff.wind_up + staff.cooldown)
				names.append(staff.display_name)
		if staffs.is_empty() or plan.plants != null:
			continue
		var name: String = "%s, %s" % [profile.name, " and ".join(names)]
		_mgr.set_cap(2048)
		var way := WayThrough.new(_spells, _mgr)
		way.ranges = FROM
		way.play(staffs, waits, plan.seconds + 4.0, plan.gap)
		check(way.struck, "%s comes near somebody" % name)
		check(way.lost().is_empty(), "%s leaves no way out from %s" % [name, way.lost()])
		after_each()
		before_each()


## The leaves it draws in from behind somebody and the ring its heap throws back at them, over each other: between the
## tines' tracks there is always a way.
func test_what_it_rakes_in_and_throws_back_leaves_a_way_through() -> void:
	for profile: AIProfile in RAKE.profiles():
		var entries: Array[StaffCards] = RAKE.staffs if profile == RAKE.profile else RAKE.phases[0].staffs
		for plan: AttackPlan in profile.attack_plans:
			if plan.plants == null or plan.plants.beyond == null:
				continue
			var staffs: Array[CompiledStaff] = []
			var waits := PackedFloat32Array()
			for at: int in plan.staffs:
				staffs.append(StaffKit.foes_staff(_spells, entries[at].cards, entries[at].staff, 1.0))
				waits.append(entries[at].staff.wind_up + entries[at].staff.cooldown)
			_mgr.set_cap(2048)
			var way := WayThrough.new(_spells, _mgr)
			way.ranges = FROM
			var room: Rect2 = way.room
			var beyond: StaffBeyond = plan.plants.beyond
			way.goes = func(hand: int, cast: int) -> Transform2D:
				if beyond.from_body.has(hand):
					return Transform2D.IDENTITY
				var from: Vector3 = beyond.place(Vector2.ZERO, Vector2(120.0, 0.0), room, cast)
				return Transform2D(from.z, Vector2(from.x, from.y))
			way.play(staffs, waits, 8.0, plan.gap)
			check(way.struck, "%s: it comes near somebody" % profile.name)
			check(way.lost().is_empty(), "%s: no way out from %s" % [profile.name, way.lost()])
			after_each()
			before_each()


## All but its Scratch, for whoever comes close, does something to a wizard far away.
func test_nearly_all_it_does_reaches_far() -> void:
	for profile: AIProfile in RAKE.profiles():
		var entries: Array[StaffCards] = RAKE.staffs if profile == RAKE.profile else RAKE.phases[0].staffs
		for plan: AttackPlan in profile.attack_plans:
			if plan.within > 0.0:
				continue
			var most: float = 0.0
			for at: int in plan.staffs:
				for node: CompiledSpell in StaffKit.foes_staff(_spells, entries[at].cards, entries[at].staff, 1.0).nodes:
					most = maxf(most, node.speed * node.lifetime)
			check(most > FAR, "%s, attack with %s: %.0f px" % [profile.name, plan.staffs, most])
