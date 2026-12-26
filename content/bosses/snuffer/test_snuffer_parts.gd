extends "res://tests/support/suite.gd"
## The Snuffer stands together as the tool that draws it says (`places.json`, tools/castle_art): each part's picture on
## its pivot, each on the part it hangs from, none left out, and its cracked hood cut as the whole one is.
##
## This test is the Snuffer's own: deleting its folder deletes it (decision 28).

const PLACES: JSON = preload("res://content/bosses/snuffer/places.json")
const SCENE: PackedScene = preload("res://content/bosses/snuffer/snuffer.tscn")
## The parts that are not named as their picture is: its first length is its foot, and its other hoods (cracked, fallen, its bright edge) are the same part.
const NAMED: Dictionary[String, String] = {"post_1": "Foot", "hood_cracked": "Hood", "hood_fallen": "Hood", "hood_edge": "Hood"}


func test_its_parts_stand_where_they_are_drawn() -> void:
	var sprite: Node = (own(SCENE.instantiate()) as Node).get_node("Sprite")
	var places := PLACES.data as Dictionary
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite as Sprite2D, parts)
	check_equal(places.size(), parts.size() + 3, "each part is drawn, the hood four times")
	for art: String in places:
		var place: Dictionary = places[art]
		var part := sprite.find_child(_name(art), true, false) as BodyPart
		check(part != null, "%s has its node" % art)
		if part == null:
			continue
		check_equal(part.position, Vector2(place["position"][0], place["position"][1]), "%s at its place" % art)
		check_equal(part.offset, Vector2(place["offset"][0], place["offset"][1]), "%s's picture on its pivot" % art)
		check_equal(part.hframes, int(place["frames"]), "%s's frames" % art)
		if place["under"] != "":
			check_equal(String(part.get_parent().name), _name(place["under"]), "%s hangs from it" % art)


static func _name(art: String) -> String:
	return NAMED.get(art, art.to_pascal_case())
