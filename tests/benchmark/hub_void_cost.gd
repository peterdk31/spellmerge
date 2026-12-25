extends SceneTree
## The hub's deep void's frame cost (hub awakening HA6, gameplay/feel/hub_void.gd): the real hub with four
## seats, its void taken; times FRAMES calls of the void's frame at rest (the glyphs' steps, the debris'
## drift) and FRAMES with the reveal's front running from the coast to the room's far corner (the
## kindling, its mask asked a few dozen times a frame), and prints them with what the layers draw.
## Not a unit test.
##
## godot --headless --path . --script res://tests/benchmark/hub_void_cost.gd

const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const HubVoidScript := preload("res://gameplay/feel/hub_void.gd")

const DT: float = 1.0 / 60.0
const FRAMES: int = 600


func _initialize() -> void:
	await process_frame
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var feel: Node = root.get_node("Feel")
	for seat in 4:
		input.call("add_virtual_device", seat)
	EventBus.of(root).emit_signal("hub_requested", 0)
	for i in 120:
		await process_frame
		if flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null:
			break
	for i in 30:
		await process_frame
	var dark: HubDarkScript = feel.call(&"hub_dark") as HubDarkScript
	var deep: HubVoidScript = dark.deep_void()
	var pool: Object = (feel.call(&"spectacle") as Object).get(&"pool")
	if deep.ring_count() == 0 or pool == null:
		print("VOID COST FAILED: the hub's void or the motes' pool is missing")
		quit(1)
		return
	var origin := Vector2(800.0, 440.0)
	var rest: PackedInt64Array = PackedInt64Array()
	var reveal: PackedInt64Array = PackedInt64Array()
	for i in FRAMES:
		var t: int = Time.get_ticks_usec()
		deep.step_void(DT, false, 0.0, origin, pool)
		rest.append(Time.get_ticks_usec() - t)
	for i in FRAMES:
		var front: float = lerpf(200.0, 1000.0, float(i % 120) / 119.0)
		var t: int = Time.get_ticks_usec()
		deep.step_void(DT, true, front, origin, pool)
		reveal.append(Time.get_ticks_usec() - t)
	var items: int = 0
	for layer: Node in root.get_tree().get_nodes_in_group(&"void_layer"):
		items += layer.find_children("*", "CanvasItem", true, false).size()
	print("BENCH: void rest mean %.1f us, max %d us a frame" % [_mean(rest), _max(rest)])
	print("BENCH: void reveal mean %.1f us, max %d us a frame (%d motes kindled, at most %d a frame)" % [_mean(reveal), _max(reveal), deep.kindled, deep.most_a_frame])
	print("BENCH: void layers %d canvas items, %d rings, %d slabs" % [items, deep.ring_count(), deep.slab_count()])
	print("VOID COST OK")
	quit(0)


func _mean(values: PackedInt64Array) -> float:
	var total: int = 0
	for v: int in values:
		total += v
	return float(total) / float(maxi(values.size(), 1))


func _max(values: PackedInt64Array) -> int:
	var most: int = 0
	for v: int in values:
		most = maxi(most, v)
	return most
