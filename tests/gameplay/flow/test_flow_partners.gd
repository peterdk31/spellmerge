extends "res://tests/support/suite.gd"
## A boss with partners (`EnemyBase.partners`; content/bosses/README.md, "Partners"), on the real
## autoloads: a test boss made here (the imp's body, in a lair of its own) with an imp beside it. They
## stand together and know each other; the one left hears of the other's fall and starts its phase for it,
## healed and protected; the payoff comes once, as the last falls, whichever that is; the room is cleared
## only then; and a snapshot keeps who stands with whom.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const LEAD_ID: StringName = &"test_partners_lead"
const LAIR: StringName = &"test_partners_lair"
const COINS: int = 7

var flow: FlowScript
var input: Node
var events: EventBus
var combat: Node
var registry: Node
var was_run: StringName
var cleared: int = 0
var paid: Array = []
var deaths: Array = []
var lead_data: EnemyBase


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	cleared = 0
	paid.clear()
	deaths.clear()
	events.connect("room_cleared", _on_room_cleared)
	events.connect("enemy_died", _on_enemy_died)
	events.burst_paid.connect(_on_burst_paid)
	if registry.call("get_resource", &"bosses", LEAD_ID) == null:
		registry.call("add", &"bosses", _make_lead())
	lead_data = registry.call("get_resource", &"bosses", LEAD_ID) as EnemyBase
	was_run = flow.run_id_to_play
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)
	input.add_virtual_device(0)
	events.emit_signal("play_requested", 0)
	Spawning.land(flow)


func after_each() -> void:
	events.disconnect("room_cleared", _on_room_cleared)
	events.disconnect("enemy_died", _on_enemy_died)
	events.burst_paid.disconnect(_on_burst_paid)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = was_run
	input.leave(0)
	await commands_applied()


func _on_room_cleared(_room_id: StringName, _number: int) -> void:
	cleared += 1


func _on_burst_paid(actor: int, data: EnemyBase, _killer: int, _position: Vector2) -> void:
	paid.append([actor, data])


func _on_enemy_died(_killer: int, enemy: Node, _position: Vector2, _shot: int) -> void:
	deaths.append((enemy as Actor).bursting)


func _make_lead() -> EnemyBase:
	var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
	data.id = LEAD_ID
	data.boss = true
	data.biomes = [LAIR] as Array[StringName]
	data.max_health = 100.0
	data.coins = COINS
	data.partners = [&"ember_imp"] as Array[StringName]
	var phase := EnemyPhase.new()
	phase.partner_falls = true
	phase.heals_to = 0.7
	phase.transition = 0.5
	phase.done_cue = CueBase.ENEMY_DEATH_CUE
	data.phases = [phase] as Array[EnemyPhase]
	return data


func _lead() -> Actor:
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data.id == LEAD_ID:
			return enemy as Actor
	return null


func _partner() -> Actor:
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data.id != LEAD_ID:
			return enemy as Actor
	return null


func test_its_data_is_sound_and_wrong_ones_are_named() -> void:
	check_equal(lead_data.problems(), PackedStringArray(), "a boss with a partner")
	var wrong: EnemyBase = lead_data.duplicate() as EnemyBase
	wrong.boss = false
	check(not wrong.problems().is_empty(), "only a boss has partners")
	wrong.boss = true
	wrong.partners = [LEAD_ID] as Array[StringName]
	check(not wrong.problems().is_empty(), "nobody is its own partner")


## The partner is the boss's: it hits by the boss's row of the place, whatever its own data is.
func test_the_partner_hits_as_hard_as_its_lead_s_place_says() -> void:
	flow.stop_run()
	var pinned := registry.call("get_resource", &"runs", flow.run_id_to_play) as RunDefinition
	pinned.scaling = RunScaling.new()
	pinned.scaling.per_place = [PlaceHarm.make(1.5, 1.1, 1.2)] as Array[PlaceHarm]
	events.emit_signal("play_requested", 0)
	Spawning.land(flow)
	pinned.scaling = null
	check_equal([_lead().harm, _partner().harm], [1.5, 1.5], "both by the bosses' row")


func test_they_stand_beside_each_other_and_know_it() -> void:
	var lead: Actor = _lead()
	var partner: Actor = _partner()
	check(lead != null and partner != null and flow.enemies_left() == 2, "both stand")
	check_equal(lead.partners, [partner] as Array[Actor], "it knows its partner")
	check_equal(partner.partners, [lead] as Array[Actor], "and the partner it")
	var apart: float = lead.place().distance_to(partner.place())
	check(apart > 20.0 and apart <= RoomAdds.BESIDE + 1.0, "beside it: %s px" % apart)
	check(not root.get_node("Projectiles").call("circle_blocked", partner.position, partner.wall_radius()), "clear of the walls")


func test_the_one_left_starts_its_phase_healed_and_the_payoff_waits() -> void:
	var lead: Actor = _lead()
	var partner: Actor = _partner()
	var fell: Vector2 = partner.place()
	lead.health.take(80.0)
	combat.call("hit", -1, partner, 10000.0)
	check_equal(deaths, [true], "the first to fall falls as one whose payoff waits")
	check(lead.partners.is_empty() and lead.partners_fallen == 1, "the one left heard")
	check(lead.partner_fell_at.is_equal_approx(fell), "and where")
	check(lead.health.is_protected(), "nothing hurts it before its phase")
	lead.phases.step(0.01)
	check_equal(lead.phases.current, 0, "its phase for it starts")
	check(is_equal_approx(lead.health.health, lead.health.max_health * 0.7), "healed to its share: %s" % lead.health.health)
	flow.step(0.01)
	check(paid.is_empty() and cleared == 0, "no payoff, and the room goes on")
	var shown: Array[StringName] = []
	var on_cue: Callable = func(_a: int, cue: StringName, _at: Vector2, _d: Vector2, _s: float, _c: Color, _p: int) -> void: shown.append(cue)
	events.cue_shown.connect(on_cue)
	lead.phases.step(0.3)
	check(shown.is_empty(), "its transition goes on")
	lead.phases.step(0.3)
	lead.phases.step(0.3)
	events.cue_shown.disconnect(on_cue)
	check_equal(shown, [CueBase.ENEMY_DEATH_CUE] as Array[StringName], "its done cue once, as it ends")
	lead.health.protect(0.0)
	Spawning.land(flow)
	for i in 60:
		lead.health.step(0.1)
	combat.call("hit", -1, lead, 10000.0)
	flow.step(0.01)
	check_equal(deaths, [true, false], "the boss falls as itself: its own death pays")
	check(paid.is_empty(), "never twice")
	check_equal(cleared, 1, "and the room is cleared")


func test_the_boss_falls_first_and_its_payoff_comes_with_its_partner() -> void:
	var lead: Actor = _lead()
	var id: int = lead.id
	combat.call("hit", -1, lead, 10000.0)
	flow.step(0.01)
	check(paid.is_empty() and cleared == 0, "it waits for the partner")
	check_equal(deaths, [true], "it falls as one whose payoff waits")
	var partner: Actor = _partner()
	partner.health.protect(0.0)
	for i in 10:
		partner.health.step(0.1)
	combat.call("hit", -1, partner, 10000.0)
	flow.step(0.01)
	check_equal(paid, [[id, lead_data]], "the boss's payoff, once")
	check_equal(cleared, 1, "the room is cleared")


## One blast on both: the first struck falls, the other is protected and comes to its last phase.
func test_one_blast_never_takes_both() -> void:
	var lead: Actor = _lead()
	var partner: Actor = _partner()
	combat.call("hit", -1, partner, 10000.0)
	combat.call("hit", -1, lead, 10000.0)
	check_equal(deaths, [true], "one of them fell")
	check(not lead.is_dying(), "the other stands")
	lead.phases.step(0.01)
	check_equal(lead.phases.current, 0, "and comes to its last phase")


func test_neither_ever_falls_into_a_pit() -> void:
	var lead: Actor = _lead()
	var partner: Actor = _partner()
	check(partner.never_falls() and lead.never_falls(), "not while both stand")
	combat.call("hit", -1, lead, 10000.0)
	check(partner.never_falls(), "nor the one left alone")


func test_the_registry_names_a_wrong_partner() -> void:
	check_equal(registry.call("validate_partners").size(), int((registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).coins > 0), "a foe that pays coins is no partner")
	var was: Array[StringName] = lead_data.partners
	lead_data.partners = [&"nobody_at_all"] as Array[StringName]
	check(String(registry.call("validate_partners")[0]).contains("nobody_at_all"), "one there is none of")
	lead_data.partners = was


## A snapshot taken in the middle of the merge goes on from there.
func test_a_snapshot_in_the_merge_goes_on() -> void:
	var tick: Node = root.get_node("Tick")
	combat.call("hit", -1, _partner(), 10000.0)
	flow.step(0.01)
	_lead().phases.step(0.01)
	var left: float = _lead().phases.done_left
	check(left > 0.0, "its merge goes on")
	var snapshot: Snapshot = Snapshot.take(tick.call("state_areas"), root)
	check_equal(snapshot.problems, PackedStringArray(), "the snapshot is whole")
	_lead().phases.step(0.4)
	check_equal(snapshot.restore(tick.call("state_areas"), root), PackedStringArray(), "restored without problems")
	check(is_equal_approx(_lead().phases.done_left, left), "with as much of it left")
	check(_lead().partners_fallen == 1 and _lead().partners.is_empty() and _lead().phases.current == 0, "alone, in its last phase")


func test_a_healthier_one_is_not_hurt_by_its_heal() -> void:
	var lead: Actor = _lead()
	combat.call("hit", -1, _partner(), 10000.0)
	lead.phases.step(0.01)
	check(is_equal_approx(lead.health.health, lead.health.max_health), "at full health it stays so")


func test_a_snapshot_keeps_who_stands_with_whom() -> void:
	var tick: Node = root.get_node("Tick")
	var snapshot: Snapshot = Snapshot.take(tick.call("state_areas"), root)
	check_equal(snapshot.problems, PackedStringArray(), "the snapshot is whole")
	combat.call("hit", -1, _partner(), 10000.0)
	flow.step(0.01)
	check_equal(snapshot.restore(tick.call("state_areas"), root), PackedStringArray(), "restored without problems")
	check_equal(flow.enemies_left(), 2, "both stand again")
	check_equal(_lead().partners, [_partner()] as Array[Actor], "and know each other")
	check_equal(_lead().partners_fallen, 0, "none fell")


## With an actor id free for the lead alone neither stands: a partner left out would be a fight half won.
func test_short_of_an_id_for_the_partner_neither_stands() -> void:
	var actors := root.get_node("Actors") as ActorsScript
	var held := PackedInt32Array()
	while actors.open_count() < ActorsScript.ACTORS - 1:
		held.append(actors.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY))
	var before: int = flow._enemies.size()
	check(flow._stand_enemy(flow.world, lead_data, Vector2(100.0, 100.0)) == null, "the lead does not stand")
	check_equal(flow._enemies.size(), before, "nor its partner")
	actors.close(held[0])
	check(flow._stand_enemy(flow.world, lead_data, Vector2(100.0, 100.0)) != null, "an id for each")
	check_equal(flow._enemies.size(), before + 2, "both stand")
	for at in range(1, held.size()):
		actors.close(held[at])
