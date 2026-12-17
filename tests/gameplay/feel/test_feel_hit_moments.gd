extends "res://tests/support/suite.gd"
## Feel's hits heard after the tick's steps (perf plan change 4, T4-9b, second part:
## docs/milestones/perf-plan.md). Feel hears a hit's impact, damage and kind, a death, a reaction,
## an arc, a shot's end, a deflect and a block through `ViewLater.hear_at`: what each reads of the
## simulation is read as the event is sent (its moment), and its look is shown after the steps,
## when the manager's `impact_*` are cleared, the shot's slot may be another shot's and the body may
## be gone. Each look here is sent once at once and once in a tick with what its moment read
## changed before the kept call is made: both show the same. An event the hit table tells as a row
## is left as it is sent (its look is the row's, read in the drawn frame).

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## A drawn frame short enough that nothing shown in it ends.
const FRAME: float = 0.001
const OWN: Color = Color("3b9bd9")
const CORE: Color = Color("ff5a3c")

var bus: EventsScript
var feel: FeelScript
var mgr: ManagerScript
var actors: ActorSeats.ActorsScript


func before_each() -> void:
	_world()


func after_each() -> void:
	ViewLater.run()
	ViewLater.holding = false


## A bus, a projectile manager and a Feel of their own (a test makes a second for its other way).
func _world() -> void:
	bus = own(EventsScript.new()) as EventsScript
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.events = bus
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = bus
	actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	feel.actors = actors
	feel.drive_engine = false
	feel.preset = preset
	feel.projectiles = mgr
	root.add_child(feel)


## An enemy of its own colour, an actor of the enemy ramp, not owned (a test frees it).
func _enemy(at: Vector2) -> Actor:
	var enemy := Actor.new()
	enemy.data = EnemyBase.new()
	enemy.data.hit_color = OWN
	enemy.id = ActorSeats.enemy(actors)
	enemy.actors = actors
	root.add_child(enemy)
	Actor.set_place_of(enemy, at)
	return enemy


## Every flash Feel shows now, by its id: how many, and the newest's numbers; then its labels.
func _shown() -> Array:
	var ids: Array = feel._job_flashes._flash_codes.keys()
	ids.sort()
	var shown: Array = []
	for id: StringName in ids:
		var count: int = feel.flashes_of(id)
		if count > 0:
			shown.append([id, count, feel.flash_info(id)])
	shown.append(feel.live_labels())
	return shown


## Plays `send` (which sends its events, and returns what `spoil` needs) at once in one world, and
## in a tick in another, where `spoil` changes what the moments read before the kept calls are
## made: both show the same, and the tick's shows nothing until its steps end. Returns what showed.
func _both_ways(send: Callable, spoil: Callable, what: String) -> Array:
	var sent: Variant = send.call()
	spoil.call(sent)
	var at_once: Array = _shown()
	check(at_once.size() > 1, "%s: sent at once, it shows (%s)" % [what, at_once])
	_world()
	ViewLater.holding = true
	sent = send.call()
	check_equal(_shown(), [0], "%s: nothing shown in the steps" % what)
	spoil.call(sent)
	ViewLater.run()
	check_equal(_shown(), at_once, "%s: after the steps, as it was when sent" % what)
	return at_once


## The shot's impact as the manager tells it: its look named while the event goes out.
func _tell_impact(target: Node, at: Vector2, way: Vector2) -> void:
	mgr.impact_core = CORE
	mgr.impact_look = 3
	mgr.impact_tag = 5
	bus.projectile_impact.emit(0, target, at, way)
	mgr.impact_core = Color.WHITE
	mgr.impact_look = 0
	mgr.impact_tag = 0


## A drawn frame after the rows written above: the manager hands its views over as a tick's end
## does (`ProjectileManager.hand_views`: no Tick steps this manager), then Feel steps. Feel hands
## nothing over itself (perf plan T4-10f).
func _frame() -> void:
	mgr.hand_views()
	feel.step(FRAME)


func test_a_hand_sent_hit_shows_after_the_steps_as_it_was_sent() -> void:
	var send := func() -> Actor:
		var enemy: Actor = _enemy(Vector2(100.0, 50.0))
		_tell_impact(enemy, Vector2(92.0, 50.0), Vector2.RIGHT)
		bus.hit_landed.emit(0, enemy, 5.0, enemy.global_position, &"shot", -1, &"")
		bus.damage_dealt.emit(0, enemy, 5.0, enemy.global_position)
		return enemy
	# The body is gone before the kept calls are made.
	var spoil := func(enemy: Actor) -> void:
		enemy.free()
	_both_ways(send, spoil, "a hit")
	check_equal(feel.flashes_of(&"spray"), 1, "its spray")
	var spray: Dictionary = feel.flash_info(&"spray")
	check((spray["at"] as Vector2).is_equal_approx(Vector2(92.0, 50.0)), "from where its shot struck")
	check_equal(spray["core"], OWN, "in its body's own colour, though it is gone")


func test_a_wall_impact_takes_the_look_told_as_it_was_sent() -> void:
	var send := func() -> int:
		_tell_impact(null, Vector2(40.0, 40.0), Vector2.DOWN)
		return 0
	_both_ways(send, func(_sent: int) -> void: pass, "a wall impact")


func test_a_row_s_events_are_left_in_the_steps() -> void:
	var enemy: Actor = _enemy(Vector2(100.0, 50.0))
	var table: HitTable = mgr.hit_table
	ViewLater.holding = true
	var kept: int = ViewLater.kept_total
	table.told = table.write(0, enemy, Vector2(92.0, 50.0), Vector2.RIGHT, 0, -1, 1, &"", 0, Color.WHITE, 0)
	bus.projectile_impact.emit(0, enemy, Vector2(92.0, 50.0), Vector2.RIGHT)
	table.told = table.write_damage(0, enemy, enemy.id, enemy.global_position, 5.0, &"shot", -1, &"", OWN)
	bus.hit_landed.emit(0, enemy, 5.0, enemy.global_position, &"shot", -1, &"")
	bus.damage_dealt.emit(0, enemy, 5.0, enemy.global_position)
	table.told = table.write_reaction(0, &"shatter", Vector2(100.0, 50.0), -1, 0, 0)
	bus.reaction_triggered.emit(0, &"shatter", Vector2(100.0, 50.0), -1)
	table.told = table.write_arc(0, Vector2(100.0, 50.0), Vector2(180.0, 50.0))
	bus.discharge_arc.emit(0, Vector2(100.0, 50.0), Vector2(180.0, 50.0))
	table.told = -1
	check_equal(ViewLater.kept_total, kept, "no call kept for a row's event")
	ViewLater.run()
	check_equal(_shown(), [0], "and nothing shown after the steps")
	_frame()
	check_equal(feel.flashes_of(&"spray"), 1, "the rows show it once, at the drawn frame")
	check_equal(feel.live_arcs(), 1, "its arc too")
	check_equal(feel.live_labels(), 1, "and its reaction's name")
	enemy.free()


func test_a_row_s_death_reads_its_body_after_the_steps() -> void:
	var enemy: Actor = _enemy(Vector2(100.0, 50.0))
	var boss := EnemyBase.new()
	boss.hit_color = OWN
	boss.boss = true
	enemy.data = boss
	var table: HitTable = mgr.hit_table
	ViewLater.holding = true
	table.told = table.write_death(0, enemy, enemy.global_position, -1, Color.WHITE, 0, OWN)
	bus.enemy_died.emit(0, enemy, enemy.global_position, -1)
	table.told = -1
	check_equal(feel._dead_count, 0, "its body is not read in the steps")
	ViewLater.run()
	check_equal(feel._dead_count, 1, "read after them, while it is there")
	check_equal(feel._dead_boss[0], 1, "with what it was (a boss)")
	check_equal(_shown(), [0], "its look waits for its row")
	# The tick frees the dead body before the frame is drawn.
	enemy.free()
	_frame()
	check(feel.live_flashes() > 0, "the row shows its death at the drawn frame, its body gone")


func test_a_dead_body_is_read_where_it_died() -> void:
	# A dying body still takes its step (its row moves on), and one that leaves play closes its id:
	# its node is put where it stood as its death was sent, either way.
	for closes: bool in [false, true]:
		var enemy: Actor = _enemy(Vector2(100.0, 50.0))
		var table: HitTable = mgr.hit_table
		ViewLater.holding = true
		table.told = table.write_death(0, enemy, Vector2(100.0, 50.0), -1, Color.WHITE, 0, OWN)
		bus.enemy_died.emit(0, enemy, Vector2(100.0, 50.0), -1)
		table.told = -1
		# The steps go on: its row moves, its node stays where they began.
		actors.places[enemy.id] = Vector2(130.0, 50.0)
		var id: int = enemy.id
		if closes:
			enemy.id = ActorSeats.ActorsScript.NONE
			enemy.global_position = Vector2(60.0, 50.0)
		ViewLater.run()
		check_equal(enemy.global_position, Vector2(100.0, 50.0), "its node where it died (id closed: %s)" % closes)
		if not closes:
			check_equal(actors.shown[id], Vector2(100.0, 50.0), "and known to the table as shown there, so the steps' end puts it back by its row")
		enemy.id = id
		enemy.free()
		_frame()


func test_a_hand_sent_death_takes_its_killing_shot_as_it_was_sent() -> void:
	var send := func() -> Array:
		var enemy: Actor = _enemy(Vector2(100.0, 50.0))
		var slot: int = mgr.spawn(0, Vector2(90.0, 50.0), Vector2(60.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 7)
		mgr.set_core(slot, CORE)
		mgr.set_look(slot, 3)
		bus.enemy_died.emit(0, enemy, enemy.global_position, slot)
		return [enemy, slot]
	# Its slot is another shot's by the time the kept call is made.
	var spoil := func(sent: Array) -> void:
		mgr._kill(sent[1] as int)
		var again: int = mgr.spawn(1, Vector2(300.0, 300.0), Vector2(0.0, 60.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 9)
		mgr.set_core(again, Color.GREEN)
	var shown: Array = _both_ways(send, spoil, "a death")
	check(feel.flashes_of(&"puff") > 0, "its puff (%s)" % [shown])
	check_equal(feel.flash_info(&"puff")["core"], OWN, "in the body's own colour")


func test_a_shot_s_end_takes_the_look_told_as_it_was_sent() -> void:
	var send := func() -> int:
		var slot: int = mgr.spawn(0, Vector2(90.0, 50.0), Vector2(60.0, 0.0), 5.0)
		mgr.impact_body = ManagerScript.KIND_BOLT
		mgr.impact_core = CORE
		mgr.impact_look = 3
		mgr.impact_heading = Vector2.UP
		bus.projectile_expired.emit(0, Vector2(90.0, 50.0), 0, slot)
		mgr.impact_body = 0
		mgr.impact_core = Color.WHITE
		mgr.impact_look = 0
		mgr.impact_heading = Vector2.ZERO
		return slot
	_both_ways(send, func(slot: int) -> void: mgr._kill(slot), "a shot's end")


func test_an_end_on_a_wall_is_left_as_it_is_sent() -> void:
	ViewLater.holding = true
	var kept: int = ViewLater.kept_total
	mgr.impact_body = ManagerScript.KIND_BOLT
	mgr.expired_on_wall = true
	bus.projectile_expired.emit(0, Vector2(90.0, 50.0), 0, -1)
	mgr.expired_on_wall = false
	check_equal(ViewLater.kept_total, kept, "no call kept: its impact showed it")
	mgr.impact_body = 0
	ViewLater.run()
	check_equal(_shown(), [0], "and nothing shown")


func test_a_deflect_aims_the_way_its_shot_left() -> void:
	var send := func() -> int:
		var slot: int = mgr.spawn(1, Vector2(90.0, 50.0), Vector2(0.0, -60.0), 5.0)
		bus.shot_deflected.emit(1, Vector2(90.0, 50.0), 0, slot)
		return slot
	# Its slot is another shot's, flying another way.
	var spoil := func(slot: int) -> void:
		mgr._kill(slot)
		mgr.spawn(1, Vector2(90.0, 50.0), Vector2(60.0, 0.0), 5.0)
	var shown: Array = _both_ways(send, spoil, "a deflect")
	var dirs: Array = shown.slice(0, -1).map(func(each: Array) -> Vector2: return (each[2] as Dictionary)["dir"])
	check(dirs.has(Vector2.UP), "aimed the way the deflected shot left (%s)" % [dirs])


func test_a_shield_s_block_turns_toward_where_its_shot_was() -> void:
	var send := func() -> int:
		var slot: int = mgr.spawn(0, Vector2(90.0, 50.0), Vector2.ZERO, 5.0)
		mgr.set_shield(slot, 2)
		bus.shot_blocked.emit(0, Vector2(90.0, 80.0), 0, slot)
		return slot
	# The shielded shot ended (its place unknown) before the kept call is made.
	_both_ways(send, func(slot: int) -> void: mgr._kill(slot), "a shield's block")


func test_a_parry_is_known_by_the_carrier_told_as_it_was_sent() -> void:
	var send := func() -> int:
		mgr.impact_carrier = &"swing"
		bus.shot_blocked.emit(0, Vector2(90.0, 80.0), 0, -1)
		mgr.impact_carrier = &""
		return 0
	_both_ways(send, func(_sent: int) -> void: pass, "a parry")


func test_a_hand_sent_reaction_takes_its_shot_as_it_was_sent() -> void:
	var send := func() -> int:
		var slot: int = mgr.spawn(0, Vector2(90.0, 50.0), Vector2(60.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 7)
		mgr.set_look(slot, 3)
		bus.reaction_triggered.emit(0, &"shatter", Vector2(10.0, 20.0), slot)
		bus.discharge_arc.emit(0, Vector2(10.0, 20.0), Vector2(90.0, 20.0))
		return slot
	var spoil := func(slot: int) -> void:
		mgr._kill(slot)
		mgr.spawn(1, Vector2(300.0, 300.0), Vector2(0.0, 60.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 9)
	_both_ways(send, spoil, "a reaction and its arc")
	check_equal(feel.live_labels(), 1, "its name")
	check_equal(feel.live_arcs(), 1, "and its arc")


func test_the_walls_listeners_leave_an_impact_on_a_body() -> void:
	# The spectacle's still motes and the mouths hear a wall's impact only: one on a body is left as
	# it is sent, and a wall's keeps the simulation's time as it struck.
	var spectacle: FeelScript.SpectacleScript = feel.spectacle()
	var mouths: FeelScript.MouthLooksScript = feel.mouth_looks()
	check(ViewLater.hears(bus.projectile_impact, spectacle._on_impact), "the spectacle hears impacts as a view")
	check(ViewLater.hears(bus.projectile_impact, mouths._on_impact), "the mouths too")
	var enemy: Actor = _enemy(Vector2(100.0, 50.0))
	mgr.sim_time = 2.5
	check_equal(spectacle._wall_moment([0, enemy, Vector2.ZERO, Vector2.RIGHT]), null, "the spectacle leaves an impact on a body")
	check_equal(mouths._wall_moment([0, enemy, Vector2.ZERO, Vector2.RIGHT]), null, "the mouths too")
	check_equal(spectacle._wall_moment([0, null, Vector2.ZERO, Vector2.RIGHT]), [2.5], "a wall's: the simulation's time as it struck")
	check_equal(mouths._wall_moment([0, null, Vector2.ZERO, Vector2.RIGHT]), [], "a wall's flares its mouth")
	ViewLater.holding = true
	var kept: int = ViewLater.kept_total
	var table: HitTable = mgr.hit_table
	table.told = table.write(0, enemy, Vector2(92.0, 50.0), Vector2.RIGHT, 0, -1, 1, &"", 0, Color.WHITE, 0)
	bus.projectile_impact.emit(0, enemy, Vector2(92.0, 50.0), Vector2.RIGHT)
	table.told = -1
	check_equal(ViewLater.kept_total, kept, "a row's impact on a body keeps no call at all")
	enemy.free()


func test_a_moment_reads_its_shot_s_tag_before_its_slot_is_another_s() -> void:
	# A cue's motes and marks are its spell's (its tag), which no flash shows: each moment hands the
	# tag of the shot as its event is sent.
	var slot: int = mgr.spawn(0, Vector2(90.0, 50.0), Vector2(60.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 7)
	mgr.set_look(slot, 3)
	mgr.impact_body = ManagerScript.KIND_BOLT
	var ended: Array = feel._job_hits._expired_moment([0, Vector2.ZERO, 0, slot])
	mgr.impact_body = 0
	var died: Array = feel._job_hits._death_moment([0, null, Vector2.ZERO, slot])
	var reacted: Array = feel._job_statuses._reaction_moment([0, &"shatter", Vector2.ZERO, slot])
	mgr._kill(slot)
	check_equal(mgr.spawn(1, Vector2(300.0, 300.0), Vector2(0.0, 60.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 9), slot, "the slot is another shot's")
	check_equal(ended[3], 7, "a shot's end: its tag then")
	check_equal([died[3], died[5]], [3, 7], "a death: its killing shot's look and tag then")
	check_equal(reacted, [7, 3], "a reaction: its shot's tag and look then")


func test_a_shot_whose_card_names_an_expire_cue_goes_off_with_it() -> void:
	# A wall's life running out crumbles it into pale dust (`CarrierCard.expire_cue`, `wall_crumble`;
	# the owner, 2026-12-17); a bolt with none goes off as `expire`, a rune with none shows nothing.
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	feel.registry = registry
	var slot: int = mgr.spawn(0, Vector2(90.0, 50.0), Vector2.ZERO, 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 7)
	var moments: Array = []
	for told: Array in [[&"wall", ManagerScript.KIND_RUNE], [&"bolt", ManagerScript.KIND_BOLT], [&"rune", ManagerScript.KIND_RUNE]]:
		mgr.impact_carrier_card = told[0] as StringName
		mgr.impact_body = told[1] as int
		moments.append(feel._job_hits._expired_moment([0, Vector2.ZERO, 0, slot]))
	mgr.impact_carrier_card = &""
	mgr.impact_body = 0
	# The moment hands on the card and whether it is a bolt; the listener looks the cue up (a moment
	# writes nothing of its view, and the lookup fills the cues' cache).
	check_equal((moments[0] as Array).slice(4), [&"wall", false], "a wall's moment: its card, no bolt")
	check_equal((moments[1] as Array).slice(4), [&"bolt", true], "a bolt's moment: its card, a bolt")
	check_equal((moments[2] as Array).slice(4), [&"rune", false], "a rune's moment: its card, no bolt")
	var hits: FeelHits = feel._job_hits
	check_equal(hits._expire_cue(&"wall", false), &"wall_crumble", "a wall crumbles")
	check_equal(hits._expire_size(&"wall"), (registry.get_resource(&"spells", &"wall") as CarrierCard).radius, "as big as its card's radius")
	check_equal(hits._expire_cue(&"bolt", true), &"expire", "a bolt goes off as ever")
	check_equal(hits._expire_size(&"bolt"), 0.0, "at its own size, as ever")
	mgr.impact_carrier_card = &"wall"
	mgr.impact_body = ManagerScript.KIND_RUNE
	mgr.expired_on_wall = true
	check(feel._job_hits._expired_moment([0, Vector2.ZERO, 0, slot]) == null, "a shot ended on a wall showed its impact: no crumble")
	mgr.expired_on_wall = false
	mgr.impact_carrier_card = &""
	mgr.impact_body = 0
	check_equal(hits._expire_cue(&"rune", false), &"", "a rune with none shows nothing of it")
