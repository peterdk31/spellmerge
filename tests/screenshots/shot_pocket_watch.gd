extends "res://tests/support/relic_clip.gd"
## The Pocket Watch in play (the owner, 2026-12-26), two wizards:
##
## - `full_room`: a room of foes at its throat, their shots in the air, stopped by player one; both players
##   go on moving and casting among them, and time goes on.
## - `boss_pattern`: a boss's own pattern in the middle of its attack, stopped and let go.
##
## `-- <clip>` takes that one alone.

const WATCH: StringName = &"pocket_watch"
const BOSS: EnemyBase = preload("res://content/bosses/last_mourner/last_mourner.tres")
## How many of the boss's shots are in the air as it is stopped, and the most ticks waited for them.
const BOSS_SHOTS: int = 14
const BOSS_WAIT: int = 1500
const SHOOTERS: Array[StringName] = [&"ember_imp", &"bone_husk", &"spitter", &"rime_crook", &"bone_scepter", &"ember_imp", &"spitter"]


func take() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	if not _seat_two():
		return
	var watch: Array[StringName] = [WATCH]
	if (only.is_empty() or only.has("full_room")) and (not await _start(PINNED_ROOM, watch) or not await _full_room()):
		return
	if (only.is_empty() or only.has("boss_pattern")) and await _start(PINNED_ROOM, watch):
		await _boss_pattern()


func _full_room() -> bool:
	var middle: Vector2 = _clear_spot(Vector2(128.0, 40.0))
	_put(_one, middle + Vector2(-90.0, 14.0))
	_put(_two, middle + Vector2(-130.0, -24.0))
	var foes: Array[Actor] = []
	for i in SHOOTERS.size():
		var data := root.get_node("Registry").call("get_resource", &"enemies", SHOOTERS[i]) as EnemyBase
		var foe := data.scene.instantiate() as Actor
		foe.data = data
		foes.append(_stand(foe, middle + Vector2(70.0 + 38.0 * (i % 3), -40.0 + 40.0 * (i / 3) + 12.0 * (i % 3))))
	return await _stopped("full_room", middle, 40, foes)


func _boss_pattern() -> bool:
	var middle: Vector2 = _clear_spot(Vector2(128.0, 40.0))
	_put(_one, middle + Vector2(-70.0, 30.0))
	_put(_two, middle + Vector2(-110.0, -20.0))
	var boss := BOSS.scene.instantiate() as Actor
	boss.data = BOSS
	_stand(boss, middle + Vector2(60.0, 0.0))
	return await _stopped("boss_pattern", middle, 60, [boss] as Array[Actor])


## The watch used once `foes` have shots in the air (after `at_least` ticks), and the clip of it.
func _stopped(clip: String, middle: Vector2, at_least: int, foes: Array[Actor]) -> bool:
	var stopped: StoppedTime = _one.actors.stopped
	_one.health.max_health = 1000.0
	_one.health.health = 1000.0
	_two.health.max_health = 1000.0
	_two.health.health = 1000.0
	await settle(at_least)
	if clip == "boss_pattern" and not await wait_for(_boss_shoots, BOSS_WAIT):
		fail("the boss never had %d shots in the air" % BOSS_SHOTS)
		return false
	if clip == "full_room":
		_volleys(foes[0], middle)
		await settle(10)
	var frames: Array[Image] = []
	for tick in 190:
		if tick == 12:
			_use(WATCH)
		if tick == 24:
			_walks[0].move = Vector2(0.6, -0.5)
			_walks[1].move = Vector2(0.5, 0.6)
			_walks[0].held = 0
		elif tick == 80:
			_walks[0].move = Vector2(-0.4, 0.5)
			_walks[1].move = Vector2.ZERO
		elif tick == 125:
			_walks[0].move = Vector2.ZERO
			_walks[0].held = -1
		if tick == 20 and not stopped.is_on():
			fail("time does not stand still")
			return false
		if tick % EVERY == 0:
			frames.append(crop_round(await grab(), on_screen(middle), HALF))
		await settle(1)
	_keep(frames, clip)
	for foe in foes:
		if is_instance_valid(foe):
			foe.queue_free()
	return true


## Three arcs of `foe`'s shots on their way to the players: what is in the air of a full room.
func _volleys(foe: Actor, middle: Vector2) -> void:
	for row in 3:
		for i in 7:
			var way: Vector2 = Vector2.from_angle(PI + (i - 3) * 0.16)
			_one.projectiles.spawn(foe.caster_number(), middle + Vector2(110.0, 0.0) + way * (60.0 + 34.0 * row), way * 60.0, 5.0, 5.0, _one.projectiles.LAYER_PLAYER)


func _boss_shoots() -> bool:
	var shots: Node = _one.projectiles
	var count: int = 0
	for slot in shots._high:
		if shots.is_alive(slot) and _one.actors.team_of(shots.get_actor_of(slot)) == _one.actors.TEAM_ENEMIES:
			count += 1
	return count >= BOSS_SHOTS
