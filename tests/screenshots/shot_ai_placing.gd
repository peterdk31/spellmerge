extends "res://tests/support/screenshot.gd"
## Placing from range (gameplay/ai/README.md, "Placing"; the owner, 2026-12-12): the Bound Three's
## Rime Staff, a lobber that keeps its distance, against player 1's wizard (protected, standing
## still) in the hub. It lays its homing frost rune at the wizard from range (`placing_rune`) and
## raises its ice wall across the line between them (`placing_wall`), each shot the moment it lands,
## the two of them in view; `placing_rune_later` is the rune four seconds on, creeping
## toward the wizard.

const RIME := preload("res://content/bosses/bound_three/rime_staff/rime_staff.tres")
## How far the Rime Staff starts from the wizard.
const AWAY: float = 150.0
## The least distance between the two as a placing lands, for it to count as from range.
const RANGE: float = 80.0
## Frames it may take for both to land.
const MOST: int = 60 * 40

var _shots: Node = null
var _found: PackedInt32Array = PackedInt32Array()


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Projectiles"]):
		return
	var flow: Node = root.get_node("Flow")
	_shots = root.get_node("Projectiles")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	Downed.of(wizard).protect(3600.0)
	await settle(10)
	var body := RIME.scene.instantiate() as Actor
	body.data = RIME
	root.add_child(body)
	Actor.set_place_of(body, wizard.place() + Vector2(AWAY, 0.0))
	var seen: Dictionary = {}
	for frame in MOST:
		await physics_frame
		if not is_instance_valid(body) or seen.size() >= 2:
			break
		Actor.set_place_of(wizard, wizard.place())
		var count: int = int(_shots.call("hazards_hurting", body, _found))
		for n in count:
			var slot: int = _found[n]
			var wall: bool = (_shots.call("hazard_half", slot) as Vector2) != Vector2.ZERO
			var kind: String = "wall" if wall else "rune"
			if seen.has(kind):
				continue
			seen[kind] = true
			var far: float = body.place().distance_to(wizard.place())
			if far < RANGE:
				fail("the %s was placed %d px off, not from range" % [kind, int(far)])
				return
			print("placing_%s: %d px off" % [kind, int(far)])
			var middle: Vector2 = (body.place() + wizard.place()) * 0.5 + Vector2(0.0, -12.0)
			var image: Image = await grab()
			save_crop(image, on_screen(middle), "placing_" + kind, Vector2i(130, 70), 2)
			if not wall:
				await settle(240)
				if is_instance_valid(body):
					middle = (body.place() + wizard.place()) * 0.5 + Vector2(0.0, -12.0)
				save_crop(await grab(), on_screen(middle), "placing_rune_later", Vector2i(130, 70), 2)
	if seen.size() < 2:
		fail("the Rime Staff placed only %s" % [seen.keys()])
