extends "res://tests/support/relic_rig.gd"
## Thistledown (content/relics/thistledown/; the owner, 2026-12-22: "a hover"): used, its wearer floats
## over pits and props for its seconds, while it recharges; at their end over a pit they fall. What a hover
## does and how it ends: tests/gameplay/actor/test_hover_ends.gd.
const ID: StringName = &"thistledown"
const STEP: float = 1.0 / 60.0

var _refused: Array[String] = []


func before_each() -> void:
	super()
	_refused.clear()
	_world.bus.inventory_refused.connect(func(_player: int, reason: String) -> void: _refused.append(reason))


## `count` steps of `body` as the game steps it.
func _tick(body: Actor, count: int) -> void:
	for i in count:
		_world.frames.tick(STEP)
		body.tick_step(STEP)
		_world.projectiles.step(STEP)
		_world.combat.step(STEP)


func _use(body: Actor) -> void:
	_refused.clear()
	_world.bus.quick_use_requested.emit(0, body.inventory.quick_slot_of(ItemKinds.bag_of(ItemKinds.RELIC), ID))


func test_it_is_an_active_relic_that_hovers() -> void:
	var relic: RelicBase = _check_active_relic(ID)
	check(relic != null and relic.tier == LootTier.RARE, "a rare relic")
	var hover := relic.active_use.effect as HoverUse
	check(hover != null and relic.active_use.cooldown > 2.0 * hover.seconds, "it hovers, a good while less than it recharges")


func test_used_it_floats_over_a_pit_and_recharges() -> void:
	_world.projectiles.set_holes([Rect2(60.0, -200.0, 96.0, 400.0)] as Array[Rect2])
	var body: Actor = _wizard([&"bolt"], ID)
	_tick(body, 1)
	_use(body)
	check_equal(_refused, [] as Array[String], "nothing refused")
	check(body.hovers(), "it floats")
	check(body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), ID) > 0.0, "and recharges")
	_use(body)
	check_equal(_refused, ["That is still recharging."] as Array[String], "not twice")
	_world.hold(0, &"move_right")
	_tick(body, 120)
	_world.release(0, &"move_right")
	check(body.place().x > 156.0 and not body.is_falling(), "across the pit: %s" % body.place())


## The hover is the body's once it began: dropped, the relic takes nothing back.
func test_dropped_in_the_middle_it_floats_on_to_its_end() -> void:
	_world.projectiles.set_holes([Rect2(60.0, -200.0, 96.0, 400.0)] as Array[Rect2])
	var body: Actor = _wizard([&"bolt"], ID)
	_tick(body, 1)
	_use(body)
	body.set_place(Vector2(100.0, 0.0))
	check(body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), ID), "let go over the pit")
	_tick(body, 10)
	check(body.hovers() and not body.is_falling(), "it floats on")
	for i in 400:
		_tick(body, 1)
		if not body.hovers():
			break
	_tick(body, 2)
	check(body.is_falling(), "its time over, it falls: %s" % body.place())
