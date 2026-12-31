extends RefCounted
## The list of the sound room (docs/milestones/sound.md, section 7) and of the developer menu's Sounds (`sound_desk.gd`): every sound id the game names, read
## from its data, never from a list kept here: the cues' `sound` and their `held` parts', a carrier
## card's `cast_sound` and `hit_sound` and an infusion's `cast_hint` (Feel's cast sounds), an enemy's
## `death_sound`, its phases' held `look.sound` and its adds' `circle_sound`, its music, a room's music and its ambience's
## layers and accents (and its dark bed's), what moves in a room's art (`RoomNoises.SOUNDS`), and the ids Feel names itself (`feel_names`: its preset's
## `hit_sound` and each hit kind's `kind_looks` sound, the cast sound, the pickups' and the loot
## landings' by tier, the hub's blink and rune chime, an islet's rise, a freed folk's shaft and a
## chamber's doors, and what lives in the castle's rooms) and
## the HUD's menu sounds (`UiSounds.all`, played on the UI bus; sound plan AU8), which the room
## hands to `read`. Each id has the kind it is played as (the first that names it wins) and every
## place it is named; every music track and ambience is kept too, with its owner.
##
##     var names := SoundNames.new()
##     names.read(registry, SoundNames.feel_names(preset, &"cast"))
##     for id: StringName in names.ids(): ...

const VIEW_ONLY: bool = true

const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const PickupSoundsScript := preload("res://gameplay/feel/pickup_sounds.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const HubSoundScript := preload("res://gameplay/feel/hub_sound.gd")
const RuneChimesScript := preload("res://gameplay/feel/rune_chimes.gd")
const IsletRiseScript := preload("res://gameplay/feel/islet_rise.gd")
const ChamberDoorLooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const TornHoleScript := preload("res://gameplay/feel/torn_hole.gd")
const EndingSoundsScript := preload("res://gameplay/feel/ending/ending_sounds.gd")
const TrickShowScript := preload("res://gameplay/feel/trick_show.gd")
const FolkBeamsScript := preload("res://gameplay/feel/folk_beams.gd")
const RoomNoisesScript := preload("res://gameplay/feel/room_noises.gd")
const PasserScript := preload("res://gameplay/feel/passer.gd")
const CatScript := preload("res://gameplay/feel/sleeping_cat.gd")
const HandScript := preload("res://gameplay/feel/reaching_hand.gd")
const FenceSoundsScript := preload("res://gameplay/feel/fence_sounds.gd")
const LastDoorScript := preload("res://gameplay/feel/last_door.gd")
## How the air breaks as a room is won and as a boss falls (gameplay/flow, `ClearedAir`): data, heard from here.
const AIR_BREAKS: Array[ShotShatter] = [preload("res://gameplay/flow/shatters/room.tres"), preload("res://gameplay/flow/shatters/boss.tres")]

## Music finished before its place is built, and what it waits for: heard here, and no file nothing names.
## When the place's data names a track, its line here goes (a test says so).
const WAITING_MUSIC: Dictionary[StringName, String] = {}

## How a sound is played: a one-shot (SFX), held while its moment lasts (SFX), a layer of a music
## track (MusicDuck), a room's bed loop or one of its accents (Ambience), or a menu's sound (UI).
enum Kind { ONE_SHOT, HELD, MUSIC, BED, ACCENT, UI }

## Each named id's kind, and where it is named (lines such as "cue hit_spark").
var kinds: Dictionary[StringName, Kind] = {}
var where: Dictionary[StringName, PackedStringArray] = {}
## Every music track the data names (each once), and its first owner's name, by index.
var tracks: Array[MusicTrack] = []
var track_owners: PackedStringArray = PackedStringArray()
## Every ambience the data names (each once), and its first owner's name, by index.
var beds: Array[Ambience] = []
var bed_owners: PackedStringArray = PackedStringArray()

## The metadata of an animation that sounds, as a scene stores it, and the things of rooms read already.
const SOUNDS_PROPERTY: StringName = &"metadata/room_sounds"
var _read_things: Dictionary[PackedScene, bool] = {}


## The ids Feel names itself, as [id, where] pairs for `read` (a held one [id, where, Kind.HELD]): `preset`'s `hit_sound`, each hit kind's
## sound (`kind_looks`, in kind order), `cast` (Feel's `CAST_SOUND`, a carrier's with none), each
## kind of pickup's (`PickupSounds.ids`) and each loot tier's landing (`LootLooks.SOUNDS`, played by
## loot_landings.gd as a drop lands), the hub's blink and rune chime, an islet's rise
## (`islet_rise.gd`), a freed folk's shaft of light (`folk_beams.gd`) and a chamber's doors as they light
## and as a wizard votes at one (`chamber_door_looks.gd`), the way home (`torn_hole.gd`), and the run's ending (`ending_sounds.gd`).
static func feel_names(preset: FeelPresetScript, cast: StringName) -> Array:
	var found: Array = [[preset.hit_sound, "Feel's hit sound (its preset)"]]
	var kinds_named: Array = preset.kind_looks.keys()
	kinds_named.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
	for kind: Variant in kinds_named:
		var look: Dictionary = preset.kind_looks[kind]
		found.append([StringName(look.get("sound", "")), "Feel's %s hit (its preset's kind_looks)" % kind])
	found.append([cast, "Feel's cast sound (a carrier card with none of its own)"])
	for id: StringName in PickupSoundsScript.ids():
		found.append([id, "Feel's pickup sound (pickup_sounds.gd)"])
	for id: StringName in LootLooksScript.SOUNDS:
		found.append([id, "Feel's loot landing sound by tier (loot_looks.gd)"])
	found.append([HubSoundScript.BLINK_SOUND, "Feel's blink in the hub's dark (hub_sound.gd)"])
	found.append([RuneChimesScript.SOUND, "Feel's rune chime as a ring crosses a place (rune_chimes.gd)"])
	found.append([IsletRiseScript.RISE_SOUND, "Feel's chord as an islet rises in the hub (islet_rise.gd)"])
	found.append([FolkBeamsScript.SOUND, "Feel's shaft of light as a folk is freed (folk_beams.gd)"])
	found.append([ChamberDoorLooksScript.LIT_SOUND, "Feel's light of a chamber's doors (chamber_door_looks.gd)"])
	found.append([ChamberDoorLooksScript.VOTE_SOUND, "Feel's lamp as a wizard votes at a chamber's door (chamber_door_looks.gd)"])
	for id: StringName in TornHoleScript.SOUNDS:
		found.append([id, "Feel's way home as it opens (torn_hole.gd)"])
	for how: ShotShatter in AIR_BREAKS:
		found.append([how.sound, "the last shots breaking (%s)" % how.resource_path.get_file()])
	found.append([TornHoleScript.ROOM_TONE, "Feel's way home while it is open (torn_hole.gd)", Kind.HELD])
	for id: StringName in EndingSoundsScript.ids():
		found.append([id, "Feel's sound of the run's ending (ending/ending_sounds.gd)"])
	for id: StringName in EndingSoundsScript.CREDITS.layers:
		found.append([id, "Feel's music of the run's credits (ending/ending_music.tres)", Kind.MUSIC])
	for id: StringName in TrickShowScript.SOUNDS:
		found.append([id, "Feel's sound of the Magician's tricks (trick_show.gd)"])
	found.append([PasserScript.STEP_SOUND, "Feel's wizard going by behind the arches (passer.gd)", Kind.ACCENT])
	found.append([CatScript.PURR, "Feel's cat on the library's shelf (sleeping_cat.gd)", Kind.ACCENT])
	found.append([CatScript.GRUMBLE, "Feel's cat after a noise (sleeping_cat.gd)", Kind.ACCENT])
	found.append([HandScript.PATS_SOUND, "Feel's hand under the table (reaching_hand.gd)", Kind.ACCENT])
	found.append([HandScript.SPOON_SOUND, "Feel's hand as it finds the spoon (reaching_hand.gd)", Kind.ACCENT])
	for id: StringName in FenceSoundsScript.HUMS:
		found.append([id, "Feel's hum of the fences between shots (fence_sounds.gd)", Kind.HELD])
	found.append([LastDoorScript.OPENS_SOUND, "Feel's cat flap as it opens (last_door.gd)"])
	found.append([LastDoorScript.PEEKS_SOUND, "Feel's cat flap as something looks out (last_door.gd)", Kind.ACCENT])
	return found


## Reads every folder of `registry` (`get_folders`, `get_all`), `feel`'s own ids: pairs of
## [id, where] (`feel_names`), and the menus' sounds `ui` (`UiSounds.all`).
func read(registry: Node, feel: Array, ui: Array[StringName] = []) -> void:
	kinds.clear()
	where.clear()
	tracks.clear()
	track_owners.clear()
	beds.clear()
	bed_owners.clear()
	_read_things.clear()
	for pair: Array in feel:
		note(pair[0] as StringName, (pair[2] if pair.size() > 2 else Kind.ONE_SHOT) as Kind, pair[1] as String)
	for id: StringName in ui:
		note(id, Kind.UI, "the HUD's menu sound (UiSounds)")
	var folders: Array[StringName] = registry.call(&"get_folders")
	for folder: StringName in folders:
		var all: Array[Resource] = registry.call(&"get_all", folder)
		for resource: Resource in all:
			if resource is CueBase:
				_read_cue(resource as CueBase)
			elif resource is CarrierCard:
				for move: CarrierCard in (resource as CarrierCard).moves():
					note(move.cast_sound, Kind.ONE_SHOT, "carrier %s's cast" % (resource as CarrierCard).id)
					note(move.hit_sound, Kind.ONE_SHOT, "carrier %s's hit" % (resource as CarrierCard).id)
					note(move.held_sound, Kind.HELD, "carrier %s's held sound" % (resource as CarrierCard).id)
			elif resource is ElementBase:
				note((resource as ElementBase).cast_hint, Kind.ONE_SHOT, "infusion %s's cast hint" % (resource as ElementBase).id)
				note((resource as ElementBase).held_hint, Kind.HELD, "infusion %s's held hint" % (resource as ElementBase).id)
				note((resource as ElementBase).hit_hint, Kind.ONE_SHOT, "infusion %s's voice in a hit" % (resource as ElementBase).id)
				note((resource as ElementBase).status_hum, Kind.HELD, "infusion %s's status on a body" % (resource as ElementBase).id)
				note((resource as ElementBase).lent_chime, Kind.ONE_SHOT, "infusion %s's chime as a shot takes it from a flower bed" % (resource as ElementBase).id)
			elif resource is LodgerBase:
				note((resource as LodgerBase).voice, Kind.ONE_SHOT, "lodger %s's voice" % (resource as LodgerBase).id)
				note((resource as LodgerBase).clink, Kind.ONE_SHOT, "lodger %s against its cup" % (resource as LodgerBase).id)
			elif resource is EnemyBase:
				_read_enemy(resource as EnemyBase)
			elif resource is RoomBase:
				var room := resource as RoomBase
				_read_track(room.music, "room %s" % room.id)
				_read_bed(room.ambience, "room %s" % room.id)
				_read_art(room.scene, "room %s" % room.id)
	for id: StringName in WAITING_MUSIC:
		if not kinds.has(id):
			var track := MusicTrack.new()
			track.layers = [id]
			_read_track(track, WAITING_MUSIC[id])


## Every named id, in id order.
func ids() -> Array[StringName]:
	var found: Array[StringName] = []
	for id: StringName in kinds:
		found.append(id)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found


## Names `id` (empty: nothing) as played as `kind`, at `place`.
func note(id: StringName, kind: Kind, place: String) -> void:
	if id == &"":
		return
	if not kinds.has(id):
		kinds[id] = kind
		where[id] = PackedStringArray()
	if not where[id].has(place):
		where[id].append(place)


## The ambience whose layer or accent `id` is (null: none).
func bed_of(id: StringName) -> Ambience:
	for bed: Ambience in beds:
		for layer: AmbienceLayer in bed.layers:
			if layer != null and layer.sound == id:
				return bed
		for accent: AmbienceAccent in bed.accents:
			if accent != null and accent.sounds.has(id):
				return bed
	return null


## The decibels the accent `id` plays at in `bed` (the bed's and the accent's own; 0: not one of its), or at in no bed
## (null: a small sound of what lives in a room, `RoomNoises`).
static func accent_volume(bed: Ambience, id: StringName) -> float:
	if bed == null:
		return RoomNoisesScript.LEVEL
	for accent: AmbienceAccent in bed.accents:
		if accent != null and accent.sounds.has(id):
			return bed.volume + accent.volume
	return 0.0


## What the things placed in the room `scene` name for their animations (`RoomNoises.SOUNDS`), read with none of them made.
func _read_art(scene: PackedScene, owner: String) -> void:
	if scene == null:
		return
	var room: SceneState = scene.get_state()
	for i in room.get_node_count():
		var thing: PackedScene = room.get_node_instance(i)
		if thing == null or _read_things.has(thing):
			continue
		_read_things[thing] = true
		var parts: SceneState = thing.get_state()
		for node in parts.get_node_count():
			for at in parts.get_node_property_count(node):
				if parts.get_node_property_name(node, at) == SOUNDS_PROPERTY:
					for id: Variant in parts.get_node_property_value(node, at) as Dictionary:
						note(StringName(id), Kind.ACCENT, "%s's %s" % [owner, parts.get_node_name(0)])


func _read_cue(cue: CueBase) -> void:
	note(cue.sound, Kind.ONE_SHOT, "cue %s" % cue.id)
	for part: Dictionary in cue.parts:
		if StringName(part.get("part", "")) == &"held":
			note(StringName(part.get("sound", "")), Kind.HELD, "cue %s held" % cue.id)


func _read_enemy(enemy: EnemyBase) -> void:
	note(enemy.death_sound, Kind.ONE_SHOT, "enemy %s death" % enemy.id)
	if enemy.shatter != null:
		note(enemy.shatter.sound, Kind.ONE_SHOT, "enemy %s, its shots breaking as it falls" % enemy.id)
	_read_track(enemy.music, "enemy %s" % enemy.id)
	for at in enemy.phases.size():
		var phase: EnemyPhase = enemy.phases[at]
		if phase != null and phase.look != null:
			note(phase.look.sound, Kind.HELD, "enemy %s phase %d" % [enemy.id, at])
			if phase.look.shatter != null:
				note(phase.look.shatter.sound, Kind.ONE_SHOT, "enemy %s phase %d, its shots breaking" % [enemy.id, at])
		if phase != null:
			note(phase.burst_sound, Kind.ONE_SHOT, "enemy %s phase %d burst" % [enemy.id, at])
			for entry: EnemyAdds in phase.adds:
				if entry != null and entry.circle_sound != &"":
					note(entry.circle_sound, Kind.HELD, "adds circling enemy %s in phase %d" % [enemy.id, at])


func _read_track(track: MusicTrack, owner: String) -> void:
	if track == null:
		return
	if not tracks.has(track):
		tracks.append(track)
		track_owners.append(owner)
	for layer: StringName in track.layers:
		note(layer, Kind.MUSIC, "music of %s" % owner)


func _read_bed(bed: Ambience, owner: String) -> void:
	if bed == null:
		return
	if not beds.has(bed):
		beds.append(bed)
		bed_owners.append(owner)
	for layer: AmbienceLayer in bed.layers:
		if layer != null:
			note(layer.sound, Kind.BED, "ambience of %s" % owner)
	for accent: AmbienceAccent in bed.accents:
		if accent != null:
			for id: StringName in accent.sounds:
				note(id, Kind.ACCENT, "ambience of %s" % owner)
	if bed.dark != null and bed.dark != bed:
		_read_bed(bed.dark, "%s (dark)" % owner)
