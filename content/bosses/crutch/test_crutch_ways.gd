extends "res://tests/support/card_rig.gd"
## Every attack of the Crutch and the Cane leaves a way through for a wizard who walks (`WayThrough`), over and
## over as fast as it goes, from close by as from its range: with no dash, and against the aim as late as it is
## locked. The Crutch's own are played with the Cane's fan besides. A charge is told by its lane's width alone and a
## jump by the ring it comes down in, and what either ends in is played from where it stops.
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
	return StaffKit.foes_staff(_spells, cards, staff, data.stats.spell_scale)


func _check_way(name: String, staffs: Array[CompiledStaff], waits: PackedFloat32Array, from: PackedFloat32Array = FROM, places: Array[Transform2D] = [], gap: float = 0.8) -> void:
	_mgr.set_cap(2048)
	var way := WayThrough.new(_spells, _mgr)
	way.ranges = from
	way.places = places
	way.play(staffs, waits, SECONDS, gap)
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
			var spell: CompiledSpell = _compiled(data, entry, lock, cards).casts[0].group.spells[0]
			var dash: int = cards.find(&"dash")
			var leap: int = cards.find(&"leap")
			if dash >= 0:
				# Out of its lane once its aim is locked; then what it lets go where it stops.
				var wide: float = _hurt_radius(data) * spell.radius_scale + WayThrough.BODY
				check(wide <= WALKS * profile.aim_lock, "%s: its lane, %s px to either side, is left in %s s" % [name, wide, profile.aim_lock])
			elif leap >= 0:
				# It comes down where its target stood as it left the floor: out of the ring while it is in the air.
				var ring: float = spell.radius + WayThrough.BODY
				var air: float = spell.ray_length / spell.speed
				check(ring <= WALKS * air, "%s: its ring, %s px, is left in the %.2f s it is in the air" % [name, ring, air])
			if dash >= 0 or leap >= 0:
				cards = cards.slice(maxi(dash, leap) + 1)
				lock = INF
			var made: CompiledStaff = _compiled(data, entry, lock, cards)
			var staffs: Array[CompiledStaff] = [made]
			var waits := PackedFloat32Array([made.casts[0].wind_up + made.casts[0].delay])
			if beside != null and not plan.called:
				staffs.append(beside)
				waits.append(CANE.staffs[0].staff.wind_up + CANE.staffs[0].staff.cooldown)
			_check_way(name, staffs, waits)


## The small ones, which no plan has: made on their own, whenever their time comes round. The Crutch's Shove Off
## is what staying on its toes costs, a scratch and a push: from there it takes a dash, or being behind it.
func _check_small(data: EnemyBase, profile: AIProfile, entries: Array[StaffCards]) -> void:
	var planned: Dictionary[int, bool] = {}
	for plan: AttackPlan in profile.attack_plans:
		for at: int in plan.staffs:
			planned[at] = true
	for at in entries.size():
		var entry: StaffCards = entries[at]
		if planned.has(at) or entry.uses.has(&"evade"):
			continue
		var staff: StaffBase = entry.staff
		var from: PackedFloat32Array = FROM
		if entry.cards.has(&"claws"):
			from = FROM.slice(1)
			var scratch: float = _compiled(data, entry, INF, entry.cards).casts[0].group.spells[0].damage
			check(scratch <= 4.0, "%s: a scratch (%s)" % [staff.display_name, scratch])
		_check_way("%s: %s" % [data.id, staff.display_name], [_compiled(data, entry, profile.aim_lock, entry.cards)], PackedFloat32Array([staff.wind_up + staff.cooldown]), from)


func _hurt_radius(data: EnemyBase) -> float:
	var body: Node = own(data.scene.instantiate())
	return (body.get_node(^"Hurtbox") as Hurtbox).radius


func test_every_attack_of_the_two_leaves_a_way_through() -> void:
	var taps: StaffCards = CANE.staffs[0]
	_check_plans(CRUTCH, CRUTCH.profile, CRUTCH.staffs, _compiled(CANE, taps, CANE.profile.aim_lock, taps.cards))
	_check_plans(CANE, CANE.profile, CANE.staffs, null)
	_check_small(CRUTCH, CRUTCH.profile, CRUTCH.staffs)
	_check_small(CANE, CANE.profile, CANE.staffs)


func test_every_attack_of_either_alone_leaves_a_way_through() -> void:
	_check_plans(CRUTCH, CRUTCH.phases[0].profile, CRUTCH.phases[0].staffs, null)
	_check_plans(CANE, CANE.phases[0].profile, CANE.phases[0].staffs, null)
	_check_small(CRUTCH, CRUTCH.phases[0].profile, CRUTCH.phases[0].staffs)
	_check_small(CANE, CANE.phases[0].profile, CANE.phases[0].staffs)


## The grid of rows, nearer than in their hall, where there is more time to see them come: the Cane's from both sides with
## the Crutch's from the north, and the Cane's own three once it is alone.
func test_the_crossing_rows_leave_a_way_through() -> void:
	var gap: AttackPlan = CANE.profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.calls >= 0)[0]
	var cross: AttackPlan = CRUTCH.profile.attack_plans[gap.calls]
	_check_grid("Mind the Gap", [CANE.staffs[gap.staffs[0]], CANE.staffs[gap.staffs[1]], CRUTCH.staffs[cross.staffs[0]]])
	var last: EnemyPhase = CANE.phases[-1]
	var three: Array = last.profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.staffs.size() == 3 and plan.plants != null)
	check_equal(three.size(), 1, "one attack of three rows")
	_check_grid("Mind the Step, alone", Array(three[0].staffs).map(func(at: int) -> StaffCards: return last.staffs[at]))


## Rows from the west, the east and the north, all at once.
func _check_grid(title: String, rows: Array) -> void:
	var staffs: Array[CompiledStaff] = []
	var waits := PackedFloat32Array()
	for entry: StaffCards in rows:
		staffs.append(_compiled(CANE, entry, INF, entry.cards))
		waits.append(entry.staff.wind_up + entry.staff.cooldown)
	var half: Vector2 = WayThrough.HALF - Vector2(20.0, 20.0)
	_check_way(title, staffs, waits, FROM, [Transform2D(0.0, Vector2(-half.x, 0.0)), Transform2D(PI, Vector2(half.x, 0.0)), Transform2D(PI * 0.5, Vector2(0.0, -half.y))], 0.0)


## The two who come down on one spot, one after the other: what both throw there.
func test_two_leaps_on_one_spot_leave_a_way_through() -> void:
	var staffs: Array[CompiledStaff] = []
	for pair: Array in [[CANE, CANE.staffs[7]], [CRUTCH, CRUTCH.staffs[1]]]:
		var entry: StaffCards = pair[1]
		check(entry.cards.has(&"leap"), "%s leaps" % entry.staff.display_name)
		staffs.append(_compiled(pair[0], entry, INF, entry.cards.slice(entry.cards.find(&"leap") + 1)))
	_check_way("A Leg Up, both", staffs, PackedFloat32Array([INF, INF]))
