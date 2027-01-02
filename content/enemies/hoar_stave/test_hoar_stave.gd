extends "res://tests/support/suite.gd"
## The Hoar Stave (docs/milestones/crypt-enemies.md): it plants a totem, a frozen copy of its own head that shoots frost
## for it, and has nothing left for itself while that may stand. Its answer: hit the totem three times, however hard, or
## walk until it crumbles.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const FOE: EnemyBase = preload("res://content/enemies/hoar_stave/hoar_stave.tres")
## The staff a wizard's plain bolt is cast with.
const STAFF: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
## The game's tick.
const STEP: float = 1.0 / 60.0
const PLENTY: float = 10000.0
## How far it stands from its target.
const AWAY: float = 130.0

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	_world.entities = own(EntitiesScript.new()) as EntitiesScript
	_world.entities.events = _world.bus
	_world.entities.projectiles = _world.projectiles
	_world.entities.spells = _world.spells
	_world.entities.actors = _world.actors
	_world.entities.combat = _world.combat
	root.add_child(_world.entities)
	_world.players[0].health.max_health = PLENTY
	_world.players[0].health.health = PLENTY


func after_each() -> void:
	_world.free_all()


## It, by its own profile, its target AWAY from it along `way`.
func _foe(way: Vector2 = Vector2.RIGHT) -> Actor:
	_world.players[0].set_place(way * AWAY)
	var body: Actor = _world.enemy(FOE.scene, FOE, Vector2.ZERO)
	AiFixture.ai(body).profile = FOE.profile
	AiFixture.ai(body).started(body)
	return body


## `count` ticks of the world, as long as the game's own.
func _run(count: int) -> void:
	for i in count:
		for body in _world.enemies:
			if is_instance_valid(body) and body.is_inside_tree():
				body.step(STEP)
				body.move(STEP)
		_world.combat.step(STEP)
		_world.projectiles.step(STEP)
		_world.spells.call("step", STEP)
		_world.board.step(STEP)
		_world.entities.step(STEP)


func _totem(body: Actor) -> Actor:
	return _world.entities.body_of_kind(&"totem", body.id)


## Runs until its totem stands (null: none in `seconds`).
func _planted(body: Actor, seconds: float = 6.0) -> Actor:
	for i in int(seconds / STEP):
		_run(1)
		if _totem(body) != null:
			return _totem(body)
	return null


## A wizard's plain bolt strikes `totem`, flying along `way`: its push and all.
func _strike(totem: Actor, way: Vector2, damage: float = 5.0) -> void:
	_world.combat.hit(_world.players[0].id, totem, damage, way, _bolt_push())


func _bolt_push() -> float:
	var staff := _world.spells.call("compile_staff", [&"bolt"] as Array[StringName], STAFF) as CompiledStaff
	return staff.casts[0].group.spells[0].hit.knockback


func test_it_is_sound_and_the_crypts() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"crypt"] as Array[StringName], "it is the crypt's")
	check(FOE.staffs[0].staff.wind_up >= 0.8, "its totem is told long before (%.2f s)" % FOE.staffs[0].staff.wind_up)
	check_equal([FOE.coins, FOE.coins_most], [3, 5], "it carries what one of its cost does")


## The trick, and that walking on is an answer: the totem shoots, its maker does not, and it crumbles by itself.
func test_its_totem_shoots_for_it_and_crumbles() -> void:
	var body: Actor = _foe()
	var totem: Actor = _planted(body)
	check(totem != null, "it plants a totem")
	if totem == null:
		return
	check(totem.place().x > 40.0, "between itself and its target (%s)" % totem.place())
	var by: Dictionary[int, int] = {}
	_world.bus.damage_dealt.connect(func(_caster: int, target: Node, _amount: float, _at: Vector2) -> void:
		if target == _world.players[0]:
			by[0] = by.get(0, 0) + 1)
	var stood: int = 0
	while _totem(body) != null and stood < 600:
		_run(1)
		stood += 1
	check(by.get(0, 0) >= 4, "who stands still is hit again and again (%d)" % by.get(0, 0))
	check(absf(stood * STEP - SpellLimits.TOTEM_SECONDS) < 0.3, "it crumbled after its 4 s (%.2f)" % (stood * STEP))
	check_equal(body.health.health, body.health.max_health, "its maker was not hit by it")


## The answer: three hits, however small, and its maker stands open for what is left of the totem's time.
func test_three_hits_break_it_and_its_maker_stands_open() -> void:
	var body: Actor = _foe()
	var totem: Actor = _planted(body)
	if totem == null:
		check(false, "no totem")
		return
	_run(30)
	check(body.combat.open_left(body.id) > 3.0, "it is open (%.2f s left)" % body.combat.open_left(body.id))
	var stood: Vector2 = body.place()
	for n in 3:
		check(_totem(body) != null, "after %d hits it stands" % n)
		_strike(totem, Vector2.LEFT, 0.5)
		_run(20)
	check(_totem(body) == null, "the third broke it")
	check(body.combat.open_left(body.id) > 2.0, "its maker is open still (%.2f s)" % body.combat.open_left(body.id))
	_run(100)
	check(_totem(body) == null, "and plants no other meanwhile")
	check(body.place().distance_to(stood) < 2.0, "nor walks away")
	var before: float = body.health.health
	_world.combat.hit(_world.players[0].id, body, 4.0)
	check(is_equal_approx(before - body.health.health, 6.0), "a hit counts half as much again (%.1f)" % (before - body.health.health))


## Its weak moment is heard as it begins, once.
func test_its_weak_moment_is_heard() -> void:
	var cue := load("res://content/cues/hoar_stave_open.tres") as CueBase
	check(cue != null and ResourceLoader.exists("res://content/enemies/hoar_stave/sounds/%s/%s.tres" % [cue.sound, cue.sound]), "its cue has its sound")
	var heard: Array[float] = []
	var body: Actor = _foe()
	LookCues.clear()
	check(_planted(body) != null, "it plants")
	for i in 120:
		_run(1)
		LookCues.play(func(id: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void:
			if id == cue.id:
				heard.append(body.combat.open_left(body.id)))
	check_equal(heard.size(), 1, "heard once")
	check(not heard.is_empty() and heard[0] > 3.5, "as it opens (%s left)" % [heard])


## The owner, 2027-01-02: the two never overlap. Planted any way, and knocked straight back at its maker by all the
## bolts it can take and still stand, no pixel of it lies on one of its maker's.
func test_the_two_never_overlap() -> void:
	check(_bolt_push() > 50.0, "a bolt pushes (%.0f)" % _bolt_push())
	for at in 16:
		var way: Vector2 = Vector2.from_angle(TAU * at / 16.0)
		after_each()
		before_each()
		var body: Actor = _foe(way)
		var totem: Actor = _planted(body)
		if totem == null:
			check(false, "no totem toward %s" % way)
			continue
		check_equal(CopyLook.of(totem).sprite.position, (body.get_node(^"Sprite/CopyArt") as CopyArt).position, "its head sits on its post, however its maker leaned")
		check_equal(_shared(body, totem), 0, "planted toward %s they share no pixel" % way)
		var far: float = totem.place().distance_to(body.place())
		for n in int(SpellLimits.TOTEM_HITS) - 1:
			_strike(totem, -way)
			_run(20)
		check(_totem(body) != null, "two hits leave it standing")
		check_equal(_shared(body, totem), 0, "knocked back from %s they share no pixel (%s from it)" % [way, totem.place() - body.place()])
		check(totem.place().distance_to(body.place()) < far - 8.0, "the hits did push it at its maker")
		totem.set_place(body.place() + Vector2(0.0, 6.0))
		check(_shared(body, totem) > 200, "stood on its maker they would share many")


## How many art pixels of `body`, as it stands at rest, its totem's picture or post lies on.
func _shared(body: Actor, totem: Actor) -> int:
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var copy: Sprite2D = CopyLook.of(totem).sprite
	var head: Image = (load("res://content/enemies/hoar_stave/totem@2x.png") as Texture2D).get_image()
	var mine: Image = PartsPicture.of(sprite).get_image()
	var frame: int = head.get_width() / copy.hframes
	var found: int = 0
	var apart: Vector2 = totem.place() - body.place()
	for y in mine.get_height():
		for x in mine.get_width():
			if mine.get_pixel(x, y).a < 0.5:
				continue
			# This pixel from the totem's feet, in the world.
			var there: Vector2 = Vector2(0.0, -14.0) + (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(mine.get_size()) * 0.5) * 0.5 - apart
			if absf(there.x) <= TotemLook.HALF_W * TotemLook.PX and there.y <= 0.0 and there.y >= -TotemLook.HEIGHT * TotemLook.PX:
				found += 1
				continue
			var on: Vector2i = Vector2i(((there - copy.position) * 2.0 + Vector2(frame, head.get_height()) * 0.5).floor())
			if Rect2i(0, 0, frame, head.get_height()).has_point(on) and head.get_pixelv(on).a > 0.5:
				found += 1
	return found


## Which of the two is the totem: its own frozen head, not a second staff, and each hit knocks a pair of its shards
## off, a frame at a time.
func test_its_totem_is_its_frozen_head_and_shows_the_hits_it_took() -> void:
	var body: Actor = _foe()
	var totem: Actor = _planted(body)
	if totem == null:
		check(false, "no totem")
		return
	var art := body.get_node(^"Sprite/CopyArt") as CopyArt
	var copy: Sprite2D = CopyLook.of(totem).sprite
	check(not art.is_visible_in_tree(), "the body itself never shows it")
	check_equal(copy.hframes, art.hframes, "its totem wears it")
	_run(20)
	check_equal(copy.frame, 0, "whole")
	for n in 2:
		_strike(totem, Vector2.LEFT)
		for i in 30:
			var was: int = copy.frame
			_run(1)
			check(copy.frame == was or copy.frame == was + 1, "a frame at a time (%d to %d)" % [was, copy.frame])
		check_equal(copy.frame, art.steps_a_hit * (n + 1), "after %d hits" % (n + 1))
	check_equal(copy.frame, art.hframes - 1, "its last frame is the last before it breaks")


## Any other body's totem is a picture of the body, as ever.
func test_a_body_with_no_art_of_its_own_is_copied_as_it_is() -> void:
	check(CopyArt.of(null) == null, "no body, no art")
	var plain: Actor = _world.imp(Vector2(-200.0, 0.0))
	check(CopyArt.of(plain.get_node(^"Sprite") as Sprite2D) == null, "the Cinder Rod has none")
	var look := own(TotemLook.new()) as TotemLook
	look.copy_look(plain)
	check_equal(look.sprite.texture, PartsPicture.of(plain.get_node(^"Sprite") as Sprite2D), "its copy is the picture of its parts")
	check_equal(look.sprite.hframes, 1, "one frame")
