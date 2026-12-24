class_name TrickBase
extends Resource
## One of the Magician's tricks (docs/milestones/magician.md): what he says round it and what it gives.
## One folder is one trick (`content/tricks/<id>/`); a room kind of the fill `trick` names it
## (`RoomKind.trick`). How a kind of trick is played is a subclass of numbers (`HatsTrickBase`) and its
## rules in Flow (`HatsTrick`).

## The registry folder of the tricks.
const FOLDER: StringName = &"tricks"

## Its id: its folder's name.
@export var id: StringName = &""
@export_group("What he says")
## Said as somebody first comes in, as the drum rolls, as nobody was right, and at the end.
@export var greeting: Array[String] = []
@export var before: Array[String] = []
@export var wrong: Array[String] = []
@export var after: Array[String] = []
@export_group("What it gives")
## The reward table (content/rewards) a player who did all of it picks from.
@export var rewards: StringName = &""
## The coins a player who did less gets, by how much they did (the first: played, and nothing
## right).
@export var coins: PackedInt32Array = PackedInt32Array()


## Every line he may say in it.
func lines() -> Array[String]:
	var out: Array[String] = []
	for said: Array[String] in [greeting, before, wrong, after]:
		out.append_array(said)
	return out


## What is wrong with it, one line each (empty when it is fine).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id == &"":
		found.append("A trick has no id.")
	if rewards == &"":
		found.append("%s: names no reward table (rewards)." % id)
	for amount: int in coins:
		if amount < 0:
			found.append("%s: gives %d coins; 0 or more." % [id, amount])
	return found
