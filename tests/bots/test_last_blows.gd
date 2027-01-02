extends "res://tests/support/suite.gd"
## Tests for what a playtest says a fallen wizard fell to (tests/bots/last_blows.gd): the blow is announced
## after the fall, so it is told once the tick is over; a heal, another body's hit and one long past are not.

const LastBlowsScript := preload("res://tests/bots/last_blows.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")

var _ticks: int = 0


func after_each() -> void:
	(root.get_node("Flow") as FlowScript).stop_run()
	root.get_node("PlayerInput").call("leave", 0)
	await commands_applied()


func test_a_fall_is_told_with_the_blow_that_follows_it() -> void:
	var flow := root.get_node("Flow") as FlowScript
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "a run starts")
	var wizard := flow.get_wizard(0) as Actor
	var events: EventBus = EventBus.of(root)
	var blows := LastBlowsScript.new()
	blows.hear(events, func() -> int: return _ticks, root.get_node("Actors") as LastBlowsScript.ActorsScript)
	events.hit_landed.emit(-1, wizard, 7.0, Vector2.ZERO, &"shot", 0, &"spray")
	_ticks = LastBlowsScript.SPAN + 1
	events.hit_landed.emit(-1, wizard, 9.0, Vector2.ZERO, &"heal", 0, &"mend")
	check(blows.told().is_empty(), "nobody fell")
	blows.down(0)
	events.hit_landed.emit(wizard.id, wizard, 102.0, Vector2.ZERO, &"shot", 0, &"bolt")
	var lines: PackedStringArray = blows.told()
	check_equal(lines.size(), 1, "one fall")
	check(lines[0].contains("102.0 by P1 (shot bolt)"), "with its blow: %s" % lines[0])
	check(not lines[0].contains("spray") and not lines[0].contains("mend"), "and no other: %s" % lines[0])
	check(blows.told().is_empty(), "told once")
