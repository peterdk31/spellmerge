extends "res://tests/support/suite.gd"
## Combat's view (perf plan T4-10f, gameplay/combat/combat_view.gd): the statuses and the health
## the drawn frame reads.
##
## Attached (today) every answer is Combat's own, at once. Detached (as it will be with the tick on
## a thread of its own) every answer is the last hand-over's: Combat is changed with none (a status
## put on and one run out, a hit, a body gone) and the view, Feel's poll of the shown statuses and
## the dummy's reads still show the first state, then the second once it is handed over. A reader
## pointed back at Combat shows the second state too early here.

const ActorFixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const STEP: float = 0.0625

var _world: ActorFixture


func before_each() -> void:
	_world = ActorFixture.new(root)


func after_each() -> void:
	_world.free_all()


## A plain body Combat opens an actor for, with `health`.
func _plain(health: float = 40.0) -> Node2D:
	var body := own(Node2D.new()) as Node2D
	root.add_child(body)
	_world.combat.register_actor(body, health, 10.0)
	return body


## What the view answers about `who` (a node or an id), as one value to compare.
func _answers(view: CombatView, who: Variant) -> Array:
	var out: Array = [view.health_of(who)]
	for status in CombatScript.STATUSES:
		out.append(view.status_left(who, status))
		out.append(view.has_status(who, status))
	return out


func _combat_answers(who: Variant) -> Array:
	var combat: CombatScript = _world.combat
	var out: Array = [combat.health_of(who)]
	for status in CombatScript.STATUSES:
		out.append(combat.status_left(who, status))
		out.append(combat.has_status(who, status))
	return out


func test_attached_it_answers_as_combat_at_once() -> void:
	var combat: CombatScript = _world.combat
	var plain: Node2D = _plain()
	var kit: Actor = _world.actor(Vector2(60.0, 0.0), [&"health", &"hurtbox"])
	check(not combat.view.detached, "attached to begin with")
	combat.apply_status(0, plain, CombatScript.BURN, 3.0, 2.0)
	combat.apply_status(0, kit, CombatScript.CHILL, 2.0, 0.2)
	combat.hit(0, kit, 7.0)
	for who: Variant in [plain, kit, combat.actor_of(plain), kit.id, 9999, null]:
		check_equal(_answers(combat.view, who), _combat_answers(who), "the view answers as Combat about %s" % [who])
	check(combat.view.has_status(plain, CombatScript.BURN) and combat.view.health_of(kit) == 43.0, "and what was put on shows at once: %s" % [_answers(combat.view, kit)])


func test_detached_it_holds_the_last_hand_over() -> void:
	var combat: CombatScript = _world.combat
	var plain: Node2D = _plain()
	var gone: Node2D = _plain(12.0)
	var kit: Actor = _world.actor(Vector2(60.0, 0.0), [&"health", &"hurtbox"])
	var plain_id: int = combat.actor_of(plain)
	combat.apply_status(0, plain, CombatScript.BURN, 0.25, 2.0)
	combat.apply_status(0, kit, CombatScript.HEX, 3.0, 0.2)
	_world.table.detach_view()
	kit.write_view()
	combat.detach_view()
	var first: Dictionary = {}
	for who: Variant in [plain, gone, kit, plain_id, kit.id]:
		first[who] = _combat_answers(who)
		check_equal(_answers(combat.view, who), first[who], "detached, it holds Combat as it was about %s" % [who])
	# The second state, with no hand-over: the burn runs out, a chill is put on, hits land, a body goes.
	combat.apply_status(0, plain, CombatScript.CHILL, 5.0, 0.2)
	combat.apply_status(0, kit, CombatScript.BURN, 5.0, 1.0)
	combat.hit(0, plain, 9.0)
	combat.hit(0, kit, 11.0)
	for i in 8:
		combat.step(STEP)
	combat.unregister_actor(gone)
	check(not combat.has_status(plain, CombatScript.BURN) and combat.has_status(plain, CombatScript.CHILL) and combat.health_of(gone) == -1.0, "Combat itself is in its second state")
	for who: Variant in [plain, gone, kit, plain_id, kit.id]:
		check_equal(_answers(combat.view, who), first[who], "with no hand-over the view still answers the first state about %s" % [who])
		check(first[who] != _combat_answers(who), "which Combat no longer does about %s" % [who])
	# The kit body's health is its row's (`Actor.seen`), written with the bodies' rows.
	kit.write_view()
	combat.hand_view()
	for who: Variant in [plain, gone, kit, plain_id, kit.id]:
		check_equal(_answers(combat.view, who), _combat_answers(who), "handed over, it answers the second state about %s" % [who])
	# A body freed between hand-overs answers as one not registered, by its id too.
	plain.free()
	check_equal(combat.view.status_left(plain_id, CombatScript.CHILL), 0.0, "a freed body has no status")
	check_equal(combat.view.health_of(plain_id), -1.0, "nor health")
	combat.view.attach()
	check_equal(_answers(combat.view, kit), _combat_answers(kit), "attached again, it asks Combat")


func test_a_runs_start_and_a_restore_hand_over_at_once() -> void:
	var combat: CombatScript = _world.combat
	var plain: Node2D = _plain()
	combat.apply_status(0, plain, CombatScript.BURN, 3.0, 2.0)
	combat.detach_view()
	check(combat.view.has_status(plain, CombatScript.BURN), "the copy holds the burn")
	combat._status_left.fill(0.0)
	combat.rebuild_derived()
	check(not combat.view.has_status(plain, CombatScript.BURN), "a restore hands the rows over at once")
	combat.apply_status(0, plain, CombatScript.HEX, 3.0, 0.2)
	combat.hand_view()
	combat.begin_run()
	check(combat.view != null and combat.view.detached, "a run's start keeps the view, detached")
	check_equal(_answers(combat.view, plain), _combat_answers(plain), "and hands the fresh rows over at once")
	check_equal(combat.view.health_of(plain), -1.0, "nobody is registered")


## The Tick calls the hand-over at each tick's end (`SimArea.hands_views`; the place itself is
## tests/core/test_tick.gd's).
func test_combat_joins_the_tick_with_its_hand_over() -> void:
	var area := SimArea.new(&"Combat", _world.combat)
	check(not area.hand_views.is_valid(), "an area hands nothing over until it says so")
	check(FileAccess.get_file_as_string("res://gameplay/combat/combat.gd").contains(".hands_views(hand_view)"), "Combat joins the Tick with `hands_views(hand_view)`")


## Feel's poll of the shown statuses reads the view: a status that ran out in Combat still shows
## until the hand-over, and a moment (`status_applied`, read as it is sent) reads Combat itself.
func test_feels_poll_reads_the_view() -> void:
	var combat: CombatScript = _world.combat
	var feel := own(FeelScript.new()) as FeelScript
	feel.events = _world.bus
	feel.combat = combat
	feel.actors = _world.table
	feel.registry = _world.registry
	feel.drive_engine = false
	feel.preset = FeelPresetScript.new()
	root.add_child(feel)
	var enemy := own(Node2D.new()) as Node2D
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = preload("res://art/vfx/hit_spark.svg")
	enemy.add_child(sprite)
	root.add_child(enemy)
	combat.register_actor(enemy, 100.0, 10.0)
	combat.detach_view()
	# The moment reads Combat as the event is sent, whatever the stale copy holds (no burn).
	combat.apply_status(0, enemy, CombatScript.BURN, 0.25, 2.0)
	feel.step(STEP)
	check_equal(feel.live_statuses(), 1, "the status is shown from its moment, read of Combat")
	combat.hand_view()
	for i in 8:
		combat.step(STEP)
	check(not combat.has_status(enemy, CombatScript.BURN), "the burn ran out in Combat")
	for i in 12:
		feel.step(STEP)
	check_equal(feel.live_statuses(), 1, "with no hand-over Feel still shows it")
	combat.hand_view()
	for i in 12:
		feel.step(STEP)
	check_equal(feel.live_statuses(), 0, "handed over, the poll ends it")
