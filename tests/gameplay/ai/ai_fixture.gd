extends RefCounted
## A small world for the enemy tests: its own event bus, actor table (`actors`, which the services,
## the wizards and the imps use instead of the autoload), projectile manager, Spells (with the
## real cards, from a scanned registry) and Combat, a number of wizards, and imps: actors made from
## the real scene and data (actors G6: an Actor with Health, Hurtbox, Contact, Mover, Caster, its
## AIController and CreatureLook), in the tree and stepped only by hand. `free_all()` frees
## everything, so a test that builds a world with this leaves nothing behind.

const CombatScript := preload("res://gameplay/combat/combat.gd")
const EventsScript := preload("res://core/events/events.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const AudioScript := preload("res://core/audio/audio.gd")
const WizardScene := preload("res://content/wizard/base/wizard.tscn")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ImpData := preload("res://content/enemies/ember_imp/ember_imp.tres")

## Time moves by this fixed binary fraction.
const STEP: float = 0.0625

## The profile the world's enemies play by unless a test gives another: exact aim, no lead, no
## randomness, no dodging, no teamwork, so a test sees the same steps every run.
static var _exact: AIProfile = null


## Seconds an enemy test staff winds up (its telegraph; docs/milestones/cast-timing.md).
const WIND_UP: float = 0.5


## A plain enemy staff (winding up `wind_up`, no cooldown unless `delay`, a pool of `max_mana`
## filling at `regen` a second) holding `cards` (ids by slot), one per slot.
static func staff_entry(cards: Array, max_mana: float = 1000.0, regen: float = 1000.0, delay: float = 0.0, wind_up: float = WIND_UP) -> StaffCards:
	var ids: Array[StringName] = []
	for id: Variant in cards:
		ids.append(StringName(str(id)))
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = maxi(ids.size(), 1)
	staff.cooldown = delay
	staff.wind_up = wind_up
	staff.max_mana = max_mana
	staff.mana_regen = regen
	return StaffCards.make(staff, ids)


## Enemy data on the imp's body (id `test_caster`) holding one staff per row of `rows` (card ids),
## each a `staff_entry` with these numbers. The tests' one way to give an enemy staffs.
static func staffed(rows: Array, max_mana: float = 1000.0, regen: float = 1000.0, delay: float = 0.0) -> EnemyBase:
	var data: EnemyBase = ImpData.duplicate() as EnemyBase
	data.id = &"test_caster"
	data.staffs = [] as Array[StaffCards]
	for row: Variant in rows:
		data.staffs.append(staff_entry(row as Array, max_mana, regen, delay))
	return data


static func exact() -> AIProfile:
	if _exact == null:
		_exact = AIProfile.new()
		_exact.name = "exact"
		_exact.lead = 0.0
		_exact.randomness = 0.0
		_exact.dodge = 0.0
		_exact.teamwork = 0.0
	return _exact

var bus: EventBus
var actors: ActorsScript
var combat: Node
var projectiles: Node
var registry: Node
var spells: Node
## The totems the imps ask (`lure`); null leaves the "Entities" autoload, which has none.
var entities: EntitiesScript = null
## The team board every AI of this world shares, stepped with the world (`run`, `run_all`).
var board: TeamBoard = TeamBoard.new()
var enemies: Array[Actor] = []
var players: Array[Actor] = []
## Feel, for the telegraph lanes (`with_feel`; docs/milestones/cast-timing.md, T6b); null until
## asked, then stepped with the world.
var feel: Node = null
## Feel's own Audio (`with_feel`), on the fixture's bus and registry, freed with it.
var audio: AudioScript = null
var _root: Node


## `player_count` wizards (actors made from the real scene, actors G7) are added to `root` (they
## must be in the tree to be hit).
func _init(root: Node, player_count: int = 1) -> void:
	_root = root
	# The AI's tests script its reactions step by step: every enemy thinks every tick (the game's
	# rate, `AIController.THINK_EVERY`, is put back by `free_all`).
	AIController.think_every = 1
	bus = EventsScript.new()
	projectiles = ProjectileManagerScript.new()
	projectiles.events = bus
	actors = ActorsScript.new()
	projectiles.actors = actors
	registry = RegistryScript.new()
	registry.call("scan")
	spells = SpellsScript.new()
	spells.set("registry", registry)
	spells.set("actors", actors)
	spells.call("bind", projectiles, bus)
	combat = CombatScript.new()
	combat.events = bus
	combat.projectiles = projectiles
	combat.spells = spells
	combat.set("actors", actors)
	combat._ready()
	for index in player_count:
		players.append(wizard(index, Vector2(1000.0, 1000.0 * index)))


## A wizard actor of seat `index` from the real scene (actors G7), wired to this world and in the
## tree (its hurtbox registers it in Combat as it enters), stepped by nobody. With `frames` (a
## frames service of the test's own, online-ready N12) its seat reads its input there, and it holds
## `cards` (four lists of card ids) on `staff` for every button.
func wizard(index: int, at: Vector2, frames: FramesScript = null, staff: StaffBase = null, cards: Array = [[], [], [], []], staffs: Array[StaffBase] = []) -> Actor:
	var body := WizardScene.instantiate() as Actor
	var seat: PlayerController = PlayerController.seat_wizard(body, index, staff, cards.duplicate(true), staffs)
	if frames != null:
		seat.frames = frames
		seat.registry = registry
	body.events = bus
	body.combat = combat
	body.projectiles = projectiles
	body.spells = spells
	body.actors = actors
	body.set_local_place(at)
	_root.add_child(body)
	body.ticking = false
	return body


## An imp from the real scene (sprite, telegraph, poses) with the real data, in the tree at `at`.
func imp(at: Vector2 = Vector2.ZERO, data: EnemyBase = ImpData) -> Actor:
	return enemy(ImpData.scene, data, at)


## An enemy actor of `scene` with `data`, this world's services, in the tree at `at`, stepped
## only by hand.
## `ready`: (body) -> void, called with it before it enters play (an elite's card).
func enemy(scene: PackedScene, data: EnemyBase, at: Vector2 = Vector2.ZERO, ready: Callable = Callable()) -> Actor:
	var body: Actor = scene.instantiate() as Actor
	body.data = data
	if ready.is_valid():
		ready.call(body)
	body.set_local_place(at)
	wire(body)
	_root.add_child(body)
	body.ticking = false
	enemies.append(body)
	return body


## A scene of the imp whose body is one sprite, `picture`, in place of its loose parts: what poses
## and a page of one body are tested on, whatever the content's own bodies are made of.
static func one_sprite(picture: Texture2D) -> PackedScene:
	var body: Node = ImpData.scene.instantiate()
	var sprite := body.get_node(^"Sprite") as Sprite2D
	for part in sprite.get_children():
		sprite.remove_child(part)
		part.free()
	sprite.texture = picture
	var scene := PackedScene.new()
	scene.pack(body)
	body.free()
	return scene


## The art `body` is drawn from: its `Sprite`'s own, or its first loose part's.
static func art_of(body: Node) -> Texture2D:
	var sprite := body.get_node(^"Sprite") as Sprite2D
	if sprite.texture != null:
		return sprite.texture
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite, parts)
	return null if parts.is_empty() else parts[0].texture


## An enemy on the imp's body holding `rows` (`staffed`, big pools) at `at`, playing by `profile`
## (`exact()` when null), in this world.
func staffed_enemy(rows: Array, at: Vector2 = Vector2.ZERO, profile: AIProfile = null) -> Actor:
	var body: Actor = ImpData.scene.instantiate() as Actor
	ai(body).profile = profile if profile != null else exact()
	body.data = staffed(rows)
	body.set_local_place(at)
	wire(body)
	_root.add_child(body)
	body.ticking = false
	enemies.append(body)
	return body


## This world's services on `body` (and its AI's totems), so the autoloads are not used.
func wire(body: Actor) -> void:
	body.events = bus
	body.combat = combat
	body.projectiles = projectiles
	body.spells = spells
	body.actors = actors
	var mind: AIController = ai(body)
	if mind != null and mind.profile == null:
		mind.profile = exact()
	if mind != null and entities != null:
		mind.entities = entities
	if mind != null:
		mind.board = board


## One imp with the first wizard `distance` px to its right, in range to wind up.
func imp_facing_player(distance: float = 80.0) -> Actor:
	players[0].set_local_place(Vector2(distance, 0.0))
	return imp()


## Every open actor's body in this world's actor table, by id.
func bodies() -> Array[Actor]:
	var out: Array[Actor] = []
	var ids := PackedInt32Array()
	ids.resize(ActorsScript.ACTORS)
	var n: int = actors.open_ids(ids)
	for i in n:
		var body: Actor = actors.node_of(ids[i]) as Actor
		if body != null:
			out.append(body)
	return out


## The world's areas by name, as the Tick's `state_areas` names them (online-ready N1): its services,
## then `more` (a scene's own services), then every actor's body by actor id, in that order.
func areas(more: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"actors": actors, "projectiles": projectiles, "spells": spells, "combat": combat}
	out.merge(more)
	for body in bodies():
		out[SimHash.BODY_PREFIX + str(body.id)] = body
	return out


## `enemies` and `players` found again from the actor table (a snapshot restored made some bodies
## again): a body driven by a brain is an enemy, one by a seat a player, by actor id.
func regather() -> void:
	enemies.clear()
	players.clear()
	for body in bodies():
		if body.home_controller is AIController:
			enemies.append(body)
		elif body.home_controller is PlayerController:
			players.append(body)


## The AI in `body`'s scene (its home controller), or null.
static func ai(body: Actor) -> AIController:
	for child in body.get_children():
		if child is AIController:
			return child as AIController
	return null


## The creature look in `body`'s scene, or null.
static func look(body: Actor) -> CreatureLook:
	for child in body.get_children():
		if child is CreatureLook:
			return child as CreatureLook
	return null


## Feel on this world (its bus, actors, registry, projectiles and Spells), in the tree and stepped
## with it: what draws an enemy's telegraph lane (`Feel.lanes()`). Made once.
func with_feel() -> Node:
	if feel == null:
		audio = AudioScript.new()
		audio.events = bus as EventsScript
		audio.registry = registry
		_root.add_child(audio)
		feel = FeelScript.new()
		feel.set("audio", audio)
		feel.set("events", bus)
		feel.set("actors", actors)
		feel.set("drive_engine", false)
		feel.set("registry", registry)
		feel.set("projectiles", projectiles)
		feel.set("spells", spells)
		_root.add_child(feel)
		# The tests look at the enemies' lanes, which the setting hides by default.
		feel.call(&"set_enemy_telegraphs", true)
	return feel


## The telegraph lanes Feel draws (`with_feel` first).
func lanes() -> Node:
	return with_feel().call("lanes") as Node


## `count` physics frames: the actor, then the body moves, then Combat, the projectiles and
## Spells (and Feel, when there is one).
func run(body: Actor, count: int) -> void:
	for i in count:
		body.step(STEP)
		body.set_local_place(body.position + body.velocity * STEP)
		combat.step(STEP)
		projectiles.step(STEP)
		spells.call("step", STEP)
		board.step(STEP)
		if feel != null:
			feel.call("step", STEP)


## `count` physics frames of every enemy, then the systems.
func run_all(count: int) -> void:
	for i in count:
		for body in enemies:
			if is_instance_valid(body) and body.is_inside_tree():
				body.step(STEP)
				body.set_local_place(body.position + body.velocity * STEP)
		combat.step(STEP)
		projectiles.step(STEP)
		spells.call("step", STEP)
		board.step(STEP)
		if entities != null:
			entities.step(STEP)


func free_all() -> void:
	AIController.think_every = AIController.THINK_EVERY
	for body in enemies:
		if is_instance_valid(body):
			body.free()
	enemies.clear()
	for body in players:
		if is_instance_valid(body):
			body.free()
	players.clear()
	if feel != null and is_instance_valid(feel):
		feel.free()
	feel = null
	if audio != null and is_instance_valid(audio):
		audio.clear_world()
		audio.music.stop()
		audio.ambience.stop()
		audio.buses.reset()
		audio.free()
	audio = null
	for node: Node in [combat, spells, registry, projectiles, actors]:
		if node != null and is_instance_valid(node):
			node.free()
	bus = null
	combat = null
	spells = null
	registry = null
	projectiles = null
	actors = null
	bus = null
