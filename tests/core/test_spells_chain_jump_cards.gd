extends "res://tests/support/suite.gd"
## A chain flies the shot that hit on to its next target itself (the owner, 2026-12-18: "Chain should
## always chain the current projectile"), so every card it has goes on with it (phase R, R1b,
## docs/milestones/M2-rules.md, rules 2 and 6): homing, bounce, ghost, spiral, linger, growth, return,
## shield, pierce, arc, magnet and its trigger ride on, one jump fewer, with the life it had left (at
## least enough to get there). A sticky shot sticks to what it hit instead: it flies on no more.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")

const BIG: int = 100000

## The first shot of the last `_on_jump`'s cast: its slot and seq.
var _first: Vector2i = Vector2i(-1, -1)


## Casts `cards` at an imp 60 px away with a second one 60 px below it, runs until the first
## chain jump flies, and returns `probe.call(arena, slot)` for it (null when no jump came). The
## shot it flew on in is the one cast (`_first`, its slot and seq).
func _on_jump(cards: Array, probe: Callable) -> Variant:
	var arena := ArenaScript.new(root)
	arena.add_imp(Vector2(60.0, 0.0), BIG)
	arena.add_imp(Vector2(60.0, 60.0), BIG)
	var staff: CompiledStaff = arena.install_cards(0, 0, cards)
	var spell: CompiledSpell = staff.casts[0].group.spells[0]
	arena.cast(0, 0)
	_first = Vector2i(-1, -1)
	for slot in arena.projectiles.get_cap():
		if arena.projectiles.is_alive(slot) and arena.spells._profiles.get(arena.projectiles.get_tag_of(slot)) == spell:
			_first = Vector2i(slot, arena.projectiles.get_seq_of(slot))
			break
	var out: Variant = null
	for step in 60:
		arena.run(ArenaScript.STEP)
		var slot: int = _jump_slot(arena, spell)
		if slot >= 0:
			out = probe.call(arena, slot)
			break
	arena.free_all()
	return out


## The live shot of `spell` that is a jump (one jump fewer than the carrier), or -1.
func _jump_slot(arena: ArenaScript, spell: CompiledSpell) -> int:
	var mgr: ManagerScript = arena.projectiles
	for slot in mgr.get_cap():
		if not mgr.is_alive(slot) or arena.spells._profiles.get(mgr.get_tag_of(slot)) != spell:
			continue
		if arena.spells._rec_chain[slot] == spell.chain_jumps - 1:
			return slot
	return -1


func _has(cards: Array, probe: Callable, what: String) -> void:
	var with: Variant = _on_jump(["chain"] + cards + ["bolt"], probe)
	check(with != null, "%s: a jump flies" % what)
	check(with == true, "%s: the jump keeps it" % what)
	check(_on_jump(["chain", "bolt"], probe) == false, "%s: a plain jump has none (the probe tells)" % what)


func test_a_jump_homes() -> void:
	_has(["homing"], func(a: ArenaScript, s: int) -> bool: return a.projectiles._turn[s] > 0.0, "homing")


func test_a_jump_bounces() -> void:
	_has(["bounce"], func(a: ArenaScript, s: int) -> bool: return a.projectiles._bounce[s] > 0, "bounce")


func test_a_jump_is_a_ghost() -> void:
	_has(["ghost"], func(a: ArenaScript, s: int) -> bool: return a.projectiles._flags[s] & ManagerScript.F_GHOST != 0, "ghost")


func test_a_jump_spirals() -> void:
	_has(["spiral"], func(a: ArenaScript, s: int) -> bool: return a.projectiles._flags[s] & ManagerScript.F_WAVE != 0, "spiral")


func test_a_jump_returns() -> void:
	_has(["return"], func(a: ArenaScript, s: int) -> bool: return a.projectiles._flags[s] & ManagerScript.F_RETURN != 0, "return")


func test_a_jump_lingers() -> void:
	_has(["linger"], func(a: ArenaScript, s: int) -> bool: return a.projectiles._linger[s] > 0.0, "linger")


func test_a_jump_grows() -> void:
	_has(["growth"], func(a: ArenaScript, s: int) -> bool: return a.projectiles._growth[s] > 1.0, "growth")


func test_a_sticky_shot_sticks_and_flies_on_no_more() -> void:
	check(_on_jump(["chain", "sticky", "bolt"], func(_a: ArenaScript, _s: int) -> bool: return true) == null, "it does not fly on: it is stuck to the first imp")


func test_a_jump_shields() -> void:
	_has(["shield"], func(a: ArenaScript, s: int) -> bool: return a.projectiles.get_shield_of(s) > 0, "shield")


func test_a_jump_pierces() -> void:
	# A chained shot pierces a body for each jump it has left; its own pierce is on top.
	_has(["pierce"], func(a: ArenaScript, s: int) -> bool: return a.projectiles._pierce[s] > a.spells._rec_chain[s], "pierce")


func test_a_jump_zaps() -> void:
	_has(["zap"], func(a: ArenaScript, s: int) -> bool: return a.spells._rec_zapper[s] == 1, "zap")


func test_a_jump_pulls() -> void:
	_has(["magnet"], func(a: ArenaScript, s: int) -> bool: return a.spells._rec_magnet[s] == 1, "magnet")


func test_a_jump_keeps_its_timer() -> void:
	var timed: Callable = func(a: ArenaScript, s: int) -> bool:
		for i in a.spells._lc_count:
			if a.spells._lc_kind[i] == a.spells.LC_SLOT and a.spells._lc_ref[i] == s and a.spells._lc_seq[i] == a.projectiles.get_seq_of(s):
				return true
		return false
	check(_on_jump(["timer", "chain", "bolt", "nova", "bolt"], timed) == true, "a timer bolt's jump runs the timer")


func test_the_shot_that_hit_flies_on_toward_the_next() -> void:
	var probe: Callable = func(a: ArenaScript, s: int) -> Array:
		return [s, a.projectiles.get_seq_of(s), a.projectiles.get_velocity_of(s), a.projectiles._life[s], a.projectiles.get_position_of(s)]
	var got: Variant = _on_jump(["chain", "bolt"], probe)
	check(got != null, "it flies on")
	if got == null:
		return
	check_equal(Vector2i(got[0], got[1]), _first, "the same shot: its slot and seq")
	var way: Vector2 = got[2]
	check(way.y > 0.0 and absf(way.x) < way.y, "toward the imp below the first: %s" % way)
	var bolt: CarrierCard = load("res://content/spells/carriers/bolt/bolt.tres") as CarrierCard
	var at: Vector2 = got[4]
	check(float(got[3]) * way.length() >= at.distance_to(Vector2(60.0, 60.0)), "with life enough to get there (%s s)" % [got[3]])
	check(way.length() <= bolt.speed * SpellLimits.SHOT_SPEED_START + 1.0 and way.length() >= bolt.speed * SpellLimits.SHOT_SPEED_END - 1.0, "at its own speed (its burst and drift): %s" % way.length())
