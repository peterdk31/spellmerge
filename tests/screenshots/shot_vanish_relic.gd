extends "res://tests/support/relic_clip.gd"
## The relic that vanishes, in play (the owner, 2026-12-22), two wizards:
##
## - `glimmer_cape`: player one uses Glimmer Cape inside a ring of shots closing on it and steers its
##   glow round a pillar and out through the ring, player two looking on.
## - `hover_and_vanish`: the two abilities together, as the Last Mourner has them: player one, held up by
##   Thistledown, vanishes before a pit and appears on its far side, player two left behind on this one.
## - `two_capes`: both players vanish at once and cross, each in its own colour.
## - `beside_the_mourner`: player one and the Last Mourner vanish at once, side by side.
##
## `-- <clip>` takes that one alone.

const GLIMMER: StringName = &"glimmer_cape"
const HOVER: StringName = &"thistledown"
## The ring's shots: how many, how far out they start, and how fast they close.
const RING: int = 20
const RING_AT: float = 120.0
const RING_SPEED: float = 85.0
const MOURNER: EnemyBase = preload("res://content/bosses/last_mourner/last_mourner.tres")


## Drives a body that walks `way`, nothing else.
class Walker:
	extends ActorController
	var way: Vector2 = Vector2.ZERO

	func think(actor: Actor, _delta: float) -> void:
		actor.intent.move = way


func take() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	if not _seat_two():
		return
	var capes: Array[StringName] = [GLIMMER]
	if _wants(only, "glimmer_cape") and (not await _start(PINNED_ROOM, capes) or not await _vanish()):
		return
	if _wants(only, "two_capes") and (not await _start(PINNED_ROOM, capes) or not await _cross()):
		return
	if _wants(only, "beside_the_mourner") and (not await _start(PINNED_ROOM, capes) or not await _beside_the_mourner()):
		return
	if _wants(only, "hover_and_vanish") and await _start(PIT_ROOM, [GLIMMER, HOVER] as Array[StringName]):
		await _across()


static func _wants(only: PackedStringArray, clip: String) -> bool:
	return only.is_empty() or only.has(clip)


## Both players at once, past each other.
func _cross() -> bool:
	var middle: Vector2 = _clear_spot(Vector2(128.0, 40.0))
	_put(_one, middle + Vector2(-80.0, -16.0))
	_put(_two, middle + Vector2(80.0, 24.0))
	_two.inventory.add(ItemStack.of(ItemKinds.RELIC, GLIMMER, 1))
	await settle(60)
	var frames: Array[Image] = []
	for tick in 130:
		if tick == 20:
			_use(GLIMMER)
			_use(GLIMMER, 1)
			_walks[0].move = Vector2(0.75, 0.2)
			_walks[1].move = Vector2(-0.75, -0.2)
		elif tick == 84:
			_walks[0].move = Vector2.ZERO
			_walks[1].move = Vector2.ZERO
		if tick % EVERY == 0:
			frames.append(crop_round(await grab(), on_screen(middle), HALF))
		await settle(1)
	_keep(frames, "two_capes")
	return true


func _beside_the_mourner() -> bool:
	var middle: Vector2 = _clear_spot(Vector2(128.0, 40.0))
	_put(_one, middle + Vector2(-90.0, 24.0))
	_put(_two, middle + Vector2(-330.0, 24.0))
	var data := MOURNER.duplicate() as EnemyBase
	data.relics = [GLIMMER]
	var boss := data.scene.instantiate() as Actor
	boss.data = data
	_stand(boss, middle + Vector2(20.0, 30.0))
	var walker := Walker.new()
	root.add_child(walker)
	boss.drive(walker)
	await settle(150)
	var frames: Array[Image] = []
	for tick in 130:
		if tick == 20:
			_use(GLIMMER)
			ItemUses.use(boss, ItemKinds.bag_of(ItemKinds.RELIC), GLIMMER, boss.events)
			_walks[0].move = Vector2(0.4, 0.0)
			walker.way = Vector2(0.4, 0.0)
		elif tick == 84:
			_walks[0].move = Vector2.ZERO
			walker.way = Vector2.ZERO
		if tick % EVERY == 0:
			frames.append(crop_round(await grab(), on_screen(middle + Vector2(0.0, -14.0)), HALF))
		await settle(1)
	_keep(frames, "beside_the_mourner")
	boss.queue_free()
	return true


func _vanish() -> bool:
	var middle: Vector2 = _clear_spot(Vector2(128.0, 40.0))
	if not middle.is_finite():
		fail("no clear floor for the vanish")
		return false
	var from: Vector2 = middle + Vector2(-90.0, 0.0)
	var pillar: Actor = _stand(PropBody.make(STONE), middle + Vector2(-20.0, 8.0))
	_put(_one, from)
	_put(_two, middle + Vector2(110.0, 36.0))
	await settle(60)
	# The ring's caster: a foe out of the picture that does nothing itself.
	var foe := (HUSK as EnemyBase).scene.instantiate() as Actor
	foe.data = HUSK
	_stand(foe, _one.projectiles.bounds().position + Vector2(48.0, 48.0))
	foe.drive(null)
	await settle(2)
	_ring_of_shots(foe, from)
	var health: float = _one.health.health
	var frames: Array[Image] = []
	for tick in 150:
		if tick == 38:
			_use(GLIMMER)
			# Up and round the pillar, then down behind it.
			_walks[0].move = Vector2(0.8, -0.6)
		elif tick == 72:
			_walks[0].move = Vector2(1.0, 0.0)
		elif tick == 100:
			_walks[0].move = Vector2(0.8, 0.6)
		elif tick == 116:
			_walks[0].move = Vector2.ZERO
		if tick % EVERY == 0:
			frames.append(crop_round(await grab(), on_screen(middle), HALF))
		await settle(1)
	if _one.health.health < health:
		fail("the ring hit it")
		return false
	if _one.place().x < middle.x:
		fail("the glow did not get past the pillar: %s" % _one.place())
		return false
	_keep(frames, "glimmer_cape")
	pillar.queue_free()
	foe.queue_free()
	await settle(30)
	return true


## `foe`'s shots in a ring round `at`, closing on it.
func _ring_of_shots(foe: Actor, at: Vector2) -> void:
	for i in RING:
		var way: Vector2 = Vector2.from_angle(TAU * i / RING)
		_one.projectiles.spawn(foe.caster_number(), at + Vector2(0.0, -8.0) + way * RING_AT, -way * RING_SPEED, 2.6, 5.0, _one.projectiles.LAYER_PLAYER)


## Hovering, across a pit unseen.
func _across() -> bool:
	var pit: Array = _pit()
	if pit.is_empty():
		fail("no pit to cross")
		return false
	var lip: Vector2 = pit[0]
	var far: float = pit[1]
	_put(_one, lip + Vector2(-60.0, 0.0))
	_put(_two, lip + Vector2(-90.0, 20.0))
	await settle(60)
	var middle := Vector2((lip.x + far) * 0.5, lip.y)
	var frames: Array[Image] = []
	var over_unseen: bool = false
	for tick in 165:
		if tick == 10:
			_use(HOVER)
		elif tick == 40:
			_walks[0].move = Vector2.RIGHT
		elif tick == 44:
			_use(GLIMMER)
		if _one.place().x > far + 20.0:
			_walks[0].move = Vector2.ZERO
		over_unseen = over_unseen or (_one.is_gone() and _grid.is_hole(_one.place()))
		if _one.is_falling():
			fail("it fell")
			return false
		if tick % EVERY == 0:
			frames.append(crop_round(await grab(), on_screen(middle), HALF))
		await settle(1)
	if not over_unseen or not _one.is_present() or _one.place().x < far:
		fail("it did not cross the pit unseen and come back on the far side: %s" % _one.place())
		return false
	_keep(frames, "hover_and_vanish")
	return true
