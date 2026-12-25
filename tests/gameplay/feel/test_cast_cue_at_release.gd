extends "res://tests/support/suite.gd"
## A seat's cast cue plays as its cast leaves the staff, with that cast's own carrier card
## (`CarrierCard.cast_cue`; the owner, 2026-12-20, found while building the Thunderbolt's sky-call):
## a wound-up cast's at the end of its wind-up, not at its press, and never the card the staff cast
## before. The player sends its seat's `spell_cast` on the cast's `cast_left`; Feel plays the cue on
## it. Real wizard scene, real spell runtime, real Feel.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")

var _world: Fixture
var _feel: FeelScript
## Every `spell_cast`'s carrier card, in order.
var _sent: Array[StringName] = []


func before_each() -> void:
	_world = Fixture.new(root)
	_feel = own(FeelScript.new()) as FeelScript
	_feel.events = _world.bus
	_feel.projectiles = _world.projectiles
	_feel.actors = _world.table
	_feel.registry = _world.registry
	_feel.spells = _world.spells
	_feel.drive_engine = false
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	_feel.preset = preset
	root.add_child(_feel)
	_sent.clear()
	_world.bus.spell_cast.connect(func(_p: int, card: StringName, _o: Vector2, _d: Vector2) -> void: _sent.append(card))


func after_each() -> void:
	_world.free_all()


## The cast cue of carrier card `card` (`CarrierCard.cast_cue`).
func _cast_cue(card: StringName) -> CueBase:
	return _feel.cue_of((_world.registry.get_resource(&"spells", card) as CarrierCard).cast_cue)


## Steps the world until staff `at` of `body` no longer winds up, at most `limit` steps; how many.
func _until_left(body: Actor, at: int, limit: int = 40) -> int:
	var steps: int = 0
	while steps < limit and _world.spells.is_winding(body.caster.number, at):
		_world.run(1)
		steps += 1
	return steps


func test_a_fresh_staffs_first_wound_up_cast_plays_its_own_cue_as_it_leaves() -> void:
	var thunderbolt: CarrierCard = _world.registry.get_resource(&"spells", &"thunderbolt") as CarrierCard
	check(thunderbolt.wind_up > 0.0, "the Thunderbolt winds up")
	var cue: CueBase = _cast_cue(&"thunderbolt")
	check(cue != null and cue.kick > 0.0 and cue.kick_way == &"down", "its cast cue kicks the camera down")
	var wizard: Actor = _world.wizard(0, Vector2(40.0, 80.0), [[&"thunderbolt"], [], [], []])
	_world.run(2)
	check(wizard.caster.cast(0), "the press casts")
	check(_world.spells.is_winding(wizard.caster.number, 0), "and the staff winds up")
	check(_sent.is_empty(), "no spell_cast at the press: %s" % [_sent])
	check_equal(_feel.flashes_of(&"cast"), 0, "no cast flash at the press")
	check_equal(_feel.kick(), Vector2.ZERO, "no cast kick at the press")
	var steps: int = _until_left(wizard, 0)
	check(steps > 0 and not _world.spells.is_winding(wizard.caster.number, 0), "the wind-up ends (%d steps)" % steps)
	check_equal(_sent, [&"thunderbolt"] as Array[StringName], "one spell_cast as the cast leaves, naming its own card")
	check_equal(_feel.flashes_of(&"cast"), 1, "its cast flash as it leaves")
	# Its strike lands in the same step and may kick too: at least the cast cue's, down.
	check(_feel.kick().y >= cue.kick - 0.001, "and its own kick, down by its cue's pixels: %s" % [_feel.kick()])


func test_a_wound_up_cast_never_plays_the_card_cast_before_it() -> void:
	var wizard: Actor = _world.wizard(0, Vector2(40.0, 80.0), [[&"bolt"], [], [], []])
	_world.run(2)
	check(wizard.caster.cast(0), "the bolt casts")
	check_equal(_sent, [&"bolt"] as Array[StringName], "a cast with no wind-up is told at its press, as it leaves")
	_world.run(30)
	_sent.clear()
	check(wizard.caster.set_staff(0, [&"thunderbolt"] as Array[StringName]), "the staff is rebuilt as a Thunderbolt")
	_world.run(2)
	check(wizard.caster.cast(0), "the press casts")
	check(_sent.is_empty(), "the bolt before it is not told again at the press: %s" % [_sent])
	_until_left(wizard, 0)
	check_equal(_sent, [&"thunderbolt"] as Array[StringName], "the Thunderbolt's own card as it leaves")


func test_a_multicast_tells_one_spell_cast_as_it_leaves_naming_its_first_carrier() -> void:
	var wizard: Actor = _world.wizard(0, Vector2(40.0, 80.0), [[&"triple", &"black_hole", &"hammer", &"bolt"], [], [], []])
	_world.run(2)
	check(wizard.caster.cast(0), "the press casts")
	check(_sent.is_empty(), "nothing told at the press of a wound-up multicast: %s" % [_sent])
	_until_left(wizard, 0)
	check_equal(_sent, [&"black_hole"] as Array[StringName], "one spell_cast as it leaves, its first carrier's (the one its wind-up shows first)")
