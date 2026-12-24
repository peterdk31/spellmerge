extends "res://tests/support/card_rig.gd"
## Every attack of the Crutch and the Cane leaves a way through for a wizard who walks (`WayThrough`), over and
## over as fast as it goes, from close by as from its range: with no dash, and against the aim as late as it is
## locked. A big attack of one is played with the shots of the other, as they come in the fight.
##
## This test is the two's own: deleting its folder deletes it.

const WayThrough := preload("res://tests/support/way_through.gd")
const CRUTCH: EnemyBase = preload("res://content/bosses/crutch/crutch.tres")
const CANE: EnemyBase = preload("res://content/bosses/crutch/cane/cane.tres")
## From its toes to where it is met.
const FROM: PackedFloat32Array = [44.0, 90.0, 130.0]
const SECONDS: float = 6.0
## A walking wizard, pixels a second.
const WALKS: float = 90.0


## `entry`, cast by `data`, as late as its aim can still follow a wizard.
func _compiled(data: EnemyBase, entry: StaffCards, aim_lock: float, cards: Array[StringName]) -> CompiledStaff:
	var staff := entry.staff.duplicate() as StaffBase
	staff.first_wait = 0.0
	staff.wind_up = minf(staff.wind_up, aim_lock)
	return _spells.compile_staff(cards, staff, data.stats.spell_scale)


func _check_way(name: String, staffs: Array[CompiledStaff], waits: PackedFloat32Array) -> void:
	_mgr.set_cap(2048)
	var way := WayThrough.new(_spells, _mgr)
	way.ranges = FROM
	way.play(staffs, waits, SECONDS)
	check(way.struck, "%s strikes somewhere" % name)
	check(way.lost().is_empty(), "%s leaves no way out from %s" % [name, way.lost()])
	after_each()
	before_each()


func _check_plans(data: EnemyBase, profile: AIProfile, entries: Array[StaffCards], beside: CompiledStaff) -> void:
	for plan: AttackPlan in profile.attack_plans:
		for at: int in plan.staffs:
			var entry: StaffCards = entries[at]
			var name: String = "%s: %s" % [data.id, entry.staff.display_name]
			var lock: float = profile.aim_lock if plan.follows else INF
			var cards: Array[StringName] = entry.cards
			var dash: int = cards.find(&"dash")
			if dash >= 0:
				# Out of its lane once its aim is locked; then what it lets go where it stops.
				var charge: CompiledSpell = _compiled(data, entry, lock, cards).casts[0].group.spells[0]
				var wide: float = _hurt_radius(data) * charge.radius_scale + WayThrough.BODY
				check(wide <= WALKS * profile.aim_lock, "%s: its lane, %s px to either side, is left in %s s" % [name, wide, profile.aim_lock])
				cards = cards.slice(dash + 1)
				lock = INF
			var made: CompiledStaff = _compiled(data, entry, lock, cards)
			var staffs: Array[CompiledStaff] = [made]
			var waits := PackedFloat32Array([made.casts[0].wind_up + made.casts[0].delay])
			if beside != null and not plan.covers:
				staffs.append(beside)
				waits.append(CANE.staffs[0].staff.wind_up + CANE.staffs[0].staff.cooldown)
			_check_way(name, staffs, waits)


func _hurt_radius(data: EnemyBase) -> float:
	var body: Node = own(data.scene.instantiate())
	return (body.get_node(^"Hurtbox") as Hurtbox).radius


func test_every_attack_of_the_two_leaves_a_way_through() -> void:
	var taps: StaffCards = CANE.staffs[0]
	_check_plans(CRUTCH, CRUTCH.profile, CRUTCH.staffs, _compiled(CANE, taps, CANE.profile.aim_lock, taps.cards))
	_check_plans(CANE, CANE.profile, CANE.staffs, null)


func test_every_attack_of_either_alone_leaves_a_way_through() -> void:
	_check_plans(CRUTCH, CRUTCH.phases[0].profile, CRUTCH.phases[0].staffs, null)
	_check_plans(CANE, CANE.phases[0].profile, CANE.phases[0].staffs, null)
