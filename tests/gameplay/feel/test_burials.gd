extends "res://tests/support/suite.gd"
## Dead bosses buried where they fell (gameplay/feel/burials.gd, `BossBurial`): the body's own drawing is
## taken in the moment it dies, with no jump, settles on its grave's ground, its parts go in the stages
## they name, and it is over in its seconds; its ground is `EntranceLook`'s, backwards. Through Feel's
## `enemy_died` such a body leaves no pieces, and one with no burial goes as ever.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ItemsScript := preload("res://gameplay/items/items.gd")
const STEP: float = 1.0 / 60.0
const SECONDS: float = 2.0

var _world: Fixture
var _burials: Burials
var _look: EntranceLook
var _cues: Array[StringName] = []


func before_each() -> void:
	_world = Fixture.new(root)
	_burials = Burials.new()
	_look = own(EntranceLook.new()) as EntranceLook
	root.add_child(_look)
	_cues.clear()
	_look.play_cue = func(cue: StringName, _actor: int, _at: Vector2) -> void: _cues.append(cue)


func after_each() -> void:
	_burials.clear()
	_world.free_all()


static func _burial() -> BossBurial:
	var burial := BossBurial.new()
	burial.seconds = SECONDS
	for row: Array in [[&"cloak", 0.2, 0.8], [&"home", 0.5, 1.3], [&"open", 0.6, 1.0], [&"staff", 1.0, 1.9]]:
		var stage := EntranceStage.new()
		stage.id = row[0]
		stage.from = row[1]
		stage.to = row[2]
		stage.cue = row[0]
		burial.stages.append(stage)
	burial.wisps_in = &"cloak"
	burial.lent_in = &"home"
	burial.breaks_in = &"open"
	return burial


## A boss of one part that is buried 40 px deep by the stage `staff`.
func _boss(at: Vector2, burial: BossBurial = _burial()) -> Actor:
	var data := EnemyBase.new()
	data.boss = true
	data.burial = burial
	var body := Actor.new()
	body.data = data
	body.add_child(Hurtbox.new())
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	body.add_child(sprite)
	var staff := BodyPart.new()
	staff.name = "Staff"
	staff.texture = ImageTexture.create_from_image(Image.create(8, 32, false, Image.FORMAT_RGBA8))
	staff.position = Vector2(0.0, -16.0)
	staff.comes = &"staff"
	staff.buried = 40.0
	sprite.add_child(staff)
	body.add_child(BodyLamp.new())
	_world.add(body, at)
	return body


func test_its_data_is_checked() -> void:
	check_equal(_burial().problems("it"), PackedStringArray(), "sound")
	var wrong: BossBurial = _burial()
	wrong.keeps_clear = -1.0
	wrong.breaks_in = &"never"
	check_equal(wrong.problems("it").size(), 2, "each fault told")
	var data := EnemyBase.new()
	data.id = &"it"
	data.burial = _burial()
	var phase := EnemyPhase.new()
	phase.bursts = true
	data.phases = [phase] as Array[EnemyPhase]
	var told: String = "\n".join(data.problems())
	check(told.contains("no boss") and told.contains("nothing is left to bury"), "only a boss's, and none that bursts")


func test_its_parts_go_in_the_stages_they_name() -> void:
	var burial: BossBurial = _burial()
	check_equal([burial.came(&"staff", 0.0), burial.came(&"staff", 1.9), burial.came(&"other", 1.9)], [1.0, 0.0, 1.0], "there until its stage; what names none stays")
	check_equal([burial.loosened(&"staff", 0.0), burial.loosened(&"staff", 1.0)], [1.0, 0.0], "at rest before it goes")


func test_it_is_taken_as_it_was_and_goes_down() -> void:
	var body: Actor = _boss(Vector2(100.0, 100.0))
	var part := body.get_node("Sprite/Staff") as BodyPart
	part.take_rest()
	var was: Vector2 = part.global_position
	check(_burials.bury(body, (body.get_node("Sprite") as Sprite2D).global_transform, 0.0), "taken")
	_burials.dig(body.id, Vector2(110.0, 104.0))
	check(part.global_position.distance_to(was) < 0.01, "where it was drawn")
	check(body.get_node_or_null("Sprite") == null and _burials.going[0].held.get_child_count() == 2, "its own drawing and its lamp, not copies")
	var last: Vector2 = was
	for frame in ceili(0.95 / STEP):
		_burials.step(STEP)
		check(part.global_position.distance_to(last) <= 1.6, "no jump (frame %d)" % frame)
		last = part.global_position
	check(last.distance_to(was + Vector2(10.0, 4.0)) <= 1.5, "settled over its grave (%s)" % last)
	for frame in ceili(0.98 / STEP):
		_burials.step(STEP)
	check(part.global_position.y > 104.0 + 20.0, "in the ground")
	for frame in 8:
		_burials.step(STEP)
	check(_burials.going.is_empty(), "over in its seconds")


func test_its_ground_opens_takes_it_and_closes() -> void:
	var prop: PropBase = (load("res://content/props/tombstone_round/tombstone_round.tres") as PropBase).duplicate() as PropBase
	prop.lends_light = true
	_world.add(PropBody.make(prop), Vector2(200.0, 100.0))
	var body: Actor = _boss(Vector2(100.0, 100.0))
	_burials.bury(body, Transform2D(0.0, Vector2(100.0, 100.0)), 0.0)
	for frame in ceili(SECONDS / STEP) - 1:
		_burials.step(STEP)
		_look.step(_world.table, STEP, _burials)
	check_equal(_cues, [&"cloak", &"home", &"open", &"staff"] as Array[StringName], "each stage's cue, once")
	check_equal(_look.lenders_of(body), PackedVector2Array([Vector2(200.0, 100.0)]), "its light goes to the grave near")
	for frame in ceili((EntranceLook.CLOSES + 0.2) / STEP):
		_burials.step(STEP)
		_look.step(_world.table, STEP, _burials)
	check_equal(_look.drawn(), 0, "closed over it")


func test_one_with_no_burial_or_no_parts_is_not_taken() -> void:
	check(not _burials.bury(_boss(Vector2(100.0, 100.0), null), Transform2D.IDENTITY, 0.0), "no burial")
	var bare: Actor = _boss(Vector2(150.0, 100.0))
	bare.get_node("Sprite/Staff").free()
	check(not _burials.bury(bare, Transform2D.IDENTITY, 0.0) and bare.get_node_or_null("Sprite") != null, "no parts")
	_burials.bury(_boss(Vector2(100.0, 100.0)), Transform2D.IDENTITY, 0.0)
	_burials.clear()
	check(_burials.going.is_empty(), "a new world has none of the last one's")


func test_feel_buries_it_whole_and_others_break_as_ever() -> void:
	for buried: bool in [true, false]:
		var events := own(EventsScript.new()) as EventBus
		var feel: FeelScript = own(FeelScript.new()) as FeelScript
		feel.events = events
		feel.actors = _world.table
		root.add_child(feel)
		var body: Actor = _boss(Vector2(100.0, 100.0), _burial() if buried else null)
		events.enemy_died.emit(0, body, Vector2(100.0, 100.0), -1)
		check_equal((feel.get(&"_burials") as Burials).going.size(), 1 if buried else 0, "buried by its data")
		check_equal(feel.remnants().left, 0 if buried else 1, "its pieces fly only when it is not")


## The orchestrator, 2026-12-22: "Loot appears as after any boss, not under the sinking staff."
func test_what_it_leaves_lies_clear_of_its_grave() -> void:
	var projectiles := own(ProjectilesScript.new()) as ProjectilesScript
	var events := own(EventsScript.new()) as EventBus
	var items: ItemsScript = own(ItemsScript.new()) as ItemsScript
	items.actors = _world.table
	items.projectiles = projectiles
	items.events = events
	for node: Node in [projectiles, items]:
		root.add_child(node)
	for buried: bool in [true, false]:
		var body: Actor = _boss(Vector2(100.0, 100.0), _burial() if buried else null)
		var clear: Vector2 = BossBurial.beside(body.data, body.place(), projectiles.grid())
		check_equal(clear, Vector2(100.0, 160.0) if buried else Vector2(100.0, 100.0), "beside its grave, never up behind its staff")
		body.die(ActorsScript.NONE)
		items.call("_on_item_drop_requested", body.id, ItemStack.of(ItemKinds.POTION, &"any", 1))
		var lies: Vector2 = items.lying().back().at
		check((lies.distance_to(Vector2(100.0, 100.0)) > 36.0) == buried, "where its data says (%s)" % lies)


## Every boss of the game with a burial: nothing of it is left over the ground as it ends.
func test_every_burial_takes_all_of_its_body() -> void:
	var registry: Node = root.get_node("Registry")
	for id: StringName in registry.call("get_ids", &"bosses"):
		var data := registry.call("get_resource", &"bosses", id) as EnemyBase
		# One that stays is left lying (`test_one_that_stays...`).
		if data.burial == null or data.burial.stays:
			continue
		var body := data.scene.instantiate() as Actor
		body.data = data
		_world.add(body, Vector2(300.0, 300.0))
		check(body.get_node_or_null("Face") == null, "%s: a face is not taken with it" % id)
		var sprite := body.get_node("Sprite") as Sprite2D
		check(_burials.bury(body, sprite.global_transform, 0.0), "%s: taken" % id)
		var one: Burials.Going = _burials.going.back()
		while one.into + 2.0 * STEP < data.burial.seconds:
			_burials.step(STEP)
		for part in one.parts:
			check_equal(data.burial.came(part.comes, one.into), 0.0, "%s: %s goes in a stage" % [id, part.name])
			if part is SpiritBody or part.texture == null:
				continue
			# The top of its art, not of its picture's empty edge.
			var used: Rect2i = part.texture.get_image().get_used_rect()
			var corner: Vector2 = part.offset + Vector2(used.position) - (part.texture.get_size() * 0.5 if part.centered else Vector2.ZERO)
			check((part.global_transform * corner).y > 300.0 + BodyPart.FLOOR_UNDER, "%s: %s is under the ground" % [id, part.name])
		_burials.clear()


func test_a_world_gone_takes_it_along() -> void:
	var body: Actor = _boss(Vector2(100.0, 100.0))
	_burials.bury(body, Transform2D(0.0, Vector2(100.0, 100.0)), 0.0)
	check(_burials.going[0].held.get_parent() == body.get_parent(), "among the bodies, drawn in their order")
	_burials.going[0].held.free()
	_burials.step(STEP)
	check(_burials.going.is_empty(), "forgotten")


func test_one_that_stays_is_left_lying_until_another_world_stands() -> void:
	var burial: BossBurial = _burial()
	burial.stays = true
	var body: Actor = _boss(Vector2(100.0, 100.0), burial)
	_burials.bury(body, (body.get_node("Sprite") as Sprite2D).global_transform, 0.0)
	for frame in ceili(SECONDS / STEP) + 30:
		_burials.step(STEP)
	check(_burials.going.is_empty() and _burials.lying.size() == 1, "over, and lying there")
	var left: Node2D = _burials.lying[0]
	check(is_instance_valid(left) and left.is_visible_in_tree(), "still drawn")
	_burials.clear()
	check(_burials.lying.is_empty() and (not is_instance_valid(left) or left.is_queued_for_deletion()), "gone with its world")


## A boss's night (`BossNight`, `PhaseLook.night`): it falls slowly in the phase that asks for it, stays while its boss is on
## its way out, and lifts once it is gone.
func test_a_bosss_night_falls_and_lifts_slowly() -> void:
	var body: Actor = _boss(Vector2(100.0, 100.0))
	for dark: float in [-1.0, 0.8, -1.0]:
		var phase := EnemyPhase.new()
		phase.look = PhaseLook.new()
		phase.look.night = dark
		body.data.phases.append(phase)
	var night := BossNight.new()
	body.phases = own(Phases.new()) as Phases
	body.phases.current = 0
	body.seen.made()
	night.step(_world.table.view, _burials, STEP)
	check_equal(night.night, 0.0, "a phase that says none has none")
	body.phases.current = 2
	night.step(_world.table.view, _burials, STEP)
	check(night.night > 0.0 and night.night < 0.01, "it falls, it does not drop")
	for frame in 600:
		night.step(_world.table.view, _burials, STEP)
	check(is_equal_approx(night.night, 0.8), "as dark as the last phase that said so")
	check(night.reach() > 1000.0, "and the lamps far off are out")
	_burials.bury(body, (body.get_node("Sprite") as Sprite2D).global_transform, 0.0)
	_world.table.close(body.id)
	for frame in 30:
		night.step(_world.table.view, _burials, STEP)
	check(is_equal_approx(night.night, 0.8), "dark while it goes")
	_burials.clear()
	night.step(_world.table.view, _burials, STEP)
	check(night.night < 0.8 and night.night > 0.79, "then the light comes back, slowly")
