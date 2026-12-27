extends RefCounted
## Himself at his desk: a layer of the desk's look (content/props/wizards_desk/), taken off his stool while he is anywhere
## else in the room (`ending_room.gd`, `last_foe_show.gd`). View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const AT_DESK: Texture2D = preload("res://content/props/wizards_desk/wizard@2x.png")

const VIEW_ONLY: bool = true


## His picture there, among the bodies of `table` (null: there is none).
static func find(table: ActorsScript) -> Sprite2D:
	var ids := PackedInt32Array()
	for at in table.view.open_ids(ids):
		var body: Node = table.view.node_of(ids[at])
		if body == null:
			continue
		for child in body.get_children():
			var look := child as PropLook
			var found: Sprite2D = look.sprite_of(AT_DESK) if look != null else null
			if found != null:
				return found
	return null
