extends RefCounted
## The bosses that show (`boss_shown` to `boss_hidden`), and how high up the tallest of them is drawn: the
## party's camera leans up so its head is not under its health bar (`PartyCamera.lean_to`). View only.

const EventsScript := preload("res://core/events/events.gd")
## No boss shows: nothing to lean to.
const NONE: float = INF

var _shown: PackedInt32Array = PackedInt32Array()
## How tall each is drawn as it stands, px over its feet at its size 1 (0: not measured yet).
var _tall: PackedFloat32Array = PackedFloat32Array()


func bind(events: EventsScript) -> void:
	ViewLater.hear(events.boss_shown, _on_boss_shown)
	ViewLater.hear(events.boss_hidden, _on_boss_hidden)
	ViewLater.hear(events.room_built, _on_room_built)


## The highest world y a shown boss is drawn at, near enough to `party` to fight it (NONE: none is).
func top(table: ActorsView, party: Rect2, near: float) -> float:
	var highest: float = NONE
	for n in _shown.size():
		var body := table.node_of(_shown[n]) as Actor
		if body == null or body.is_dying():
			continue
		var feet: Vector2 = table.place_of(body)
		if party.grow(near).has_point(feet):
			if _tall[n] == 0.0:
				_tall[n] = _height_of(body)
			highest = minf(highest, feet.y - _tall[n] * body.seen.size)
	return highest


## How tall `body`'s art stands, all its parts (a parasol, a hat) with it.
static func _height_of(body: Actor) -> float:
	var sprite := body.get_node_or_null(^"Sprite") as Sprite2D
	if sprite == null:
		return maxf(body.seen.top(), 1.0)
	return maxf(-BodyPart.reach_of(sprite, sprite.get_transform(), -1.0), 1.0)


func _on_boss_shown(actor: int, _boss_name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void:
	if not _shown.has(actor):
		_shown.append(actor)
		_tall.append(0.0)


func _on_boss_hidden(actor: int) -> void:
	var at: int = _shown.find(actor)
	if at >= 0:
		_shown.remove_at(at)
		_tall.remove_at(at)


## A new world: the last one's bosses are gone with it.
func _on_room_built(_room_id: StringName, number: int, _layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		_shown.clear()
		_tall.clear()
