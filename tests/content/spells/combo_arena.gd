extends RefCounted
## The test arena for the combo catalogue (M2 part 14): the real registry, projectile manager,
## spell runtime and combat, wired together outside the scene tree's autoloads, with imps (plain
## `Node2D`s that Combat knows as enemies) standing where a combo wants them. It builds a
## staff from card ids, casts it and moves time on in the same order as project.godot
## (projectiles, spells, combat). Whoever uses it calls `free_all()` afterwards.
##
## Example (see test_combos.gd):
##   var arena := ArenaScript.new(root)
##   var imp: Node2D = arena.add_imp(Vector2(100.0, 0.0))
##   arena.install_cards(0, 0, [&"fire", &"bolt"])
##   arena.cast(0, 0)
##   arena.run(1.0)
##
## Every imp has an enemy's stagger meter (`CombatStagger`, kind `enemy`: its interrupt mark a
## quarter of its health) and no casts; `stagger_peak` is how near its interrupt part came to that
## mark (a combo's `staggered` check: what a jolted shot would break).

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const CoverScript := preload("res://gameplay/cover/cover.gd")
const FLOOR_KIND: CoverKind = preload("res://content/cover/floor/floor.tres")
## The floor's room (`use_floor`; a room with nothing in it is a screen, 640 x 360): round the
## caster, who stands at (0, 0) and aims along +x.
const FLOOR_ROOM: Rect2 = Rect2(-160.0, -180.0, 640.0, 360.0)

const STEP: float = 1.0 / 60.0
## Health of an imp, high enough that no combo kills it by accident.
const IMP_HEALTH: float = 400.0
const IMP_RADIUS: float = 10.0
## How far short of a wall a move stops (`answer_moves`): about a wizard's body.
const MOVE_CLEARANCE: float = 8.0
## Mana handed to every cast.
const MANA: float = 100.0

## A body that is the actor `actor_id` (Combat registers it under that id).
class Guard extends Node2D:
	var actor_id: int = -1

var registry: Node
var bus: EventsScript
var projectiles: ManagerScript
var spells: SpellsScript
var combat: CombatScript
## The totems cards make, once `add_entities` made them (null before: a totem is then only asked
## for, `spawns`).
var entities: EntitiesScript = null
## Every imp added, in order.
var imps: Array[Node2D] = []
## Each imp's highest interrupt part seen after a step, as a share of its mark (0 to 1), in `imps`' order.
var stagger_peaks: PackedFloat32Array = PackedFloat32Array()
## Each imp's row in Combat (its actor id), and the health it was given, in `imps`' order.
var _imp_rows: PackedInt32Array = PackedInt32Array()
var _imp_health: PackedFloat32Array = PackedFloat32Array()
## The stagger kind every imp's meter is (`StaggerRules`): a plain enemy's.
const IMP_STAGGER: StringName = &"enemy"
## Every caster_move_requested as [caster, mode] (a dash card moves its caster, staffs A6a).
var caster_moves: Array = []
## Every reaction_triggered as [caster, id, position].
var reactions: Array = []
## Every status_applied as [caster, imp, status id, health the imp had lost by then].
var statuses: Array = []
## Every heal_dealt as [caster, body, amount].
var heals: Array = []
## Every wizard body added (`add_guard`), in order.
var bodies: Array[Node2D] = []
## The most live shots seen after any step.
var peak_shots: int = 0
## Every enemy shot a barrier or a shielded shot stopped (`shield_blocked`, `shot_blocked`).
var blocks: Array = []
## Every body a hit asked to draw in to its caster (`reel_requested`).
var reeled: Array[Node] = []
## How many of the killed were asked to get up as ghosts.
var ghosts: int = 0
## Every enemy shot a deflect turned (`shot_deflected`), as the deflecting actor.
var deflects: Array = []
## Every entity a cast asked for (totems), as [actor, kind].
var spawns: Array = []
## When true, `run` moves the imps by the push combat keeps for them (a pull or a knockback); off,
## imps stand where they are put.
var pushable: bool = false
## Seconds of arena time that have passed.
var time: float = 0.0
## The floor's cover (`use_floor`; null without): the real cover area with the `floor` kind, stepped
## after Combat, so what lands on the floor and what burns there plays as in the game.
var cover: CoverScript = null

var _walls: Array[Rect2] = []
## Enemy shots sent so far (`shoot_at`): each goes from a staff of its own, so none waits for another's cooldown.
var _foe_shots: int = 0
var _root: Node
var _owned: Array[Object] = []
## Where each player stands (the origin of casts and the orbit anchor).
var _casters: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]


func _init(root: Node) -> void:
	_root = root
	registry = _own(RegistryScript.new()) as Node
	registry.call("scan")
	bus = _own(EventsScript.new()) as EventsScript
	projectiles = _own(ManagerScript.new()) as ManagerScript
	projectiles.events = bus
	projectiles.set_cap(512)
	# Four wizards seated 0-3 at actor ids 0-3, as the combos name their casters; spells and
	# combat find the table through the manager.
	projectiles.actors = _own(ActorSeats.table()) as ActorSeats.ActorsScript
	spells = _own(SpellsScript.new()) as SpellsScript
	spells.registry = registry
	spells.bind(projectiles, bus)
	combat = _own(CombatScript.new()) as CombatScript
	combat.events = bus
	combat.projectiles = projectiles
	combat.spells = spells
	combat._ready()
	bus.reaction_triggered.connect(func(player: int, id: StringName, at: Vector2, _shot: int) -> void: reactions.append([player, id, at]))
	bus.caster_move_requested.connect(func(player: int, mode: StringName, _to: Vector2, _seconds: float, _tag: int) -> void: caster_moves.append([player, mode]))
	bus.shield_blocked.connect(func(actor: int, _at: Vector2, _tag: int) -> void: blocks.append(actor))
	bus.shot_blocked.connect(func(actor: int, _at: Vector2, _tag: int, _shot: int) -> void: blocks.append(actor))
	bus.ghost_requested.connect(func(_caster: int, _target: Node, _at: Vector2, _seconds: float) -> void: ghosts += 1)
	bus.reel_requested.connect(func(_caster: int, target: Node, _strength: float, _tint: Color, _look: int) -> void: reeled.append(target))
	bus.shot_deflected.connect(func(actor: int, _at: Vector2, _tag: int, _shot: int) -> void: deflects.append(actor))
	bus.entity_spawn_requested.connect(func(actor: int, kind: StringName, _at: Vector2, _seconds: float, _tag: int) -> void: spawns.append([actor, kind]))
	bus.heal_dealt.connect(func(caster: int, target: Node, amount: int, _at: Vector2) -> void: heals.append([caster, target, amount]))
	bus.status_applied.connect(func(player: int, target: Node, id: StringName) -> void: statuses.append([player, target, id, lost(target as Node2D)]))


## Puts an imp at `at`; it can be hurt and killed, and shots can hit it. Its hit circle is
## `offset` from `at` (a real enemy's hurtbox sits above its feet).
func add_imp(at: Vector2, health: float = IMP_HEALTH, offset: Vector2 = Vector2.ZERO) -> Node2D:
	var imp := _own(Node2D.new()) as Node2D
	_root.add_child(imp)
	Actor.set_place_of(imp, at)
	var row: int = combat.register_actor(imp, health, IMP_RADIUS, 0, offset)
	# A plain body has no meter of its own (`Combat._register`): an imp's is an enemy's, with no casts.
	combat.stagger.open(row, IMP_STAGGER, false, health)
	stagger_peaks.append(0.0)
	_imp_rows.append(row)
	_imp_health.append(health)
	if cover != null:
		# An actor of the table, so the floor's statuses and strikes reach it.
		var id: int = projectiles.actors.open(ActorSeats.ActorsScript.TEAM_ENEMIES, ActorSeats.ActorsScript.RAMP_ENEMY)
		projectiles.actors.set_node(id, imp)
	imps.append(imp)
	return imp


## Lays the floor's cover under the arena (FLOOR_ROOM; a combo's `floor`): call it before adding imps,
## which then stand in it as actors of the table.
func use_floor() -> void:
	var layout := _own(Node2D.new()) as Node2D
	layout.position = FLOOR_ROOM.position
	layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i.ZERO)
	cover = _own(CoverScript.new()) as CoverScript
	cover.events = bus
	cover.actors = projectiles.actors
	cover.registry = registry
	cover.sim = Sim.seeded(7)
	cover.use_kinds([FLOOR_KIND] as Array[CoverKind])
	_root.add_child(cover)
	bus.room_built.emit(&"combo_floor", 0, layout)
	bus.room_entered.emit(&"combo_floor", 0)


## Puts a body for the actor `player` at `at` that Combat knows (so a barrier on it works) and
## shots hit. Returns the node.
func add_guard(player: int, at: Vector2) -> Node2D:
	var guard := _own(Guard.new()) as Guard
	guard.actor_id = player
	_root.add_child(guard)
	Actor.set_place_of(guard, at)
	combat.register_actor(guard, IMP_HEALTH, IMP_RADIUS)
	# The actor's node, as an Actor sets its own: what its spells start on and spare (`Spells._launch`).
	projectiles.actors.set_node(player, guard)
	bodies.append(guard)
	return guard


## Takes `amount` of health off the wizard body `body`, hit by an actor no wizard drives (so a
## mend has something to heal).
func hurt(body: Node2D, amount: int) -> void:
	combat.hit(ActorSeats.enemy(projectiles.actors), body, amount)


## Health given to wizard bodies by heals, all together (not the imps': a mend heals them too).
func healed() -> int:
	var total: int = 0
	for row: Array in heals:
		if not imps.has(row[1]):
			total += int(row[2])
	return total


## Sends an enemy bolt (a real cast, with a hit that hurts) from `from` toward `to`, cast by an
## actor no wizard drives (from a staff of its own each time, up to SpellLimits.STAFFS at once).
func shoot_at(from: Vector2, to: Vector2) -> void:
	var enemy: int = ActorSeats.enemy(projectiles.actors)
	var staff: int = _foe_shots % SpellLimits.STAFFS
	_foe_shots += 1
	var ids: Array[StringName] = [&"bolt"]
	spells.install_staff(enemy, staff, spells.compile_staff(ids, plain_staff(1)))
	projectiles.set_anchor(enemy, from)
	spells.cast_staff(enemy, staff, from, from.direction_to(to), MANA)


## Moves each player where its cards ask (`caster_move_requested`: a dash, a teleport, a pull...),
## at once, and answers where it landed (`caster_move_finished`), so a move's end point and its
## landing strike happen there, as a wizard's Mover would (a step later for all but a teleport).
## A move stops MOVE_CLEARANCE short of the first wall in its way, and a dash stopped so is answered
## as ended by the wall (`walled`: its `on wall` fires, boss plan OB12): a simplification, since the
## Mover slides a glancing dash on and ends only one met head on. Its guard body, if it has
## one, goes along.
func answer_moves() -> void:
	bus.caster_move_requested.connect(func(player: int, mode: StringName, move: Vector2, _seconds: float, tag: int) -> void:
		if player < 0 or player >= _casters.size() or not move.is_finite():
			return
		var from: Vector2 = _casters[player]
		var goal: Vector2 = projectiles.clip_to_walls(from, from + move)
		var walled: bool = not goal.is_equal_approx(from + move)
		if walled:
			goal = goal.move_toward(from, MOVE_CLEARANCE)
		move_caster(player, goal)
		bus.caster_move_finished.emit(player, mode, _casters[player], tag, walled and mode == &"dash"))


## Makes the totems cards ask for (`Entities`, stepped by `run`): a totem is an actor
## that is hurt, guarded and fires its payloads from its body.
func add_entities() -> void:
	entities = EntitiesScript.new()
	entities.events = bus
	entities.projectiles = projectiles
	entities.spells = spells
	entities.actors = projectiles.actors
	entities.combat = combat
	_root.add_child(entities)
	_owned.push_front(entities)


## Puts the body of teammate `player` at `at`: a shot of another actor hits it, and it is nothing else, so it takes no damage. Returns the node.
func add_mate(at: Vector2, player: int) -> Node2D:
	var mate := _own(Node2D.new()) as Node2D
	_root.add_child(mate)
	Actor.set_place_of(mate, at)
	projectiles.add_target(mate, IMP_RADIUS, ManagerScript.LAYER_PLAYER, player)
	return mate


## Puts a wall over `rect` (pixels, the caster at (0, 0)): shots end, bounce or pass on it as
## their cards say.
func add_wall(rect: Rect2) -> void:
	_walls.append(rect)
	projectiles.set_walls(_walls)


## Where `player` stands. Casts start here and the player's orbit circles it.
func place_caster(player: int, at: Vector2) -> void:
	_casters[player] = at


## Moves `player` to `at` at once: where its casts start and its anchor is, and its guard body,
## if it has one, goes along (a caster stepping away from its `on near` rune).
func move_caster(player: int, at: Vector2) -> void:
	_casters[player] = at
	projectiles.set_anchor(player, at)
	for body: Node2D in bodies:
		if (body as Guard).actor_id == player:
			Actor.set_place_of(body, at)


## Builds `cards` (card ids, one per slot) into `player`'s staff `staff` on a plain staff with
## no delay or recharge of its own (staffs A6b; a `cooldown` after its cycle when asked: a staff slow
## enough that a carrier's staff animation plays at its card's pace, `StaffPoses.leave_rates`), and returns the compiled staff, so a test can
## look at its casts and wasted cards. An empty staff is installed as no build. `foe`: its cards as a foe
## holds them (`CarrierCard.in_hands`).
func install_cards(player: int, staff: int, cards: Array, cooldown: float = 0.0, foe: bool = false) -> CompiledStaff:
	var ids: Array[StringName] = []
	for id: Variant in cards:
		ids.append(StringName(str(id)))
	var base: StaffBase = plain_staff(ids.size())
	base.cooldown = cooldown
	var compiled: CompiledStaff = spells.compile_staff(ids, base, 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], foe)
	spells.install_staff(player, staff, compiled)
	return compiled


## A staff of `slots` slots with no delay or recharge of its own, for tests.
static func plain_staff(slots: int) -> StaffBase:
	var staff := StaffBase.new()
	staff.id = &"arena"
	staff.slots = clampi(slots, 1, 64)
	staff.cooldown = 0.0
	return staff


## Casts `player`'s staff `staff` (its next cast) toward `direction` (+x by default). True when
## it was cast.
func cast(player: int, staff: int, direction: Vector2 = Vector2.RIGHT) -> bool:
	# An orbit has to find its anchor already set, as it is every physics step in the game.
	projectiles.set_anchor(player, _casters[player])
	# A cast is a new press: it sets off the staff's live `on recast` carriers too, as a wizard's.
	return spells.press_staff(player, staff, _casters[player], direction, MANA) != SpellsScript.REFUSED


## Moves time on, a step at a time, until `player`'s staff `staff` may cast again (its wind-up and
## its delay over: as a held button casts again), at most `most` seconds. True once it may.
func run_until_ready(player: int, staff: int, most: float = 5.0) -> bool:
	for i in int(ceilf(most / STEP)):
		if spells.cooldown_left(player, staff) <= 0.0:
			return true
		run(STEP)
	return spells.cooldown_left(player, staff) <= 0.0


## Moves time on by `seconds` in fixed steps.
func run(seconds: float) -> void:
	for i in int(ceilf(seconds / STEP)):
		for player in _casters.size():
			projectiles.set_anchor(player, _casters[player])
		projectiles.step(STEP)
		spells.step(STEP)
		combat.step(STEP)
		if entities != null:
			entities.step(STEP)
		if cover != null:
			cover.step(STEP)
		if pushable:
			for imp in imps:
				if is_instance_valid(imp):
					Actor.set_place_of(imp, imp.global_position + combat.consume_knockback(imp, STEP) * STEP)
		time += STEP
		peak_shots = maxi(peak_shots, projectiles.get_count())
		_note_stagger()


## Runs `seconds` on as `run` does and returns each shot that appeared meanwhile, once: where it was
## first seen (a step after it left) and which way it went, as [place, unit way] pairs, in order.
func run_watching_shots(seconds: float) -> Array:
	var seen: Dictionary = {}
	var shots: Array = []
	for i in int(ceilf(seconds / STEP)):
		run(STEP)
		for slot in projectiles.get_count() + 64:
			if projectiles.is_alive(slot) and not seen.has(Vector2i(slot, projectiles.get_seq_of(slot))):
				seen[Vector2i(slot, projectiles.get_seq_of(slot))] = true
				shots.append([projectiles.get_position_of(slot), projectiles.get_velocity_of(slot).normalized()])
	return shots


## Each imp's interrupt part after a step, its highest kept in `stagger_peaks`.
func _note_stagger() -> void:
	for i in imps.size():
		if not is_instance_valid(imps[i]):
			continue
		var row: int = _imp_rows[i]
		var mark: float = combat.stagger.mark_of(row)
		if mark > 0.0:
			stagger_peaks[i] = maxf(stagger_peaks[i], combat.stagger.toward_of(row) / mark)


## True when `imp`'s interrupt part reached `share` of its mark (1: the mark, where a wind-up breaks),
## within one step's drain: the part is read after each step, so a hit that just reaches the mark
## has drained that much by then.
func staggered(imp: Node2D, share: float = 1.0) -> bool:
	var i: int = imps.find(imp)
	if i < 0:
		return false
	var drain: float = combat.stagger.rules.kind_of(IMP_STAGGER).drain_share * STEP if combat.stagger.rules != null else 0.0
	return stagger_peaks[i] + drain + 0.0001 >= share


## Health `imp` has lost (all of it once it is dead and gone).
func lost(imp: Node2D) -> int:
	# Of the health it was given (an imp of other health than IMP_HEALTH loses from its own).
	var i: int = imps.find(imp)
	var given: float = _imp_health[i] if i >= 0 else IMP_HEALTH
	var left: float = combat.health_of(imp) if is_instance_valid(imp) else -1.0
	# Whole points: health is decimal, 7.5 lost is 7 (a hair over, for float sums of specks).
	return roundi(given) if left < 0.0 else floori(given - left + 0.0001)


## True when `imp` has died (a spell's hit or anything else took all its health).
func died(imp: Node2D) -> bool:
	return not is_instance_valid(imp) or combat.health_of(imp) < 0


## True when `status_id` was ever put on `imp`.
func was_given(imp: Node2D, status_id: StringName) -> bool:
	for row: Array in statuses:
		if row[1] == imp and row[2] == status_id:
			return true
	return false


## Health `imp` had lost when `status_id` was first put on it, or -1 if it never was.
func lost_when_given(imp: Node2D, status_id: StringName) -> int:
	for row: Array in statuses:
		if row[1] == imp and row[2] == status_id:
			return row[3] as int
	return -1


## The ids of the reactions seen, in order.
func reaction_ids() -> Array:
	var ids: Array = []
	for row: Array in reactions:
		ids.append(row[1])
	return ids


## Frees everything the arena made.
func free_all() -> void:
	for object in _owned:
		if is_instance_valid(object) and not object is RefCounted:
			if object is Node and (object as Node).is_inside_tree():
				(object as Node).get_parent().remove_child(object as Node)
			object.free()
	_owned.clear()
	imps.clear()
	stagger_peaks.clear()
	_imp_rows.clear()
	_imp_health.clear()
	# Its listeners capture this object, which holds the bus: let go so both are freed.
	bus = null


func _own(object: Object) -> Object:
	_owned.append(object)
	return object
