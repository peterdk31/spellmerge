class_name KeptProps
extends RefCounted
## The props of a world that are not as its rooms' layouts have them, as a saved run keeps them (run saves
## RS3, docs/milestones/run-saves.md): gone (a barrel broken), or in another state (a candle lit). A row a
## prop: its room, its number in the room's layout and its state, "" for one that is gone. How hurt one is
## is not kept: a prop still standing stands whole.

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"rooms", &"numbers", &"states"]

var rooms: PackedInt32Array = PackedInt32Array()
var numbers: PackedInt32Array = PackedInt32Array()
var states: Array[StringName] = []


## The changed props among `contents`' bodies, in the rooms the party has entered (`life`; any other room
## begins as it is placed), `biome` saying what each layout places. One that rests with no id (`far`) is as placed.
static func of(contents: RoomContents, far: FarProps, biome: BiomeWorld, life: RoomLife) -> KeptProps:
	var kept := KeptProps.new()
	for room in contents.starts.size():
		# A fight still under way begins anew, its props with it (`KeptRun.put_rooms`).
		if not life.has(room, RoomLife.ENTERED) or (life.has(room, RoomLife.STARTED) and not life.has(room, RoomLife.CLEARED)):
			continue
		var places: RoomPlaces = biome.room_places(room)
		for number in places.placed.size():
			if not places.placed[number] is PropBase:
				continue
			var slot: int = contents.starts[room] + number
			var body := contents.bodies[slot] as Actor if is_instance_valid(contents.bodies[slot]) else null
			if body == null or body.is_dying():
				if not far.has(slot):
					kept._add(room, number, &"")
			elif body.state_triggers != null and body.state_triggers.state_id() != &"" and not body.state_triggers.is_in(places.starts_in(number)):
				kept._add(room, number, body.state_triggers.state_id())
	return kept


func _add(room: int, number: int, state: StringName) -> void:
	rooms.append(room)
	numbers.append(number)
	states.append(state)


## The props of `contents`, stood in `world` as the layouts have them, made as they were kept. One the
## layout has no longer is passed over.
func put(world: Node2D, contents: RoomContents, far: FarProps, biome: BiomeWorld) -> void:
	for row in rooms.size():
		if rooms[row] < 0 or rooms[row] >= contents.starts.size():
			continue
		var places: RoomPlaces = biome.room_places(rooms[row])
		if numbers[row] < 0 or numbers[row] >= places.placed.size() or not places.placed[numbers[row]] is PropBase:
			continue
		var slot: int = contents.starts[rooms[row]] + numbers[row]
		far.drop(slot)
		contents.stand_changed(world, places, numbers[row], slot, states[row])


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return RunKeep.uneven(self, [[&"rooms", &"numbers", &"states"]])
