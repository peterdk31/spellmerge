extends "res://tests/support/suite.gd"
## Deflect (melee I3; docs/milestones/M2-staffs.md, "Phase I: melee", "Deflect"): a shot of another
## team that touches a deflecting carrier turns off it, flies 1.7 times faster with its life
## started again, and becomes the carrier's caster's (its team, hit credit and targets); a rally
## speeds up each time. It works on every carrier that touches shots: a shot (bolt, a circling bolt, wall),
## a swing's sweep and a beam's line. With a shield on the same carrier the deflect goes first
## (owner, 2026-10-29), so the compiler lists the shield as wasted; a deflect sets off `on block`.
## Swings and beams now touch shots, so a shield on them blocks too (the parry). All are the real
## cards (the Deflect card is content/spells/modifiers/deflect/, melee I5), in the combo arena.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

var arena: ArenaScript
var enemy: int = -1
## Every shot_deflected and shot_blocked as [actor, tag].
var deflected: Array = []
var blocked: Array = []


func before_each() -> void:
	arena = ArenaScript.new(root)
	enemy = ActorSeats.enemy(arena.projectiles.actors)
	deflected.clear()
	blocked.clear()
	arena.bus.shot_deflected.connect(func(actor: int, _at: Vector2, tag: int, _shot: int) -> void: deflected.append([actor, tag]))
	arena.bus.shot_blocked.connect(func(actor: int, _at: Vector2, tag: int, _shot: int) -> void: blocked.append([actor, tag]))


func after_each() -> void:
	arena.free_all()


## An enemy shot at `at` flying with `velocity`, hitting wizards (radius 3, 3 s of life).
func _enemy_shot(at: Vector2, velocity: Vector2) -> int:
	return arena.projectiles.spawn(enemy, at, velocity, 3.0, 3.0, ManagerScript.LAYER_PLAYER)


## A real enemy bolt (its hits hurt) from `from` toward the origin; returns its slot.
func _enemy_bolt(from: Vector2) -> int:
	arena.shoot_at(from, Vector2.ZERO)
	# The cast's shot is launched on the next step.
	arena.run(1.0 / 60.0)
	for slot in 512:
		if arena.projectiles.is_alive(slot):
			return slot
	return -1


func _cast(cards: Array) -> CompiledStaff:
	var staff: CompiledStaff = arena.install_cards(0, 0, cards)
	check(arena.cast(0, 0), "%s is cast" % [cards])
	return staff


func test_a_deflecting_swing_bats_an_enemy_shot_back_as_its_casters() -> void:
	# The sweep runs from 0.12 s to 0.18 s; the enemy bolt (220 px/s, bursting out at
	# SpellLimits.SHOT_SPEED_START times it and slowing) is about 39 to 15 px away then.
	var shot: int = _enemy_bolt(Vector2(100.0, 0.0))
	var speed: float = arena.projectiles.get_velocity_of(shot).length()
	var imp: Node2D = arena.add_imp(Vector2(150.0, 0.0))
	_cast(["deflect", "katana"])
	# A deflect starts the shot's life, and so its speed curve, again: one step after it, it flies
	# 1.7 times as fast as it did one step after it was shot (`speed`).
	var steps: int = 0
	while deflected.is_empty() and steps < 15:
		arena.run(1.0 / 60.0)
		steps += 1
	arena.run(1.0 / 60.0)
	check_equal(deflected.size(), 1, "one deflect")
	check_equal(arena.projectiles.get_actor_of(shot), 0, "the shot is the swinging wizard's now")
	var way: Vector2 = arena.projectiles.get_velocity_of(shot)
	check(way.x > 0.0, "it flies out, away from the hand: %s" % way)
	check(absf(way.length() - speed * SpellLimits.DEFLECT_SPEEDUP) < 0.01, "1.7 times faster: %f, not %f" % [way.length(), speed * SpellLimits.DEFLECT_SPEEDUP])
	arena.run(1.0)
	check(arena.lost(imp) > 0, "it hits the enemies' side now")


func test_a_rally_speeds_up_each_time_and_the_shot_changes_hands() -> void:
	var shot: int = _enemy_shot(Vector2(100.0, 0.0), Vector2(-100.0, 0.0))
	check(arena.projectiles.deflect_shot(shot, 0, Vector2.RIGHT, 7), "the wizard deflects it")
	check_equal(arena.projectiles.get_actor_of(shot), 0, "it is the wizard's")
	check(arena.projectiles.get_velocity_of(shot).is_equal_approx(Vector2(170.0, 0.0)), "mirrored and 1.7 times faster")
	check(arena.projectiles.deflect_shot(shot, enemy, Vector2.LEFT, 9), "the enemy deflects it back")
	check_equal(arena.projectiles.get_actor_of(shot), enemy, "it is the enemy's again")
	check(arena.projectiles.get_velocity_of(shot).is_equal_approx(Vector2(-289.0, 0.0)), "faster again: %s" % arena.projectiles.get_velocity_of(shot))
	check_equal(deflected, [[0, 7], [enemy, 9]], "each deflect is announced with the deflecting carrier")


func test_a_shot_already_going_away_keeps_its_way() -> void:
	var shot: int = _enemy_shot(Vector2(100.0, 0.0), Vector2(100.0, 0.0))
	arena.projectiles.deflect_shot(shot, 0, Vector2.RIGHT, 7)
	check(arena.projectiles.get_velocity_of(shot).is_equal_approx(Vector2(170.0, 0.0)), "not turned back in, only faster")


func test_a_deflected_homing_shot_hunts_its_new_casters_enemies() -> void:
	# An enemy homing shot comes for the wizard; batted back, it bends onto an imp off its line.
	var shot: int = _enemy_bolt(Vector2(100.0, 0.0))
	arena.projectiles.set_homing(shot, 6.0, 200.0)
	# Off its line, far enough out that the shot, bursting out again, has slowed enough to turn.
	var imp: Node2D = arena.add_imp(Vector2(180.0, 70.0))
	_cast(["deflect", "katana"])
	arena.run(2.0)
	check_equal(deflected.size(), 1, "deflected")
	check(arena.lost(imp) > 0, "it turned onto the imp off its line")


func test_a_deflecting_orbit_turns_a_shot_behind_its_caster() -> void:
	# A deflecting bolt that circles its caster (Orbit, docs/milestones/carrier-modifiers.md Part 5)
	# guards it all round: it comes round to a shot waiting on its circle behind the wizard.
	_cast(["deflect", "orbit", "bolt"])
	var shot: int = _enemy_shot(Vector2(-36.0, 0.0), Vector2(0.0, 2.0))
	arena.run(1.0)
	check(deflected.size() >= 1, "the circling bolt deflects it")
	check_equal(arena.projectiles.get_actor_of(shot), 0, "it is the wizard's now")


func test_a_deflecting_bolt_that_flies_off_leaves_a_shot_behind_alone() -> void:
	# The same without Orbit: the bolt flies off along the aim and never meets it.
	_cast(["deflect", "bolt"])
	var shot: int = _enemy_shot(Vector2(-36.0, 0.0), Vector2(0.0, 2.0))
	arena.run(1.0)
	check_equal(deflected.size(), 0, "nothing deflects it")
	check_equal(arena.projectiles.get_actor_of(shot), enemy, "it is still the enemy's")


func test_a_deflecting_wall_sends_shots_back() -> void:
	_cast(["deflect", "wall"])
	var shot: int = _enemy_shot(Vector2(90.0, 0.0), Vector2(-60.0, 0.0))
	arena.run(1.5)
	check(deflected.size() >= 1, "the wall deflects it")
	check(arena.projectiles.get_velocity_of(shot).x > 0.0, "back the way it came")


func test_a_deflecting_beam_mirrors_a_shot_crossing_it() -> void:
	_cast(["deflect", "beam"])
	var shot: int = _enemy_shot(Vector2(100.0, -30.0), Vector2(0.0, 150.0))
	arena.run(0.3)
	check_equal(deflected.size(), 1, "the beam deflects it")
	var way: Vector2 = arena.projectiles.get_velocity_of(shot)
	check(way.y < 0.0 and is_equal_approx(way.length(), 150.0 * SpellLimits.DEFLECT_SPEEDUP), "mirrored off the line, faster: %s" % way)


func test_a_shielded_swing_parries_and_a_shielded_beam_blocks() -> void:
	_enemy_shot(Vector2(60.0, 0.0), Vector2(-200.0, 0.0))
	_cast(["shield", "katana"])
	arena.run(0.3)
	check_equal(blocked.size(), 1, "the swing's shield stops the shot (the parry)")
	check_equal(deflected.size(), 0, "nothing deflected")
	blocked.clear()
	arena.install_cards(1, 0, ["shield", "beam"])
	arena.place_caster(1, Vector2(0.0, 200.0))
	arena.cast(1, 0)
	_enemy_shot(Vector2(100.0, 170.0), Vector2(0.0, 150.0))
	arena.run(0.4)
	check_equal(blocked.size(), 1, "a beam's shield stops a shot crossing it too")


func test_deflect_goes_first_so_a_shield_beside_it_is_wasted() -> void:
	var staff: CompiledStaff = arena.install_cards(0, 0, ["shield", "deflect", "katana"])
	check(staff.wasted.has(0), "the shield is listed as wasted: %s" % [staff.wasted])
	_enemy_shot(Vector2(60.0, 0.0), Vector2(-200.0, 0.0))
	arena.cast(0, 0)
	arena.run(0.3)
	check_equal(deflected.size(), 1, "the shot is deflected")
	check_equal(blocked.size(), 0, "not blocked")
	# On a dash the shield is a barrier on the caster, which a deflect does not replace.
	check(not arena.install_cards(0, 0, ["shield", "deflect", "dash"]).wasted.has(0), "a dash keeps its shield")


func test_a_deflect_sets_off_on_block() -> void:
	# The nova goes off where the shot was turned and chills an imp beside it, out of the arc.
	var imp: Node2D = arena.add_imp(Vector2(30.0, -32.0))
	_enemy_shot(Vector2(60.0, 0.0), Vector2(-200.0, 0.0))
	_cast(["on_block", "deflect", "katana", "frost", "nova", "bolt"])
	arena.run(1.0)
	check_equal(deflected.size(), 1, "deflected")
	check(arena.was_given(imp, &"chill"), "the block's nova chilled the imp")


func test_a_teammates_shot_is_never_deflected() -> void:
	var mate_shot: int = arena.projectiles.spawn(1, Vector2(60.0, 0.0), Vector2(-200.0, 0.0), 3.0, 3.0, ManagerScript.LAYER_ENEMY)
	_cast(["deflect", "katana"])
	arena.run(0.3)
	check_equal(deflected.size(), 0, "a shot of the same team passes")
	check_equal(arena.projectiles.get_actor_of(mate_shot), 1, "and stays its caster's")


## (Its timer struck on for who cast it, beside whoever had turned the shot back.)
func test_a_turned_shots_timer_fires_for_its_turner() -> void:
	var by: Array[int] = []
	arena.bus.carrier_ended.connect(func(actor: int, card: StringName, _at: Vector2, _way: Vector2, _wide: float, _tint: Color, _look: int) -> void:
		if card == &"thunderbolt":
			by.append(actor))
	_cast(["timer", "slow", "bolt", "thunderbolt"])
	arena.run(0.9)
	check_equal(by, [0] as Array[int], "the caster's own at first")
	for slot in 512:
		if arena.projectiles.is_alive(slot):
			arena.projectiles.deflect_shot(slot, enemy, Vector2.LEFT, 0)
			break
	arena.run(1.0)
	check(by.size() >= 2, "it strikes on: %s" % [by])
	check(by.slice(1).all(func(actor: int) -> bool: return actor == enemy), "for who turned it: %s" % [by])


## A shot an enemy turned still seeks the enemies' foes once that enemy fell, and not its friends.
func test_a_turned_shot_keeps_its_turners_side_when_the_turner_falls() -> void:
	for falls: bool in [false, true]:
		after_each()
		before_each()
		var fired: Array[int] = [0]
		arena.bus.carrier_ended.connect(func(_actor: int, card: StringName, _at: Vector2, _way: Vector2, _wide: float, _tint: Color, _look: int) -> void:
			fired[0] += int(card == &"thunderbolt"))
		_cast(["on_near", "slow", "bolt", "thunderbolt"])
		arena.run(0.5)
		for slot in 512:
			if arena.projectiles.is_alive(slot):
				arena.projectiles.deflect_shot(slot, enemy, Vector2.RIGHT, 0)
				arena.add_imp(arena.projectiles.get_position_of(slot) + Vector2(30.0, 30.0))
				break
		if falls:
			arena.projectiles.actors.close(enemy)
		arena.run(0.5)
		check_equal(fired[0], 0, "it leaves the enemies' own alone (turner fell: %s)" % falls)


## A deflected shot is its new owner's in the lists of shots by budget too: it stayed in the old one's, and as it
## ended both lists were broken (2026-12-30), so with no slot free another shot than the oldest was dropped.
func test_a_deflected_shot_changes_the_list_of_its_owner() -> void:
	var pm: ManagerScript = arena.projectiles
	var shots := PackedInt32Array()
	for n in 3:
		shots.append(_enemy_shot(Vector2(100.0 + n * 20.0, 0.0), Vector2(-10.0, 0.0)))
	var own: int = pm.spawn(0, Vector2(0.0, 60.0), Vector2(1.0, 0.0), 3.0, 3.0, ManagerScript.LAYER_ENEMY)
	pm.deflect_shot(shots[0], 0, Vector2.RIGHT, 0)
	check_equal(_listed(pm, 0), PackedInt32Array([own, shots[0]]), "the wizard's shots, the oldest first")
	check_equal(_listed(pm, ManagerScript.ActorsScript.SHARED), PackedInt32Array([shots[1], shots[2]]), "the enemies'")
	pm._kill(shots[0])
	pm._kill(shots[1])
	check_equal(_listed(pm, 0), PackedInt32Array([own]), "the wizard's once it ended")
	check_equal(_listed(pm, ManagerScript.ActorsScript.SHARED), PackedInt32Array([shots[2]]), "the enemies' once one ended")


## The shots of `budget` by its list, as it is dropped from.
static func _listed(pm: ManagerScript, budget: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var slot: int = pm._own_head[budget]
	while slot >= 0 and out.size() < 16:
		out.append(slot)
		slot = pm._own_next[slot]
	return out
