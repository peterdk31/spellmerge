extends "res://tests/support/suite.gd"
## How a sheep is drawn (`sheep_looks.gd`, `sheep_look.gd`; the Polymorph card) from its body's state alone: into the
## wool and out of it with no jump, half-way in for one that joins late, everything of the body's given back.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const LooksScript := preload("res://gameplay/feel/sheep_looks.gd")
const LookScript := preload("res://gameplay/feel/sheep_look.gd")
const SHEEP: PolymorphKind = preload("res://content/spells/carriers/polymorph/sheep.tres")
## The seconds it is one here.
const FOR: float = 5.0
const FRAME: float = 1.0 / 60.0

var fx: Fixture
var looks: LooksScript
var _cues: Array[StringName] = []


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	looks = own(LooksScript.new()) as LooksScript
	root.add_child(looks)
	_cues.clear()
	looks.play_cue = func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: _cues.append(cue)


func after_each() -> void:
	fx.free_all()


func _foe(at: Vector2 = Vector2(200.0, 200.0)) -> Actor:
	var data: EnemyBase = Fixture.staffed([])
	data.max_health = 100.0
	var body: Actor = fx.imp(at, data)
	body.drive(null)
	return body


func _frames(body: Actor, seconds: float) -> void:
	for i in roundi(seconds / FRAME):
		if is_instance_valid(body) and body.is_inside_tree():
			body.tick_step(FRAME)
		looks.step(fx.actors, null, FRAME)


func _face(body: Actor) -> Face:
	for child in body.get_children():
		if child is Face:
			return child as Face
	return null


func test_it_puffs_into_wool_and_back_and_gives_everything_back() -> void:
	var foe: Actor = _foe()
	_frames(foe, 0.1)
	check(looks.look_of(foe) == null, "itself: drawn by its own looks")
	check(Polymorph.turn(foe, SHEEP, FOR), "turned")
	_frames(foe, FRAME)
	var look: LookScript = looks.look_of(foe)
	check(look != null, "drawn as a sheep")
	if look == null:
		return
	check_equal(looks.bursts(), 1, "wool flies")
	var last: float = look._sunk()
	check(last < 0.2, "it only begins to sink into it: %s" % last)
	for i in 40:
		_frames(foe, FRAME)
		var now: float = look._sunk()
		check(now >= last and now - last < 0.25, "no jump: %s after %s" % [now, last])
		last = now
	check_equal(last, 1.0, "all in the wool")
	_frames(foe, 4.0)
	check_equal(looks.bursts(), 0, "the puff is over")
	_frames(foe, 0.5)
	check(not foe.is_polymorphed(), "itself again")
	check(looks.look_of(foe) == look and looks.bursts() == 1, "the wool flies off it")
	last = look._sunk()
	while looks.look_of(foe) != null and last > 0.0:
		_frames(foe, FRAME)
		if is_instance_valid(look) and looks.look_of(foe) != null:
			check(look._sunk() <= last and last - look._sunk() < 0.35, "no jump back: %s after %s" % [look._sunk(), last])
			last = look._sunk()
		else:
			break
	check(looks.look_of(foe) == null, "drawn by its own looks again")
	var face: Face = _face(foe)
	if face != null:
		check(face.position == Vector2.ZERO and face.scale == Vector2.ONE, "its face is where it was")
	await process_frame
	check(foe.get_node_or_null(^"SheepLook") == null, "and nothing of it stays")


func test_one_met_half_way_is_a_sheep_at_once_without_a_puff() -> void:
	var foe: Actor = _foe()
	check(Polymorph.turn(foe, SHEEP, FOR), "turned")
	for i in 60:
		foe.tick_step(FRAME)
	_frames(foe, FRAME)
	check(looks.look_of(foe) != null, "drawn as a sheep")
	check_equal(looks.bursts(), 0, "with no puff")
	check_equal(looks.look_of(foe)._sunk(), 1.0, "all in the wool")


func test_a_hurt_makes_it_hop_and_bleat_once_a_hop() -> void:
	var foe: Actor = _foe()
	Polymorph.turn(foe, SHEEP, FOR)
	_frames(foe, 0.6)
	check(_cues.is_empty(), "quiet: %s" % [_cues])
	fx.combat.hit(0, foe, 1)
	_frames(foe, FRAME * 3.0)
	fx.combat.hit(0, foe, 1)
	_frames(foe, FRAME * 3.0)
	check(looks.look_of(foe).hop() > 0.0, "it hops")
	check_equal(_cues, [LooksScript.HURT_CUE] as Array[StringName], "and bleats once")
	_frames(foe, 1.0)
	check_equal(looks.look_of(foe).hop(), 0.0, "down again")


func test_one_that_dies_as_a_sheep_leaves_wool() -> void:
	var foe: Actor = _foe()
	Polymorph.turn(foe, SHEEP, FOR)
	_frames(foe, 1.5)
	check_equal(looks.bursts(), 0, "nothing in the air")
	foe.free()
	fx.enemies.clear()
	looks.step(fx.actors, null, FRAME)
	check_equal(looks.bursts(), 1, "its wool flies off")
	looks.step(fx.actors, null, FRAME)
	check(looks.look_of(fx.players[0]) == null, "and nothing else is drawn")


func test_a_player_s_hooves_and_bow_are_its_own_colour() -> void:
	var wizard: Actor = fx.players[0]
	Polymorph.turn(wizard, SHEEP, FOR)
	_frames(wizard, 0.2)
	var look: LookScript = looks.look_of(wizard)
	check(look != null and look.colour != Color.WHITE, "tinted")


## Itself again, and turned anew while its wool still flies off (nothing guards a body from that): the wool swells back
## from where it was, in no jump.
func test_turned_again_as_it_comes_back_it_goes_on_from_there() -> void:
	var foe: Actor = _foe()
	Polymorph.turn(foe, SHEEP, 0.6)
	for i in 120:
		_frames(foe, FRAME)
		var out: LookScript = looks.look_of(foe)
		if out != null and out.back_for > 0.1:
			break
	var look: LookScript = looks.look_of(foe)
	check(look != null and look.back_for > 0.1 and not foe.is_polymorphed(), "on its way back")
	if look == null:
		return
	Polymorph.turn(foe, SHEEP, FOR)
	var was := Vector3(look.sunk(), look._wool.scale.x, look.modulate.a)
	for i in 40:
		_frames(foe, FRAME)
		var now := Vector3(look.sunk(), look._wool.scale.x, look.modulate.a)
		check(looks.look_of(foe) == look and (now - was).abs().length() < 0.35, "frame %d in no jump: %s to %s" % [i, was, now])
		was = now
	check(was.x > 0.99 and was.z > 0.99, "a whole sheep")
