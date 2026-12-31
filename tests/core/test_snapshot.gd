extends "res://tests/support/suite.gd"
## Snapshots (online-ready N10, core/sim/snapshot.gd): a scripted scene (tests/core/sim_scenes.gd)
## snapshotted at a tick and restored into a fresh world of the same kind plays on with the same
## hashes in every area at every tick as the scene it was taken from. A member wrongly in DERIVED
## (state that is not saved) parts the two, and the desync report names it.
##
## Each scene takes seconds: the runner plays them in processes of their own (tests/support/suite.gd):
# unit-test-shards: 2

const SnapshotSame := preload("res://tests/support/snapshot_same.gd")
const SimScenes := preload("res://tests/core/sim_scenes.gd")
const ContentFight := preload("res://tests/core/content_fight.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const TotemCard := preload("res://content/spells/modifiers/totem/totem.tres")
const PoolCard := preload("res://content/spells/carriers/pool/pool.tres")
const BoltCard := preload("res://content/spells/carriers/bolt/bolt.tres")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const WallClock := preload("res://tests/support/wall_clock.gd")

## Ticks played before the snapshot, and after it.
## A restore across into a world that laid another biome (`test_a_twelve_room_biome_costs_the_snapshot_its_map`):
## its runs (the fastest counts), what one usually costs in GDScript references (`WallClock`) on a
## quiet machine (2026-11-20, a 4-core container), and the slack over that, so a 2x slowdown fails
## on any machine, loaded or not.
const ACROSS_RUNS: int = 3
const ACROSS_USUAL: float = 6.0
const ACROSS_SLACK: float = 1.5
const BEFORE: int = 70
## Ticks the leap scene plays before its snapshot: its wizard in the air, its presses made.
const LEAP_BEFORE: int = 16
## Steps into the burrow scene: under the ground, and digging in.
const BURROW_BEFORE: int = 10
const BURROW_DIGGING: int = 2
const AFTER: int = 80
## Ticks a totem fight plays after its snapshot: past several totems' ends and new ones.
const TOTEM_AFTER: int = 240
## Between the storm's casts (at 0, 0.2 and 0.5 s).
const STORM_EARLY: int = 20
## Where a body is marked, for so many steps of so long (`_mark_body`).
const MARK_AT: Vector2 = Vector2(300.0, 200.0)
const MARK_STEPS: int = 6
const MARK_STEP: float = 1.0 / 60.0


func test_a_staffed_fight_restored_plays_on_the_same() -> void:
	_check_restored(&"fight", BEFORE)


func test_a_fight_restored_at_its_start_plays_on_the_same() -> void:
	_check_restored(&"fight", 1)


## Before the storm's last casts (its stage casts them on its own clock, the scene's input, which
## the restored stage takes on), and after them.
func test_a_spell_storm_restored_plays_on_the_same() -> void:
	_check_restored(&"storm", STORM_EARLY)
	_check_restored(&"storm", BEFORE)


## A wizard in the air (the `leap` scene: a slowed Leap with a Timer on it) with a press of two
## staffs and its timer's payload waiting for the landing (a body in the air casts nothing until it
## lands; the owner, 2026-12-01): what waits is state, so the restored scene lands, makes them and
## jumps again as the played one does.
func test_a_leap_restored_in_the_air_with_casts_waiting_plays_on_the_same() -> void:
	var played := SimScenes.new(root, &"leap")
	for i in LEAP_BEFORE:
		played.step()
	var wizard: Actor = played._fight.players[0]
	check(wizard.is_airborne(), "the wizard is in the air at the snapshot")
	check(wizard.caster.is_waiting(1) and wizard.caster.is_waiting(2), "a press of two staffs waits for the landing")
	var payloads: int = 0
	for launch: SpellRuntime.PendingLaunch in played._fight.spells._pending:
		payloads += int(launch.landing)
	check(payloads > 0, "and its timer's payload")
	var snapshot := SnapshotSame.take(played.areas(), played.world())
	var restored := SimScenes.new(root, &"leap")
	_check_problems(&"leap", restored.restore(snapshot, played))
	var again: Actor = restored._fight.players[0]
	check(again.is_airborne() and restored._fight.actors.in_air(again.id), "restored, its row says it is in the air")
	check(again.caster.is_waiting(1) and again.caster.is_waiting(2), "and its presses wait")
	var kept: int = 0
	for launch: SpellRuntime.PendingLaunch in restored._fight.spells._pending:
		kept += int(launch.landing)
	check_equal(kept, payloads, "and its timer's payloads")
	var casts: Array[int] = []
	again.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void: casts.append(at))
	for i in AFTER:
		restored.step()
	check_equal(casts, [1, 2] as Array[int], "they are made after the landing, in the order asked")
	played.free_all()
	restored.free_all()
	_check_restored(&"leap", LEAP_BEFORE)


## A wizard under the ground (the `burrow` scene), its button held and its timer's payload waiting: restored it is under there, goes
## on, and comes up where and when the played one does; and again as it digs in.
func test_a_burrow_restored_under_the_ground_plays_on_the_same() -> void:
	var played := SimScenes.new(root, &"burrow")
	for i in BURROW_BEFORE:
		played.step()
	var wizard: Actor = played._fight.players[0]
	check(wizard.is_gone() and wizard.fade.tunnel.held, "under the ground at the snapshot, its button held")
	var restored := SimScenes.new(root, &"burrow")
	_check_problems(&"burrow", restored.restore(Snapshot.take(played.areas(), played.world()), played))
	var again: Actor = restored._fight.players[0]
	check(again.is_gone() and again.fade.tunnel.tags == wizard.fade.tunnel.tags, "restored, it is under for the same card")
	for i in AFTER:
		played.step()
		restored.step()
		check(again.is_gone() == wizard.is_gone() and again.place() == wizard.place(), "step %d: %s, %s" % [i, wizard.place(), again.place()])
	played.free_all()
	restored.free_all()
	_check_restored(&"burrow", BURROW_BEFORE)
	_check_restored(&"burrow", BURROW_DIGGING)


## A possession under way: the enemy's controller drives one wizard and a puppet added in play
## drives the other (a node no scene makes, and controllers pointed at in another body).
## One part of a world, for the unit tests below.
class Item:
	extends RefCounted
	var n: int = 0
	var tags: Array[StringName] = []

	## Idle while it holds nothing (`StateWalk`'s idle objects).
	func idle() -> bool:
		return n == 0 and tags.is_empty()


## Made in code: state like any object, not content.
class Data:
	extends Resource
	var v: int = 0


class Holder:
	extends RefCounted
	const SPARES: Array[StringName] = [&"spares"]
	var order: Dictionary[StringName, int] = {}
	var items: Array[Item] = []
	var first: Item = null
	var again: Item = null
	var waiting: Item = Item.new()
	var nested: Array = []
	var numbers: PackedFloat32Array = PackedFloat32Array()
	var names: Array[StringName] = []
	var spares: Array[Item] = []
	var data: Data = Data.new()


## The pieces of a snapshot, without a game: values copied, arrays and dictionaries with their
## types and their order, an object met twice one object, an idle object fresh, a spare list its
## size, a resource made in code copied; restored into the same holder twice and into a new one.
func test_a_snapshot_restores_plain_objects() -> void:
	var holder := Holder.new()
	for key: StringName in [&"b", &"a", &"c"]:
		holder.order[key] = holder.order.size()
	var item := Item.new()
	item.n = 3
	item.tags = [&"x"]
	holder.items = [item, Item.new()]
	holder.first = item
	holder.again = item
	holder.nested = [[1, 2], {"k": item}]
	holder.numbers = PackedFloat32Array([1.5, 2.5])
	holder.names = [&"p", &"q"]
	holder.spares = [Item.new(), Item.new(), Item.new()]
	holder.data.v = 7
	var snapshot := Snapshot.take({"holder": holder})
	_check_problems(&"plain", snapshot.problems)
	for target: Holder in [holder, holder, Holder.new()]:
		# What happens after the snapshot, undone by it.
		holder.order.erase(&"b")
		holder.order[&"b"] = 9
		item.n = 99
		holder.again = Item.new()
		holder.numbers[0] = -1.0
		holder.names.append(&"r")
		holder.spares.clear()
		holder.data.v = 8
		holder.waiting.n = 5
		check_equal(snapshot.restore({"holder": target}).size(), 0, "restored without problems")
		check_equal(target.order.keys(), [&"b", &"a", &"c"], "a dictionary keeps the order it was filled in")
		check_equal(target.order.get_typed_key_builtin(), TYPE_STRING_NAME, "and its type")
		check_equal(target.first.n, 3, "an object's members")
		check(target.first == target.again, "an object met twice is one object")
		check(target.items[0] == target.first, "in an array too")
		check(target.items.get_typed_script() == Item, "an array keeps its type")
		check(target.nested[1]["k"] == target.first, "and inside untyped arrays and dictionaries")
		check_equal(target.nested[0], [1, 2], "plain values")
		check_equal(target.numbers, PackedFloat32Array([1.5, 2.5]), "a packed array")
		check_equal(target.names, [&"p", &"q"] as Array[StringName], "a typed array of values")
		check_equal(target.waiting.n, 0, "an idle object comes back fresh")
		check_equal(target.spares.size(), 3, "a spare list comes back at its size")
		check_equal(target.data.v, 7, "a resource made in code is state, copied")
	check(snapshot.restore({"holder": holder}).is_empty() and holder.data.v == 7, "the snapshot itself never changed")


## An object that makes nodes from its state (`restore_nodes`), holding another that does too; the
## calls go to one list both share (not state).
class Maker:
	extends RefCounted
	const DERIVED: Array[StringName] = [&"calls"]
	var label: String = ""
	var inner: Maker = null
	var calls: Array[String] = []

	func restore_nodes() -> void:
		calls.append(label)


## `restore_nodes()` of every object restored that has one, the outermost first: a holder sets up
## what it holds before that one makes its nodes (core/sim/snapshot.gd, step 4).
func test_restore_nodes_runs_outermost_first() -> void:
	var outer := Maker.new()
	outer.label = "outer"
	outer.inner = Maker.new()
	outer.inner.label = "inner"
	var calls: Array[String] = []
	outer.calls = calls
	outer.inner.calls = calls
	var snapshot := Snapshot.take({"maker": outer})
	_check_problems(&"makers", snapshot.problems)
	check_equal(snapshot.restore({"maker": outer}).size(), 0, "restored without problems")
	check_equal(calls, ["outer", "inner"] as Array[String], "the holder first, then what it holds")


## Restored into a plain fight (no possession, no puppet), so both are made again.
func test_a_possessed_fight_restored_plays_on_the_same() -> void:
	_check_restored(&"possessed", BEFORE, &"fight")
	var played := SimScenes.new(root, &"possessed")
	for i in BEFORE:
		played.step()
	var snapshot := SnapshotSame.take(played.areas(), played.world())
	var restored := SimScenes.new(root, &"fight")
	_check_problems(&"possessed", restored.restore(snapshot, played))
	var areas: Dictionary = restored.areas()
	var first: Actor = areas["actor 0"]
	var second: Actor = areas["actor 1"]
	var enemy: Actor = areas["actor 2"]
	var puppet: Node = second.get_node_or_null(^"Puppet")
	check(puppet is PuppetController, "the puppet added in play is made again")
	check(second.controller == puppet, "the puppet drives the second wizard")
	check(first.controller == enemy.home_controller, "the enemy's controller drives the first wizard")
	check(first.possessed_by != null and enemy.home_controller.possessions.has(first.possessed_by), "the possession is one object, held by its target and its driver")
	played.free_all()
	restored.free_all()


## Enemies that hover and fade away to elsewhere (graveyard GY13), taken at every stage of a fade: the
## `FadeAway` their data adds in play is made again, and each goes on to the same place.
func test_enemies_fading_away_restored_play_on_the_same() -> void:
	var stages: Dictionary = {}
	var played := SimScenes.new(root, &"fading")
	var at: Array[int] = []
	for i in 80:
		var fresh: bool = false
		for body: Variant in played.areas().values():
			if body is Actor and body.fade != null and not stages.has(body.fade.stage):
				stages[body.fade.stage] = true
				fresh = true
		if fresh:
			at.append(i)
		played.step()
	played.free_all()
	check_equal(stages.size(), 4, "every stage is met: %s" % [stages.keys()])
	for before in at:
		_check_restored(&"fading", before + 2)


func test_enemies_fading_away_rolled_back_play_on_the_same() -> void:
	_check_rolled_back(&"fading", 30)


## Three wizards in a hover for a while (the owner, 2026-12-22), taken in it, as the one comes down off the
## prop it ended over, as the next falls, and as the third is gone and falls out of its vanish.
func test_hovers_restored_play_on_the_same() -> void:
	var stages: Dictionary = {}
	var played := SimScenes.new(root, &"uses")
	for i in 70:
		var bodies: Array[Actor] = played._fight.players
		for body: int in bodies.size():
			var met: String = "%d: hovers %s, settles %s, falls %s, fades %d" % [body, bodies[body].hovers(), bodies[body].mover.settling, bodies[body].is_falling(), bodies[body].fade.stage]
			if not stages.has(met):
				stages[met] = i
		played.step()
	played.free_all()
	check(stages.has("0: hovers false, settles true, falls false, fades 0") and stages.has("1: hovers false, settles false, falls true, fades 0") and stages.has("2: hovers true, settles false, falls false, fades 2") and stages.has("2: hovers false, settles false, falls true, fades 3"), "every stage is met: %s" % [stages])
	for before: int in stages.values():
		_check_restored(&"uses", before + 1)


func test_hovers_rolled_back_play_on_the_same() -> void:
	_check_rolled_back(&"uses", 12)


## A fight with sheep in it (the Polymorph card), taken right as one turns (its hand not emptied yet), as sheep,
## and guarded after: as a machine that joins then would have it.
func test_sheep_restored_play_on_the_same() -> void:
	for before: int in [7, 13, 25, 70]:
		_check_restored(&"sheep", before)
	var played := SimScenes.new(root, &"sheep")
	for i in 25:
		played.step()
	var restored := SimScenes.new(root, &"fight")
	_check_problems(&"sheep", restored.restore(Snapshot.take(played.areas(), played.world()), played))
	for key: String in ["actor 0", "actor 2"]:
		var was: Actor = played.areas()[key]
		var now: Actor = restored.areas()[key]
		check(was.is_polymorphed() and now.is_polymorphed(), "%s: a sheep in both" % key)
		check_equal(now.polymorph.left, was.polymorph.left, "%s: for as long" % key)
	played.free_all()
	restored.free_all()


func test_sheep_rolled_back_play_on_the_same() -> void:
	_check_rolled_back(&"sheep", 10)


## Who came through a portal last is dead and gone when somebody joins: the game played on and the one restored are the
## same game, and say so (two machines were told they had parted).
func test_a_portals_last_guest_gone_at_the_snapshot_is_no_parting() -> void:
	var played := SimScenes.new(root, &"fight")
	for i in BEFORE:
		played.step()
	var gone := Node2D.new()
	(played._fight.spells._carriers[&"portal"] as CarrierPortal)._rest(gone, 1000.0)
	gone.free()
	var restored := SimScenes.new(root, &"fight")
	_check_problems(&"fight", restored.restore(SnapshotSame.take(played.areas(), played.world()), played))
	check_equal(SimHash.areas(restored.areas()), SimHash.areas(played.areas()), "every area's hash")
	played.free_all()
	restored.free_all()


## The same world restored to an earlier tick (rollback, later) plays on as it did from there,
## twice from one snapshot; the fight after an enemy died since (made again from its scene) and an
## imp joined (freed).
func test_a_fight_rolled_back_plays_on_the_same() -> void:
	_check_rolled_back(&"fight")


## The storm rolled back: shots, carriers and the stage's imps of another timeline.
func test_a_storm_rolled_back_plays_on_the_same() -> void:
	_check_rolled_back(&"storm")


## Play `scene` for `before` ticks, snapshot it, play on, and restore the snapshot into the same
## world twice (the fight disturbed first): each time it plays on as the first time did.
func _check_rolled_back(scene: StringName, before: int = BEFORE) -> void:
	var played := SimScenes.new(root, scene)
	for i in before:
		played.step()
	var snapshot := SnapshotSame.take(played.areas(), played.world())
	_check_problems(scene, snapshot.problems)
	var input := _input_of(played)
	var first := Desync.new()
	for i in AFTER:
		played.step()
		first.capture(played.areas())
	for again in 2:
		played.disturb()
		_check_problems(scene, played.restore(snapshot, input))
		var names: Array = played.areas().keys()
		var taken: Array = snapshot.areas.keys()
		names.sort()
		taken.sort()
		check_equal(names, taken, "%s rolled back (%d): its bodies are the snapshot's" % [scene, again])
		var later := Desync.new()
		for i in AFTER:
			played.step()
			later.capture(played.areas())
		check_equal(Desync.first_parting(first, later), -1, "%s rolled back (%d) plays on as it did" % [scene, again])
	played.free_all()


## A scene of the same kind, standing in for `played`'s input at this tick (the stage's casts to
## come), as `restore` takes it.
func _input_of(played: SimScenes) -> Object:
	return played.input_copy()


## Play `scene` for `before` ticks, snapshot it, then play it on and, beside it, a fresh scene
## restored from the snapshot; the two agree at the snapshot's tick and every tick after.
func _check_restored(scene: StringName, before: int, fresh_as: StringName = &"") -> void:
	var tick: int = _parting(scene, before, -1, fresh_as)
	if tick == -1:
		return
	# Again, keeping the parting tick's leaves, so the report names the members.
	var a := Desync.new(tick)
	var b := Desync.new(tick)
	_parting(scene, before, tick, fresh_as, a, b)
	check(false, "%s restored at tick %d: %s" % [scene, before, Desync.compare(a, b)])


## The first tick (0 = right after the restore) the played scene and the restored one part, or -1.
## The restored scene is made as `fresh_as` (the same scene when empty), then plays as `scene`.
func _parting(scene: StringName, before: int, keep: int, fresh_as: StringName = &"", a: Desync = null, b: Desync = null) -> int:
	var played := SimScenes.new(root, scene)
	for i in before:
		played.step()
	var snapshot := SnapshotSame.take(played.areas(), played.world())
	if keep == -1:
		_check_problems(scene, snapshot.problems)
	var restored := SimScenes.new(root, fresh_as if fresh_as != &"" else scene)
	restored.name = scene
	var problems: PackedStringArray = restored.restore(snapshot, played)
	if keep == -1:
		_check_problems(scene, problems)
	var first: Desync = a if a != null else Desync.new()
	var second: Desync = b if b != null else Desync.new()
	first.capture(played.areas())
	second.capture(restored.areas())
	for i in AFTER:
		played.step()
		restored.step()
		first.capture(played.areas())
		second.capture(restored.areas())
	played.free_all()
	restored.free_all()
	return Desync.first_parting(first, second)


func _check_problems(scene: StringName, problems: PackedStringArray) -> void:
	for problem in problems:
		check(false, "%s: %s" % [scene, problem])


## A totem restored is a whole totem (online-ready N10b): Entities builds its totems in code and
## pools them, so the snapshot asks it to make one again (`remake_body`): its components and mind,
## off the Tick (Entities steps it), its row's again, and its owner's look copied onto it.
func test_a_totem_restored_is_made_again_by_entities() -> void:
	var played := ContentFight.new(root, ContentFight.CARD, TotemCard)
	var at: int = -1
	for i in 240:
		played.step()
		if played.entities.count(EntitiesScript.TOTEM) > 0:
			at = i
			break
	check(at >= 0, "the totem card made a totem")
	var snapshot := SnapshotSame.take(played.areas(), played.world)
	_check_problems(&"totem", snapshot.problems)
	played.free_all()
	var restored := ContentFight.new(root, ContentFight.CARD, TotemCard)
	_check_problems(&"totem", restored.restore(snapshot, at))
	var totem: Actor = null
	for child: Node in restored.entities.get_children():
		if child is Actor:
			totem = child as Actor
	check(totem != null, "the totem is made again under Entities")
	if totem == null:
		restored.free_all()
		return
	check(restored.entities.body_of_kind(&"totem", totem.belongs_to) == totem, "its row holds it again")
	check(totem.health != null and totem.get_node_or_null(^"Hurtbox") is Hurtbox and totem.get_node_or_null(^"Mover") is Mover and totem.get_node_or_null(^"Caster") is Caster, "it has its components")
	check(totem.get_node_or_null(^"Mind") is AimController and totem.controller == totem.get_node(^"Mind"), "its mind drives it")
	check(not totem.ticking, "Entities steps it, not the Tick")
	var look: CopyLook = totem.get_node_or_null(^"Look") as CopyLook
	check(look != null and look.sprite.texture != null, "it looks like its owner again")
	restored.free_all()


## A totem fight rolled back into the same world plays on as it did, twice from one snapshot
## (online-ready N10b): after the snapshot totems end and rows hold new ones, which may take the actor
## ids of the snapshot's totems (ids are handed out again), so a body built in code is matched by its
## name (its row) as well as its id, and each totem is made new, with nothing of an earlier one.
func test_a_totem_fight_rolled_back_plays_on_the_same() -> void:
	var fight := ContentFight.new(root, ContentFight.CARD, TotemCard)
	var at: int = -1
	for i in 240:
		fight.step()
		if fight.entities.count(EntitiesScript.TOTEM) > 0:
			at = i
			break
	check(at >= 0, "the totem card made a totem")
	var snapshot := SnapshotSame.take(fight.areas(), fight.world)
	_check_problems(&"totem", snapshot.problems)
	var first := Desync.new()
	for i in TOTEM_AFTER:
		fight.step()
		first.capture(fight.areas())
	for again in 2:
		_check_problems(&"totem", fight.restore(snapshot, at))
		var later := Desync.new()
		for i in TOTEM_AFTER:
			fight.step()
			later.capture(fight.areas())
		check_equal(Desync.first_parting(first, later), -1, "the totem fight rolled back (%d) plays on as it did" % again)
	fight.free_all()


## A totem whose actor id another row's totem took after the snapshot (ids are handed out again)
## comes back as its own row's when the world is rolled back (online-ready N10b): a body built in
## code is matched by its name as well as its id, so the other row's is freed and this one made again.
func test_a_rolled_back_totem_is_its_rows_though_its_id_was_taken() -> void:
	var fight := ContentFight.new(root, ContentFight.CARD, BoltCard)
	var wizard: Actor = fight.fight.players[0]
	var enemy: Actor = fight.fight.enemies[0]
	var bus: EventBus = fight.fight.bus
	bus.emit_signal(&"entity_spawn_requested", wizard.id, EntitiesScript.TOTEM, Vector2(20.0, 0.0), 6.0, 1)
	var own: Actor = fight.entities.body_of_kind(&"totem", wizard.id)
	check(own != null, "the wizard's totem is made")
	if own == null:
		fight.free_all()
		return
	var own_name: StringName = own.name
	var own_id: int = own.id
	var snapshot := SnapshotSame.take(fight.areas(), fight.world)
	bus.emit_signal(&"entity_end_requested", wizard.id, 1)
	bus.emit_signal(&"entity_spawn_requested", enemy.id, EntitiesScript.TOTEM, Vector2(150.0, 40.0), 6.0, 2)
	var other: Actor = fight.entities.body_of_kind(&"totem", enemy.id)
	check(other != null and other.id == own_id and other.name != own_name, "the enemy's totem takes the ended totem's id in another row")
	_check_problems(&"totem", fight.restore(snapshot, 0))
	var back: Actor = fight.entities.body_of_kind(&"totem", wizard.id)
	check(back != null and back.is_inside_tree() and back.name == own_name and back.id == own_id, "the wizard's totem is back in its own row")
	check(fight.entities.body_of_kind(&"totem", enemy.id) == null, "the enemy's totem is gone")
	check_equal(fight.entities.count(EntitiesScript.TOTEM), 1, "one totem")
	fight.free_all()


## Regression (2026-12-30): a run's start set the stamps of the shots' hit memory (`_mark_stamp`,
## state) back to 0 but left the last run's marks (`_target_mark`, DERIVED). As the new run's stamps
## came to an old mark, a shot took a body it had never hit as already hit and passed it by, where
## the same run in a fresh game, or restored from a snapshot, hit it.
func test_a_run_after_another_hits_as_a_fresh_games() -> void:
	for native: bool in [true, false] as Array[bool]:
		var fresh: ProjectileManagerScript = _marking_manager(native)
		var used: ProjectileManagerScript = _marking_manager(native)
		# A piercing shot on a body for some steps marks it at each.
		_mark_body(used)
		check(used.spawn(0, MARK_AT, Vector2.ZERO, 1.0, 4.0, ProjectileManagerScript.LAYER_ENEMY, 3) >= 0, "a shot stands on the body")
		for i in MARK_STEPS:
			used.step(MARK_STEP)
		check(used._mark_stamp >= MARK_STEPS, "it was marked at each step")
		# The run ends: its body leaves (`begin_run` drops the row).
		used._target_layer[0] = 0
		used.begin_run()
		var as_fresh: Array[bool] = _spent_of(fresh)
		check(not as_fresh.has(false), "native %s: in a fresh game each shot is spent as it touches the body" % native)
		check_equal(_spent_of(used), as_fresh, "native %s: and in a run after another" % native)


## A projectile manager of no game, with `native` loops or GDScript's.
func _marking_manager(native: bool) -> ProjectileManagerScript:
	var manager := own(ProjectileManagerScript.new()) as ProjectileManagerScript
	manager.native = native
	manager.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	return manager


## A body registered with `manager` at MARK_AT, its first row.
func _mark_body(manager: ProjectileManagerScript) -> void:
	var body := own(Node2D.new()) as Node2D
	root.add_child(body)
	body.global_position = MARK_AT
	manager.add_target(body, 10.0)


## Whether each of 2 x MARK_STEPS shots, one a step on a new body in `manager`, was spent on it that step.
func _spent_of(manager: ProjectileManagerScript) -> Array[bool]:
	_mark_body(manager)
	var spent: Array[bool] = []
	for i in MARK_STEPS * 2:
		var slot: int = manager.spawn(0, MARK_AT, Vector2.ZERO, 1.0)
		manager.step(MARK_STEP)
		spent.append(not manager.is_alive(slot))
	return spent


## A shot restored draws as its card's body again (online-ready N12): which batch draws a card's
## shader is this machine's number (`register_body`, in the order it first met each), so the
## projectile manager keeps it as VIEW and Spells gives the live shots theirs after a restore.
func test_a_shot_restored_draws_as_its_card() -> void:
	var played := ContentFight.new(root, ContentFight.CARD, PoolCard)
	var at: int = -1
	var slots: Array[int] = []
	for i in 240:
		played.step()
		slots = _card_body_shots(played)
		if not slots.is_empty():
			at = i
			break
	check(at >= 0, "a pool shot draws as its card's shader")
	var snapshot := SnapshotSame.take(played.areas(), played.world)
	played.free_all()
	var restored := ContentFight.new(root, ContentFight.CARD, PoolCard)
	_check_problems(&"pool", restored.restore(snapshot, at))
	check_equal(_card_body_shots(restored), slots, "the restored shots draw as their card's shader")
	restored.free_all()


## The live shots of `fight` that draw as the pool card's own shader.
static func _card_body_shots(fight: ContentFight) -> Array[int]:
	var out: Array[int] = []
	var shots: Node = fight.fight.projectiles
	for slot: int in shots.call(&"get_cap"):
		if shots.call(&"get_body_shader_of", slot) == PoolCard.look_shader:
			out.append(slot)
	return out


## Regression (review, items I8): a seat's panel is told the restored body's numbers, also when they
## equal what was last said of another body. Seat 0 drives its wizard when the snapshot is taken,
## then possesses an enemy (the panel hears the enemy's), and the snapshot is restored into the same
## world: the seat hears its wizard again, and the next step says the wizard's health.
func test_a_restore_mid_possession_tells_the_seat_its_bodys_numbers() -> void:
	var played := SimScenes.new(root, &"fight")
	played.step()
	var areas: Dictionary = played.areas()
	var wizard: Actor = areas["actor 0"]
	var enemy: Actor = areas["actor 2"]
	var seat: PlayerController = wizard.home_controller as PlayerController
	var snapshot := SnapshotSame.take(areas, played.world())
	_check_problems(&"fight", snapshot.problems)
	check(Possession.begin(wizard, enemy, 30.0) != null, "seat 0 possesses the enemy")
	played.step()
	check(seat.shown() == enemy, "its panel is the enemy's")
	var said: Array = []
	enemy.events.player_stats_changed.connect(func(p: int, h: float, mh: float, _m: float, _mm: float) -> void: said.append([p, h, mh]))
	_check_problems(&"fight", played.restore(snapshot))
	areas = played.areas()
	wizard = areas["actor 0"]
	seat = wizard.home_controller as PlayerController
	check(seat.shown() == wizard, "restored, the seat drives its wizard")
	check(wizard.health.changed.is_connected(seat._on_health_changed), "and hears its health")
	# The fight's scene steps only its enemies: the wizard's own step, as the Tick's.
	wizard.step(1.0 / 16.0)
	check(said.has([0, wizard.health.health, wizard.health.max_health]), "the wizard's numbers are said again at its next step: %s" % [said])
	played.free_all()


## A body's stats (boss plan OB7) are its own state: changed in play, they come back as they were
## in a fresh world, not as its data's (the body takes its data's only once, `Stats.taken`), and
## the fight plays on the same.
func test_a_body_s_changed_stats_are_restored() -> void:
	var played := SimScenes.new(root, &"fight")
	var enemy: Actor = played.areas()["actor 2"]
	enemy.stats.power = 2.5
	enemy.stats.mass = 4.0
	enemy.stats.resist[Stats.POSSESS] = 0.5
	for i in BEFORE:
		played.step()
	var snapshot := SnapshotSame.take(played.areas(), played.world())
	var restored := SimScenes.new(root, &"fight")
	_check_problems(&"stats", restored.restore(snapshot, played))
	var again: Actor = restored.areas()["actor 2"]
	check_equal(again.stats.power, 2.5, "its power as it was")
	check_equal(again.stats.mass, 4.0, "its mass")
	check_equal(again.stats.resist_of(Stats.POSSESS), 0.5, "its possess resist")
	var first := Desync.new()
	var second := Desync.new()
	for i in AFTER:
		played.step()
		restored.step()
		first.capture(played.areas())
		second.capture(restored.areas())
	check_equal(Desync.first_parting(first, second), -1, "and the fight plays on the same")
	played.free_all()
	restored.free_all()


## "Equip + move cards" (the owner, 2026-12-21; `Inventory.equip_moving_cards`, `CardMove`): a staff
## from the bag put on a slot taking its cards along, then (with a second staff on a slot) a swap
## trading them; the moved cards are state like any, so a snapshot after the moves restores them and
## the fight plays on the same.
func test_cards_moved_by_equip_and_a_swap_are_restored() -> void:
	var played := SimScenes.new(root, &"fight")
	var wizard: Actor = _seat_zero(played)
	check(wizard != null and wizard.inventory != null, "a wizard with an inventory")
	if wizard == null:
		played.free_all()
		return
	var inventory: Inventory = wizard.inventory
	for i in BEFORE:
		played.step()
	var hands: PackedInt32Array = inventory.hands()
	check(hands[0] != Inventory.NO_STAFF, "a staff on its first slot")
	inventory.add(ItemStack.card(&"bolt", 2))
	check_equal(inventory.set_cards(hands[0], [&"bolt", &"bolt"] as Array[StringName]), Inventory.Refusal.NONE, "two bolts on it")
	var bagged := ItemStack.of_staff(load("res://content/wizard/staffs/crystal/crystal.tres") as StaffBase, [] as Array[StringName])
	check(inventory.add(bagged), "a staff in the bag")
	var number: int = inventory.numbers()[inventory.numbers().size() - 1]
	check_equal(inventory.equip_moving_cards(number, 0), Inventory.Refusal.NONE, "equipped, the bolts moved")
	check_equal(inventory.cards_of(number).slice(0, 2), [&"bolt", &"bolt"] as Array[StringName], "the bolts on the new staff")
	if hands[1] != Inventory.NO_STAFF:
		check_equal(inventory.equip_moving_cards(hands[1], 0), Inventory.Refusal.NONE, "a swap trading the cards")
	var cards: Array = _all_cards(inventory)
	for i in 3:
		played.step()
	var snapshot := SnapshotSame.take(played.areas(), played.world())
	var restored := SimScenes.new(root, &"fight")
	_check_problems(&"moved cards", restored.restore(snapshot, played))
	var again: Inventory = _seat_zero(restored).inventory
	check_equal(again.hands(), inventory.hands(), "the staffs on their slots as they were")
	check_equal(_all_cards(again), _all_cards(inventory), "every staff's cards")
	check(not cards.is_empty(), "cards told")
	var first := Desync.new()
	var second := Desync.new()
	for i in AFTER:
		played.step()
		restored.step()
		first.capture(played.areas())
		second.capture(restored.areas())
	check_equal(Desync.first_parting(first, second), -1, "and the fight plays on the same")
	played.free_all()
	restored.free_all()


## Every staff's cards of `inventory`, by its numbers.
func _all_cards(inventory: Inventory) -> Array:
	var out: Array = []
	for number in inventory.numbers():
		out.append(inventory.cards_of(number))
	return out


## The first seat's wizard of `scene`.
func _seat_zero(scene: SimScenes) -> Actor:
	for area: Variant in scene.areas().values():
		if area is Actor and (area as Actor).seat() == 0:
			return area as Actor
	return null


## A snapshot's cost of a biome (connected biomes CB2, docs/milestones/connected-biomes.md, "The wall
## grid"): a twelve-room biome adds its map and the projectile manager's target grid to a snapshot, a
## few kilobytes (test_state_declared.gd names the target grid's share); a
## restore into the same world lays nothing again and leaves the grid as it was, and a restore into a
## world with another biome lays the restored one, the same to the byte, in well under a second.
func test_a_twelve_room_biome_costs_the_snapshot_its_map() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var mgr := own(ProjectileManagerScript.new()) as ProjectileManagerScript
	var empty: int = BiomeMaps.state_bytes({"Projectiles": mgr})
	var into := own(Node2D.new()) as Node2D
	var biome: BiomeWorld = BiomeMaps.laid(registry, mgr, into)
	# A Wall card's stones standing in the nave: play's state in the grid.
	var stone: int = mgr.spawn(0, biome.room_rect(1).get_center() + Vector2(0.0, 40.0), Vector2.ZERO, 5.0, 4.0, ProjectileManagerScript.LAYER_ENEMY, 0, 1, ProjectileManagerScript.MOTION_STILL)
	check(mgr.set_solid(stone, Vector2.RIGHT, 3, 8.0), "a solid stone shot")
	mgr.step(1.0 / 60.0)
	var areas: Dictionary = {"Projectiles": mgr, "Biome": biome}
	var grid: RoomGrid = mgr.grid()
	var walk := StateWalk.new()
	walk.with_paths = false
	var hashes: Dictionary = SimHash.areas(areas, walk)
	var laid: PackedByteArray = var_to_bytes([grid._wall_cells, grid._walk_cells, grid._bounds])
	var started: int = Time.get_ticks_usec()
	var snapshot := SnapshotSame.take(areas)
	var take_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var held: int = BiomeMaps.state_bytes(areas) - empty
	started = Time.get_ticks_usec()
	check_equal(snapshot.restore(areas), PackedStringArray(), "restored in place without problems")
	var restore_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	check_equal(var_to_bytes([grid._wall_cells, grid._walk_cells, grid._bounds]), laid, "the grid as it was")
	check_equal(into.get_child_count(), 23, "nothing laid again: twelve rooms and eleven bridges")
	# Into a world that laid another biome (a joining machine's): the restored map is laid.
	# Timed on ACROSS_RUNS such worlds in turn with the GDScript reference, the fastest of each
	# (tests/support/wall_clock.gd): the last is the one checked.
	var others: Array[BiomeWorld] = []
	var others_into: Array[Node2D] = []
	for run in ACROSS_RUNS:
		others_into.append(own(Node2D.new()) as Node2D)
		others.append(BiomeMaps.laid(registry, mgr, others_into[run], BiomeMaps.walk_through(registry)))
	var next: Array[int] = [0]
	var restored: Array[PackedStringArray] = []
	var timed: WallClock.Timed = WallClock.against(func() -> void:
		restored.append(snapshot.restore({"Projectiles": mgr, "Biome": others[next[0]]}))
		next[0] += 1, WallClock.gdscript_reference, ACROSS_RUNS)
	for problems: PackedStringArray in restored:
		check_equal(problems, PackedStringArray(), "restored across without problems")
	var other: BiomeWorld = others[ACROSS_RUNS - 1]
	var other_into: Node2D = others_into[ACROSS_RUNS - 1]
	var across_ms: float = float(timed.work_usec) / 1000.0
	check_equal(var_to_bytes([grid._wall_cells, grid._walk_cells, grid._bounds]), laid, "the grid laid again from the map, the stones in it, the same to the byte")
	var again := StateWalk.new()
	again.with_paths = false
	check_equal(SimHash.areas({"Projectiles": mgr, "Biome": other}, again), hashes, "and the state hashes as the snapshot's: nothing laid again touched it")
	check_equal(other_into.get_child_count(), 23, "its pieces laid")
	print("CB2 snapshot cost of a 12-room biome: adds %d bytes; taken in %.1f ms, restored in place in %.1f ms, across (laid again) in %.1f ms" % [held, take_ms, restore_ms, across_ms])
	check(held < 8192, "the biome adds a few kilobytes to the snapshot: %d bytes" % held)
	print("CB2 snapshot across: %.2f GDScript references (one %d us)" % [timed.multiple, timed.reference_usec])
	check(timed.multiple <= ACROSS_USUAL * ACROSS_SLACK, "laid again in %.2f GDScript references, within %.1f (%.1f ms)" % [timed.multiple, ACROSS_USUAL * ACROSS_SLACK, across_ms])
	biome.clear()
	for world: BiomeWorld in others:
		world.clear()
