extends RefCounted
## A small world for the actor kit's tests (actors G4): its own event bus, projectile manager,
## Spells, Combat and actor table, and actors put together in code from the kit's components with
## a scripted controller (`Scripted`). `free_all()` frees everything.
##
## Spells reads its cards from `registry`: the real one (scanned) by default, or a stand-in with
## cards a test made in code (a `FakeRegistry`; tests may read spell fields, fixtures may not).

const EventsScript := preload("res://core/events/events.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")

## Time moves by this fixed binary fraction.
const STEP: float = 0.0625
## The stand-in prop's ground (a box at its feet), its body's centre from the feet (its hurt
## circle's and its hand's) and the hurt circle's radius.
const PROP_SIZE: Vector2 = Vector2(16.0, 16.0)
const PROP_CENTRE: Vector2 = Vector2(0.0, -8.0)
const PROP_RADIUS: float = 12.0


## A controller that wants what a test sets: a walk, an aim, staffs pressed once or held.
class Scripted:
	extends ActorController
	var move: Vector2 = Vector2.ZERO
	var aim: Vector2 = Vector2.ZERO
	## Staffs to press at the next think (each once).
	var presses: Array[int] = []
	var held: Array[int] = []
	var thinks: int = 0
	var started_count: int = 0
	var stopped_count: int = 0

	func think(actor: Actor, _delta: float) -> void:
		thinks += 1
		actor.intent.move = move
		actor.intent.aim = aim
		for staff in presses:
			actor.intent.press(staff)
		presses.clear()
		for staff in ActorIntent.STAFFS:
			actor.intent.hold(staff, held.has(staff))

	func started(_actor: Actor) -> void:
		started_count += 1

	func stopped(_actor: Actor) -> void:
		stopped_count += 1


## Cards made in code, by id.
class FakeRegistry:
	extends Node
	var items: Dictionary = {}

	func get_resource(_folder: StringName, id: StringName) -> Resource:
		return items.get(id)


var bus: EventsScript
var projectiles: ProjectilesScript
var registry: Node
var spells: SpellsScript
var combat: CombatScript
var table: ActorsScript
var actors: Array[Actor] = []
var _root: Node


## A world in `root`; `fake` (a FakeRegistry a test filled) replaces the real registry.
func _init(root: Node, fake: FakeRegistry = null) -> void:
	_root = root
	bus = EventsScript.new()
	projectiles = ProjectilesScript.new()
	projectiles.events = bus
	projectiles.set_bounds(Rect2(-400.0, -400.0, 1040.0, 800.0))
	table = ActorsScript.new()
	projectiles.actors = table
	if fake != null:
		registry = fake
	else:
		registry = RegistryScript.new()
		registry.call("scan")
	spells = SpellsScript.new()
	spells.registry = registry
	spells.actors = table
	spells.bind(projectiles, bus)
	combat = CombatScript.new()
	combat.events = bus
	combat.projectiles = projectiles
	combat.spells = spells
	combat.actors = table
	combat._ready()


## An actor at `at` with the components named in `kinds` (&"health", &"hurtbox", &"contact",
## &"mover", &"caster"), driven by `controller` (null: none), added to the tree and ready. The
## caster's staffs are `cards` (one row per staff), on a plain staff of no delay unless `staff`.
func actor(at: Vector2, kinds: Array[StringName], controller: ActorController = null, cards: Array = [], staff: StaffBase = null) -> Actor:
	var body := Actor.new()
	body.name = "Actor%d" % actors.size()
	_wire(body)
	if kinds.has(&"health"):
		var health := Health.new()
		health.max_health = 50
		body.add_child(health)
	if kinds.has(&"hurtbox"):
		body.add_child(Hurtbox.new())
	if kinds.has(&"contact"):
		body.add_child(Contact.new())
	if kinds.has(&"mover"):
		body.add_child(Mover.new())
	if kinds.has(&"caster"):
		var caster := Caster.new()
		caster.staff_count = maxi(cards.size(), 1)
		caster.start_cards = cards
		caster.staff = staff
		body.add_child(caster)
	if controller != null:
		body.add_child(controller)
	return add(body, at)


## A stand-in prop (props W4, docs/milestones/props.md), not yet added: an actor of the world's
## team with no controller and no Mover, Health 50, a 16 px box of ground at its feet, a hurt circle
## on its body above, and a Caster with `cards` (one row per staff) on `staff` when it has any.
static func prop_body(cards: Array = [], staff: StaffBase = null) -> Actor:
	var body := Actor.new()
	body.name = "Prop"
	body.idle_team = ActorsScript.TEAM_WORLD
	body.body_offset = PROP_CENTRE
	body.hand_offset = PROP_CENTRE
	var health := Health.new()
	health.max_health = 50
	body.add_child(health)
	var hurtbox := Hurtbox.new()
	hurtbox.radius = PROP_RADIUS
	hurtbox.offset = PROP_CENTRE
	body.add_child(hurtbox)
	var footprint := Footprint.new()
	footprint.name = "Footprint"
	footprint.size = PROP_SIZE
	body.add_child(footprint)
	if not cards.is_empty():
		var caster := Caster.new()
		caster.staff_count = cards.size()
		caster.start_cards = cards
		caster.staff = staff
		body.add_child(caster)
	return body


## `prop_body(cards, staff)` added at `at`.
func prop(at: Vector2, cards: Array = [], staff: StaffBase = null) -> Actor:
	return add(prop_body(cards, staff), at)


## The footprint of `body` (null for none).
static func footprint_of(body: Actor) -> Footprint:
	for child in body.get_children():
		if child is Footprint:
			return child as Footprint
	return null


## Services set on `body`, so the autoloads are not used.
func _wire(body: Actor) -> void:
	body.events = bus
	body.combat = combat
	body.projectiles = projectiles
	body.spells = spells
	body.actors = table


## `body` (made in code or from a scene) with this world's services, in the tree at `at`, stepped
## only by hand.
func add(body: Actor, at: Vector2) -> Actor:
	_wire(body)
	body.position = at
	_root.add_child(body)
	body.ticking = false
	actors.append(body)
	return body


## Ready `body`, made again by a snapshot, for this world (its services, kept with the others): a
## snapshot's `prepare`, before the snapshot adds it where it was.
func prepare(body: Node) -> void:
	var made := body as Actor
	if made == null:
		return
	_wire(made)
	made.ticking = false
	actors.append(made)


## `count` steps: every actor, then its body moves by its velocity, then the systems.
func run(count: int) -> void:
	for i in count:
		for body in actors:
			if is_instance_valid(body) and body.is_inside_tree():
				body.step(STEP)
				body.set_local_place(body.position + body.velocity * STEP)
		projectiles.step(STEP)
		spells.step(STEP)
		combat.step(STEP)


## Hit `body` with a bolt of `element` (&"fire": a fire bolt; empty: a plain bolt) from a shooter
## whose muzzle is 40 px left of its body's middle, level with it (a low prop too), run until it
## lands (30 steps at most), then free the shooter (its statuses on the body stay). The elements of
## the hits that landed on `body`, in order (empty: none landed).
func shoot(body: Actor, element: StringName) -> Array[StringName]:
	var hits: Array[StringName] = []
	var heard := func(_by: int, _amount: float, hit: StringName) -> void: hits.append(hit)
	body.damaged.connect(heard)
	var cards: Array[StringName] = [&"bolt"]
	if element != &"":
		cards.push_front(element)
	var shooter: Actor = actor(body.global_position + body.body_offset + Vector2(-40.0, 0.0), [&"caster"], Scripted.new(), [cards])
	shooter.aim = Vector2.RIGHT
	shooter.set_local_place(shooter.position + body.global_position + body.body_offset + Vector2(-40.0, 0.0) - shooter.muzzle_position())
	if shooter.caster.cast(0):
		for i in 30:
			run(1)
			if not hits.is_empty():
				break
	if is_instance_valid(body):
		body.damaged.disconnect(heard)
	actors.erase(shooter)
	shooter.free()
	return hits


## The tag a card of `body`'s staff `staff` carries now (for moves asked by hand).
func tag_of(body: Actor, staff: int = 0) -> int:
	return SpellTag.make(body.caster_number(), staff, 0, 0)


func free_all() -> void:
	for body in actors:
		if is_instance_valid(body):
			body.free()
	actors.clear()
	for node: Node in [combat, spells, registry, projectiles, table]:
		if node != null and is_instance_valid(node):
			node.free()
	bus = null

