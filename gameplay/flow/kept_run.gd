class_name KeptRun
extends RefCounted
## Flow's part of a saved run (run saves RS2, docs/milestones/run-saves.md), the record `RECORD` of a
## `RunCheckpoint`: the room the party enters, what became of the rooms before it, and every seat's wizard,
## those whose player is away too. Plain values: Flow fills it in as a room is entered and puts the party
## back by it as the run goes on. The map is the run area's record, what lies in the rooms the rewards'.

const RECORD: StringName = &"party"
const SEATS: int = 4

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"room", &"flags", &"seen", &"scales", &"places", &"entered", &"picks", &"from_armory", &"births", &"wizards", &"place", &"done"]

## The room the party enters.
var room: int = -1
## Each room's flags (`RoomLife`) and whether the party knows it (`PartyMap.seen`).
var flags: PackedByteArray = PackedByteArray()
var seen: PackedByteArray = PackedByteArray()
## The biomes entered so far (`WorldScaling`).
var scales: PackedFloat32Array = PackedFloat32Array()
var places: PackedInt32Array = PackedInt32Array()
var entered: int = 0
## The builds picked at the Armory, by seat, and whether the run began from it (`Armory`).
var picks: Array[StringName] = []
var from_armory: bool = false
## How many bodies the run has had (`Actors.births`): what a foe drops is rolled by its number.
var births: int = 0
## By seat: its wizard (null: none in this run).
var wizards: Array[KeptWizard] = []
## The place of the run the party is in (its number among the map's biomes; a pocket's is its host's), and by
## place 1 where its bosses are down: all a new map needs (`move_to`).
var place: int = 0
var done: PackedByteArray = PackedByteArray()


## The rooms and the biomes as they are, the party about to enter `into` of `map`; whether a place's
## bosses are down is `is_done`'s to say.
func take_rooms(into: int, life: RoomLife, party_map: PartyMap, scaling: WorldScaling, map: BiomeMap, is_done: Callable) -> void:
	room = into
	place = map.biome_of(into)
	if map.pocket_of(into) >= 0:
		place = map.pocket_hosts[map.pocket_of(into)]
	done.resize(map.world_biomes())
	for at in done.size():
		done[at] = 1 if is_done.call(at) else 0
	flags = life.flags.duplicate()
	seen = party_map.seen.duplicate()
	scales = scaling.scales.duplicate()
	places = scaling.places.duplicate()
	entered = scaling.entered


## How many rooms the party has come into, the one it enters among them (the first, where it began, is none).
func rooms_entered() -> int:
	var count: int = 1
	for at in range(1, flags.size()):
		count += 1 if at != room and flags[at] & RoomLife.ENTERED != 0 else 0
	return count


## Whether it is of a run on `map`: a room past the first, and a row for each of its rooms and biomes.
func fits(map: BiomeMap) -> bool:
	return room > 0 and room < map.rooms() and flags.size() == map.rooms() and seen.size() == map.rooms() \
		and scales.size() == map.biome_count() and places.size() == map.biome_count()


## The same party in `map`, a new one (an update took a room of the old one away): it comes into the first room
## of the place it was in. The places it had done and those on the way there (`before`: by place, 1) count as
## done, every room of them; the rest is as a run begins.
func move_to(map: BiomeMap, before: PackedByteArray) -> void:
	place = clampi(place, 0, map.world_biomes() - 1)
	room = map.first_room(place)
	flags.resize(map.rooms())
	flags.fill(0)
	seen.resize(map.rooms())
	seen.fill(0)
	for at in map.rooms():
		var of_place: int = map.biome_of(at)
		if at == 0 or before[of_place] != 0:
			flags[at] = RoomLife.ENTERED | RoomLife.CLEARED
			seen[at] = 1
	if scales.size() != map.biome_count():
		scales.resize(map.biome_count())
		scales.fill(0.0)
		places.resize(map.biome_count())
		places.fill(WorldScaling.NOT_ENTERED)
		entered = 0


## Each wizard's items as this build has them (`KnownItems`).
func settle(registry: KnownItems.RegistryScript) -> void:
	for wizard: KeptWizard in wizards:
		if wizard != null:
			wizard.settle(registry)


## The rooms and the biomes put back (`fits` first): a fight left undone begins anew when its room is
## entered.
func put_rooms(life: RoomLife, party_map: PartyMap, scaling: WorldScaling) -> void:
	life.flags = flags.duplicate()
	for at in life.flags.size():
		if life.has(at, RoomLife.STARTED) and not life.has(at, RoomLife.CLEARED):
			life.flags[at] = 0
	party_map.seen = seen.duplicate()
	scaling.scales = scales.duplicate()
	scaling.places = places.duplicate()
	scaling.entered = entered


## The party of `seats` (a bit a seat) as the run's start seats it: each its own wizard's holdings.
func party_of(seats: int) -> PartyLoadout:
	var party := PartyLoadout.new()
	for seat in SEATS:
		if wizards[seat] != null and seats & (1 << seat) != 0:
			party.put(seat, wizards[seat].loadout())
	return party


## A wizard for a saved run to read into (`RunKeep`).
func saved_blank(_member: StringName) -> Object:
	return KeptWizard.new()


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	if wizards.size() != SEATS or picks.size() != SEATS or births < 0 or entered < 0 or place < 0:
		return "not a wizard and a pick for each player, or a count below none"
	return RunKeep.uneven(self, [[&"flags", &"seen"], [&"scales", &"places"]])
