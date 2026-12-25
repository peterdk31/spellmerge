class_name RoomRim
extends Resource
## What stands along a floating room's rim, where nobody walks (docs/milestones/crypt-looks.md, "The
## rim"; `RoomBase.rim`): the pieces of a place's walls still standing on the slab's top lip with the
## dark behind them, and those that go down from its bottom lip. Feel lays them along the room's own
## lip as it stands in the world (gameplay/feel/rim_ruins.gd), so they fit it mirrored or not and a new
## room has them without placing any. Rooms of one biome share one file. Drawn only: nothing in the game
## reads it.

## Pictures that stand on the top lip by their bottom edge (`<name>@2x`, palette colours; quieter than
## a body, as all of a room's own art).
@export var standing: Array[Texture2D] = []
## Pictures that hang from the bottom lip by their top edge.
@export var hanging: Array[Texture2D] = []
## The most pieces that hang from one room's bottom lip.
@export_range(0, 16) var hanging_most: int = 1
## The least and the most clear lip between two pieces (px).
@export_range(0.0, 512.0, 1.0) var gap_least: float = 24.0
@export_range(0.0, 512.0, 1.0) var gap_most: float = 96.0
## How far a piece keeps from the middle of a socket on its lip (px): a door or a bridge stands there.
@export_range(32.0, 256.0, 1.0) var clear: float = 56.0
## How uneven the lip under a piece may be (px): more, and the piece would float or stand on the floor.
@export_range(0.0, 32.0, 1.0) var uneven: float = 8.0


## What is wrong with it, one line each (empty when it is fine).
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	var name: String = "%s's rim" % owner
	if standing.is_empty() and hanging.is_empty():
		found.append("%s has no pictures" % name)
	if standing.has(null) or hanging.has(null):
		found.append("%s: one of its pictures is empty" % name)
	if not (gap_least >= 0.0 and gap_most >= gap_least):
		found.append("%s: its gaps are not 0 or more, the least first" % name)
	if not (clear >= RoomSocket.MOUTH * 0.5):
		found.append("%s: its clear is less than half a socket's mouth (%s px)" % [name, RoomSocket.MOUTH * 0.5])
	if not (uneven >= 0.0):
		found.append("%s: its uneven is less than 0" % name)
	return found
