extends "res://tests/support/suite.gd"
## The Old Broom's Swept Rows (docs/milestones/boss-old-broom-2.md, "Swept Rows"): a row of shots from one side of its
## hall and one of another shape from the other, that fly through each other. A lesson, so what is checked is that it is
## fair: it comes alone the first time, every way is shown before it is flown, and there is always room to stand, in the
## hall laid either way round; and that its tracks lie where the shots fly. That a whole phase can be walked unhit:
## tests/bots/broom_perfect.gd.
##
## This test is the broom's own: deleting its folder deletes it (decision 28).

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const HALL: RoomBase = preload("res://content/rooms/crypt/boss_broom/boss_broom.tres")
const LAIR: StringName = &"test_broom_rows_lair"
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 28122026
const ROWS: StringName = &"Swept Rows"
const CUE: StringName = &"broom_rows"
## The least room a wizard has to spare between two shots, past its own width (px).
const TO_SPARE: float = 16.0


## A row as it was told: when, from which staff, its shots' ways (from, to, from...), in the hall's own pixels, and more.
class Told extends RefCounted:
	var at: float = 0.0
	var left_after: float = -1.0
	var hand: int = -1
	var card: StringName = &""
	var cue: StringName = &""
	var tint: Color = Color.WHITE
	var strikes: float = 0.0
	var ways := PackedVector2Array()


var flow: FlowScript
var tick: TickScript
var input: Node
var spells: SpellsScript
var broom: EnemyBase
var kept: Array[StringName] = []
var boss: Actor
var told: Array[Told] = []
var now: float = 0.0
## The hall's rectangle in the world.
var hall := Rect2()


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	spells = root.get_node("Spells") as SpellsScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	SessionRules.machine().boss_intros = 0
	var registry: Node = root.get_node("Registry")
	broom = registry.call("get_resource", &"bosses", &"old_broom") as EnemyBase
	kept = broom.biomes
	broom.biomes = [LAIR] as Array[StringName]
	flow.run_id_to_play = PinnedRun.pin(registry, HALL, LAIR, RoomKind.FILL_BOSS)
	told.clear()
	now = 0.0
	input.call("add_virtual_device", 0)
	var events: EventBus = EventBus.of(root)
	events.play_requested.emit(0)
	tick.sim.run_seed = RUN_SEED
	boss = flow.entrances.bodies[0] as Actor
	var wizard := flow.get_wizard(0) as Actor
	wizard.health.invincible = true
	wizard.set_place(boss.place() + Vector2(90.0, 60.0))
	hall = boss.projectiles.grid().place_rect(boss.projectiles.grid().place_at(boss.place()))
	events.cast_winding.connect(_on_winding)
	events.cast_left.connect(_on_left)
	_until(func() -> bool: return not boss.is_spawning(), 20.0)


func after_each() -> void:
	var events: EventBus = EventBus.of(root)
	events.cast_winding.disconnect(_on_winding)
	events.cast_left.disconnect(_on_left)
	broom.biomes = kept
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	input.call("leave", 0)
	await commands_applied()


func _on_winding(caster: int, staff: int, _card: StringName, origin: Vector2, direction: Vector2, _seconds: float, tint: Color, _look: int, tag: int, cue: StringName, _cards: Array[StringName], _each: PackedFloat32Array) -> void:
	if caster != boss.id:
		return
	var row := Told.new()
	row.at = now
	row.hand = staff
	row.card = boss.caster.staff_of(staff).display_name
	row.cue = cue
	row.tint = tint
	row.strikes = spells.carrier_radius(tag)
	row.ways = spells.carrier_ways(tag, origin, direction)
	for n in row.ways.size():
		row.ways[n] -= hall.position
	told.append(row)


func _on_left(caster: int, staff: int) -> void:
	for n in range(told.size() - 1, -1, -1):
		if caster == boss.id and told[n].hand == staff:
			told[n].left_after = now - told[n].at
			return


## Seconds until `there` holds, or -1 after `most`.
func _until(there: Callable, most: float) -> float:
	var health: float = boss.health.health
	for i in roundi(most / STEP):
		if there.call():
			return i * STEP
		tick.run(STEP)
		now += STEP
		boss.health.health = health
	return -1.0


## The first pair of rows of phase `phase` (-1 its first), left.
func _pair(phase: int) -> Array[Told]:
	if phase >= 0:
		boss.health.health = boss.health.max_health * broom.phases[phase].health_below
		check(_until(func() -> bool: return boss.phases.current == phase, 3.0) >= 0.0, "phase %d" % phase)
		# (Not for its first: that may have begun in the very tick it stood.)
		told.clear()
	check(_until(func() -> bool: return _rows().size() >= 2 and _rows()[1].left_after > 0.0, 45.0) >= 0.0, "phase %d: its rows come" % phase)
	return _rows()


func _rows() -> Array[Told]:
	return told.filter(func(one: Told) -> bool: return one.card == ROWS)


## The first thing it does is its rows, alone: nothing else of it until they are over, nobody at its side, and it stands.
## Then its Sweep, the attack it is known by.
func test_it_opens_with_its_rows_alone() -> void:
	var from := Vector2.ZERO
	check(_until(func() -> bool: return not told.is_empty(), 10.0) >= 0.0, "it winds up")
	from = boss.place()
	check(_until(func() -> bool: return told[-1].card != ROWS, 20.0) >= 0.0, "something comes after them")
	var rows: Array[Told] = _rows()
	check_equal(rows.size(), told.size() - 1, "nothing between them")
	check_equal(rows.size(), 2, "one from each side")
	check(rows.size() < 2 or rows[0].hand != rows[1].hand, "from its two staffs")
	check_equal(told[-1].card, &"Sweep", "then its Sweep")
	check(flow.get(&"_enemies").all(func(one: Node) -> bool: return not is_instance_valid(one) or one == boss), "no mite is awake")
	check(from.distance_to(boss.place()) < 60.0, "it stands while they fly (%.0f px)" % from.distance_to(boss.place()))


## Its rows keep their beat when they take the hand of the dust that settles under them: that hand is let go of, so the
## second row does not wind up with the first. (Regression: what stood there was held down still.)
func test_its_rows_keep_their_beat_over_the_dust() -> void:
	var brain: AIBrain = (boss.controller as AIController).brain
	check(_until(func() -> bool: return told.any(func(one: Told) -> bool: return one.card == &"Settling Dust"), 40.0) >= 0.0, "dust settles")
	var rows: int = 0
	for plan: AttackPlan in broom.profile.attack_plans:
		if plan.staffs.size() == 2:
			rows = broom.profile.attack_plans.find(plan)
	told.clear()
	var drawn: Callable = func() -> bool:
		if brain.state != AIBrain.State.ATTACK:
			brain.attack_next = rows
		return _rows().size() >= 2
	check(_until(drawn, 40.0) >= 0.0, "then its rows")
	check(_rows().size() >= 2 and _rows()[1].at - _rows()[0].at > broom.profile.attack_plans[rows].gap - 0.1, "one after the other (%s)" % [_rows().map(func(one: Told) -> float: return one.at)])


## However hard it is hit, the lesson is seen: nothing breaks its first rows (`AttackPlan.takes_stagger`), and they hurt it
## as ever.
func test_nothing_breaks_its_first_rows() -> void:
	var combat: Node = root.get_node("Combat")
	check(_until(func() -> bool:
		combat.call("hit", 0, boss, 6.0)
		return told.size() >= 2 and told[1].left_after > 0.0, 12.0) >= 0.0, "both fly")
	check_equal(_rows().size(), 2, "neither was begun again")


## In every phase: each row is shown a good while before it flies; the two are of two shapes and colours, face to face;
## between any two shots of a row a wizard has room to spare, and the later ones' are no wider than the first's.
func test_every_row_is_shown_and_leaves_room() -> void:
	var wide: float = 2.0 * (flow.get_wizard(0) as Actor).hurtbox.outer_radius()
	var gaps: Array[float] = []
	for phase in range(-1, broom.phases.size()):
		var rows: Array[Told] = _pair(phase)
		if rows.size() < 2:
			return
		check(rows[0].tint != rows[1].tint, "phase %d: two colours" % phase)
		var stars: Array = boss.staff_entries().filter(func(entry: StaffCards) -> bool: return entry.staff.display_name == ROWS).map(func(entry: StaffCards) -> bool: return entry.cards.has(&"void"))
		check(rows.slice(0, 2).all(func(row: Told) -> bool: return boss.caster.staff_of(row.hand).throws_orbs), "phase %d: drawn as orbs and stars" % phase)
		check(stars.size() == 2 and stars[0] != stars[1], "phase %d: and two shapes, a round orb and a star" % phase)
		var least: float = INF
		for row: Told in rows.slice(0, 2):
			check_equal(row.cue, CUE, "phase %d: its own wind-up" % phase)
			check(row.left_after >= 1.0, "phase %d: shown %.2f s before it flies" % [phase, row.left_after])
			check(row.ways.size() >= 12, "phase %d: a row (%d shots)" % [phase, row.ways.size() / 2])
			var heights: Array[float] = []
			for n in range(0, row.ways.size(), 2):
				heights.append(row.ways[n].y)
				check(absf(row.ways[n].y - row.ways[n + 1].y) < 0.1, "straight across")
			heights.sort()
			for n in heights.size() - 1:
				least = minf(least, heights[n + 1] - heights[n] - 2.0 * row.strikes - wide)
		check(signf(rows[0].ways[1].x - rows[0].ways[0].x) == -signf(rows[1].ways[1].x - rows[1].ways[0].x), "phase %d: they fly at each other" % phase)
		check(least >= TO_SPARE, "phase %d: room to spare between two shots of a row (%.1f px)" % [phase, least])
		gaps.append(least)
	check(gaps.min() == gaps[-1] and gaps[0] > gaps[-1], "its first are the widest apart: %s" % [gaps])


## Its hall may be laid mirrored in a world: its rows start where they do, in shares of the room, so each start must be on
## the floor, clear of every wall and pillar, whichever way round the hall lies.
func test_its_rows_start_on_the_floor_whichever_way_the_hall_lies() -> void:
	var pillars: Array[Rect2] = []
	for node: Node in flow.room_props():
		if (node as Actor).prop != null and (node as Actor).prop.id == &"crypt_pillar":
			pillars.append(Rect2((node as Actor).place() - hall.position, Vector2.ZERO).grow((node as Actor).wall_radius()))
	check_equal(pillars.size(), 4, "its pillars")
	for phase in range(-1, broom.phases.size()):
		var rows: Array[Told] = _pair(phase)
		for by: int in PieceShape.MIRRORINGS:
			var laid: PieceShape = PieceShape.of_room(HALL, by)
			var walls: Array[Rect2] = laid.walls.duplicate()
			for pillar: Rect2 in pillars:
				walls.append(laid.flip_rect(pillar, by))
			for row: Told in rows.slice(0, 2):
				for n in range(0, row.ways.size(), 2):
					check(not walls.any(func(wall: Rect2) -> bool: return wall.grow(row.strikes).has_point(row.ways[n])), "phase %d, laid %d: a shot starts at %s" % [phase, by, row.ways[n]])


## Its tracks lie along the very ways the shots fly, from its wind-up until they are gone.
## A track that fell behind its shots, which slow down as they fly, would lie on when they are gone (it did).
func test_its_tracks_lie_where_its_shots_fly() -> void:
	var look: SweptLook = boss.get_node(^"SweptLook") as SweptLook
	check(_until(func() -> bool: return not told.is_empty() and look.lying() == 1, 10.0) >= 0.0, "a row lies as it winds up")
	var drawn: PackedVector2Array = look.last_ways()
	check_equal(drawn.size(), told[0].ways.size(), "a track a shot")
	for n in mini(drawn.size(), told[0].ways.size()):
		check(drawn[n].distance_to(told[0].ways[n] + hall.position) < 0.5, "the track's end is the shot's: %s, %s" % [drawn[n], told[0].ways[n] + hall.position])
	check(_until(func() -> bool: return told.size() == 2 and told[1].left_after > 0.0, 10.0) >= 0.0, "both leave")
	for n in 30:
		look._process(STEP)
	check_equal(look.lying(), 2, "they lie on while the shots fly")
	for n in 60 * 11:
		look._process(STEP)
	check_equal(look.lying(), 0, "none lies on for ever")


## A phase that clears the air takes the shots: their tracks fade with them.
func test_its_tracks_fade_with_shots_a_phase_clears() -> void:
	var look: SweptLook = boss.get_node(^"SweptLook") as SweptLook
	check(_until(func() -> bool: return told.size() == 2 and told[1].left_after > 0.0, 12.0) >= 0.0, "both fly")
	check(broom.phases[0].clears_air, "its second phase clears the air")
	boss.health.health = boss.health.max_health * broom.phases[0].health_below
	check(_until(func() -> bool: return boss.phases.current == 0, 3.0) >= 0.0, "it begins")
	_until(func() -> bool: return false, 0.1)
	for n in 60:
		look._process(STEP)
	check_equal(look.lying(), 0, "no track is left")


## A row broken off as it winds up fades, and does not blink out.
func test_a_row_broken_off_fades() -> void:
	var look: SweptLook = boss.get_node(^"SweptLook") as SweptLook
	check(_until(func() -> bool: return not told.is_empty() and look.lying() == 1, 10.0) >= 0.0, "a row lies as it winds up")
	root.get_node("Combat").call("daze", boss, 1.0)
	_until(func() -> bool: return false, 0.1)
	check(told[0].left_after < 0.0, "it is broken off")
	look._process(STEP)
	check_equal(look.lying(), 1, "it is there still")
	for n in 60:
		look._process(STEP)
	check_equal(look.lying(), 0, "and then gone")


## Its body rears back and sweeps the way of each row, not the way it aims (`BodyGesture.goes_its_way`).
func test_its_body_sweeps_the_way_of_each_row() -> void:
	var look: CreatureLook = boss.find_children("*", "CreatureLook")[0] as CreatureLook
	for n in 2:
		check(_until(func() -> bool: return told.size() == n + 1 and look._way_of_stand() != Vector2.ZERO, 10.0) >= 0.0, "row %d winds up" % (n + 1))
		var way: Vector2 = (told[n].ways[1] - told[n].ways[0]).normalized()
		check(look._gesture_now() != null and look._gesture_now().goes_its_way, "with a gesture of its own")
		check(look._way_of_stand().dot(way) > 0.99, "row %d: that way (%s, %s)" % [n + 1, look._way_of_stand(), way])
		_until(func() -> bool: return told[n].left_after > 0.0, 5.0)
