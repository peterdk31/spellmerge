extends "res://tests/support/suite.gd"
## A room's floor picture is loaded only near a view, so its ground scene says the picture's commonest colours beside it
## (`RoomBase.floor_shades`, written by tools/near_pictures.py): they are the picture's own, in every room.


func test_every_floor_says_its_pictures_own_colours() -> void:
	var registry: Node = root.get_node("Registry")
	var said: int = 0
	for id: StringName in registry.call("get_ids", &"rooms"):
		var room := registry.call("get_resource", &"rooms", id) as RoomBase
		if room == null or room.scene == null:
			continue
		var layout: Node = room.scene.instantiate()
		var ground := layout.get_node_or_null(^"Floor") as Sprite2D
		if ground != null and ground.texture is NearPicture:
			said += 1
			var picture: Texture2D = registry.call("art_take", (ground.texture as NearPicture).path) as Texture2D
			check(ground.has_meta(RoomBase.FLOOR_COLOURS_META), "%s: its floor says its colours (python3 tools/near_pictures.py)" % id)
			check_equal(RoomBase.floor_shades(ground), RoomBase.shades_in(picture), "%s: its floor's colours (python3 tools/near_pictures.py)" % id)
			check_equal(ground.texture.get_size(), picture.get_size(), "%s: its floor's size" % id)
		layout.free()
	check(said > 80, "the rooms' floors are looked at (%d)" % said)
