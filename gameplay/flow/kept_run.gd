class_name KeptRun
extends RefCounted
## Flow's part of a saved run (run saves RS2, docs/milestones/run-saves.md), the record `RECORD` of a
## `RunCheckpoint`: the room the party enters, what became of the rooms before it, and every seat's wizard,
## those whose player is away too. Plain values: Flow fills it in as a room is entered and puts the party
## back by it as the run goes on. The map is the run area's record, what lies in the rooms the rewards'.

const RECORD: StringName = &"party"
const SEATS: int = 4

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"room", &"flags", &"seen", &"scales", &"places", &"entered", &"picks", &"from_armory", &"births", &"wizards"]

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


## The rooms and the biomes as they are, the party about to enter `into`.
func take_rooms(into: int, life: RoomLife, party_map: PartyMap, scaling: WorldScaling) -> void:
	room = into
	flags = life.flags.duplicate()
	seen = party_map.seen.duplicate()
	scales = scaling.scales.duplicate()
	places = scaling.places.duplicate()
	entered = scaling.entered


## Whether it is of a run on `map`: a room past the first, and a row for each of its rooms and biomes.
func fits(map: BiomeMap) -> bool:
	return room > 0 and room < map.rooms() and flags.size() == map.rooms() and seen.size() == map.rooms() \
		and scales.size() == map.biome_count() and places.size() == map.biome_count()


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
	if wizards.size() != SEATS or picks.size() != SEATS or births < 0 or entered < 0:
		return "not a wizard and a pick for each player, or a count below none"
	return RunKeep.uneven(self, [[&"flags", &"seen"], [&"scales", &"places"]])
