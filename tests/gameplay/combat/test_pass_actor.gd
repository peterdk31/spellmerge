extends "res://tests/support/relic_rig.gd"
## A caster that spares one actor (`ProjectileManager.set_pass_actor`; a soul spares its summoner, the
## owner, 2026-12-04, gameplay/ai/README.md, "Souls"): its spells pass through that actor's body whatever
## its layer, and what they cast in turn (a blast, a chain's jump, an `on hit` trigger's payload, a beam)
## passes it too, while every other body is hit as before. The spared actor is carried in each shot's
## hit mask (`hits_of`, SPARE_SHIFT), so the native kernel and the GDScript test it alike. It is state:
## hashed, and kept through a snapshot. Real wizards, real cards (the relic rig): seat 0 casts, seat 1's
## wizard is the one spared.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")


func _fresh() -> void:
	_world.free_all()
	_world = Fixture.new(root)


func _as_cards(combo: Array) -> Array[StringName]:
	var cards: Array[StringName] = []
	cards.assign(combo)
	return cards


## Seat 0's wizard holding `cards`, sparing seat 1's wizard at `spared_at` when `spare` (turned to the
## enemies' team when `turned`: a chain jumps to foes only), and a foe at each of `foes`: [caster,
## spared, foes].
func _room(cards: Array, spared_at: Vector2, foes: Array[Vector2], spare: bool, turned: bool = false) -> Array:
	var body: Actor = _wizard(_as_cards(cards))
	var spared: Actor = _wizard([&"bolt"], &"", 1, spared_at)
	if turned:
		_world.table.set_driver(spared.id, ActorsScript.TEAM_ENEMIES, ActorsScript.NONE)
		_world.run(1, false)
	var bodies: Array[Node2D] = []
	for at: Vector2 in foes:
		bodies.append(_foe(at))
	if spare:
		_world.projectiles.set_pass_actor(body.id, spared.id)
	return [body, spared, bodies]


## Casts `cards` with and without sparing seat 1's wizard: without, it is hit (so the test is not
## empty); with, it is untouched and every foe still is hit. Each on the native kernel (where it is
## loaded) and on the GDScript, its reference.
func _check_spares(what: String, cards: Array, spared_at: Vector2, foes: Array[Vector2], seconds: float = 1.5, turned: bool = false) -> void:
	for native: bool in [true, false]:
		for spare: bool in [false, true]:
			_check_spare(what + (" (native)" if native else " (gdscript)"), cards, spared_at, foes, seconds, turned, native, spare)


func _check_spare(what: String, cards: Array, spared_at: Vector2, foes: Array[Vector2], seconds: float, turned: bool, native: bool, spare: bool) -> void:
	_world.projectiles.set_native(native)
	var room: Array = _room(cards, spared_at, foes, spare, turned)
	var spared: Dictionary = _watch(room[1] as Actor)
	var struck: Array[Dictionary] = []
	for foe: Node2D in room[2]:
		struck.append(_watch(foe))
	_cast_out(room[0] as Actor, seconds)
	if not spare:
		check(not _untouched(spared), "%s: unspared, it hits the one in its way: %s" % [what, _landed_on(spared)])
	else:
		check_equal(_landed_on(spared), [0, 0, 0.0], "%s: it passes the one it spares" % what)
		for n in struck.size():
			check(not _untouched(struck[n]), "%s: and still hits foe %d: %s" % [what, n, _landed_on(struck[n])])
	_fresh()


func test_a_bolt_passes_the_spared_body_and_hits_the_foe_behind() -> void:
	_check_spares("a bolt", [&"bolt"], Vector2(0.0, 40.0), [Vector2(0.0, 90.0)])


func test_a_blast_round_it_passes_the_spared_body() -> void:
	_check_spares("a blast", [&"fire", &"blast", &"pulse"], Vector2(16.0, 0.0), [Vector2(0.0, 18.0)])


func test_a_chain_never_jumps_to_the_spared_body() -> void:
	# The bolt hits the first foe; the spared wizard (turned: a chain jumps to foes only, as an elite is
	# to a wizard's soul) is the nearest body to jump to, the second foe next.
	_check_spares("a chain", [&"lightning", &"chain", &"bolt"], Vector2(24.0, 50.0), [Vector2(0.0, 50.0), Vector2(-40.0, 50.0)], 1.5, true)


func test_an_on_hit_triggers_payload_passes_the_spared_body() -> void:
	# The bolt hits the foe below; its nova of bolts flies out round it, past the spared wizard beside it
	# to the other foe on the far side.
	_check_spares("an on hit nova", [&"on_hit", &"bolt", &"fire", &"nova", &"bolt"], Vector2(30.0, 50.0), [Vector2(0.0, 50.0), Vector2(-30.0, 50.0)])


func test_a_beam_passes_the_spared_body_to_the_foe_behind() -> void:
	# Rays of a caster that spares an actor are walked one by one (`ray_walks`), as for a ward's.
	_check_spares("a beam", [&"lightning", &"beam"], Vector2(0.0, 40.0), [Vector2(0.0, 90.0)], 1.0)


func test_a_body_that_belongs_to_the_spared_actor_is_still_hit() -> void:
	# Its other souls and totems name it as their owner (`set_target_owner`): only its own body is
	# spared, so a bolt through it stops at the body of its behind it.
	for native: bool in [true, false]:
		_world.projectiles.set_native(native)
		var room: Array = _room([&"bolt"], Vector2(0.0, 40.0), [Vector2(0.0, 90.0)], true)
		var spared: Actor = room[1]
		var its: Node2D = (room[2] as Array)[0]
		check(_world.projectiles.set_target_owner(its, spared.id), "the body behind belongs to the spared one")
		var seen: Dictionary = _watch(spared)
		var struck: Dictionary = _watch(its)
		_cast_out(room[0] as Actor, 1.5)
		check_equal(_landed_on(seen), [0, 0, 0.0], "native %s: the spared body is passed" % native)
		check(not _untouched(struck), "native %s: what belongs to it is hit: %s" % [native, _landed_on(struck)])
		_fresh()


func test_the_mask_and_its_end() -> void:
	var room: Array = _room([&"bolt"], Vector2(0.0, 40.0), [], true)
	var body: Actor = room[0]
	var spared: Actor = room[1]
	var pm: ManagerScript = _world.projectiles
	check_equal(pm.spared_by(body.id), spared.id, "it spares seat 1's wizard")
	check_equal(pm.spared_by(spared.id), -1, "the spared one spares nobody")
	var mask: int = pm.hits_of(body.id)
	# Every layer but its own side's posts (a totem's: `own_post`), which its side's spells pass.
	var plain: int = ManagerScript.ACTOR_LAYERS & ~pm.own_post(body.id)
	check_equal(pm.own_post(body.id), ManagerScript.LAYER_POST, "a wizard's side's posts")
	check_equal(mask & ((1 << ManagerScript.SPARE_SHIFT) - 1), plain, "its layers are untouched")
	check_equal(mask & ManagerScript.SPARE_OWNED, 0, "its own body, not what belongs to it")
	check(ManagerScript.spares(mask, _world.table.key_of(spared.id), spared.id), "the mask spares its body (by its key)")
	check(not ManagerScript.spares(mask, _world.table.key_of(body.id), body.id), "and nobody else")
	check(not ManagerScript.spares(mask, -spared.id - 1, spared.id), "nor a body that belongs to it (no actor's own: a key below 0)")
	check(not ManagerScript.spares(ManagerScript.ACTOR_LAYERS, -1, -1), "a mask sparing nobody spares nothing")
	check(pm.passes_target(body.id, spared), "passes_target says so")
	pm.set_pass_actor(body.id, -1)
	check_equal(pm.spared_by(body.id), -1, "ended")
	check_equal(pm.hits_of(body.id), plain, "its mask is the plain one again")


func test_the_spared_actor_is_state_hashed_and_kept_through_a_snapshot() -> void:
	var body: Actor = _wizard([&"bolt"])
	var spared: Actor = _wizard([&"bolt"], &"", 1, Vector2(0.0, 40.0))
	var hash_bare: int = SimHash.of(_world.projectiles)
	_world.projectiles.set_pass_actor(body.id, spared.id)
	check(SimHash.of(_world.projectiles) != hash_bare, "state: in the manager's hash")
	var areas: Dictionary = {"projectiles": _world.projectiles}
	var snapshot: Snapshot = Snapshot.take(areas)
	_world.projectiles.set_pass_actor(body.id, -1)
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	check_equal(_world.projectiles.spared_by(body.id), spared.id, "restored with the snapshot")
	var seen: Dictionary = _watch(spared)
	_cast_out(body, 1.5)
	check_equal(_landed_on(seen), [0, 0, 0.0], "and its bolt passes the spared wizard")


## A summoner's side (`set_pass_owned`): its spells pass every body that belongs to it (its souls),
## but its own body and every other are hit as before.
func test_a_caster_that_passes_what_belongs_to_it() -> void:
	for native: bool in [true, false]:
		for on: bool in [false, true]:
			_world.projectiles.set_native(native)
			var body: Actor = _wizard([&"bolt"])
			var its: Node2D = _foe(Vector2(0.0, 40.0))
			var behind: Node2D = _foe(Vector2(0.0, 90.0))
			check(_world.projectiles.set_target_owner(its, body.id), "the body in the way belongs to the caster")
			_world.projectiles.set_pass_owned(body.id, on)
			var mask: int = _world.projectiles.hits_of(body.id)
			check_equal((mask & ManagerScript.SPARE_OWNED) != 0, on, "the mask says so")
			check(not ManagerScript.spares(mask, _world.table.key_of(body.id), body.id), "never its own body")
			var seen: Dictionary = _watch(its)
			var struck: Dictionary = _watch(behind)
			_cast_out(body, 1.5)
			if on:
				check_equal(_landed_on(seen), [0, 0, 0.0], "native %s: its bolt passes what belongs to it" % native)
				check(not _untouched(struck), "native %s: and hits the foe behind: %s" % [native, _landed_on(struck)])
			else:
				check(not _untouched(seen), "native %s: off, it hits what belongs to it: %s" % [native, _landed_on(seen)])
			_fresh()


func test_a_caster_that_passes_what_belongs_to_it_is_still_hit_by_its_own_return() -> void:
	var body: Actor = _wizard([&"return", &"bolt"])
	_world.projectiles.set_pass_owned(body.id, true)
	var seen: Dictionary = _watch(body)
	_cast_out(body)
	check(not _untouched(seen), "its returning bolt hits it as before: %s" % [_landed_on(seen)])


func test_passing_what_belongs_to_it_is_state() -> void:
	var body: Actor = _wizard([&"bolt"])
	var hash_bare: int = SimHash.of(_world.projectiles)
	_world.projectiles.set_pass_owned(body.id, true)
	check(SimHash.of(_world.projectiles) != hash_bare, "in the manager's hash")
	var areas: Dictionary = {"projectiles": _world.projectiles}
	var snapshot: Snapshot = Snapshot.take(areas)
	_world.projectiles.set_pass_owned(body.id, false)
	check(snapshot.restore(areas).is_empty(), "restored")
	check(_world.projectiles.passes_owned(body.id), "kept through a snapshot")
