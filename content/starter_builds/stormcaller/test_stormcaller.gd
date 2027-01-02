extends "res://tests/support/starter_checks.gd"
## The Stormcaller (content/starter_builds/stormcaller): one of the Armory's starter builds (run loop RL8). The
## checks every build runs are tests/support/starter_checks.gd's: sound, no card wasted, a dash, fair
## staffs, and its loadout. Its own: what its bolt strikes gets a totem that swings (the owner, 2026-12-30).
const BUILD: StarterBuild = preload("res://content/starter_builds/stormcaller/stormcaller.tres")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const STEP: float = 1.0 / 60.0


func build() -> StarterBuild:
	return BUILD


## On a new save, whose card pool has neither the Totem nor any other blueprint's card yet.
func test_a_new_save_starts_with_it_and_its_totem_rises_by_the_foe_and_strikes_it() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var input: Node = root.get_node("PlayerInput")
	var frames: Node = root.get_node("Frames")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.call(&"add_virtual_device", 0)
	frames.call(&"hold_meta", RunMeta.new())
	var party := PartyLoadout.new()
	party.put(0, BUILD.loadout(_registry()))
	flow.mode = FlowScript.MODE_HUB
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0, party), "a run starts")
	var wizard := flow.get_wizard(0) as Actor
	check_equal(wizard.caster.cards_of(1).slice(0, 5), BUILD.staffs[1].cards, "with every card of its staff")
	var dummy: Actor = flow.dummies()[0] as Actor
	Actor.set_local_place_of(wizard, Actor.local_place_of(dummy) + Vector2(-150.0, 0.0))
	var hits: Array[int] = [0]
	EventBus.of(root).damage_dealt.connect(func(_caster: int, target: Node, _amount: float, _at: Vector2) -> void: hits[0] += int(target == dummy))
	var aim := OnePress.new()
	frames.call(&"set_source", 0, aim)
	var entities: Node = root.get_node("Entities")
	var totem: Actor = null
	for tick in 240:
		(root.get_node("Tick") as Node).call(&"run", STEP)
		if totem == null:
			totem = entities.call(&"body_of_kind", &"totem", wizard.id) as Actor
			if totem != null:
				check(totem.place().distance_to(dummy.place()) < totem.place().distance_to(wizard.place()), "it rises by the foe, not by its wizard")
				hits[0] = 0
	check(totem != null, "a totem rises where the bolt strikes")
	check(hits[0] >= 3, "and strikes on by itself: %d hits after the bolt's" % hits[0])
	frames.call(&"set_source", 0, null)
	frames.call(&"hold_meta", null)
	flow.stop_run()
	flow.world_parent = null
	input.call(&"leave", 0)
	await commands_applied()


## The Storm staff pressed once, to the right.
class OnePress extends FrameSource:
	var ticks: int = 0

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_aim(Vector2.RIGHT)
		ticks += 1
		if ticks == 5:
			frame.press(1)
