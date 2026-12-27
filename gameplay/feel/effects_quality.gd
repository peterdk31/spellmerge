extends RefCounted
## How much the screen's effects cost (the owner's one pass, 2026-11-22; docs/milestones/connected-biomes.md,
## "One pass"): one row of numbers a level, so the quality setting ("Effects")
## turns every effect down by choosing a row, and nothing else knows how ("Effects", `EffectsSetting` in
## core/settings: Low, Medium and High a row each, Auto a row chosen by the frames' times,
## `effects_auto.gd`; the owner's choice of 2026-11-21). The spectacle reads it
## (`Spectacle.set_effects_quality`) and hands each number to the effect it names; whether an effect
## is drawn at all stays its own setting ("Dynamic lighting", "Shadows", "Fog", "Dust in the air").
## View only.

enum Level { LOW, MEDIUM, HIGH }

## The level the game draws at unless told (the look the owner chose).
const DEFAULT_LEVEL: Level = Level.HIGH
## The rows: the light's cell (world px, one of LightGrid.CELLS) and whether it is smoothed between the
## cells' middles; the mist's layers of billows (1 to 3); the share of the air's motes given off (the
## rooms', the kinds' and the void's); the share of the floor's motes (a flat cover kind's: sparks
## over live water, steam's wisps) and whether its ripples, twinkles and wisps play (the floor's look,
## docs/milestones/floor-look.md: none of either at Low); the holes' lenses drawn at most (none at Low:
## their art alone) and the share of the motes spiralling into them (gameplay/feel/hole_looks.gd); the
## share of the motes gathering into the staff tips as casts wind up (gameplay/feel/wind_gathers.gd); the
## share of the smoke plumes' puffs born (gameplay/feel/plumes.gd: thinner at Low, never none);
## whether the spells' light lies on the floor too, or on things and bodies alone (gameplay/feel/world_glow.gd);
## whether the rooms' long shades fall on what stands in them, or on the floor alone (gameplay/feel/shade_field.gd; bodies throw theirs onto it at every level).
const ROWS: Dictionary[Level, Dictionary] = {
	Level.LOW: {&"light_cell": 16.0, &"light_smooth": true, &"mist_billows": 1, &"air_share": 0.5, &"floor_motes": 0.0, &"floor_shimmer": false, &"hole_warps": 0, &"hole_motes": 0.5, &"wind_motes": 0.5, &"plume_share": 0.4, &"glow_floor": false, &"shade_bodies": false},
	Level.MEDIUM: {&"light_cell": 8.0, &"light_smooth": true, &"mist_billows": 2, &"air_share": 0.75, &"floor_motes": 0.5, &"floor_shimmer": true, &"hole_warps": 8, &"hole_motes": 0.75, &"wind_motes": 0.75, &"plume_share": 0.7, &"glow_floor": true, &"shade_bodies": true},
	Level.HIGH: {&"light_cell": 8.0, &"light_smooth": true, &"mist_billows": 3, &"air_share": 1.0, &"floor_motes": 1.0, &"floor_shimmer": true, &"hole_warps": 8, &"hole_motes": 1.0, &"wind_motes": 1.0, &"plume_share": 1.0, &"glow_floor": true, &"shade_bodies": true},
}

## The level and its row's numbers (`_init`). Read only.
var level: Level = DEFAULT_LEVEL
var light_cell: float = 0.0
var light_smooth: bool = false
var mist_billows: int = 0
var air_share: float = 0.0
var floor_motes: float = 0.0
var floor_shimmer: bool = false
var hole_warps: int = 0
var hole_motes: float = 0.0
var wind_motes: float = 0.0
var plume_share: float = 0.0
var glow_floor: bool = true
var shade_bodies: bool = true


## The level a step cheaper than `at` (LOW stays LOW), and a step dearer (HIGH stays HIGH).
static func lower(at: Level) -> Level:
	return maxi(int(at) - 1, int(Level.LOW)) as Level


static func higher(at: Level) -> Level:
	return mini(int(at) + 1, int(Level.HIGH)) as Level


## The row the "Effects" setting's fixed `mode` names (`EffectsSetting`: LOW, MEDIUM, HIGH; AUTO's row is
## the watcher's, `effects_auto.gd`, and HIGH until it has watched).
static func of_setting(mode: int) -> Level:
	match mode:
		EffectsSetting.LOW:
			return Level.LOW
		EffectsSetting.MEDIUM:
			return Level.MEDIUM
	return Level.HIGH


## The "Effects" setting's word for `at` (`EffectsSetting.LOW`, MEDIUM, HIGH): what the menu shows
## Auto drawing.
static func setting_of(at: Level) -> int:
	match at:
		Level.LOW:
			return EffectsSetting.LOW
		Level.MEDIUM:
			return EffectsSetting.MEDIUM
	return EffectsSetting.HIGH


func _init(at: Level = DEFAULT_LEVEL) -> void:
	level = at if ROWS.has(at) else DEFAULT_LEVEL
	var row: Dictionary = ROWS[level]
	light_cell = row[&"light_cell"]
	light_smooth = row[&"light_smooth"]
	mist_billows = row[&"mist_billows"]
	air_share = row[&"air_share"]
	floor_motes = row[&"floor_motes"]
	floor_shimmer = row[&"floor_shimmer"]
	hole_warps = row[&"hole_warps"]
	hole_motes = row[&"hole_motes"]
	wind_motes = row[&"wind_motes"]
	plume_share = row[&"plume_share"]
	glow_floor = row[&"glow_floor"]
	shade_bodies = row[&"shade_bodies"]
