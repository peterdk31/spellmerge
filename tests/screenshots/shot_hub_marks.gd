extends "res://tests/support/screenshot.gd"
## The hub's floor heavily marked (the owner's report of 2026-12-14: the hub "with a lot of 'ground'
## marks"; gameplay/feel/marks.gd, "The sprite shows only the marked part"): 5,000 stamps of every
## kind round the player, as cues stamp them (`Marks.stamp`, seeded), the whole picture
## (`hub_marks_many`), a close look (`hub_marks_close`) and one on the corner of four of the layer's
## tiles (`hub_marks_edge`: a stamp across a tile's edge is drawn into each tile it reaches and shows
## no seam; the shots are the same, pixel for pixel, as the one untiled layer's); then a wipe and
## three marks alone, each tile showing their box and nothing round it (`hub_marks_few`).

const MarksScript := preload("res://gameplay/feel/marks.gd")

const MANY: int = 5000
const SPREAD: Vector2 = Vector2(360.0, 220.0)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Feel"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle()
	var marks: Object = (root.get_node("Feel").call(&"spectacle") as Object).get(&"marks")
	if marks == null:
		fail("the floor marks are off")
		return
	var at: Vector2 = (flow.call("get_wizard", 0) as Node2D).global_position
	var kinds: int = (marks.call(&"kinds") as Array).size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var colours: Array[Color] = [Color("e0592f"), Color("5fc8f0"), Color("9be35a"), Color("c46ef0")]
	for i in MANY:
		var spot: Vector2 = at + Vector2(rng.randf_range(-SPREAD.x, SPREAD.x), rng.randf_range(-SPREAD.y, SPREAD.y))
		marks.call(&"stamp", i % kinds, spot, rng.randf_range(3.0, 22.0), rng.randf() * TAU, 1 + i % 4, colours[i % colours.size()])
		if i % 256 == 255:
			await settle(1)
	await settle(30)
	if int(marks.get(&"stamped")) != MANY:
		fail("%d of %d stamps taken" % [int(marks.get(&"stamped")), MANY])
		return
	await shot("hub_marks_many")
	await snap(at + Vector2(40.0, 30.0), "hub_marks_close", Vector2i(120, 68), 3)
	# The tile corner nearest the wizard, down and to the right.
	var origin: Vector2 = marks.call(&"origin")
	var corner: Vector2 = origin + (((at - origin) / MarksScript.TILE).floor() + Vector2.ONE) * MarksScript.TILE
	await snap(corner, "hub_marks_edge", Vector2i(120, 68), 3)
	marks.call(&"clear")
	for k in 3:
		marks.call(&"stamp", k % kinds, at + Vector2(-90.0 + 60.0 * k, 50.0), 14.0, 0.7 * k, 1, colours[k])
	await settle(30)
	await shot("hub_marks_few")
