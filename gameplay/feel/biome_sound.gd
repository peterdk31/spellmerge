extends RefCounted
## What a biome sounds like, read from its own rooms (docs/milestones/graveyard.md, GY6): the music
## and the ambience most of them name (`RoomBase.music`, `RoomBase.ambience`; between equals the first
## by room id, null where none names one). A room borrowed into the biome plays these instead of its
## own (`MapRules.borrows`; gameplay/feel/room_hearing.gd). View only.

var music: MusicTrack = null
var ambience: Ambience = null


## Biome `biome`'s sound, from `rooms` (every room there is, in id order: the registry's `rooms`). Its
## walkways do not count: the music never follows a bridge.
static func of(rooms: Array[Resource], biome: StringName) -> RefCounted:
	var tracks: Array[Resource] = []
	var beds: Array[Resource] = []
	for item: Resource in rooms:
		var room := item as RoomBase
		if room == null or room.biome != biome or room.walkway:
			continue
		if room.music != null:
			tracks.append(room.music)
		if room.ambience != null:
			beds.append(room.ambience)
	var made := new()
	made.music = _most_named(tracks) as MusicTrack
	made.ambience = _most_named(beds) as Ambience
	return made


## The one of `named` there most often, the first of equals (null: none).
static func _most_named(named: Array[Resource]) -> Resource:
	var most: Resource = null
	for item: Resource in named:
		if most == null or named.count(item) > named.count(most):
			most = item
	return most
