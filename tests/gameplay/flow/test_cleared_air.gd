extends "res://tests/support/suite.gd"
## What foes leave in the air as nobody is left to fight (`ClearedAir`), on the real autoloads: a won room's shots are
## gone in the tick it is won and told to the drawing to break, a boss's as it falls, once, and by its own way; never
## as a foe falls while others stand, and never a wizard's shot, one turned back, or one of a caster still in play.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
## The boss's: a room is pinned once, with the filling it is first pinned with.
const LAIR_ROOM: RoomBase = preload("res://content/rooms/crypt/arena_02.tres")
const LEAD_ID: StringName = &"test_cleared_air_lead"
const LAIR: StringName = &"test_cleared_air_lair"
const FAR: float = 8.0

var flow: FlowScript
var input: Node
var combat: Node
var registry: Node
var spells: SpellsScript
var shots: ManagerScript
var was_run: StringName


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	combat = root.get_node("Combat")
	registry = root.get_node("Registry")
	spells = root.get_node("Spells") as SpellsScript
	shots = root.get_node("Projectiles") as ManagerScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	was_run = flow.run_id_to_play
	if registry.call("get_resource", &"bosses", LEAD_ID) == null:
		var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
		data.id = LEAD_ID
		data.boss = true
		data.biomes = [LAIR] as Array[StringName]
		data.partners = [&"ember_imp"] as Array[StringName]
		registry.call("add", &"bosses", data)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = was_run
	input.leave(0)
	shots.clear()
	shots.breaks.clear()
	await commands_applied()


## A run of the one room, filled with `fill`, its foes standing.
func _play(biome: StringName, fill: StringName) -> void:
	flow.run_id_to_play = PinnedRun.pin(registry, LAIR_ROOM if biome == LAIR else ARENA, biome, fill)
	input.add_virtual_device(0)
	EventBus.of(root).emit_signal("play_requested", 0)
	Spawning.land(flow)
	shots.breaks.clear()


## A shot of `actor`'s first staff at `at`, which strikes nobody here (no post stands in the room); the slot.
func _shot(actor: int, at: Vector2) -> int:
	return shots.spawn(actor, at, Vector2(FAR, 0.0), 5.0, 3.0, ManagerScript.LAYER_POST, 0, spells.current_tag(actor, 0))


func _fell(foe: Actor) -> void:
	foe.health.protect(0.0)
	for i in 10:
		foe.health.step(0.1)
	combat.call("hit", -1, foe, 100000.0)


func _foes() -> Array[Actor]:
	var found: Array[Actor] = []
	for foe: Node in flow._enemies:
		found.append(foe as Actor)
	return found


func test_a_won_room_s_shots_are_gone_and_break() -> void:
	_play(&"", RoomKind.FILL_ENEMIES)
	var foes: Array[Actor] = _foes()
	check(foes.size() >= 2, "several foes (%d)" % foes.size())
	var mine: Array[int] = []
	for foe: Actor in foes:
		mine.append(_shot(foe.id, foe.place()))
	var wizard: Actor = flow.get_wizard(0) as Actor
	var players: int = _shot(wizard.id, wizard.place())
	var turned: int = _shot(foes[0].id, foes[0].place())
	shots.deflect_shot(turned, wizard.id, Vector2.ZERO, spells.current_tag(wizard.id, 0))
	var last: Vector2 = foes[-1].place()
	for n in foes.size() - 1:
		_fell(foes[n])
		flow.step(0.01)
	check(mine.all(func(slot: int) -> bool: return shots.is_alive(slot)), "while one fights on, every shot flies on")
	check_equal(shots.breaks.rows, 0, "and none breaks")
	_fell(foes[-1])
	check(shots.is_alive(mine[-1]), "it flies on until the room is won")
	# The room is won in the same tick, before the fallen's ids are closed.
	flow.step(0.01)
	check(not mine.any(func(slot: int) -> bool: return shots.is_alive(slot)), "the room is won: they are gone")
	check(shots.is_alive(players) and shots.is_alive(turned), "the wizard's own and the one turned back fly on")
	check_equal(shots.breaks.rows, foes.size(), "each is told to break, once")
	check(shots.breaks.how.all(func(how: ShotShatter) -> bool: return how == ClearedAir.ROOM), "as a room's")
	check(shots.breaks.origin.count(last) == foes.size(), "outwards from where the last fell")


func test_a_boss_s_break_as_the_last_of_its_partners_falls_and_only_once() -> void:
	_play(LAIR, RoomKind.FILL_BOSS)
	var foes: Array[Actor] = _foes()
	check_equal(foes.size(), 2, "a boss and its partner")
	for order in 2:
		_shot(foes[order].id, foes[order].place())
	_fell(foes[0])
	flow.step(0.01)
	check_equal(shots.breaks.rows, 0, "one of them fell: the fight goes on")
	_fell(foes[1])
	check_equal(shots.breaks.rows, 1, "the last one's break in that very tick")
	check(shots.breaks.how.all(func(how: ShotShatter) -> bool: return how == ClearedAir.BOSS), "as a boss's")
	await process_frame
	shots.breaks.clear()
	flow.step(0.01)
	check_equal(shots.breaks.rows, 1, "and its partner's, still in the air, as the room is won")
	check(shots.breaks.how.all(func(how: ShotShatter) -> bool: return how == ClearedAir.BOSS), "all as a boss's: one breaking, one sound")
	shots.breaks.clear()
	flow.step(0.01)
	check_equal(shots.breaks.rows, 0, "none twice")


func test_only_what_the_gone_left_in_the_room_goes() -> void:
	_play(&"", RoomKind.FILL_ENEMIES)
	var foes: Array[Actor] = _foes()
	var standing: int = _shot(foes[0].id, foes[0].place())
	var gone: int = _shot(foes[1].id, foes[1].place())
	var beyond: int = _shot(foes[1].id, foes[1].place() + Vector2(200.0, 0.0))
	_fell(foes[1])
	spells.clear_left(Rect2(foes[0].place(), Vector2.ZERO).expand(shots.get_position_of(gone)).grow(4.0), PackedInt32Array([foes[1].id]))
	check(shots.is_alive(standing), "a foe that stands (one of another room) keeps its own")
	check(not shots.is_alive(gone), "the fallen one's is gone")
	check_equal(shots.breaks.rows, 0, "with no shatter none is seen to break")
	check(shots.is_alive(beyond), "one outside the room flies on")
	spells.clear_left(Rect2(-5000.0, -5000.0, 10000.0, 10000.0), PackedInt32Array([foes[0].id]))
	check(shots.is_alive(beyond), "and so does one of a body gone that did not fall there (a wizard's who left)")


## Who fell in a room, and how it breaks, is state: a game resumed in between breaks the same.
func test_who_fell_is_in_a_snapshot() -> void:
	_play(&"", RoomKind.FILL_ENEMIES)
	var foe: Actor = _foes()[0]
	var id: int = foe.id
	_fell(foe)
	flow.room_answers.breaks[0] = ClearedAir.BOSS
	await process_frame
	var areas: Dictionary = root.get_node("Tick").call("state_areas")
	var snapshot := Snapshot.take(areas, root)
	flow.room_answers.clear()
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "written back whole")
	check(flow.room_answers.fallen[0].has(id) and flow.room_answers.breaks[0] == ClearedAir.BOSS, "with who fell, and how it breaks")


## A spell that waits to leave where the fallen stood (a payload's next shots) never leaves; a standing one's does.
func test_what_waits_to_leave_is_dropped() -> void:
	_play(&"", RoomKind.FILL_ENEMIES)
	var foes: Array[Actor] = _foes()
	for foe: Actor in [foes[0], foes[1]] as Array[Actor]:
		var launch := SpellsScript.PendingLaunch.new()
		launch.actor = foe.id
		launch.generation = SpellTag.generation_of(spells.current_tag(foe.id, 0))
		launch.origin = foe.place()
		launch.due = INF
		spells._job_fires._pending.append(launch)
	_fell(foes[1])
	spells.clear_left(Rect2(-5000.0, -5000.0, 10000.0, 10000.0), PackedInt32Array([foes[1].id]))
	var left: Array = spells._job_fires._pending.filter(func(launch: SpellsScript.PendingLaunch) -> bool: return launch.due == INF)
	check(left.size() == 1 and left[0].actor == foes[0].id, "only the standing one's still waits (%d)" % left.size())
	spells._job_fires._drop_pending(func(launch: SpellsScript.PendingLaunch) -> bool: return launch.due == INF)


## A shot whose caster's id is another body's by now is still the gone one's; the other's own is not.
func test_an_id_taken_again_keeps_the_new_one_s_shots() -> void:
	_play(&"", RoomKind.FILL_ENEMIES)
	var foe: Actor = _foes()[0]
	var old: int = _shot(foe.id, foe.place())
	spells.open_caster(foe.id)
	foe.caster.rebuild()
	var new: int = _shot(foe.id, foe.place())
	check(shots.is_alive(old) and spells.cast_by_open(spells.current_tag(foe.id, 0)), "both fly, and the id is open again")
	spells.clear_left(Rect2(-5000.0, -5000.0, 10000.0, 10000.0), PackedInt32Array([foe.id]))
	check(not shots.is_alive(old) and shots.is_alive(new), "the gone one's ends, the new one's flies on")


func test_the_defaults_are_sound() -> void:
	for how: ShotShatter in [ClearedAir.ROOM, ClearedAir.BOSS]:
		check(how.problems().is_empty() and how.sound != &"", "%s" % [how.problems()])
	check(ClearedAir.ROOM.hold + ClearedAir.ROOM.spread < 0.5, "a room's holds nobody up")
	check(ClearedAir.BOSS.spread > ClearedAir.ROOM.spread, "a boss's is slower")
	var own_way := ShotShatter.new()
	var data := EnemyBase.new()
	check_equal(ClearedAir.of_boss(data), ClearedAir.BOSS, "a boss that says nothing breaks as any")
	data.shatter = own_way
	check_equal(ClearedAir.of_boss(data), own_way, "one that does, its own way")
