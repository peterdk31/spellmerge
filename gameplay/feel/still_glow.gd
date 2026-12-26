extends RefCounted
## The lights that stand still (lamps, candles, windows, flower beds: the spell light's spots) as the field's rows,
## so they light the sides of things and the floor's drawing as the spells do (the owner, 2026-12-26: "Can the new
## lighting system be used for every light in the game?"). On (`ON`) by their answer
## of the same day, "Yes, if it costs little": in the browser its cost could not be told from noise.
##
## A light of any source is one row of `spell_glow.gd`'s (ROW floats), and `R_KIND` in it is the one place that says
## how it lights: calm (PLAIN, a lamp's), or its element's way. These are written when the spots change, and
## `GlowField.hold_still` works them out only then and as a view crosses a cell: standing still they cost nothing a
## frame. A light that moves by itself (a carried lamp, live water) belongs with the moving ones (`SpellGlow.hold`).

const GlowScript := preload("res://gameplay/feel/spell_glow.gd")
const FieldScript := preload("res://gameplay/feel/glow_field.gd")
const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")

const ON: bool = true
## How strongly and how far a spot lights here, by its own strength and reach: its light already lifts the dark round it.
const STRENGTH: float = 0.55
const REACH: float = 0.9

var rows: PackedFloat32Array = PackedFloat32Array()
var count: int = 0
var _written: int = -1
var _dark: Vector2 = Vector2.INF


## The spots of `light` handed to `field` where they changed since: each with the strength of its place (`rooms`; the
## hub's `dark_place` before it, x < 0: none).
func step(field: FieldScript, light: SpellLightScript, rooms: RoomLightsScript, dark_place: Vector2) -> void:
	if light.spots_written == _written and dark_place == _dark:
		return
	_written = light.spots_written
	_dark = dark_place
	count = light.spot_count()
	rows.resize(count * GlowScript.ROW)
	rows.fill(0.0)
	var spots: PackedFloat32Array = light.spot_rows()
	for k in count:
		var s: int = k * SpellLightScript.STRIDE
		var i: int = k * GlowScript.ROW
		var at := Vector2(spots[s + SpellLightScript.ROW_X] + spots[s + SpellLightScript.SPOT_ROW_GROUND], spots[s + SpellLightScript.ROW_Y] + spots[s + SpellLightScript.SPOT_ROW_GROUND + 1])
		rows[i + GlowScript.R_AT] = at.x
		rows[i + GlowScript.R_AT + 1] = at.y
		rows[i + GlowScript.R_END] = at.x
		rows[i + GlowScript.R_END + 1] = at.y
		for c in 3:
			rows[i + GlowScript.R_COLOUR + c] = spots[s + SpellLightScript.SPOT_ROW_COLOUR + c]
		rows[i + GlowScript.R_STRENGTH] = spots[s + SpellLightScript.SPOT_ROW_STRENGTH] * STRENGTH
		rows[i + GlowScript.R_REACH] = spots[s + SpellLightScript.ROW_REACH] * REACH
		rows[i + GlowScript.R_KIND] = GlowScript.PLAIN
		rows[i + GlowScript.R_GAIN] = dark_place.x if dark_place.x >= 0.0 else (rooms.glow_at(at).x if rooms != null else 1.0)
	field.hold_still(rows, count)


## None from now on.
func let_go(field: FieldScript) -> void:
	if count > 0:
		field.hold_still(rows, 0)
	count = 0
	_written = -1
