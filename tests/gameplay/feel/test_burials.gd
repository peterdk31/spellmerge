extends "res://tests/support/suite.gd"
## Dead bosses buried where they fell (gameplay/feel/burials.gd, `BossBurial`): the body's own drawing is
## taken in the moment it dies, with no jump, settles on its grave's ground, its parts go in the stages
## they name, and it is over in its seconds; its ground is `EntranceLook`'s, backwards. Through Feel's
## `enemy_died` such a body leaves no pieces, and one with no burial goes as ever.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const ItemsScript := preload("res://gameplay/items/items.gd")
const STEP: float = 1.0 / 60.0
const SECONDS: float = 2.0

var _world: Fixture
var _burials: Burials
var _look: EntranceLook
var _cues: Array[StringName] = []


func before_each() -> void:
	_world = Fixture.new(root)
	_burials = own(Burials.new()) as Burials
	root.add_child(_burials)
	_look = own(EntranceLook.new()) as EntranceLook
	root.add_child(_look)
	_cues.clear()
	_look.play_cue = func(cue: StringName, _actor: int, _at: Vector2) -> void: _cues.append(cue)


func after_each() -> void:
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
	_burials.ground_near = func(_at: Vector2) -> Vector2: return Vector2(110.0, 104.0)
	check(_burials.bury(body, (body.get_node("Sprite") as Sprite2D).global_transform, 0.0), "taken")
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


func test_what_it_leaves_lies_clear_of_its_grave() -> void:
	var items: ItemsScript = own(ItemsScript.new()) as ItemsScript
	var feet := Vector2(100.0, 100.0)
	check(is_equal_approx(items.drop_spot(feet, Vector2.INF, 44.0).distance_to(feet), 44.0), "beside it")
	check(items.drop_spot(feet).distance_to(feet) < 20.0, "any other's a step away")
