extends "res://tests/support/suite.gd"
## Tests for what the bots' starting builds grow to by each boss (bench/bots/grown_builds.gd): each of
## them grows, fits its staff, wastes no card and is one cast that hurts; it hurts more at each step than
## at the step before; and `grow` puts the whole build on a wizard's hands with only the attack staff grown.

const BotScript := preload("res://bench/bots/bot.gd")
const BuildsScript := preload("res://bench/bots/bot_builds.gd")
const GrownScript := preload("res://bench/bots/grown_builds.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")

var _flow: FlowScript
var _input: Node


func before_each() -> void:
	_flow = root.get_node("Flow") as FlowScript
	_input = root.get_node("PlayerInput")


func after_each() -> void:
	_flow.stop_run()
	_input.call("leave", 0)
	await commands_applied()


## The staff the hand of `build` that attacks begins with.
func _staff(build: Dictionary) -> StaffBase:
	var hand: int = GrownScript.hand_of(build)
	if hand < BuildsScript.START_HANDS:
		return root.get_node("Registry").call("get_resource", &"wizard", FlowScript.STARTER_HEADS[hand]) as StaffBase
	return BuildsScript.premade_of(build).staff


func _compiled(build: Dictionary, cards: Array[StringName], levels: PackedInt32Array) -> CompiledStaff:
	return root.get_node("Spells").call("compile_staff", cards, _staff(build), 1.0, -1, levels) as CompiledStaff


## What the first cast hurts for each mana it costs: what a held staff's damage a second goes by, as its
## mana comes back at one pace.
func _worth(compiled: CompiledStaff) -> float:
	var worth: float = 0.0
	for spell: CompiledSpell in compiled.casts[0].group.spells:
		worth += spell.damage * spell.shots
	return worth / maxf(compiled.casts[0].mana, 1.0)


func test_every_build_grows_and_wastes_no_card() -> void:
	for build: Dictionary in BuildsScript.all():
		var hand: int = GrownScript.hand_of(build)
		check(hand >= 0, "%s grows" % build["name"])
		if hand < 0:
			continue
		var before: float = _worth(_compiled(build, BuildsScript.cards_held(build, hand), PackedInt32Array()))
		for step in range(1, GrownScript.STEPS + 1):
			var cards: Array[StringName] = GrownScript.cards_of(build, step)
			var levels: PackedInt32Array = GrownScript.levels_of(build, step)
			var what: String = "%s at boss %d" % [build["name"], step]
			check_equal(levels.size(), cards.size(), "%s: a level a card" % what)
			check(cards.size() <= _staff(build).slots, "%s fits its staff" % what)
			var compiled: CompiledStaff = _compiled(build, cards, levels)
			check(compiled.wasted.is_empty(), "%s wastes no card: %s" % [what, compiled.wasted])
			check_equal(compiled.casts.size(), 1, "%s is one cast" % what)
			check(compiled.casts[0].sense.harms(), "%s hurts" % what)
			var now: float = _worth(compiled)
			check(now > before, "%s: %.2f damage a mana, over the %.2f before it" % [what, now, before])
			before = now


func test_grow_puts_the_build_on_with_its_attack_grown() -> void:
	_input.call("add_virtual_device", 0)
	_flow.run_id_to_play = RunKinds.WORLD
	check(_flow.start_run(0), "a run starts")
	var wizard := _flow.get_wizard(0) as Actor
	var build: Dictionary = BuildsScript.FIGHTERS[0]
	wizard.inventory.replace_hands([_staff(build)] as Array[StaffBase], [[&"bolt"] as Array[StringName]])
	check(GrownScript.grow(wizard, build, 3), "it grows")
	check_equal(wizard.caster.cards_of(0).slice(0, 1), [&"dash"] as Array[StringName], "the other staff has the build's cards")
	var cards: Array[StringName] = GrownScript.cards_of(build, 3)
	check_equal(wizard.caster.cards_of(1).slice(0, cards.size()), cards, "the attack staff has the third step's")
	check_equal(wizard.caster.levels_of(1).slice(0, cards.size()), GrownScript.levels_of(build, 3), "at their levels")
	check(not wizard.caster.holds(2), "a build with no premade staff holds no third")
	check(GrownScript.grow(wizard, BuildsScript.MENDER, 1), "the mender's grows")
	cards = GrownScript.cards_of(BuildsScript.MENDER, 1)
	check_equal(wizard.caster.cards_of(2).slice(0, cards.size()), cards, "on the premade staff, put on its hand")
	check(not GrownScript.grow(wizard, {}, 1), "nor a build it does not know")


## A fight that starts without the hub gives its bots their builds so: with no premade staff the mender
## would have no attack at all.
func test_at_step_nought_every_bot_holds_what_the_hub_gives() -> void:
	_input.call("add_virtual_device", 0)
	_flow.run_id_to_play = RunKinds.WORLD
	check(_flow.start_run(0), "a run starts")
	var wizard := _flow.get_wizard(0) as Actor
	var bot := BotScript.new()
	var builds: Array[Dictionary] = BuildsScript.all()
	# The first and the third fighter have a premade staff too, as their seats are given it.
	for staff: StaffItem in BuildsScript.FIGHTER_STAFFS:
		if staff != null:
			var build: Dictionary = BuildsScript.FIGHTERS[0].duplicate()
			build["premade"] = staff
			builds.append(build)
	for build: Dictionary in builds:
		bot.build = build
		for time in 2:
			check(GrownScript.grow(wizard, build, 0), "%s is put on" % build["name"])
			check(bot.holds_build(wizard), "%s is held as the hub gives it" % build["name"])
			check_equal(_held(wizard), BuildsScript.held_hands(build), "%s holds no staff more" % build["name"])
	var premade: StaffItem = BuildsScript.premade_of(BuildsScript.MENDER)
	GrownScript.grow(wizard, BuildsScript.MENDER, 0)
	check_equal(wizard.caster.cards_of(2).slice(0, premade.cards.size()), premade.cards, "the mender's premade staff has its own cards")


func _held(wizard: Actor) -> int:
	return Array(wizard.inventory.hands()).filter(func(id: int) -> bool: return id != Inventory.NO_STAFF).size()
