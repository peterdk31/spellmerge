extends RefCounted
## The bosses that show (`boss_shown` to `boss_hidden`), and how high up the tallest of them is drawn: the
## party's camera leans up so its head is not under its health bar (`PartyCamera.lean_to`). View only.

const EventsScript := preload("res://core/events/events.gd")
## No boss shows: nothing to lean to.
const NONE: float = INF

var _shown: PackedInt32Array = PackedInt32Array()


func bind(events: EventsScript) -> void:
	ViewLater.hear(events.boss_shown, _on_boss_shown)
	ViewLater.hear(events.boss_hidden, _on_boss_hidden)
	ViewLater.hear(events.room_built, _on_room_built)


## The highest world y a shown boss is drawn at, near enough to `party` to fight it (NONE: none is).
func top(table: ActorsView, party: Rect2, near: float) -> float:
	var highest: float = NONE
	for id in _shown:
		var body := table.node_of(id) as Actor
		if body == null or body.is_dying():
			continue
		var feet: Vector2 = table.place_of(body)
		if party.grow(near).has_point(feet):
			highest = minf(highest, feet.y - body.seen.top())
	return highest


func _on_boss_shown(actor: int, _boss_name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void:
	if not _shown.has(actor):
		_shown.append(actor)


func _on_boss_hidden(actor: int) -> void:
	var at: int = _shown.find(actor)
	if at >= 0:
		_shown.remove_at(at)


## A new world: the last one's bosses are gone with it.
func _on_room_built(_room_id: StringName, number: int, _layout_root: Node) -> void:
	if number == EventsScript.FIRST_ROOM:
		_shown.clear()
