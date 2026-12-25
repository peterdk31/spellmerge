extends "res://tests/support/screenshot.gd"
## A wizard's bolt landing on a foe that stands right in front of a wall drawn as furniture: the
## crypt's ossuary (a bench of skulls, arena_08's two blocks), the owner's report of 2026-12-08 ("I
## can't hit enemies that are right in front of the decorations"). The foe's hit shape is drawn
## above its feet, up over the ossuary's face; the bolt, aimed at its head from below and aside,
## meets the ossuary's foot first and now still hits it (`ProjectileTargets.past_wall`).
##
## Shots: `hit_over_wall`, the room at the moment of the hit; `hit_over_wall_4x`, a crop round the
## foe and the ossuary, 4 times bigger.

const ARENA_08: RoomBase = preload("res://content/rooms/crypt/arena_08/arena_08.tres")
## The ossuary block's foot (its south face) in arena_08, and the foe's feet a body's radius off it.
const FOOT_Y: float = 176.0
const FOE_FEET: Vector2 = Vector2(224.0, FOOT_Y + 7.0)
## Where the wizard stands: below the foe and aside, so its bolt meets the ossuary's foot first.
const WIZARD_AT: Vector2 = Vector2(296.0, 252.0)
## Where on the foe the bolt is aimed: its drawn head.
const HEAD: Vector2 = Vector2(0.0, -26.0)


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Combat", "Registry"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var combat: Node = root.get_node("Combat")
	flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), ARENA_08))
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	# A foe stands up from its spawn before it can be hit.
	if not await wait_for(func() -> bool: return _foes(flow).size() > 0 and not (_foes(flow)[0] as Actor).is_down(), 600):
		fail("no foe stood up in arena_08")
		return
	var foes: Array[Node2D] = _foes(flow)
	# The one shot at stays in play (its hurtbox registered), held still: it does not tick. The rest
	# are put out of play, out of the way.
	var foe: Node2D = foes[0]
	for other: Node2D in foes:
		(other as Actor).ticking = false
		if other != foe:
			other.process_mode = Node.PROCESS_MODE_DISABLED
			Actor.set_place_of(other, Vector2(600.0, 330.0))
	Actor.set_place_of(foe, FOE_FEET)
	var wizard: Node2D = flow.call("get_wizard", 0) as Node2D
	Actor.set_place_of(wizard, WIZARD_AT)
	var aim: Vector2 = ((FOE_FEET + HEAD) - (WIZARD_AT + (wizard as Actor).hand_offset)).normalized()
	input.call("send_virtual_aim", 0, aim)
	await settle(20)
	var health_was: float = (foe as Actor).health.health
	# The second staff fires bolts (the first dashes, as in shot_arena.gd).
	input.call("send_virtual", 0, &"staff_2", 1.0)
	await physics_frame
	input.call("send_virtual", 0, &"staff_2", 0.0)
	if not await wait_for(func() -> bool: return (foe as Actor).health.health < health_was, 90):
		fail("the bolt did not hit the foe in front of the ossuary")
		return
	await physics_frame
	var image: Image = await grab()
	save(image, "hit_over_wall")
	save_crop(image, on_screen(FOE_FEET + Vector2(24.0, 0.0)), "hit_over_wall_4x", Vector2i(72, 48), 4)


## The run's foes still in the room.
func _foes(flow: Node) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for candidate: Variant in flow.get("_enemies"):
		if is_instance_valid(candidate):
			found.append(candidate as Node2D)
	return found
