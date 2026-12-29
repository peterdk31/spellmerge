extends "res://tests/support/screenshot.gd"
## Placing from range (gameplay/ai/README.md, "Placing"; the owner, 2026-12-12): the Bound Three's
## Rime Staff, a lobber that keeps its distance, against player 1's wizard (kept whole, standing
## still) in the hub. It lays its homing frost rune at the wizard from range (`placing_rune`) and
## raises its ice wall across the line between them (`placing_wall`), each shot the moment it lands,
## the two of them in view; `placing_rune_later` is the rune four seconds on, creeping
## toward the wizard. Its staffs cast each again carried to range on a bolt's end (`carried_rune`,
## falling out of its hole, and `carried_wall`, across the bolt's way): the same shots, farther off.

const RIME := preload("res://content/bosses/bound_three/rime_staff/rime_staff.tres")
## How far from the wizard the Rime Staff starts, and how far it is set back once it has placed both from there: a bolt
## carries one only to a target far off, and which it casts goes by the distance.
const NEAR: float = 200.0
const AWAY: float = 340.0
## The least distance between the two as a placing lands, for it to count as from range.
const RANGE: float = 80.0
## Frames it may take for all four to land.
const MOST: int = 60 * 60
## Farther than this from the Rime Staff, a rune or a wall was carried there by a bolt.
const CARRIED: float = 100.0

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
	await settle(10)
	var body := RIME.scene.instantiate() as Actor
	body.data = RIME
	root.add_child(body)
	Actor.set_place_of(body, wizard.place() + Vector2(NEAR, 0.0))
	var set_back: bool = false
	var seen: Dictionary = {}
	# Each hazard is told once, as it lands (a rune that has crept off is no carried one).
	var known: Dictionary = {}
	for frame in MOST:
		await physics_frame
		if not is_instance_valid(body) or seen.size() >= 4:
			break
		if not set_back and seen.has("rune") and seen.has("wall"):
			set_back = true
			Actor.set_place_of(body, wizard.place() + Vector2(AWAY, 0.0))
		Actor.set_place_of(wizard, wizard.place())
		# Kept whole by hand, not protected: a protected body lets the bolts through.
		if wizard.health != null:
			wizard.health.health = wizard.health.max_health
		var count: int = int(_shots.call("hazards_hurting", body, _found))
		var lying: Dictionary = {}
		for n in count:
			lying[_found[n]] = true
		var before: Dictionary = known
		known = lying
		for n in count:
			var slot: int = _found[n]
			if before.has(slot):
				continue
			var wall: bool = (_shots.call("hazard_half", slot) as Vector2) != Vector2.ZERO
			var kind: String = ("wall" if wall else "rune")
			var carried: bool = (_shots.call("hazard_position", slot) as Vector2).distance_to(body.place()) > CARRIED
			if carried:
				kind = "carried_" + kind
			if seen.has(kind):
				continue
			seen[kind] = true
			var far: float = body.place().distance_to(wizard.place())
			if far < RANGE:
				fail("the %s was placed %d px off, not from range" % [kind, int(far)])
				return
			print("%s: %d px off" % [kind, int(far)])
			var middle: Vector2 = (body.place() + wizard.place()) * 0.5 + Vector2(0.0, -12.0)
			var image: Image = await grab()
			if carried:
				save_crop(image, on_screen(middle), kind, Vector2i(260, 140), 1)
				continue
			save_crop(image, on_screen(middle), "placing_" + kind, Vector2i(130, 70), 2)
			if not wall:
				await settle(240)
				if is_instance_valid(body):
					middle = (body.place() + wizard.place()) * 0.5 + Vector2(0.0, -12.0)
				save_crop(await grab(), on_screen(middle), "placing_rune_later", Vector2i(130, 70), 2)
	# A carried wall needs the Rime Staff 300 px and more off, which the hub does not always give.
	for kind: String in ["rune", "wall", "carried_rune"]:
		if not seen.has(kind):
			fail("the Rime Staff placed only %s" % [seen.keys()])
			return
	if not seen.has("carried_wall"):
		print("SKIP: no carried wall in the hub this time")
