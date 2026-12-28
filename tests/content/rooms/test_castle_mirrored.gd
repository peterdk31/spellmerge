extends "res://tests/support/suite.gd"
## The castle's rooms laid mirrored across keep what is drawn in parts together (`mirrored_art.gd`, MOVES_WITH; the
## owner's bug of 2026-12-26: "The shadows cast from the crutch boss in the door is mirrored wrongly"): who stands in the
## flap and the shade each throws, the portraits and their eyes, the clock and its pendulum; in the lit rooms the cat and
## its shelf, a lamp and its light, a bookcase and its shade, the cloth, the hand and its shade, the way up each step.

const MirroredArtScript := preload("res://gameplay/feel/ground/mirrored_art.gd")
const LastDoorScript := preload("res://gameplay/feel/last_door.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Mirrored twice: the second laying of a room replays the first one's moves.
const LAYINGS: Array[int] = [0, PieceShape.MIRROR_X, PieceShape.MIRROR_X]
## How far a figure's shade may start from the figure's own foot (px).
const AT_ITS_FOOT: float = 3.0
## When both stand in the light, as the flap opens (s), in the midst of their sways too.
const STAND_AT: PackedFloat32Array = [2.8, 3.1, 3.5, 3.9, 4.4, 4.7]
const WAITS: Array[StringName] = [&"Crutch", &"Cane"]

## What is drawn on or beside another: its place, the other's, as paths from the layout (the heap and the slide stand in a
## notch of the wall, so at its mirror image).
const TOGETHER: Dictionary[StringName, Array] = {
	&"castle_table": [[^"Decor/ReachingHand1", ^"Lying/TableRug1"], [^"Decor/HangingCloth1", ^"Lying/TableRug1"], [^"Decor/SitterFeet1", ^"Decor/Light3"]],
	&"castle_library": [[^"Decor/SleepingCat1", ^"Lying/CatNook1"], [^"Decor/Light1", ^"Lying/LibraryWindow1"]],
	&"castle_cupboard": [[^"Decor/CupboardLantern1", ^"Decor/Light1"], [^"Lying/HookEmpty1", ^"Lying/PlateOldBroom1"]],
	&"castle_stairs": [[^"Lying/RoofDoor1", ^"Lying/StairScarf1"], [^"Lying/StairBooks1", ^"Lying/RoofDoor1"], [^"Lying/StairBooks2", ^"Lying/RoofDoor1"], [^"Lying/StairBooks3", ^"Lying/RoofDoor1"]],
	&"castle_wax": [[^"Decor/Heap1", ^"Lying/Flow1"]],
	&"castle_post": [[^"Decor/Slide1", ^"Lying/StrawBox1"]],
}

## How many things that belong to another a room has at least: the old staff's eyes in its heap; the letter on its slide, the
## eyes in the three parcels and the four places in the box of straw.
const BELONGS: Dictionary[StringName, int] = {&"castle_hall": 3, &"castle_corridor": 3, &"castle_wax": 1, &"castle_post": 8}

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


## Room `id` laid `mirror`, its art put.
func _laid(id: StringName, mirror: int) -> Node2D:
	var layout := own((_registry.get_resource(&"rooms", id) as RoomBase).scene.instantiate()) as Node2D
	layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(mirror & PieceShape.MIRROR_X, 0))
	root.add_child(layout)
	MirroredArtScript.place(layout)
	return layout


## The middle of the topmost drawn row of `sprite`'s picture, or (`below`) of its lowest: where a shade starts, where a foot stands.
func _edge(sprite: Sprite2D, below: bool) -> Vector2:
	var image: Image = (load(NearPicture.file_of(sprite.texture)) as Texture2D).get_image()
	var used: Rect2i = image.get_used_rect()
	var row: int = used.end.y - 1 if below else used.position.y
	var drawn: Rect2i = image.get_region(Rect2i(0, row, image.get_width(), 1)).get_used_rect()
	return sprite.global_transform * (sprite.get_rect().position + Vector2(drawn.position.x + drawn.size.x * 0.5, row + 0.5))


func test_who_stands_in_the_flap_throws_the_shade_at_its_own_foot() -> void:
	var stands: Array[PackedVector2Array] = []
	for mirror: int in LAYINGS:
		var door := _laid(&"castle_doorstep", mirror).get_node(^"FlapWay") as Node2D
		var plays := door.get_node(LastDoorScript.PLAYS) as AnimationPlayer
		var found := PackedVector2Array()
		plays.play(LastDoorScript.OPENS)
		for at: float in STAND_AT:
			plays.seek(at, true)
			for who: StringName in WAITS:
				var shade := door.get_node("Shade" + who) as Sprite2D
				var foot: Vector2 = _edge(door.get_node(NodePath(who)) as Sprite2D, true)
				var from: Vector2 = _edge(shade, false)
				check(shade.modulate.a > 0.5, "the %s throws a shade at %s s" % [who, at])
				check(foot.distance_to(from) <= AT_ITS_FOOT, "laid %d at %s s: the %s's foot at %s, its shade from %s" % [mirror, at, who, foot, from])
				found.append_array([foot - door.global_position, from - door.global_position])
		stands.append(found)
	check(stands[0] == stands[1] and stands[1] == stands[2], "the figures, their sways and their shades are the same in both layings")


## Every part of a thing stands to it as it is drawn, in both layings; the thing itself did move.
func test_what_belongs_to_a_thing_stays_on_it() -> void:
	for id: StringName in BELONGS:
		var stands: Array[PackedVector2Array] = []
		var things: Array[PackedVector2Array] = []
		for mirror: int in LAYINGS:
			var found := PackedVector2Array()
			var at := PackedVector2Array()
			for part: Node in _laid(id, mirror).find_children("*", "Node2D", true, false):
				if part.has_meta(MirroredArtScript.MOVES_WITH):
					var thing := part.get_node_or_null(part.get_meta(MirroredArtScript.MOVES_WITH) as NodePath) as Node2D
					if thing == null:
						check(false, "%s: %s belongs to nothing there" % [id, part.name])
						continue
					found.append((part as Node2D).global_position - thing.global_position)
					at.append(thing.global_position)
			stands.append(found)
			things.append(at)
		check(stands[0].size() >= BELONGS[id], "%s has some (%d)" % [id, stands[0].size()])
		check(stands[0] == stands[1] and stands[1] == stands[2], "%s: as drawn in every laying" % id)
		for part in things[0].size():
			check(things[0][part].x != things[1][part].x, "%s: thing %d is laid mirrored" % [id, part])


## The clock room's twelve candles (props, mirrored by `RoomPlaces`) stand round the dial's middle in both layings, one at
## each numeral: the numerals are the floor's art and read the same way either way.
func test_the_hours_stand_round_the_dial() -> void:
	var room := _registry.get_resource(&"rooms", &"castle_round") as RoomBase
	var laid: RoomPlaces = RoomPlaces.read(own(room.scene.instantiate()) as Node)
	var extent: Vector2 = PieceShape.of_room(room).size
	var rounds: Array[Array] = []
	for mirror: int in LAYINGS:
		var places: RoomPlaces = laid.placed_in(Vector2.ZERO, mirror, extent)
		var dial := _laid(&"castle_round", mirror).get_node(^"Lying/Dial1") as Node2D
		var hours: Array[Vector2] = []
		var box := Rect2()
		for n in places.placed_at.size():
			if (places.placed[n] as PropBase).id == &"castle_stick_mid":
				box = Rect2(places.placed_at[n], Vector2.ZERO) if hours.is_empty() else box.expand(places.placed_at[n])
				hours.append((places.placed_at[n] - dial.global_position).round())
		check_equal(hours.size(), 12, "laid %d: twelve hours" % mirror)
		check(absf(box.get_center().x - dial.global_position.x) <= AT_ITS_FOOT, "laid %d: the dial in their middle (%s, %s)" % [mirror, box.get_center(), dial.global_position])
		hours.sort()
		rounds.append(hours)
	check(rounds[0] == rounds[1] and rounds[1] == rounds[2], "a candle at every numeral in both layings")


## Eyes put by themselves on a picture of the wall are not in its middle, so they have to belong to it.
func test_eyes_by_themselves_belong_to_a_thing() -> void:
	for room: Resource in _registry.get_all(&"rooms"):
		if not String((room as RoomBase).id).begins_with("castle_"):
			continue
		var layout := own((room as RoomBase).scene.instantiate()) as Node
		for eyes: Node in layout.find_children("*", "Sprite2D", true, false):
			if eyes.is_in_group(&"watching_eyes") and eyes.owner == layout and not eyes.get_parent() is Sprite2D:
				check(eyes.has_meta(MirroredArtScript.MOVES_WITH), "%s: %s" % [(room as RoomBase).id, eyes.name])


## Where the props `id` of room `room` stand as the game reads them, laid `mirror`.
func _props(room: StringName, id: StringName, mirror: int) -> PackedVector2Array:
	var layout := own((_registry.get_resource(&"rooms", room) as RoomBase).scene.instantiate()) as Node
	var read: RoomPlaces = RoomPlaces.read(layout)
	var places: RoomPlaces = read.placed_in(Vector2.ZERO, mirror, read.size)
	var props: Array[Resource] = places.placed_of(PropBase)
	var found := PackedVector2Array()
	for at: int in props.size():
		if (props[at] as PropBase).id == id:
			found.append(places.placed_at_of(PropBase)[at])
	return found


## The library's bookcases have their shade, and its lamps their light on the floor, where the game stands them.
func test_a_props_own_art_is_where_the_prop_stands() -> void:
	for mirror: int in LAYINGS:
		var layout: Node2D = _laid(&"castle_library", mirror)
		var shades := PackedFloat32Array()
		for node: Node in layout.get_node(^"Lying").get_children():
			if String(node.name).begins_with("CaseShade"):
				shades.append((node as Node2D).position.x)
		var lights := PackedFloat32Array()
		for node: Node in layout.get_node(^"Decor").get_children():
			if node is Marker2D:
				lights.append((node as Node2D).position.x)
		for of: Array in [[&"castle_case", shades, 4], [&"castle_lamp", lights, 3]]:
			var stands: PackedVector2Array = _props(&"castle_library", of[0] as StringName, mirror)
			check_equal(stands.size(), of[2] as int, "%s: all found" % of[0])
			for at: Vector2 in stands:
				check((of[1] as PackedFloat32Array).has(at.x), "laid %d: the %s at %s has its own at %s" % [mirror, of[0], at, of[1]])


func test_the_rooms_things_stand_together_in_every_laying() -> void:
	for id: StringName in TOGETHER:
		for pair: Array in TOGETHER[id]:
			var apart := PackedVector2Array()
			var at := PackedVector2Array()
			for mirror: int in LAYINGS:
				var layout: Node2D = _laid(id, mirror)
				var one := layout.get_node_or_null(pair[0] as NodePath) as Node2D
				var other := layout.get_node_or_null(pair[1] as NodePath) as Node2D
				if one == null or other == null:
					check(false, "%s has %s and %s" % [id, pair[0], pair[1]])
					break
				apart.append(one.global_position - other.global_position)
				at.append(one.global_position)
			check(apart.size() == 3 and is_equal_approx(absf(apart[0].x), absf(apart[1].x)) and apart[1] == apart[2], "%s: %s by %s: %s" % [id, pair[0], pair[1], apart])
			check(at.size() == 3 and is_equal_approx(at[0].x + at[1].x, PieceShape.of(_laid(id, 0)).size.x), "%s: %s at its mirror image: %s" % [id, pair[0], at])


## The parts of a creature (the cat's tail and eye, the hand and its shade, the clock's pendulum) are never moved apart.
func test_a_creatures_parts_stay_as_they_are_drawn() -> void:
	for id: StringName in TOGETHER:
		var stands: Array[PackedVector2Array] = []
		for mirror: int in LAYINGS:
			var found := PackedVector2Array()
			for thing: Node in _laid(id, mirror).get_node(^"Decor").get_children():
				for part: Node in thing.find_children("*", "CanvasItem", true, false):
					found.append((part as CanvasItem).get_global_transform().origin - (thing as Node2D).global_position)
			stands.append(found)
		check(stands[0] == stands[1] and stands[1] == stands[2], "%s: as drawn" % id)
