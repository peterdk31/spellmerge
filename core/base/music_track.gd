class_name MusicTrack
extends Resource
## A piece of music as data (boss plan OB15, docs/milestones/boss-old-broom.md, "Sound"): a list of
## layers, each a sound id (`audio/music/<id>.ogg`, found by the registry as any sound; silent until
## the file exists), and how its intensity picks among them. A room names its own
## (`RoomBase.music`), and an enemy that lives overrides it (`EnemyBase.music`: a boss's music comes
## with the boss, decision 17); its phases raise the intensity (`EnemyPhase.intensity`).
##
## **Stacked** (the default), intensity n plays the first n layers together, in step (a calm bed,
## then drums over it); **not stacked**, it plays the nth alone (a second, more intense entry;
## decision 25: whoever makes the music chooses). **With `mixes`** it plays the layers its nth mix names, for
## a piece whose parts also leave (a boss's ghost form: only a voice and the piano). One plain track is one layer. Every layer starts
## together and keeps playing silent until its intensity comes, so they never drift apart; a change
## fades over `fade` seconds. Feel picks it and Audio plays it (`core/audio/music.gd`), drawn only: nothing in the
## game reads it.

## The most layers a track has.
const LAYERS_MOST: int = 4

## Its layers' sound ids, from the calmest.
@export var layers: Array[StringName] = []
## Whether an intensity plays every layer up to it (true) or that one alone (false).
@export var stacked: bool = true
## The layers each intensity plays together, by their place in `layers` (0: the first), an entry an
## intensity; empty: as `stacked` says.
@export var mixes: Array[PackedInt32Array] = []
## Seconds a layer, or the whole track, takes to fade in or out.
@export_range(0.0, 8.0, 0.05) var fade: float = 1.5
## Whether it waits, silent, while its room is dark, and comes in as the light reaches the room's edge
## (the hub's, held until its awakening's reveal reaches the coast: hub awakening HA7, Feel's
## `HubDark` says when). A room that is never dark plays it as ever.
@export var held_in_dark: bool = false
## The layers heard only as far as the room's candles are lit, by their place in `layers`: with half of them lit, at half
## their level (`Audio.light_music`, told by Feel's `hall_candles.gd`; a room that is no dark hall is all lit). Empty: none.
@export var by_light: PackedInt32Array = PackedInt32Array()


## How many intensities it has: past the last, it plays as at the last.
func intensities() -> int:
	return layers.size() if mixes.is_empty() else mixes.size()


## The first intensity that plays layer `layer` (0: none does).
func first_heard(layer: int) -> int:
	var heard := PackedByteArray()
	for at in range(1, intensities() + 1):
		audible(at, heard)
		if layer >= 0 and layer < layers.size() and heard[layer] == 1:
			return at
	return 0


## Which layers to hear at `intensity` (1: the first; past the last is the last mix or layer), 1 or 0 a layer,
## into `out` (grown to its layers when shorter; the rest 0).
func audible(intensity: int, out: PackedByteArray) -> void:
	var n: int = layers.size()
	if out.size() < n:
		out.resize(n)
	out.fill(0)
	if not mixes.is_empty():
		for layer: int in mixes[clampi(intensity, 1, mixes.size()) - 1]:
			if layer >= 0 and layer < n:
				out[layer] = 1
		return
	var at: int = clampi(intensity, 1, maxi(n, 1)) - 1
	for i in n:
		out[i] = 1 if (i <= at if stacked else i == at) else 0


## What is wrong with the track, one line each (empty when it is fine): no layer, an empty one, more
## than LAYERS_MOST, or a mix that plays nothing or a layer there is
## not, or a layer no mix plays.
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	if layers.is_empty():
		found.append("%s: its music has no layer" % owner)
	if layers.size() > LAYERS_MOST:
		found.append("%s: its music has %d layers, more than %d" % [owner, layers.size(), LAYERS_MOST])
	for i in layers.size():
		if layers[i] == &"":
			found.append("%s: its music's layer %d names no sound" % [owner, i])
	for i in mixes.size():
		if mixes[i].is_empty():
			found.append("%s: its music's mix %d plays no layer" % [owner, i])
		for layer: int in mixes[i]:
			if layer < 0 or layer >= layers.size():
				found.append("%s: its music's mix %d plays layer %d, which is not there" % [owner, i, layer])
	for layer: int in by_light:
		if layer < 0 or layer >= layers.size():
			found.append("%s: its music's by_light names layer %d, which is not there" % [owner, layer])
	if not mixes.is_empty():
		for i in layers.size():
			if first_heard(i) == 0:
				found.append("%s: its music's layer %d is in no mix" % [owner, i])
	return found
