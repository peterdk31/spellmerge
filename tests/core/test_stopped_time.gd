extends "res://tests/support/suite.gd"
## Time standing still (`StoppedTime`; the Pocket Watch): one team's time goes on and everything else in
## play stands, and goes on exactly where it stopped. **Every card and so every carrier there is** is cast
## in the card rules' world (tests/support/card_rules_world.gd) twice: through, and with time stopped for
## everybody now and then; what a player could see is the same both times, and nothing at all happens in
## between. So a new carrier that keeps something of the clock, or steps in a stop, fails here by its card's
## name (`Carrier.stand`). The rest is what stands beside the spells: shots by whose they are now, a
## status, a push, a touch.
# unit-test-shards: 4

const World := preload("res://tests/support/card_rules_world.gd")
const ContentFight := preload("res://tests/core/content_fight.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## A step of these fights: near a tick, and a sum of them is whole to the bit, so a wind-up of so many steps
## ends on the same one however long it was put off. (At the game's 1/60 it may be one tick off.)
const TICK: float = 1.0 / 64.0
## The steps a fight runs, and after which of them time stands, for how many steps (a multiple of every
## count of steps that shots take turns by, as the watch's 120 are).
const STEPS: int = 200
const STOPS: Array[int] = [3, 11, 24, 52, 95, 130]
const STANDS: int = 24
const CARD_PARTS: int = 6
## A team nobody is on: everybody's time stands.
const NOBODY: int = 9

var _registry: RegistryScript
var _shelf: World.Shelf


## The world with time standing still for everybody after some steps.
class Halting:
	extends World
	var stops: Array[int] = []
	## What was written while time stood.
	var meanwhile: PackedStringArray = PackedStringArray()

	func play(steps: int) -> void:
		for i in steps:
			_step = i
			for body: Actor in _bodies:
				if is_instance_valid(body) and body.is_inside_tree():
					body.step(TICK)
					body.move(TICK)
			_services()
			if i % SAMPLE_EVERY == 0:
				_sample()
			if stops.has(i):
				_halt()

	func _services() -> void:
		projectiles.step(TICK)
		spells.step(TICK)
		combat.step(TICK)
		entities.step(TICK)

	func _halt() -> void:
		# The looks written meanwhile are none of the fight's: what was seen last is kept for after.
		var before: int = trace.size()
		var seen: Dictionary = _last_seen.duplicate()
		var live: int = _last_entities
		_sample()
		var said: int = trace.size()
		table.stopped.stop_all_but(NOBODY, float(STANDS) * TICK)
		table.stopped.step(TICK)
		for n in STANDS:
			_services()
			_sample()
			table.stopped.step(TICK)
		meanwhile.append_array(_changes(said))
		trace.resize(before)
		_last_seen = seen
		_last_entities = live

	## The lines written since `said` but for the samples of what stands where it stood: an event, or a
	## thing sampled another way at the first look and the last.
	func _changes(said: int) -> PackedStringArray:
		var out := PackedStringArray()
		var lines: PackedStringArray = trace.slice(said)
		@warning_ignore("integer_division")
		var each: int = lines.size() / STANDS
		if each * STANDS != lines.size():
			return PackedStringArray(["%d lines in %d steps: %s" % [lines.size(), STANDS, " | ".join(lines.slice(0, 8))]])
		for n in range(each, lines.size()):
			if lines[n] != lines[n - each]:
				out.append("%s, was %s" % [lines[n], lines[n - each]])
		return out



func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_shelf = own(World.Shelf.new()) as World.Shelf
	_shelf.base = _registry


func _staff() -> StaffBase:
	var staff := StaffBase.new()
	staff.id = &"stander"
	staff.slots = 8
	staff.cooldown = 0.5
	return staff


## What a player could see of `cards` cast and cast again among foes, with time stopped after `stops`:
## the whole fight, and what of it came while time stood.
func _fight(cards: Array[StringName], stops: Array[int]) -> Array[PackedStringArray]:
	var world := Halting.new(root, _shelf, _staff())
	world.stops = stops
	world.add_wizard(cards)
	world.add_enemy(&"near", Vector2(50.0, 6.0))
	world.add_enemy(&"far", Vector2(120.0, -14.0))
	world.add_enemy(&"behind", Vector2(-40.0, 10.0))
	world.add_enemy(&"shooter", Vector2(170.0, 0.0), World.HEALTH, [&"bolt"] as Array[StringName], Vector2.LEFT, true)
	world.add_wall(Rect2(210.0, -60.0, 20.0, 120.0))
	world.press(true)
	world.play(STEPS)
	world.free_all()
	return [world.trace, world.meanwhile] as Array[PackedStringArray]


func _cards_part(part: int) -> void:
	var played: int = 0
	var at: int = -1
	for card: Resource in _registry.get_all(&"spells"):
		if not card is SpellComponent:
			continue
		at += 1
		if at % CARD_PARTS != part:
			continue
		played += 1
		_check_cards(card.get(&"id"), ContentFight.staff_for(card as SpellComponent))
	check(played > 5, "cards played: %d" % played)


func _check_cards(id: StringName, cards: Array[StringName]) -> void:
	var through: PackedStringArray = _fight(cards, [] as Array[int])[0]
	var stopped: Array[PackedStringArray] = _fight(cards, STOPS)
	var halted: PackedStringArray = stopped[0]
	check(through.size() > 10, "%s does something" % id)
	check(stopped[1].is_empty(), "%s: nothing happens while time stands: %s" % [id, " | ".join(stopped[1].slice(0, 3))])
	for n in maxi(through.size(), halted.size()):
		var a: String = through[n] if n < through.size() else "(nothing)"
		var b: String = halted[n] if n < halted.size() else "(nothing)"
		if a != b:
			check(false, "%s goes on otherwise than it stopped: %s, not %s" % [id, b, a])
			break


func test_every_card_goes_on_where_it_stopped_1() -> void:
	_cards_part(0)


func test_every_card_goes_on_where_it_stopped_2() -> void:
	_cards_part(1)


func test_every_card_goes_on_where_it_stopped_3() -> void:
	_cards_part(2)


func test_every_card_goes_on_where_it_stopped_4() -> void:
	_cards_part(3)


func test_every_card_goes_on_where_it_stopped_5() -> void:
	_cards_part(4)


func test_every_card_goes_on_where_it_stopped_6() -> void:
	_cards_part(5)
