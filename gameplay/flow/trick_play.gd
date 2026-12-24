class_name TrickPlay
extends RefCounted
## How one kind of the Magician's tricks is played between the drum roll and his bow (docs/milestones/
## magician.md): what `TrickRooms` asks of it. A kind keeps its own state by trick, in `TrickRooms`' order,
## and moves the trick's phase on with `TrickRooms.go_to`. A new kind is a subclass here, its numbers
## (`TrickBase`) and its show in Feel.

## What `gives` says for a pick from the trick's table.
const A_PICK: int = -1


## State for `count` tricks, none begun.
func fresh(_count: int) -> void:
	pass


## The drum roll of `trick` is over: it begins.
func begin(_tricks: TrickRooms, _trick: int, _driven: Array[Node2D], _game: Sim) -> void:
	pass


## Trick `trick` `delta` seconds on. True when it is over.
func step(_tricks: TrickRooms, _trick: int, _delta: float, _driven: Array[Node2D], _game: Sim) -> bool:
	return true


## What seat `seat` gets, once it is over: A_PICK, or that many coins.
func gives(_tricks: TrickRooms, _trick: int, _seat: int) -> int:
	return 0


## What the view is told with the phase (`trick_shown`): the round, the star's place and the moves.
func round_of(_trick: int) -> int:
	return 0


func star_of(_trick: int) -> int:
	return TrickLook.MIDDLE


func moves_of(_trick: int) -> PackedByteArray:
	return PackedByteArray()


## Tell the view what else trick `trick` has (it was laid, or restored).
func tell(_tricks: TrickRooms, _trick: int) -> void:
	pass
