extends "res://tests/support/screenshot.gd"
## Screenshots of Heartwood (kept staffs KS5, docs/milestones/kept-staffs.md): a boss's splinter hanging where it fell with
## the line that tells its amount (heartwood_left), the line of a boss beaten for the first time (heartwood_first), and the
## hub's counter beside the Runedust's (heartwood_hub). The boss's fall is told, not fought.

const TRIAL: StringName = &"sendoff_trial"
const PREFIX: String = "user://shot_heartwood_slot_"
const SLOT: int = 0


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Hud", "Events"]):
		return
	var flow: Node = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	var slots := SaveSlots.new(PREFIX)
	slots.delete(SLOT)
	slots.create(SLOT)
	var save_file: SaveFile = slots.open(SLOT)
	save_file.add_runedust(140)
	save_file.beat_boss(1, &"old_broom", 45, 1)
	(root.get_node("Hud").get("_save_keeper") as Node).set("slots", slots)
	root.get_node("Run").set("slots", slots)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	events.save_slot_chosen.emit(SLOT)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(120)
	await shot("heartwood_hub")
	events.apply_command(&"dev_run_requested", [0, TRIAL])
	if not await wait_for(func() -> bool: return flow.get("mode") == &"run" and flow.call("get_wizard", 0) != null, 600):
		fail("the trial run did not start")
		return
	await settle(60)
	var at: Vector2 = (flow.call("get_wizard", 0) as Actor).place() + Vector2(50.0, -20.0)
	# The trial is a dev run, of which the save takes nothing: told as a run it does.
	var hud: Node = root.get_node("Hud")
	((hud.get("_save_keeper") as Node).get("codex") as Object).set("dev", false)
	events.boss_beaten.emit(2, &"castaway", 2, 20, at)
	await settle(130)
	await shot("heartwood_left")
	events.boss_beaten.emit(2, &"shears", 0, 0, at)
	await settle(140)
	await shot("heartwood_first")
	slots.delete(SLOT)
