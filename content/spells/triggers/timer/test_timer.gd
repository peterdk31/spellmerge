extends "res://tests/support/card_rig.gd"
## The Timer card (content/spells/triggers/timer/, M2 part 13): the held spell fires every half second from where its shot is, while the shot lives.
const World := preload("res://tests/support/card_rules_world.gd")

func before_each() -> void:
	super()
	_seat_wizards()

func test_the_card_is_timer() -> void:
	_check_card(&"timer", 2)
	check_equal(_trigger(&"timer").event, TriggerBase.Event.TIMER, "its event")


func test_it_compiles_into_the_spell_numbers() -> void:
	var spell: CompiledSpell = _compile_recipe({"carrier": &"bolt", "trigger": &"timer", "held": {"carrier": &"bolt", "modifiers": [&"nova"]}})
	var trigger: TriggerBase = _trigger(&"timer")
	check_equal(spell.triggers.size(), 1, "one trigger")
	if spell.triggers.is_empty():
		return
	check_equal(spell.triggers[0].event, trigger.event, "the event is compiled")
	check_equal(spell.triggers[0].interval, trigger.wind_up, "its tick is its wind-up (its payload adds none here; docs/milestones/cast-timing.md, T8)")
	check(spell.payload != null and spell.payload.spells[0].carrier_card_id == &"bolt" and spell.payload.spells[0].nova_ways() == 8, "the payload is a nova of bolts")


func test_it_works_for_all_four_players_at_once() -> void:
	# Each player has a row of their own, 400 px apart.
	for player in 4:
		var origin := Vector2(-600.0, -600.0 + 400.0 * player)
		_build_and_cast(player, 0, {"carrier": &"rune", "trigger": &"timer", "held": {"carrier": &"bolt"}}, origin)
	_tick(100)
	for player in 4:
		var held_tag: int = _spells.current_tag(player, 0, 1)
		check_equal(_born(held_tag), 3, "player %d's held spell fired 3 time(s)" % player)
		check_equal(SpellTag.caster_of(held_tag), player, "and carries player %d's tag" % player)


func test_the_timer_waits_half_a_second() -> void:
	var timer: TriggerBase = _trigger(&"timer")
	check_equal(timer.wind_up, 0.5, "the timer ticks every half second (its wind-up; docs/milestones/cast-timing.md, T8)")
	check(not &"max_fires" in timer, "no trigger counts its fires (owner, 2026-10-29)")


func test_a_timer_fires_every_half_second_as_long_as_its_shot_lives() -> void:
	_build_and_cast(0, 0, {"carrier": &"rune", "trigger": &"timer", "held": {"carrier": &"bolt"}})
	var held_tag: int = _spells.current_tag(0, 0, 1)
	_tick(29)
	check_equal(_born(held_tag), 0, "nothing before half a second")
	_tick(3)
	check_equal(_born(held_tag), 1, "the first fire at 0.5 s")
	_tick(30)
	check_equal(_born(held_tag), 2, "the second at 1.0 s")
	_tick(60)
	check_equal(_born(held_tag), 4, "the fourth at 2.0 s")
	_tick(300)
	check_equal(_born(held_tag), 14, "and on, every half second, while the rune lives (7 s)")


func test_a_timer_fires_from_where_its_shot_is() -> void:
	_build_and_cast(0, 0, {"carrier": &"rune", "trigger": &"timer", "held": {"carrier": &"bolt"}}, Vector2(100.0, 50.0))
	_tick(32)
	var shots: Array[int] = _slots(_spells.current_tag(0, 0, 1))
	check_equal(shots.size(), 1, "one held shot")
	if not shots.is_empty():
		var at: Vector2 = _mgr.get_position_of(shots[0])
		# The rune stands twice its size ahead of where it was cast (rules R4 F3).
		var rune: Vector2 = Vector2(100.0 + (load("res://content/spells/carriers/rune/rune.tres") as CarrierCard).radius * 2.0, 50.0)
		check(at.distance_to(rune) < 20.0, "close to the rune that fired it")


func test_a_timer_stops_when_the_shot_ends() -> void:
	# A bolt lives 1.2 s: its timer fires at 0.5 s and 1.0 s only.
	_build_and_cast(0, 0, {"carrier": &"bolt", "trigger": &"timer", "held": {"carrier": &"bolt"}})
	_tick(200)
	check_equal(_born(_spells.current_tag(0, 0, 1)), 2, "two fires in the bolt's 1.2 s")


# --- Its level (the owner, 2026-12-21: "Card levels speed it") ------------------------------

func after_each() -> void:
	_at_level(0)
	super()


## Every card read at `level` from now on (0: at its slot's again), no staff compiled at another found.
func _at_level(level: int) -> void:
	StaffCompiler.test_level = level
	Caster._cache.clear()
	Caster._trials.clear()


func test_its_tick_shortens_with_its_level() -> void:
	var timer: TriggerBase = _trigger(&"timer")
	var ticks: Array[float] = [0.5, 0.3, 0.1]
	for level in [1, 2, 3]:
		check(is_equal_approx((CardLevels.leveled(timer, level) as TriggerBase).wind_up, ticks[level - 1]), "level %d's wind-up is %s s" % [level, ticks[level - 1]])
		_at_level(level)
		var spell: CompiledSpell = _compile_recipe({"carrier": &"rune", "trigger": &"timer", "held": {"carrier": &"bolt"}})
		check(spell != null and spell.triggers.size() == 1 and is_equal_approx(spell.triggers[0].interval, ticks[level - 1]), "at level %d it compiles a %s s tick" % [level, ticks[level - 1]])
	_at_level(0)
	check_equal(CardLevels.number_at(timer, CardLevels.PAYLOAD_MANA, 3), 0.7, "its level still lowers its payload's mana")
	check(CardLevels.line(timer, 2).contains("wait -0.2s"), "the builder's level line says the tick is shorter (%s)" % CardLevels.line(timer, 2))
	check_equal(Array(_spells.component_stats(&"timer", 3)), ["Every 0.1s"], "and its stats show the leveled tick")


## A rune's timer at `level` fires once a tick of `steps` steps: none just before, one just after, three
## by its third.
func _check_fires_every(level: int, steps: int) -> void:
	_at_level(level)
	_build_and_cast(0, 0, {"carrier": &"rune", "trigger": &"timer", "held": {"carrier": &"bolt"}})
	var held_tag: int = _spells.current_tag(0, 0, 1)
	_tick(steps - 2)
	check_equal(_born(held_tag), 0, "level %d: nothing before its tick" % level)
	_tick(4)
	check_equal(_born(held_tag), 1, "level %d: the first fire at %d steps" % [level, steps])
	_tick(steps * 2)
	check_equal(_born(held_tag), 3, "level %d: the third at %d steps" % [level, steps * 3])


func test_a_level_1_timer_fires_every_half_second() -> void:
	_check_fires_every(1, 30)


func test_a_level_2_timer_fires_every_0_3_seconds() -> void:
	_check_fires_every(2, 18)


func test_a_level_3_timer_fires_every_0_1_seconds() -> void:
	_check_fires_every(3, 6)


## At level 3 its tick is 0.1 s, and a payload's own wind-up adds to it: a Thunderbolt (0.15 s) strikes
## every 0.25 s from a level 3 timer on a rune, one strike a step at most, its rows ending as they come
## (at most two live: a strike's row lasts 0.3 s), in a real world (the card rules' runtime).
func test_a_level_3_timer_with_a_thunderbolt_payload_stays_bounded() -> void:
	_at_level(3)
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"timer_staff"
	staff.slots = 8
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard([&"timer", &"rune", &"thunderbolt"] as Array[StringName])
	world.add_enemy(&"E", Vector2(600.0, 0.0), 1000000.0)
	world.press()
	var strikes: Array[int] = [0, 0, 0]  # all, this step, most in a step
	world.bus.carrier_ended.connect(func(_caster: int, carrier_card: StringName, _at: Vector2, _way: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if carrier_card == &"thunderbolt":
			strikes[0] += 1
			strikes[1] += 1)
	var most_rows: Array[int] = [0]
	for step in 180:
		world._later(step, func() -> void:
			strikes[2] = maxi(strikes[2], strikes[1])
			strikes[1] = 0
			most_rows[0] = maxi(most_rows[0], CarrierThunderbolt.of(world.spells).bolt_count()))
	world.run(3.0, 3.0)
	check(strikes[0] >= 10 and strikes[0] <= 12, "a strike every 0.25 s for 3 s (%d)" % strikes[0])
	check(strikes[2] <= 1, "one strike a step at most (%d)" % strikes[2])
	check(most_rows[0] <= 2, "at most two live rows (%d)" % most_rows[0])
	world.free_all()
