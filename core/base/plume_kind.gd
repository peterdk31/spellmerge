class_name PlumeKind
extends Resource
## A kind of smoke plume (the owner, 2026-12-17: "If we went with the thick plume follow up, could
## we use it somewhere else aswell? If so, create it!"): a soft, billowing column of smoke that
## Feel raises where something smokes, drawn only (`gameplay/feel/plumes.gd`). One file per kind in
## `content/plumes/<id>.tres`; the registry finds it by its `id`, so a new use is a new file and no
## list is edited.
##
## Each plume is a stream of puffs. A puff is born small and dense where its source is, pushed off
## by `eject` (back along a moving source's way, out from a still one) and slowed by `drag`, rises
## `rise` pixels a second, wanders `drift` pixels to the side, grows from `size.x` to `size.y`
## pixels across, and thins and fades out over its `life` through its `colours`. Nothing pops: it
## fades in over the first `fade_in` of its life and is gone only once it has thinned to nothing
## (docs/STYLE.md, "Smooth"; its softness is an effect's).
##
## What raises it (any number of these; a kind naming none is raised only where something names it,
## a cue's `plume` part, `CueBase`):
## - `carriers`: the carrier cards (their ids) whose flying shots trail it. The card must draw its
##   shots with its own shader (`CarrierCard.look_shader`): Feel finds the shots by it.
## - `statuses`: the statuses (`ElementBase.status_id`: `burn`) whose bodies give it off while
##   they have one.
## - A `MoteSource` naming it (`MoteSource.plume`): a thing standing in the world (a prop in one of
##   its states, a room's art) raises it from where that source's motes leave, while the source
##   gives off (`gameplay/feel/source_motes.gd`).

## The most colours a kind's ramp has (`colours`), and the most kinds the shader holds.
const COLOURS_MOST: int = 3
const KINDS_MOST: int = 32
## The longest life a puff has (s), and the biggest a puff grows (px across).
const LIFE_MOST: float = 6.0
const SIZE_MOST: float = 96.0

## Unique name, also its file name.
@export var id: StringName = &""
## What raises it (above).
@export var carriers: Array[StringName] = []
@export var statuses: Array[StringName] = []
## Its colour over a puff's life, alpha its thickness: the first at its birth, the last at its end,
## evenly between (1 to COLOURS_MOST).
@export var colours: PackedColorArray = PackedColorArray([Color(0.45, 0.43, 0.42, 0.8), Color(0.55, 0.54, 0.54, 0.55), Color(0.62, 0.62, 0.64, 0.0)])
## Puffs a second from one source at full strength (High effects, the whole "Particle amount").
@export_range(0.0, 120.0, 0.5) var rate: float = 30.0
## A puff's size across (px) at its birth (x) and its end (y).
@export var size: Vector2 = Vector2(6.0, 24.0)
## Its life (s): the least (x) and the most (y).
@export var life: Vector2 = Vector2(1.0, 1.6)
## How fast it is pushed off its source (px/s) and how fast that push dies (a second's share).
@export_range(0.0, 200.0, 0.5) var eject: float = 20.0
@export_range(0.0, 20.0, 0.1) var drag: float = 3.0
## How fast it rises (px/s, up the screen) and how far it wanders to the side (px).
@export_range(-60.0, 60.0, 0.5) var rise: float = 10.0
@export_range(0.0, 40.0, 0.5) var drift: float = 4.0
## How far round its source it is born (px), and how far behind a moving one (px back along its way,
## spread over that many, so a fast shot's plume is unbroken between two frames).
@export_range(0.0, 64.0, 0.5) var spread: float = 2.0
@export_range(0.0, 64.0, 0.5) var behind: float = 0.0
@export_range(0.0, 64.0, 0.5) var streak: float = 0.0
## How far above its source's place it is born (px, up the screen): a body's middle over its feet.
@export_range(0.0, 64.0, 0.5) var lift: float = 0.0
## How lumpy a puff's edge is (0 a round puff, 1 a deep billow), and the share of its life it fades in.
@export_range(0.0, 1.0, 0.05) var billow: float = 0.5
@export_range(0.01, 0.5, 0.01) var fade_in: float = 0.12


func kind() -> StringName:
	return &"plume"


## Its colour at `share` (0 to 1) of a puff's life: its `colours` evenly between (as the shader).
func colour_at(share: float) -> Color:
	if colours.is_empty():
		return Color(0.0, 0.0, 0.0, 0.0)
	var at: float = clampf(share, 0.0, 1.0) * float(colours.size() - 1)
	var n: int = mini(floori(at), colours.size() - 1)
	return colours[n].lerp(colours[mini(n + 1, colours.size() - 1)], at - float(n))


## What is wrong with it, one line each (empty when nothing is).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id == &"":
		found.append("a plume kind needs an id")
	if colours.is_empty() or colours.size() > COLOURS_MOST:
		found.append("%s: it has 1 to %d colours, not %d" % [id, COLOURS_MOST, colours.size()])
	elif colours[colours.size() - 1].a > 0.0:
		found.append("%s: its last colour's alpha must be 0, so a puff thins to nothing (nothing pops)" % id)
	if life.x <= 0.0 or life.x > life.y or life.y > LIFE_MOST:
		found.append("%s: life goes from the least (x, above 0) to the most (y, at most %s s)" % [id, LIFE_MOST])
	if size.x <= 0.0 or size.y <= 0.0 or size.x > SIZE_MOST or size.y > SIZE_MOST:
		found.append("%s: size is above 0 and at most %s px" % [id, SIZE_MOST])
	for name: StringName in carriers + statuses:
		if name == &"":
			found.append("%s: a carrier or status it names has no id" % id)
	return found
