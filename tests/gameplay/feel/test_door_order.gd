extends "res://tests/support/suite.gd"
## What lies in and round a doorway is drawn over the floor and its marks and under every body
## (the owner, 2026-12-24: "The doors in the chamber run seem to be drawn on top of player"). The world's
## bodies are drawn at z 0 after Feel's looks at 0 (Feel comes before Flow in the tree).

const GatherDoorsScript := preload("res://gameplay/feel/gather_door_looks.gd")
const ChamberDoorsScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const LocksScript := preload("res://gameplay/feel/lock_looks.gd")
const MouthsScript := preload("res://gameplay/feel/mouth_looks.gd")
const MouthSymbolsScript := preload("res://gameplay/feel/mouth_symbols.gd")
const PortalsScript := preload("res://gameplay/feel/pocket_portal_looks.gd")


func test_every_doors_look_lies_under_the_bodies() -> void:
	var zs: Dictionary[String, int] = {
		"gather doors": GatherDoorsScript.Z, "chamber doors": ChamberDoorsScript.Z, "key doors": LocksScript.Z,
		"mouths": MouthsScript.Z, "mouth symbols": MouthSymbolsScript.Z, "pocket portals": PortalsScript.Z,
	}
	for look: String in zs:
		check(zs[look] <= 0, "%s: under the bodies" % look)
		check(zs[look] > RoomBase.FLOOR_Z + 1, "%s: over the floor's marks" % look)


func test_feel_is_drawn_before_the_world() -> void:
	check(root.get_node("Feel").get_index() < root.get_node("Flow").get_index(), "Feel before Flow, whose child the world is")


## At one z the tree's order is the drawing's.
func test_the_doors_looks_lie_in_their_order() -> void:
	var feel: Node = root.get_node("Feel")
	var last: int = -1
	for look: String in ["UnseenDark", "GatherDoors", "MouthLooks", "LockLooks", "MouthSymbols"]:
		var node: Node = feel.get_node_or_null(NodePath(look))
		check(node != null, "%s is Feel's" % look)
		if node == null:
			return
		check(node.get_index() > last, "%s: over the one before it" % look)
		last = node.get_index()
