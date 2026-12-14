extends SceneTree
## What drawing the bodies between ticks costs a frame (core/actors/drawn_places.gd): `follow` over
## BODIES walking bodies (each canvas item put) and standing ones (none put), and `turn` a tick.
## Prints `BENCH: drawn places` lines. godot --headless --path . --script res://tests/benchmark/drawn_places_cost.gd

const ActorsScript := preload("res://core/actors/actors.gd")
const BODIES: int = 200
const ROUNDS: int = 500


class Body:
	extends Node2D
	var id: int = -1


func _initialize() -> void:
	var table := ActorsScript.new()
	var nodes: Array[Body] = []
	for i in BODIES:
		var id: int = table.open(ActorsScript.TEAM_ENEMIES, 0, -1)
		var node := Body.new()
		node.id = id
		root.add_child(node)
		table.set_node(id, node)
		table.write_row(id, Vector2(float(i), 0.0), Vector2.ZERO, 6.0, 0)
		nodes.append(node)
	var view: ActorsView = table.view
	var ids := PackedInt32Array()
	var n: int = view.open_ids(ids)
	var walk_usec: int = 0
	var stand_usec: int = 0
	var turn_usec: int = 0
	for r in ROUNDS:
		for i in BODIES:
			table.places[nodes[i].id] += Vector2(1.5, 0.0)
		var t0: int = Time.get_ticks_usec()
		view.drawn.turn(view, ids, n)
		var t1: int = Time.get_ticks_usec()
		view.drawn.follow(view, ids, n, 0.5)
		var t2: int = Time.get_ticks_usec()
		view.drawn.follow(view, ids, n, 0.5)
		var t3: int = Time.get_ticks_usec()
		turn_usec += t1 - t0
		walk_usec += t2 - t1
		stand_usec += t3 - t2
	print("BENCH: drawn places %d bodies: turn %.1f us a tick, follow %.1f us a frame all walking, %.1f us a frame with none to put" % [BODIES, float(turn_usec) / ROUNDS, float(walk_usec) / ROUNDS, float(stand_usec) / ROUNDS])
	table.free()
	for node in nodes:
		node.free()
	quit(0)
