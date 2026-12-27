extends "res://tests/support/suite.gd"
## The gardens' four (CG4, docs/milestones/castle-gardens.md, "Enemies"), by their own data in a room with a
## bed: the Dibber shoots across it, the Hoe creaks before it leaps, the Watering Can brings a burnt bed
## back, and the Topiary is a bush till you pass, turns shots back, and burns well.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const CoverScript := preload("res://gameplay/cover/cover.gd")
const FIRE_BED: CoverKind = preload("res://content/cover/fire_bed/fire_bed.tres")
const FROST_BED: CoverKind = preload("res://content/cover/frost_bed/frost_bed.tres")
const DIBBER: EnemyBase = preload("res://content/enemies/dibber/dibber.tres")
const HOE: EnemyBase = preload("res://content/enemies/hoe/hoe.tres")
const CAN: EnemyBase = preload("res://content/enemies/watering_can/watering_can.tres")
const TOPIARY: EnemyBase = preload("res://content/enemies/topiary/topiary.tres")
const ALL: Array[EnemyBase] = [DIBBER, HOE, CAN, TOPIARY]
const LENT: Array[StringName] = [&"fire", &"frost", &"lightning"]
const TOUGH: float = 100000.0

var _world: AiFixture
var _cover: CoverScript = null


func before_each() -> void:
	_world = AiFixture.new(root)
	_world.entities = own(EntitiesScript.new()) as EntitiesScript
	_world.entities.events = _world.bus
	_world.entities.projectiles = _world.projectiles
	root.add_child(_world.entities)
	_wizard().health.max_health = TOUGH
	_wizard().health.health = TOUGH


func after_each() -> void:
	_world.free_all()
	_cover = null


func _wizard() -> Actor:
	return _world.players[0]


func _foe(data: EnemyBase, at: Vector2) -> Actor:
	var body: Actor = _world.enemy(data.scene, data, at)
	AiFixture.ai(body).profile = data.profile
	AiFixture.ai(body).started(body)
	return body


## A bed of `kind` over `over`, laid and entered.
func _bed(kind: CoverKind, over: Rect2) -> void:
	var layout := own(Node2D.new()) as Node2D
	var field := CoverField.new()
	field.kind = kind.id
	field.offset_left = over.position.x
	field.offset_top = over.position.y
	field.offset_right = over.end.x
	field.offset_bottom = over.end.y
	layout.add_child(field)
	_cover = own(CoverScript.new()) as CoverScript
	_cover.events = _world.bus
	_cover.actors = _world.actors
	_cover.registry = _world.registry
	_cover.projectiles = _world.projectiles
	_cover.sim = Sim.seeded(7)
	_cover.use_kinds([kind] as Array[CoverKind])
	root.add_child(_cover)
	_world.bus.room_built.emit(&"none", 0, layout)
	_world.bus.room_entered.emit(&"none", 0)
	_cover.step(AiFixture.STEP)


func _run(count: int) -> void:
	for i in count:
		_world.run_all(1)
		if _cover != null:
			_cover.step(AiFixture.STEP)


func test_their_data_is_sound_and_told_in_time() -> void:
	for data in ALL:
		check_equal(data.problems(), PackedStringArray(), "%s is sound" % data.id)
		check_equal(data.biomes, [&"gardens"] as Array[StringName], "%s lives in the gardens alone" % data.id)
		for entry in data.staffs:
			check(entry.staff.wind_up >= 0.5, "%s: %.2f s to read" % [entry.staff.display_name, entry.staff.wind_up])


## What the elements of the hits the wizard took were, by a Dibber with or without a bed beside them.
func _shot_with(bed: bool) -> Array[StringName]:
	if bed:
		_bed(FIRE_BED, Rect2(160.0, 176.0, 128.0, 32.0))
	_wizard().set_local_place(Vector2(300.0, 100.0))
	_foe(DIBBER, Vector2(150.0, 100.0))
	var with: Array[StringName] = []
	_wizard().damaged.connect(func(_by: int, _amount: float, element: StringName) -> void:
		if element != &"":
			with.append(element))
	_run(240)
	return with


func test_the_dibbers_shots_take_the_beds_element() -> void:
	check(_shot_with(true).has(&"fire"), "it went to where the fire bed is on its line")


func test_the_dibber_fights_without_a_bed() -> void:
	check_equal(_shot_with(false), [] as Array[StringName], "plain shots")
	check(_wizard().health.health < TOUGH, "that hit")


func test_the_hoe_creaks_then_is_on_you() -> void:
	_wizard().set_local_place(Vector2(200.0, 100.0))
	var body: Actor = _foe(HOE, Vector2(100.0, 100.0))
	var told: int = -1
	var hurt: int = -1
	for tick in 400:
		_run(1)
		if told < 0 and AiFixture.ai(body).brain.is_telegraphing():
			told = tick
		if _wizard().health.health < TOUGH:
			hurt = tick
			break
	check(told >= 0 and hurt >= 0, "it hacks")
	check(float(hurt - told) * AiFixture.STEP >= 0.5, "half a second after it creaks (%.2f s)" % (float(hurt - told) * AiFixture.STEP))


## The seconds till a burnt bed has an open flower again, with the Can near it or not.
func _back_after(watered: bool) -> float:
	_bed(FROST_BED, Rect2(160.0, 160.0, 96.0, 48.0))
	_wizard().set_local_place(Vector2(330.0, 100.0))
	_world.bus.floor_touched.emit(0, &"fire", Vector2(208.0, 184.0), 80.0, 0)
	_run(4)
	check_equal(_open(), 0, "burnt")
	if watered:
		_foe(CAN, Vector2(200.0, 60.0))
	var took: float = 0.0
	while _open() == 0 and took < 20.0:
		_run(1)
		took += AiFixture.STEP
	return took


func _open() -> int:
	return _world.entities.floors[0].open


func test_the_can_brings_a_burnt_bed_back() -> void:
	var watered: float = _back_after(true)
	after_each()
	before_each()
	var alone: float = _back_after(false)
	check(watered < alone * 0.6, "%.1f s with it, %.1f s alone" % [watered, alone])


## With no burnt bed near it waters an open one a throw away, whose rim then opens too; it walks for none.
func test_the_can_waters_an_open_bed_a_throw_away() -> void:
	check(_waters_from(Vector2(205.0, 70.0)), "its water lands on the open bed")
	after_each()
	before_each()
	check(not _waters_from(Vector2(205.0, 20.0)), "one farther off it leaves alone")


## Whether a Can at `at` throws water on an open bed within some seconds.
func _waters_from(at: Vector2) -> bool:
	var over := Rect2(160.0, 160.0, 96.0, 48.0)
	_bed(FROST_BED, over)
	_wizard().set_local_place(Vector2(330.0, 60.0))
	var wet: Array[bool] = [false]
	_world.bus.floor_touched.connect(func(_actor: int, element: StringName, where: Vector2, _radius: float, _tag: int) -> void:
		wet[0] = wet[0] or (element == &"water" and over.has_point(where)))
	_foe(CAN, at)
	_run(160)
	return wet[0]


func test_the_topiary_is_a_bush_till_you_pass() -> void:
	_foe(DIBBER, Vector2(0.0, 400.0)).health.max_health = TOUGH
	_wizard().set_local_place(Vector2(300.0, 100.0))
	var body: Actor = _foe(TOPIARY, Vector2(100.0, 100.0))
	_run(120)
	check(AiFixture.ai(body).is_lying() and body.position == Vector2(100.0, 100.0), "a bush")
	_wizard().set_local_place(Vector2(160.0, 100.0))
	_run(120)
	check(not AiFixture.ai(body).is_lying(), "no bush")
	check(_wizard().health.health < TOUGH, "its ring hits who stays")


## Asleep nothing drawn tells it from a bush but what its look says on purpose: no eyes, no elite's ring.
func test_nothing_tells_a_sleeping_topiary() -> void:
	_foe(DIBBER, Vector2(0.0, 400.0)).health.max_health = TOUGH
	_wizard().set_local_place(Vector2(400.0, 100.0))
	var body: Actor = _foe(TOPIARY, Vector2(100.0, 100.0))
	var ring := EliteLook.new()
	body.add_child(ring)
	ring.setup(body)
	_run(60)
	ring.step(AiFixture.STEP)
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var face := body.get_node(^"Face") as Face
	check(body.seen.is_lying() and not face.visible and ring.stage() == 0, "a bush")
	var bush: PropStateLook = (load("res://content/props/bush_cone/bush_cone.tres") as PropBase).looks[0]
	var shades: Array[Node] = body.get_children().filter(func(node: Node) -> bool: return node is CastShade)
	check_equal(shades.size(), 1, "it throws one long shade")
	var shade := shades[0] as CastShade
	check(shade.is_cast() and shade.art == bush.casts_art and shade.height == bush.casts and shade.position == Vector2.ZERO, "a bush's own")
	check(look.sprite.position.is_equal_approx(Vector2(0.0, -14.0)) and is_zero_approx(look.sprite.rotation), "it does not sway")
	for part in look.parts():
		if part is MomentPart and (part as MomentPart).there == MomentPart.There.UP:
			check(not part.visible, "%s is not there" % part.name)
	_wizard().set_local_place(Vector2(160.0, 100.0))
	for i in 60:
		_run(1)
		ring.step(AiFixture.STEP)
	check(face.visible and is_equal_approx(face.modulate.a, 1.0) and ring.stage() == EliteLook.STAGES, "up, it has both")
	check(not shade.is_cast(), "and throws its own shade, no more a bush's")


## An elite's own scene is the same body in the simulation: only its look is another.
func test_an_elites_scene_is_the_same_body() -> void:
	var plain: Node = own(RoomContents.make_body(TOPIARY)) as Node
	var elite: Node = own(RoomContents.make_body(TOPIARY, true)) as Node
	check_equal((elite.get_node(^"Sprite/Bush") as MomentPart).lies_as.id, &"bush_balls", "it lies as the other bush")
	check_equal(plain.scene_file_path, TOPIARY.scene.resource_path, "an ordinary one's scene")
	check_equal(elite.scene_file_path, TOPIARY.elite_scene.resource_path, "an elite's own")
	check_equal(own(RoomContents.make_body(HOE, true)).scene_file_path, HOE.scene.resource_path, "one with none wears its own")
	check_equal(_told(elite), _told(plain), "the same parts, with the same numbers")


## Each part of `body` but its looks: its name, its script and what its scene sets on it.
static func _told(body: Node) -> Dictionary:
	var told: Dictionary = {}
	for child in body.get_children():
		if child is Node2D:
			continue
		var numbers: Dictionary = {}
		for property in child.get_property_list():
			if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(property["usage"]) & PROPERTY_USAGE_STORAGE:
				numbers[property["name"]] = var_to_str(child.get(property["name"]))
		told[String(child.name)] = [(child.get_script() as Script).resource_path, numbers]
	return told


func test_fire_hurts_the_topiary_double() -> void:
	var body: Actor = _foe(TOPIARY, Vector2(100.0, 100.0))
	check_equal([body.health.weak_to, body.health.weak_takes], [&"fire", 2.0], "as its data says")
	check_equal(_foe(HOE, Vector2(0.0, 0.0)).health.weak_to, &"", "and nobody else")


## Drawn only: its body stays where it is hit.
func test_the_hoe_jumps_as_it_hacks_and_lands_in_a_furrow() -> void:
	LookCues.clear()
	var body: Actor = _foe(HOE, Vector2.ZERO)
	_wizard().set_local_place(Vector2(26.0, 0.0))
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var rest: float = look.sprite.position.y
	var highest: float = 0.0
	var landed: Array[StringName] = []
	for i in 120:
		_world.run_all(1)
		highest = maxf(highest, rest - look.sprite.position.y)
		LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: landed.append(cue))
	check(highest > look.leaps * 0.8, "it is up in the air: %.1f px" % highest)
	check(landed.has(&"hoe_turf"), "and comes down in the turf")


func test_the_dibber_winds_up_in_its_bloom_and_sheds_in_the_beds_colour() -> void:
	var body: Actor = _foe(DIBBER, Vector2.ZERO)
	_world.run_all(1)
	var look := body.get_node(^"CreatureLook") as CreatureLook
	var bloom := look.sprite.get_node(^"Middle") as MomentPart
	var at: Vector2 = bloom.global_position - body.global_position
	var drawn: Vector2 = body.hand_offset + body.seen.cast_rise()
	check(drawn.distance_to(at) < 8.0, "it gathers in its bloom: %s, %s" % [drawn, at])
	for element: StringName in LENT:
		check(bloom.sheds.has(element), "petals of %s" % element)
		for petal: Node in look.sprite.get_children():
			if String(petal.name).begins_with("Petal"):
				check((petal as MomentPart).lent_art.has(element), "%s has a picture for %s" % [petal.name, element])


## Tall as they are drawn, their casts start as low as every ordinary foe's, so where a cast starts is where its
## body stands and no hedge behind it is shot over; close under a room's upper wall they start clear of it.
func test_they_shoot_from_under_the_rooms_upper_wall() -> void:
	for data in ALL:
		check_equal(_foe(data, Vector2(600.0, 600.0)).hand_offset, Vector2(0.0, -12.0), "%s: its hand is where the others' is" % data.id)
	_world.projectiles.set_walls([Rect2(0.0, 40.0, 500.0, 40.0)] as Array[Rect2])
	_wizard().set_local_place(Vector2(300.0, 100.0))
	var body: Actor = _foe(DIBBER, Vector2(150.0, 100.0))
	for tick in 240:
		body.set_local_place(Vector2(150.0, 100.0))
		_run(1)
	check_equal(_world.spells.call("aim_origin_of", body.id), Vector2(150.0, 88.0), "its casts start at its hand, below the wall")
	check(_wizard().health.health < TOUGH, "its shots reach a wizard along the wall")
