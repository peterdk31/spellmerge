extends RefCounted
## The open portal home as the Y map marks it (connected biomes CB7; a world's last gate, open-world
## OW12, which opens in whichever boss's room the last one fell): where it stands and its small picture, a
## ring in the void's light round its base, as the portal itself is drawn (`gather_door_looks.gd`). It hears what the bus
## says of it (`gather_door_shown`); `party_map_view.gd` draws it over the symbol of the room it stands in.
## Plain data the view reads; nothing in the game reads it.

const GateMarksScript := preload("res://gameplay/feel/gate_marks.gd")
## The picture, rows of `GateMarks.MARK_SIDE` (`#` the lit shade, `+` the base, `.` none).
const RING: String = ".###.\n#+++#\n#+++#\n#+++#\n.###."
const MATERIAL: StringName = &"void"

## Where the open portal's middle is (the world's pixels; INF: none is open).
var at: Vector2 = Vector2.INF
## How many times it was told open or gone, and whether what was told last is told again after a restore
## (drawn as it stands, never played in).
var told: int = 0
var again: bool = false
var pixels: PackedByteArray = GateMarksScript.pixels_of_picture(RING)
var shades: PackedColorArray = Palette.shades_of(MATERIAL)


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.gather_door_shown, _on_gather_door_shown)


## Each door forgotten (-1; `open` true: a restore, all told again), or the portal home told open. What
## it tells as wizards step into it changes nothing here.
func _on_gather_door_shown(door: int, rule: StringName, area: Rect2, _gathered: int, _standing: int, _held: bool, open: bool) -> void:
	var now: Vector2 = Vector2.INF
	if door >= 0:
		if rule != RoomKind.DOOR_PORTAL_HOME or not open:
			return
		now = area.get_center()
		if now == at:
			return
	else:
		again = open
	at = now
	told += 1


## What was told has been read: what comes next is played in.
func read() -> void:
	again = false
