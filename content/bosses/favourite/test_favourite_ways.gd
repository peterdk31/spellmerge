extends "res://tests/support/suite.gd"
## The way through each of the Favourite's patterns (docs/milestones/boss-favourite.md): each attack by itself, cast
## again and again from one spot, leaves a wizard who only walks a way through, all round it at 90 and 130 px; and its
## Guard of Honour is two closed files with an avenue between them. (Where the figures are planted, and one over another:
## the search in the real game, tests/bots/wizard_perfect.gd --king.)
##
## This test is the boss's own: deleting its folder deletes it.
# unit-test-heavy

const StaffKit := preload("res://tests/support/staff_kit.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
const KING: EnemyBase = preload("res://content/bosses/favourite/favourite.tres")
## Half of its room's floor, but for its corners (content/rooms/castle/wizards_room).
const FLOOR := Vector2(240.0, 208.0)
## The staff in his first phase's list that is the first of the Guard's two files.
const GUARD: int = 4
## His room (its shape's size), and how wide the avenue is where the files set off, clear of both, at least and at most.
const ROOM := Rect2(0.0, 0.0, 864.0, 544.0)
const AVENUE := Vector2(90.0, 130.0)
const DT: float = 1.0 / 60.0


func test_every_pattern_of_the_first_phase_leaves_a_way_through() -> void:
	_ways(KING.profile, KING.staffs)


func test_every_pattern_of_the_second_phase_leaves_a_way_through() -> void:
	_ways(KING.phases[0].profile, KING.phases[0].staffs)


func test_every_pattern_of_the_last_phase_leaves_a_way_through() -> void:
	_ways(KING.phases[1].profile, KING.phases[1].staffs)


## `entry` as he casts it, ready at once.
func _compiled(fx: AIFixture, entry: StaffCards) -> CompiledStaff:
	var staff := entry.staff.duplicate() as StaffBase
	staff.first_wait = 0.0
	return StaffKit.foes_staff(fx.spells, entry.cards, staff, KING.stats.spell_scale)


func _ways(profile: AIProfile, staffs: Array[StaffCards]) -> void:
	for plan: AttackPlan in profile.attack_plans:
		var fx := AIFixture.new(root, 0)
		var way := WayThrough.new(fx.spells, fx.projectiles, FLOOR)
		way.room = Rect2(-FLOOR, FLOOR * 2.0).grow(WayThrough.BODY)
		var compiled: Array[CompiledStaff] = []
		var waits := PackedFloat32Array()
		var words := PackedStringArray()
		for at: int in plan.staffs:
			var entry: StaffCards = staffs[at]
			compiled.append(_compiled(fx, entry))
			waits.append(entry.staff.cooldown if entry.staff.pours else entry.staff.wind_up + entry.staff.cooldown)
			words.append(entry.staff.display_name)
		way.play(compiled, waits, plan.seconds + 3.0, plan.gap)
		check(way.struck, "%s: it strikes" % " and ".join(words))
		check(way.lost().is_empty(), "%s: no way out from %s" % [" and ".join(words), way.lost()])
		fx.free_all()


## Nobody slips between two guards of a file, none of them walks on another's line, and both files go the same way with
## room for a wizard between them.
func test_the_guards_leave_an_avenue_between_two_closed_files() -> void:
	var plan: AttackPlan = KING.profile.attack_plans.filter(func(each: AttackPlan) -> bool: return each.staffs.has(GUARD))[0]
	check_equal(plan.plants.angle_of(0), plan.plants.angle_of(1), "both march the same way")
	var edges := PackedFloat32Array()
	for number in 2:
		var entry: StaffCards = KING.staffs[plan.staffs[number]]
		var foot: Vector2 = plan.plants.place_of(number, Vector2.ZERO, 1.0, ROOM)
		var wide: float = 0.0
		var fx := AIFixture.new(root, 0)
		fx.projectiles.set_bounds(ROOM)
		fx.projectiles.set_anchor(0, foot)
		fx.spells.install_staff(0, 0, _compiled(fx, entry))
		fx.spells.cast_staff(0, 0, foot, Vector2.RIGHT, 10000.0)
		var lines := PackedFloat32Array()
		for i in roundi(2.0 / DT):
			fx.projectiles.step(DT)
			fx.spells.step(DT)
			if lines.is_empty():
				for slot in int(fx.projectiles.get(&"_high")):
					if fx.projectiles.is_alive(slot):
						lines.append(fx.projectiles.get_position_of(slot).y)
						wide = fx.projectiles.get_radius_of(slot)
		lines.sort()
		check_equal(lines.size(), 4, "%s: four abreast" % entry.staff.display_name)
		for i in range(1, lines.size()):
			var apart: float = lines[i] - lines[i - 1]
			check(apart >= wide * 2.0, "%s: %.0f px between two, each on a line of its own" % [entry.staff.display_name, apart])
			check(apart - wide * 2.0 < WayThrough.BODY * 2.0, "%s: %.0f px between two, and nobody slips through" % [entry.staff.display_name, apart])
		edges.append(lines[-1] + wide if number == 0 else lines[0] - wide)
		fx.free_all()
	var avenue: float = edges[1] - edges[0]
	check(avenue >= AVENUE.x and avenue <= AVENUE.y, "an avenue of %.0f px" % avenue)
