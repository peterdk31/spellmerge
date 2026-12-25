extends "res://tests/support/suite.gd"
## The rig of a sigil's own test (`content/sigils/<id>/test_<id>.gd`; docs/milestones/run-loop.md,
## "Sigils found, and new conditions"): a wizard holding a plain staff with a bolt on RB, the sigil put
## on it from the bag, its casts counted (`_casts`), and the check that its condition's clocks are state
## (`_check_through_snapshot`). The bolt costs 5 mana and winds down 0.35 s, so a staff that casts by
## itself casts at most 3 times a second.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")

var _world: Fixture
var _staff: StaffBase
var _casts: int = 0


func before_each() -> void:
	_world = Fixture.new(root)
	_staff = StaffBase.new()
	_staff.id = &"test"
	_staff.slots = 3
	_staff.cooldown = 0.0
	_staff.max_mana = 100.0
	_staff.mana_regen = 100.0
	_casts = 0


func after_each() -> void:
	_world.free_all()


## The sigil `id` as content: there, and with no problems.
func _check_sigil(id: StringName, when: StringName) -> SigilBase:
	var sigil: SigilBase = ItemKinds.content(ItemKinds.SIGIL, id, _world.registry) as SigilBase
	check(sigil != null, "%s is a sigil" % id)
	if sigil == null:
		return null
	check(sigil.problems().is_empty(), "%s: %s" % [id, sigil.problems()])
	check_equal(sigil.when, when, "%s waits for %s" % [id, when])
	check(sigil.icon != null and sigil.icon_small != null, "%s has both icons" % id)
	return sigil


## A wizard holding `_staff` on RB with a bolt, the sigil `id` put on it from its bag.
func _wizard(id: StringName) -> Actor:
	var hands: Array[StaffBase] = [_staff, null, null, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, false, hands)
	_world.add(body)
	body.inventory.registry = _world.registry
	body.inventory.add(ItemStack.of(ItemKinds.SIGIL, id, 1))
	check_equal(body.inventory.put_sigil(0, id), Inventory.Refusal.NONE, "%s put on RB's staff" % id)
	body.caster.cast_done.connect(func(_at: int, _o: Vector2, _d: Vector2) -> void: _casts += 1)
	return body


## `seconds` of the world, the bodies standing where they are.
func _run(seconds: float) -> void:
	_world.run(roundi(seconds / Fixture.STEP), false)


## The casts in the next `seconds`.
func _casts_in(seconds: float) -> int:
	var before: int = _casts
	_run(seconds)
	return _casts - before


## Its clocks are state: a snapshot of the caster and Spells taken now, `seconds` played (the casts
## counted and the caster hashed), then restored and the same `seconds` played again give the same.
func _check_through_snapshot(body: Actor, seconds: float) -> void:
	var areas: Dictionary = {"caster": body.caster, "spells": _world.spells}
	var snapshot: Snapshot = Snapshot.take(areas)
	var first: int = _casts_in(seconds)
	var first_hash: int = SimHash.of(body.caster)
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	var again: int = _casts_in(seconds)
	check_equal(again, first, "the same casts after the snapshot")
	check_equal(SimHash.of(body.caster), first_hash, "the same caster after the snapshot")
