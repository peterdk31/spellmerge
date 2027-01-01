extends "res://tests/support/suite.gd"
## Every sigil beside one that shapes its staff's spells (`SigilBase.shapes`: Last Word, Travel Light) on one staff: each
## does what it does alone, whoever casts the staff then: its holder, itself, its ghosts, or a copied spell.

const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const SHAPING: Array[StringName] = [&"last_word", &"travel_light"]
const SLOTS: int = 5
const STEP: float = AiFixture.STEP

var world: AiFixture = null
var entities: EntitiesScript = null
var body: Actor = null


func before_each() -> void:
	world = AiFixture.new(root, 0)
	entities = EntitiesScript.new()
	entities.events = world.bus
	entities.projectiles = world.projectiles
	entities.spells = world.spells
	entities.actors = world.actors
	entities.combat = world.combat
	root.add_child(entities)


func after_each() -> void:
	entities.free()
	entities = null
	world.free_all()
	world = null
	body = null


## A wizard with one bolt on a staff of SLOTS slots, the sigils `ids` put on it from the bag.
func _hold(ids: Array[StringName]) -> void:
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = SLOTS
	staff.cooldown = 0.25
	staff.max_mana = 200.0
	staff.mana_regen = 100.0
	body = world.wizard(0, Vector2.ZERO, null, staff, [[&"bolt"], [], [], []])
	world.players.append(body)
	body.inventory.registry = world.registry
	for id: StringName in ids:
		body.inventory.add(ItemStack.of(ItemKinds.SIGIL, id, 1))
		check_equal(body.inventory.put_sigil(0, id), Inventory.Refusal.NONE, "%s goes on with %s" % [id, ids])


func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		for player in world.players:
			player.step(STEP)
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		world.spells.call("step", STEP)
		entities.step(STEP)


## That `spell` is as `id` shapes it, its damage `plain` without (`empty`: of SLOTS slots).
func _check_shaped(spell: CompiledSpell, id: StringName, plain: float, empty: int, what: String) -> void:
	if id == &"last_word":
		check(spell.triggers.any(func(trigger: CompiledSpell.Trigger) -> bool: return trigger.again), "%s: cast again by its kills" % what)
	else:
		check(is_equal_approx(spell.damage, plain * (1.0 + 0.25 * empty)), "%s: %s of %s with %d empty" % [what, spell.damage, plain, empty])


## The first spell of `caster`'s staff as it lies with the spells, which its casts are made from.
func _spell_of(caster: Caster) -> CompiledSpell:
	return caster.actor.spells._installed[caster.number * SpellLimits.STAFFS].casts[0].group.spells[0]


func _others(shaping: StringName) -> Array[StringName]:
	return world.registry.get_ids(&"sigils").filter(func(id: StringName) -> bool: return id != shaping)


func test_beside_every_other_it_shapes_the_spell_and_the_other_does_its_own() -> void:
	for shaping: StringName in SHAPING:
		for other: StringName in _others(shaping):
			for ids: Array in [[shaping, other], [other, shaping]]:
				var row: Array[StringName] = []
				row.assign(ids)
				_hold([other] as Array[StringName])
				var holds: bool = body.caster.sigil_holds(0)
				var may: bool = body.caster.may_cast(0)
				world.players.clear()
				body.free()
				_hold(row)
				var sigil := world.registry.get_resource(&"sigils", other) as SigilBase
				check_equal(body.caster.sigil_holds(0), holds, "%s: waits as ever" % [row])
				check_equal(body.caster.may_cast(0), may, "%s: cast by whom it is" % [row])
				if not sigil.copies():
					_check_shaped(_spell_of(body.caster), shaping, _plain_bolt(other), SLOTS - 1, str(row))
				check_equal(body.caster.sigils_of(0), row, "both on it")
				world.players.clear()
				body.free()


## A bolt's damage on that staff with `other` alone (the other shaping sigil's share in it).
func _plain_bolt(other: StringName) -> float:
	var bolt := world.registry.get_resource(&"spells", &"bolt") as CarrierCard
	var spells: Node = world.spells
	var staff := StaffBase.new()
	staff.slots = SLOTS
	var on: Array[SigilBase] = [world.registry.get_resource(&"sigils", other) as SigilBase]
	check(bolt != null, "a bolt")
	return (spells.call(&"compile_staff", [&"bolt"] as Array[StringName], staff, 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], false, StaffShaping.of(on)) as CompiledStaff).casts[0].group.spells[0].damage


func test_the_ghosts_of_such_a_staff_cast_it_shaped() -> void:
	for shaping: StringName in SHAPING:
		_hold([&"staff_souls", shaping] as Array[StringName])
		_run(3.0)
		var souls: Array[Actor] = entities.souls_of(body.id)
		check_equal(souls.size(), 1, "%s: a ghost came" % shaping)
		if souls.size() == 1:
			_check_shaped(_spell_of(souls[0].caster), shaping, _plain_bolt(&"staff_souls"), SLOTS - 1, "%s, a ghost" % shaping)
		# Taken off, the ghosts that cast it so are sent away.
		body.inventory.take_sigil(0, shaping)
		check_equal(entities.souls_of(body.id).size(), 0, "%s off: they go" % shaping)
		world.players.clear()
		body.free()


func test_a_copied_spell_is_shaped_by_the_staff_s_own_empty_slots() -> void:
	for shaping: StringName in SHAPING:
		_hold([&"copycat", shaping] as Array[StringName])
		var foe: Actor = world.staffed_enemy([["nova", "atom"]], Vector2(100.0, 0.0))
		check(foe.caster.cast(0), "a foe casts")
		_run(AiFixture.WIND_UP + 0.5)
		var spell: CompiledCast = body.caster.copied_spell(0)
		check(spell != null, "%s: copied" % shaping)
		if spell != null:
			var plain: float = (world.spells.call(&"compile_staff", spell.cards, body.caster.staff_of(0), 1.0, spell.cards.size()) as CompiledStaff).casts[0].group.spells[0].damage
			_check_shaped(_spell_of(body.caster), shaping, plain, SLOTS - 1, "%s, a copy" % shaping)
		world.players.clear()
		foe.free()
		body.free()
